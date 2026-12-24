create type public.benefit_bundle_status as enum ('DRAFT','APPROVED','RETIRED');
create type public.subscription_state as enum ('FREE','TRIAL_ACTIVE','TRIAL_EXPIRED','PAID_ACTIVE','PAID_CANCEL_SCHEDULED','PAID_EXPIRED');
create type public.grant_status as enum ('ACTIVE','EXPIRED','REVOKED');
create type public.invite_status as enum ('ACTIVE','EXHAUSTED','EXPIRED','REVOKED');

create function private.valid_benefit_limits(p_limits jsonb)
returns boolean language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(p_limits) = 'object' then coalesce(
    p_limits->>'insights_level' in ('BASIC','EXTENDED_90D')
    and (p_limits - array['portfolio_published_max','branches_max','managers_max','castings_published_per_month','insights_level']) = '{}'::jsonb
    and (select bool_and(coalesce(jsonb_typeof(p_limits->key) = 'number'
      and p_limits->>key ~ '^(0|[1-9][0-9]{0,8})$', false))
      from unnest(array['portfolio_published_max','branches_max','managers_max','castings_published_per_month']) as fields(key)), false)
  else false end;
$$;

create table public.pricing_plans (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code in ('FREE','PROFESSIONAL_PRO')),
  audience text not null default 'BRAND' check (audience = 'BRAND'),
  status text not null default 'ACTIVE' check (status in ('ACTIVE','RETIRED'))
);

create table public.benefit_bundles (
  id uuid primary key default gen_random_uuid(),
  code text not null check (btrim(code) <> ''),
  version integer not null check (version > 0),
  status public.benefit_bundle_status not null default 'DRAFT',
  limits jsonb not null check (private.valid_benefit_limits(limits)),
  approved_by uuid references auth.users(id) on delete set null,
  approved_at timestamptz,
  unique (code, version),
  unique (id, version),
  check (status <> 'APPROVED' or approved_at is not null)
);

create table public.plan_entitlements (
  plan_id uuid primary key references public.pricing_plans(id),
  benefit_bundle_id uuid not null references public.benefit_bundles(id)
);

create table public.subscription_states (
  brand_id uuid primary key references public.brands(id) on delete cascade,
  plan_id uuid not null references public.pricing_plans(id),
  state public.subscription_state not null default 'FREE',
  trial_started_at timestamptz,
  trial_expires_at timestamptz,
  paid_verified_until timestamptz,
  version integer not null default 1 check (version > 0),
  check (state <> 'TRIAL_ACTIVE' or (trial_started_at is not null and trial_expires_at > trial_started_at and trial_expires_at is not null)),
  check (state not in ('PAID_ACTIVE','PAID_CANCEL_SCHEDULED') or paid_verified_until is not null)
);

create table public.campaign_invites (
  id uuid primary key default gen_random_uuid(),
  code_hash text not null unique,
  code_hint text not null check (char_length(code_hint) = 4),
  invitation_batch_id uuid,
  campaign_id uuid,
  target_role text not null check (target_role in ('MAKEUP_ARTIST','BEAUTY_CENTER','MODEL')),
  seat_limit integer not null check (seat_limit > 0),
  seats_claimed integer not null default 0 check (seats_claimed between 0 and seat_limit),
  expires_at timestamptz not null,
  invite_status public.invite_status not null default 'ACTIVE',
  created_by uuid references auth.users(id) on delete set null
);

create table public.campaign_invite_claims (
  id uuid primary key default gen_random_uuid(),
  invite_id uuid not null references public.campaign_invites(id),
  user_id uuid not null references auth.users(id),
  brand_id uuid references public.brands(id),
  claimed_at timestamptz not null default now(),
  activated_at timestamptz check (activated_at >= claimed_at),
  unique (invite_id, user_id)
);
create index campaign_invite_claims_user_idx on public.campaign_invite_claims(user_id);

create table public.campaign_attributions (
  id uuid primary key default gen_random_uuid(),
  claim_id uuid not null references public.campaign_invite_claims(id),
  event text not null check (event in ('CLAIMED','ACTIVATED','GRANTED','EXPIRED')),
  occurred_at timestamptz not null default now()
);

create table public.promotion_grants (
  id uuid primary key default gen_random_uuid(),
  target_type text not null check (target_type in ('BRAND','USER')),
  target_id uuid not null,
  benefit_bundle_id uuid not null,
  bundle_version integer not null,
  starts_at timestamptz not null,
  expires_at timestamptz not null check (expires_at > starts_at),
  grant_status public.grant_status not null default 'ACTIVE',
  reason text not null check (btrim(reason) <> ''),
  source text not null check (source in ('MANUAL_ADMIN','FOUNDER_INVITE')),
  invite_claim_id uuid references public.campaign_invite_claims(id),
  issued_by uuid references auth.users(id) on delete set null,
  idempotency_key uuid not null unique,
  revoked_by uuid references auth.users(id) on delete set null,
  revoked_reason text,
  foreign key (benefit_bundle_id, bundle_version) references public.benefit_bundles(id, version),
  exclude using gist (target_type with =, target_id with =, tstzrange(starts_at,expires_at,'[)') with &&)
    where (grant_status = 'ACTIVE')
);

create function private.guard_benefit_bundle() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.status <> 'DRAFT' and (new.code,new.version,new.limits,new.approved_at) is distinct from
    (old.code,old.version,old.limits,old.approved_at) then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'BENEFIT_BUNDLE_IMMUTABLE');
  end if;
  if (old.status <> 'DRAFT' and new.status = 'DRAFT') or (old.status = 'RETIRED' and new.status <> 'RETIRED') then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'BENEFIT_BUNDLE_STATE_INVALID');
  end if;
  return new;
end;
$$;
create trigger guard_benefit_bundle before update on public.benefit_bundles
for each row execute function private.guard_benefit_bundle();

create function private.guard_promotion_grant() returns trigger
language plpgsql set search_path = '' as $$
declare approval public.benefit_bundle_status;
begin
  if new.grant_status = 'ACTIVE' and (tg_op = 'INSERT' or old.grant_status <> 'ACTIVE'
    or new.benefit_bundle_id is distinct from old.benefit_bundle_id) then
    select status into approval from public.benefit_bundles where id=new.benefit_bundle_id for share;
    if approval is distinct from 'APPROVED' then
      perform public.raise_command_error('VALIDATION_ERROR', 'BENEFIT_BUNDLE_NOT_APPROVED');
    end if;
  end if;
  return new;
end;
$$;
create trigger guard_promotion_grant before insert or update on public.promotion_grants
for each row execute function private.guard_promotion_grant();

create function private.guard_paid_subscription() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.state in ('PAID_ACTIVE','PAID_CANCEL_SCHEDULED','PAID_EXPIRED')
    and not command._flag_enabled('PAID_SUBSCRIPTIONS') then
    perform public.raise_command_error('FEATURE_DISABLED', 'COMMAND_FEATURE_DISABLED');
  end if;
  return new;
end;
$$;
create trigger guard_paid_subscription before insert or update on public.subscription_states
for each row execute function private.guard_paid_subscription();

create function command._effective_entitlement_at(p_brand uuid, p_at timestamptz)
returns jsonb language sql stable security definer set search_path = '' as $$
  with candidates as (
    select 1 as priority,'PAID' as source,b.limits,s.paid_verified_until as expires_at
    from public.subscription_states s
    join public.pricing_plans p on p.id=s.plan_id and p.code='PROFESSIONAL_PRO' and p.status='ACTIVE'
    join public.plan_entitlements e on e.plan_id=p.id
    join public.benefit_bundles b on b.id=e.benefit_bundle_id and b.status='APPROVED'
    where s.brand_id=p_brand and s.state in ('PAID_ACTIVE','PAID_CANCEL_SCHEDULED') and p_at<s.paid_verified_until
      and command._flag_enabled('PAID_SUBSCRIPTIONS')
    union all
    select 2,'PROMOTIONAL_GRANT',b.limits,g.expires_at
    from public.promotion_grants g join public.benefit_bundles b
      on b.id=g.benefit_bundle_id and b.version=g.bundle_version and b.status in ('APPROVED','RETIRED')
    where g.target_type='BRAND' and g.target_id=p_brand and g.grant_status='ACTIVE'
      and tstzrange(g.starts_at,g.expires_at,'[)') @> p_at
    union all
    select 3,'TRIAL',b.limits,s.trial_expires_at
    from public.subscription_states s
    join public.pricing_plans p on p.id=s.plan_id and p.code='PROFESSIONAL_PRO' and p.status='ACTIVE'
    join public.plan_entitlements e on e.plan_id=p.id
    join public.benefit_bundles b on b.id=e.benefit_bundle_id and b.status='APPROVED'
    where s.brand_id=p_brand and s.state='TRIAL_ACTIVE' and p_at>=s.trial_started_at and p_at<s.trial_expires_at
    union all
    select 4,'FREE_BASE',b.limits,null::timestamptz
    from public.pricing_plans p join public.plan_entitlements e on e.plan_id=p.id
    join public.benefit_bundles b on b.id=e.benefit_bundle_id and b.status='APPROVED'
    where p.code='FREE' and p.status='ACTIVE'
  )
  select jsonb_build_object('source',source,'limits',limits,'expires_at',expires_at) from candidates
  where exists (select 1 from public.brands where id=p_brand) and p_at is not null
  order by priority limit 1;
$$;

create function command._effective_entitlement(p_brand uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select command._effective_entitlement_at(p_brand,now());
$$;

create function command._check_quota(p_brand uuid,p_limit_key text,p_current_count bigint)
returns void language plpgsql stable security definer set search_path = '' as $$
declare limits jsonb := command._effective_entitlement(p_brand)->'limits';
begin
  if p_current_count is null or p_current_count<0 or jsonb_typeof(limits->p_limit_key) is distinct from 'number' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_ENTITLEMENT_QUOTA');
  end if;
  if p_current_count >= (limits->>p_limit_key)::bigint then
    perform public.raise_command_error('QUOTA_EXCEEDED','QUOTA_EXCEEDED');
  end if;
end;
$$;

create function private.brand_castings_this_month(p_brand uuid)
returns bigint language plpgsql stable set search_path = '' as $$
declare
  month_start timestamp := date_trunc('month',now() at time zone 'Africa/Cairo');
  total bigint;
begin
  -- The castings relation is introduced by M6-05.
  if to_regclass('public.castings') is null then return 0; end if;
  select count(*) into total from public.castings
  where brand_id=p_brand and published_at >= (month_start at time zone 'Africa/Cairo')
    and published_at < ((month_start + interval '1 month') at time zone 'Africa/Cairo');
  return total;
end;
$$;

create function authz._my_brand_entitlement()
returns table (brand_id uuid,source text,limits jsonb,usage jsonb,expires_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select m.brand_id, snapshot.value->>'source', snapshot.value->'limits', jsonb_build_object(
    'branches',(select count(*) from public.branches where brand_id=m.brand_id),
    'managers',(select count(*) from public.brand_memberships where brand_id=m.brand_id and member_role='MANAGER'
      and (status='ACTIVE' or (status='INVITED' and invite_expires_at>now()))),
    'portfolio_published',(select count(*) from public.portfolio_items where brand_id=m.brand_id and publish_status='PUBLISHED'),
    'castings_published_this_month',private.brand_castings_this_month(m.brand_id)
  ), (snapshot.value->>'expires_at')::timestamptz
  from public.brand_memberships m
  cross join lateral (select command._effective_entitlement(m.brand_id) as value) snapshot
  where m.user_id=(select auth.uid()) and m.status='ACTIVE' and (select authz.auth_is_active())
    and snapshot.value is not null;
$$;

create view public.v_my_brand_entitlement with (security_invoker = true) as select * from authz._my_brand_entitlement();

alter table public.pricing_plans enable row level security;
alter table public.benefit_bundles enable row level security;
alter table public.plan_entitlements enable row level security;
alter table public.subscription_states enable row level security;
alter table public.promotion_grants enable row level security;
alter table public.campaign_invites enable row level security;
alter table public.campaign_invite_claims enable row level security;
alter table public.campaign_attributions enable row level security;

revoke all on public.pricing_plans,public.benefit_bundles,public.plan_entitlements,public.subscription_states,
  public.promotion_grants,public.campaign_invites,public.campaign_invite_claims,public.campaign_attributions,
  public.v_my_brand_entitlement from public,anon,authenticated,service_role,edge_command;
grant select on public.pricing_plans,public.plan_entitlements to anon,authenticated;
grant select (id,code,version,status,limits,approved_at) on public.benefit_bundles to anon,authenticated;
grant select on public.subscription_states,public.campaign_invite_claims,public.v_my_brand_entitlement to authenticated;
grant select (id,target_type,target_id,benefit_bundle_id,bundle_version,starts_at,expires_at,grant_status,source)
  on public.promotion_grants to authenticated;

create policy plan_public_read on public.pricing_plans for select to anon,authenticated using (status='ACTIVE');
create policy bundle_public_read on public.benefit_bundles for select to anon,authenticated using (status='APPROVED');
create policy plan_entitlement_public_read on public.plan_entitlements for select to anon,authenticated
  using (exists (select 1 from public.benefit_bundles where id=benefit_bundle_id and status='APPROVED')
    and exists (select 1 from public.pricing_plans where id=plan_id and status='ACTIVE'));
create policy subscription_owner_read on public.subscription_states for select to authenticated
  using (authz.auth_brand_role(brand_id)='OWNER');
create policy promotion_owner_read on public.promotion_grants for select to authenticated
  using (case target_type when 'BRAND' then authz.auth_brand_role(target_id)='OWNER'
    else target_id=(select auth.uid()) and (select authz.auth_is_active()) end);
create policy invite_claim_owner_read on public.campaign_invite_claims for select to authenticated
  using (user_id=(select auth.uid()) and (select authz.auth_is_active()));

revoke all on function private.valid_benefit_limits(jsonb),private.guard_benefit_bundle(),private.guard_promotion_grant(),
  private.guard_paid_subscription(),command._effective_entitlement_at(uuid,timestamptz),command._effective_entitlement(uuid),
  command._check_quota(uuid,text,bigint),private.brand_castings_this_month(uuid),authz._my_brand_entitlement()
  from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._my_brand_entitlement() to authenticated;
