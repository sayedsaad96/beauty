alter table public.promotion_grants
  add column version integer not null default 1 check (version>0),
  add column created_at timestamptz not null default now(),
  add column revoked_at timestamptz;

create index promo_grant_audit_history_idx on public.audit_events(target_id,created_at,id)
  where target_type='promotion_grant';

create function private.promo_target_owner(p_brand uuid,p_actor uuid)
returns uuid language plpgsql stable set search_path='' as $$
declare
  owner_id uuid;
begin
  select m.user_id into owner_id
  from public.brands b join public.brand_memberships m on m.brand_id=b.id
  where b.id=p_brand and b.brand_status='PUBLISHED' and m.member_role='OWNER' and m.status='ACTIVE'
    and not exists(select 1 from public.account_restrictions r where r.subject_type='BRAND' and r.subject_id=b.id
      and r.scope='ACCOUNT' and r.starts_at<=clock_timestamp() and (r.ends_at is null or r.ends_at>clock_timestamp()));
  if owner_id is null or not exists(
    select 1 from public.profiles p join auth.users u on u.id=p.user_id and u.deleted_at is null
    where p.user_id=owner_id and p.account_status='ACTIVE'
  ) or command._account_scope_restricted(owner_id,'ACCOUNT',clock_timestamp()) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','PROMO_BRAND_NOT_ELIGIBLE');
  end if;
  if owner_id=p_actor then perform public.raise_command_error('FORBIDDEN_SCOPE','SELF_GRANT_FORBIDDEN'); end if;
  return owner_id;
end;
$$;

create function private.promo_check_founder_claim(p_claim uuid,p_brand uuid,p_owner uuid)
returns void language plpgsql stable set search_path='' as $$
begin
  if not exists (
    select 1 from public.campaign_invite_claims c
    join public.campaign_invites i on i.id=c.invite_id
    join public.brands b on b.id=p_brand and b.brand_type::text=i.target_role
    where c.id=p_claim and c.brand_id=p_brand and c.user_id=p_owner and c.activated_at is not null
  ) then perform public.raise_command_error('FORBIDDEN_SCOPE','FOUNDER_CLAIM_NOT_ELIGIBLE'); end if;
  if exists(select 1 from public.promotion_grants g where g.invite_claim_id=p_claim) then
    perform public.raise_command_error('ILLEGAL_TRANSITION','FOUNDER_CLAIM_ALREADY_GRANTED');
  end if;
end;
$$;

create function private.promo_parse_date(p_value text)
returns timestamptz language plpgsql stable set search_path='' as $$
begin
  if coalesce(p_value,'') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}([.][0-9]{1,6})?(Z|[+-][0-9]{2}:[0-9]{2})$' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PROMO_DATES');
  end if;
  return p_value::timestamptz;
end;
$$;

create function private.promo_assert_window(p_start timestamptz,p_end timestamptz)
returns void language plpgsql set search_path='' as $$
begin
  if p_start is null or p_end is null or not isfinite(p_start) or not isfinite(p_end)
    or p_end<=p_start or p_end<=clock_timestamp() then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PROMO_DATES');
  end if;
end;
$$;

create function command._admin_promo_grant(req jsonb,p_scope text)
returns jsonb language plpgsql set search_path='' as $$
declare
  actor uuid := command._require_admin(p_scope,'GRANTS_MANAGE',true);
  p jsonb := req->'payload';
  reason_value text := btrim(p->>'reason_text');
  target uuid;
  target_brand uuid;
  owner_id uuid;
  expected integer;
  rid uuid;
  idem uuid;
  starts timestamptz;
  expires timestamptz;
  benefit uuid;
  benefit_version integer;
  founder_claim uuid;
  bundle_status public.benefit_bundle_status;
  grant_row public.promotion_grants%rowtype;
  before_state jsonb;
  audit_id uuid;
  result jsonb;
begin
  if req->>'command' is distinct from p_scope or jsonb_typeof(p) is distinct from 'object'
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string'
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or jsonb_typeof(p->'reason_text') is distinct from 'string' or char_length(reason_value) not between 1 and 500 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PROMO_REQUEST');
  end if;
  target := (req->>'aggregate_id')::uuid;
  rid := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  if p_scope='admin.grantPromo' then
    if req->'expected_version' is distinct from 'null'::jsonb
      or p-array['benefit_bundle_id','bundle_version','starts_at','expires_at','reason_text','invite_claim_id']<>'{}'
      or jsonb_typeof(p->'benefit_bundle_id') is distinct from 'string'
      or jsonb_typeof(p->'bundle_version') is distinct from 'number' or p->>'bundle_version' !~ '^[1-9][0-9]{0,9}$'
      or (p ? 'invite_claim_id' and jsonb_typeof(p->'invite_claim_id') is distinct from 'string') then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_PROMO_REQUEST');
    end if;
    benefit := (p->>'benefit_bundle_id')::uuid;
    benefit_version := (p->>'bundle_version')::integer;
    founder_claim := (p->>'invite_claim_id')::uuid;
    starts := private.promo_parse_date(p->>'starts_at');
    expires := private.promo_parse_date(p->>'expires_at');
    target_brand := target;
  else
    if jsonb_typeof(req->'expected_version') is distinct from 'number' or req->>'expected_version' !~ '^[1-9][0-9]{0,9}$'
      or (p_scope='admin.revokePromo' and p-'reason_text'<>'{}')
      or (p_scope='admin.extendPromo' and p-array['reason_text','expires_at']<>'{}') then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_PROMO_REQUEST');
    end if;
    expected := (req->>'expected_version')::integer;
    if p_scope='admin.extendPromo' then expires := private.promo_parse_date(p->>'expires_at'); end if;
  end if;

  result := command._idempotency_begin(actor,p_scope,idem,encode(sha256(
    convert_to(jsonb_build_array(target,expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;
  -- Serialize writes for one brand and use the existing exclusion constraint
  -- as the final invariant across every writer.
  perform pg_advisory_xact_lock_shared(73024002);
  if target_brand is null then
    select g.target_id into target_brand from public.promotion_grants g where g.id=target and g.target_type='BRAND';
    if not found then perform public.raise_command_error('NOT_FOUND','PROMO_GRANT_NOT_FOUND'); end if;
  end if;
  perform 1 from public.brands b where b.id=target_brand for no key update;
  if p_scope in ('admin.grantPromo','admin.extendPromo') then
    owner_id := private.promo_target_owner(target_brand,actor);
  end if;
  if p_scope='admin.grantPromo' then
    perform private.promo_assert_window(starts,expires);
    select b.status into bundle_status from public.benefit_bundles b
    where b.id=benefit and b.version=benefit_version and b.code='PRO' for share;
    if bundle_status is distinct from 'APPROVED' then
      perform public.raise_command_error('VALIDATION_ERROR','BENEFIT_BUNDLE_NOT_APPROVED');
    end if;
    if founder_claim is not null then
      perform 1 from public.campaign_invite_claims c where c.id=founder_claim for update;
      perform private.promo_check_founder_claim(founder_claim,target_brand,owner_id);
    end if;
    insert into public.promotion_grants(target_type,target_id,benefit_bundle_id,bundle_version,starts_at,expires_at,
      reason,source,invite_claim_id,issued_by,idempotency_key)
    values ('BRAND',target_brand,benefit,benefit_version,starts,expires,reason_value,
      case when founder_claim is null then 'MANUAL_ADMIN' else 'FOUNDER_INVITE' end,founder_claim,actor,idem)
    returning * into grant_row;
    if founder_claim is not null then
      insert into public.campaign_attributions(claim_id,event) values (founder_claim,'GRANTED');
    end if;
  else
    select * into grant_row from public.promotion_grants g where g.id=target and g.target_type='BRAND' for update;
    if not found then perform public.raise_command_error('NOT_FOUND','PROMO_GRANT_NOT_FOUND'); end if;
    if grant_row.version<>expected then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
    if grant_row.grant_status<>'ACTIVE' or grant_row.expires_at<=clock_timestamp() then
      perform public.raise_command_error('ILLEGAL_TRANSITION','PROMO_GRANT_NOT_ACTIVE');
    end if;
    before_state := jsonb_build_object('status',grant_row.grant_status,'expires_at',grant_row.expires_at,'version',grant_row.version);
    if p_scope='admin.extendPromo' then
      if expires<=grant_row.expires_at then perform public.raise_command_error('VALIDATION_ERROR','PROMO_EXPIRY_MUST_EXTEND'); end if;
      select b.status into bundle_status from public.benefit_bundles b
      where b.id=grant_row.benefit_bundle_id and b.version=grant_row.bundle_version and b.code='PRO' for share;
      if bundle_status is distinct from 'APPROVED' then
        perform public.raise_command_error('VALIDATION_ERROR','BENEFIT_BUNDLE_NOT_APPROVED');
      end if;
      update public.promotion_grants g set expires_at=expires,version=g.version+1 where g.id=target returning * into grant_row;
    else
      update public.promotion_grants g set grant_status='REVOKED',revoked_by=actor,revoked_reason=reason_value,
        revoked_at=clock_timestamp(),version=g.version+1 where g.id=target returning * into grant_row;
    end if;
  end if;
  audit_id := command._audit(rid,actor,'ADMIN',p_scope,'promotion_grant',grant_row.id,null,reason_value,before_state,
    jsonb_strip_nulls(jsonb_build_object('status',grant_row.grant_status,'version',grant_row.version,'target_id',target_brand,
      'starts_at',grant_row.starts_at,'expires_at',grant_row.expires_at,'benefit_bundle_id',grant_row.benefit_bundle_id,
      'bundle_version',grant_row.bundle_version,'source',grant_row.source,'invite_claim_id',grant_row.invite_claim_id)));
  result := jsonb_build_object('request_id',rid,'entity_id',grant_row.id,'state',grant_row.grant_status,
    'version',grant_row.version,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,p_scope,idem,result);
  return result;
exception
  when exclusion_violation then
    perform public.raise_command_error('GRANT_OVERLAP','GRANT_OVERLAP');
    return null;
  when unique_violation then
    perform public.raise_command_error('VALIDATION_ERROR','IDEMPOTENCY_KEY_REUSED');
    return null;
  when data_exception then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PROMO_REQUEST');
    return null;
end;
$$;

create function command.admin_grant_promo(req jsonb) returns jsonb
language sql security definer set search_path='' as $$ select command._admin_promo_grant(req,'admin.grantPromo') $$;
create function command.admin_extend_or_revoke_promo(req jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
  if coalesce(req->>'command','') not in ('admin.extendPromo','admin.revokePromo') then
    perform public.raise_command_error('FORBIDDEN_SCOPE','PROMO_COMMAND_NOT_ALLOWED');
  end if;
  return command._admin_promo_grant(req,req->>'command');
end;
$$;
revoke all on function private.promo_target_owner(uuid,uuid),private.promo_check_founder_claim(uuid,uuid,uuid),
  private.promo_parse_date(text),private.promo_assert_window(timestamptz,timestamptz),command._admin_promo_grant(jsonb,text),
  command.admin_grant_promo(jsonb),command.admin_extend_or_revoke_promo(jsonb)
from public,anon,authenticated,service_role,edge_command;
grant execute on function command.admin_grant_promo(jsonb),command.admin_extend_or_revoke_promo(jsonb) to edge_command;

create function authz._admin_promotion_grants()
returns table(id uuid,brand_id uuid,brand_name text,benefit_bundle_id uuid,bundle_version integer,limits jsonb,
  starts_at timestamptz,expires_at timestamptz,grant_status public.grant_status,effective_status text,
  source text,invite_claim_id uuid,version integer,created_at timestamptz,revoked_at timestamptz)
language sql stable security definer set search_path='' as $$
  select g.id,g.target_id,b.name,g.benefit_bundle_id,g.bundle_version,bundle.limits,g.starts_at,g.expires_at,g.grant_status,
    case when g.grant_status='REVOKED' then 'REVOKED'
      when g.grant_status='EXPIRED' or g.expires_at<=statement_timestamp() then 'EXPIRED'
      when g.starts_at>statement_timestamp() then 'SCHEDULED'
      when g.expires_at<=statement_timestamp()+interval '14 days' then 'EXPIRING_SOON' else 'ACTIVE' end,
    g.source,g.invite_claim_id,g.version,g.created_at,g.revoked_at
  from public.promotion_grants g join public.benefit_bundles bundle
    on bundle.id=g.benefit_bundle_id and bundle.version=g.bundle_version
  left join public.brands b on b.id=g.target_id
  where g.target_type='BRAND' and (select authz.auth_admin_can('GRANTS_MANAGE') and authz.auth_is_active());
$$;
create view public.v_admin_promotion_grants with (security_invoker=true) as select * from authz._admin_promotion_grants();

create function authz._admin_promo_grant_detail(p_grant uuid)
returns jsonb language sql stable security definer set search_path='' as $$
  select to_jsonb(g) || jsonb_build_object('history',coalesce((
    select jsonb_agg(to_jsonb(a) order by a.created_at,a.id) from (
      select a.id,a.action_code,a.actor_user_id,a.reason_text,a.before,a.after,a.created_at
      from public.audit_events a where a.target_type='promotion_grant' and a.target_id=g.id
        and a.action_code in ('admin.grantPromo','admin.extendPromo','admin.revokePromo')
      order by a.created_at desc,a.id desc limit 100
    ) a
  ),'[]'))
  from authz._admin_promotion_grants() g where g.id=p_grant;
$$;
create function public.admin_promo_grant_detail(p_grant uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  select authz._admin_promo_grant_detail(p_grant);
$$;

create function authz._admin_promo_grant_preview(p_brand uuid,p_bundle uuid,p_bundle_version integer,
  p_starts_at timestamptz,p_expires_at timestamptz,p_invite_claim_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  owner_id uuid;
  limits jsonb;
begin
  if not (authz.auth_admin_can('GRANTS_MANAGE') and authz.auth_is_active()) then return null; end if;
  owner_id := private.promo_target_owner(p_brand,(select auth.uid()));
  perform private.promo_assert_window(p_starts_at,p_expires_at);
  select b.limits into limits from public.benefit_bundles b
  where b.id=p_bundle and b.version=p_bundle_version and b.code='PRO' and b.status='APPROVED';
  if not found then perform public.raise_command_error('VALIDATION_ERROR','BENEFIT_BUNDLE_NOT_APPROVED'); end if;
  if p_invite_claim_id is not null then
    perform private.promo_check_founder_claim(p_invite_claim_id,p_brand,owner_id);
  end if;
  return jsonb_build_object('brand_id',p_brand,'benefit_bundle_id',p_bundle,'bundle_version',p_bundle_version,
    'limits',limits,'starts_at',p_starts_at,'expires_at',p_expires_at,'price_amount',0,'currency','EGP',
    'overlap',exists(select 1 from public.promotion_grants g where g.target_type='BRAND' and g.target_id=p_brand
      and g.grant_status='ACTIVE' and tstzrange(g.starts_at,g.expires_at,'[)') && tstzrange(p_starts_at,p_expires_at,'[)')));
end;
$$;
create function public.admin_promo_grant_preview(p_brand uuid,p_bundle uuid,p_bundle_version integer,
  p_starts_at timestamptz,p_expires_at timestamptz,p_invite_claim_id uuid default null)
returns jsonb language sql security invoker set search_path='' as $$
  select authz._admin_promo_grant_preview(p_brand,p_bundle,p_bundle_version,p_starts_at,p_expires_at,p_invite_claim_id);
$$;
revoke all on public.v_admin_promotion_grants from public,anon,authenticated,service_role,edge_command;
grant select on public.v_admin_promotion_grants to authenticated;
revoke all on function authz._admin_promotion_grants(),authz._admin_promo_grant_detail(uuid),public.admin_promo_grant_detail(uuid),
  authz._admin_promo_grant_preview(uuid,uuid,integer,timestamptz,timestamptz,uuid),
  public.admin_promo_grant_preview(uuid,uuid,integer,timestamptz,timestamptz,uuid)
from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._admin_promotion_grants(),authz._admin_promo_grant_detail(uuid),public.admin_promo_grant_detail(uuid),
  authz._admin_promo_grant_preview(uuid,uuid,integer,timestamptz,timestamptz,uuid),
  public.admin_promo_grant_preview(uuid,uuid,integer,timestamptz,timestamptz,uuid) to authenticated;

alter table public.notifications drop constraint notifications_category_check,
  add constraint notifications_category_check check (category in
    ('BOOKING_TRANSACTIONAL','COLLABORATION_OPERATIONAL','SAFETY_ALERT','GRANT_OPERATIONAL'));

create function private.materialize_promo_reminder(p_event private.outbox_events)
returns void language plpgsql set search_path='' as $$
declare
  grant_row public.promotion_grants%rowtype;
  lead text := p_event.payload->>'lead_days';
begin
  if p_event.aggregate_type<>'promotion_grant' or p_event.event_type<>'grant.expiry_reminder'
    or coalesce(lead,'') not in ('14','3')
    or not coalesce(pg_input_is_valid(p_event.payload->>'expires_at','timestamptz'),false) then return; end if;
  select * into grant_row from public.promotion_grants g
  where g.id=p_event.aggregate_id and g.target_type='BRAND' for share;
  if not found or grant_row.grant_status<>'ACTIVE' or grant_row.expires_at<=clock_timestamp()
    or grant_row.expires_at<>(p_event.payload->>'expires_at')::timestamptz
    or not exists(select 1 from private.grant_expiry_reminders r where r.grant_id=grant_row.id
      and r.expires_at=grant_row.expires_at and r.lead_days=lead::integer) then return; end if;

  insert into public.notifications(user_id,event_id,category,template_key,target_type,target_id)
  select m.user_id,p_event.id,'GRANT_OPERATIONAL','grant_expiry_reminder_'||lead||'_days',
    'promotion_grant',grant_row.id
  from public.brand_memberships m
  join public.profiles profile on profile.user_id=m.user_id and profile.account_status='ACTIVE'
  join auth.users u on u.id=m.user_id and u.deleted_at is null
  where m.brand_id=grant_row.target_id and m.member_role='OWNER' and m.status='ACTIVE'
    and not command._account_scope_restricted(m.user_id,'ACCOUNT',clock_timestamp())
  on conflict (user_id,event_id) do nothing;
end;
$$;
revoke all on function private.materialize_promo_reminder(private.outbox_events)
from public,anon,authenticated,service_role,edge_command;

create or replace function command.deliver_outbox_event(p_event uuid,p_claim uuid,p_push boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare
  e private.outbox_events%rowtype;
begin
  perform command._require_dispatch_job();
  select * into e from private.outbox_events where id=p_event and claim_token=p_claim for update;
  if not found then return false; end if;
  if e.status='DONE' then return true; end if;
  if e.status<>'PROCESSING' or e.lease_expires_at<=clock_timestamp() then return false; end if;
  perform command.materialize_notifications(p_event,p_claim);
  perform private.specialize_collaboration_notification(e);
  perform private.materialize_notification_reminder(p_event);
  perform private.materialize_promo_reminder(e);
  perform command.process_retention_fact(p_event,p_claim);
  if p_push then perform command.enqueue_notification_push(p_event,p_claim); end if;
  if not command.complete_outbox(p_event,p_claim) then raise sqlstate 'P8027'; end if;
  return true;
exception when sqlstate 'P8027' then return false;
end;
$$;
