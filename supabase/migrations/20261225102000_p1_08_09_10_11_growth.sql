-- P1-08, P1-09, P1-10, P1-11: Growth & Retention P1 backends (all flag-gated OFF).
-- No Commerce entities.

-- ============================================================================
-- P1-08: Loyalty / repeat-booking offers (FR-RT08, AT-56)
-- Zero rewards for reviews; budget & per-user abuse limits enforced.
-- ============================================================================
create table public.loyalty_offers (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid references public.brands(id),
  funding_source text not null check (funding_source in ('BRAND', 'PLATFORM')),
  title text not null check (btrim(title) <> ''),
  budget_egp numeric(10, 2) not null check (budget_egp > 0),
  spent_egp numeric(10, 2) not null default 0 check (spent_egp >= 0 and spent_egp <= budget_egp),
  discount_egp numeric(10, 2) not null check (discount_egp > 0),
  max_per_user integer not null default 1 check (max_per_user between 1 and 10),
  is_review_reward boolean not null default false check (not is_review_reward),
  valid_from timestamptz not null,
  valid_until timestamptz not null check (valid_until > valid_from),
  offer_status text not null default 'ACTIVE' check (offer_status in ('ACTIVE', 'PAUSED', 'EXHAUSTED', 'EXPIRED')),
  created_at timestamptz not null default clock_timestamp()
);

create index loyalty_offers_brand_idx on public.loyalty_offers(brand_id);

create table public.loyalty_offer_redemptions (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid not null references public.loyalty_offers(id),
  user_id uuid not null references public.profiles(user_id),
  booking_id uuid not null references public.service_bookings(id),
  redeemed_at timestamptz not null default clock_timestamp(),
  unique (offer_id, booking_id)
);

create index loyalty_redemptions_user_idx on public.loyalty_offer_redemptions(user_id);
create index loyalty_redemptions_booking_idx on public.loyalty_offer_redemptions(booking_id);

alter table public.loyalty_offers enable row level security;
alter table public.loyalty_offer_redemptions enable row level security;
revoke all on public.loyalty_offers, public.loyalty_offer_redemptions
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function command.p1_redeem_loyalty_offer(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'loyalty.redeemOffer';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  offer_id_val uuid := (req->>'aggregate_id')::uuid;
  booking_id_val uuid := (p->>'booking_id')::uuid;
  offer_row public.loyalty_offers;
  user_count integer;
  redemption_id uuid;
  audit_id uuid;
begin
  if not command._flag_enabled('loyalty_offers') then
    perform public.raise_command_error('FEATURE_DISABLED', 'LOYALTY_OFFERS_DISABLED');
  end if;

  select * into offer_row from public.loyalty_offers where id = offer_id_val for update;
  if not found or offer_row.offer_status <> 'ACTIVE'
    or clock_timestamp() < offer_row.valid_from
    or clock_timestamp() > offer_row.valid_until then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'LOYALTY_OFFER_UNAVAILABLE');
  end if;
  if offer_row.spent_egp + offer_row.discount_egp > offer_row.budget_egp then
    perform public.raise_command_error('BUDGET_EXCEEDED', 'LOYALTY_BUDGET_EXHAUSTED');
  end if;

  select count(*) into user_count
  from public.loyalty_offer_redemptions
  where offer_id = offer_row.id and user_id = actor;
  if user_count >= offer_row.max_per_user then
    perform public.raise_command_error('QUOTA_EXCEEDED', 'LOYALTY_USER_LIMIT_REACHED');
  end if;

  insert into public.loyalty_offer_redemptions(offer_id, user_id, booking_id)
  values (offer_row.id, actor, booking_id_val)
  returning id into redemption_id;

  update public.loyalty_offers
  set spent_egp = spent_egp + offer_row.discount_egp,
      offer_status = case when spent_egp + offer_row.discount_egp >= budget_egp then 'EXHAUSTED' else offer_status end
  where id = offer_row.id;

  audit_id := command._audit(
    req_id, actor, 'USER', scope, 'loyalty_offer_redemption', redemption_id,
    null, null, null, jsonb_build_object('offer_id', offer_row.id, 'booking_id', booking_id_val)
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', redemption_id, 'state', 'REDEEMED',
    'version', 1, 'next_action', null, 'audit_event_id', audit_id
  );
end;
$$;

-- ============================================================================
-- P1-09: Follow professionals (brands only, never model directory) & weekly digest
-- (FR-RT09, AT-55 P1 part)
-- ============================================================================
create table public.brand_follows (
  user_id uuid not null references public.profiles(user_id),
  brand_id uuid not null references public.brands(id),
  digest_opt_in boolean not null default false,
  created_at timestamptz not null default clock_timestamp(),
  primary key (user_id, brand_id)
);

create index brand_follows_brand_idx on public.brand_follows(brand_id);

alter table public.brand_follows enable row level security;
revoke all on public.brand_follows
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function authz._my_brand_follows()
returns table (brand_id uuid, digest_opt_in boolean, created_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select bf.brand_id, bf.digest_opt_in, bf.created_at
  from public.brand_follows bf
  where bf.user_id = auth.uid();
$$;

revoke all on function authz._my_brand_follows()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._my_brand_follows() to authenticated;

create or replace view public.v_my_brand_follows
with (security_invoker = true, security_barrier = true) as
  select * from authz._my_brand_follows();

revoke all on public.v_my_brand_follows
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_my_brand_follows to authenticated;

create function command.p1_toggle_brand_follow(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'follow.toggleBrand';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  target_brand uuid := (req->>'aggregate_id')::uuid;
  should_follow boolean := coalesce((p->>'follow')::boolean, true);
  digest_opt boolean := coalesce((p->>'digest_opt_in')::boolean, false);
  audit_id uuid;
begin
  if not command._flag_enabled('follow_and_digest') then
    perform public.raise_command_error('FEATURE_DISABLED', 'FOLLOW_DIGEST_DISABLED');
  end if;
  if target_brand is null or not exists (
    select 1 from public.brands where id = target_brand and brand_status = 'PUBLISHED'
  ) then
    perform public.raise_command_error('NOT_FOUND', 'PUBLISHED_BRAND_REQUIRED');
  end if;

  if should_follow then
    insert into public.brand_follows(user_id, brand_id, digest_opt_in)
    values (actor, target_brand, digest_opt)
    on conflict (user_id, brand_id) do update set digest_opt_in = excluded.digest_opt_in;
  else
    delete from public.brand_follows where user_id = actor and brand_id = target_brand;
  end if;

  audit_id := command._audit(
    req_id, actor, 'USER', scope, 'brand', target_brand,
    null, null, null, jsonb_build_object('follow', should_follow, 'digest_opt_in', digest_opt)
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', target_brand,
    'state', case when should_follow then 'FOLLOWED' else 'UNFOLLOWED' end,
    'version', 1, 'next_action', null, 'audit_event_id', audit_id
  );
end;
$$;

create function command.p1_select_digest_recipients(p_now timestamptz)
returns table (user_id uuid)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not command._flag_enabled('follow_and_digest') then
    return;
  end if;
  return query
  select distinct bf.user_id
  from public.brand_follows bf
  join public.engagement_preferences ep on ep.user_id = bf.user_id
  where bf.digest_opt_in = true
    and ep.marketing_opt_in = true
    and ep.weekly_marketing_cap > 0
    and (
      ep.quiet_hours_start is null or ep.quiet_hours_end is null
      or not (
        (p_now at time zone 'Africa/Cairo')::time >= ep.quiet_hours_start
        and (p_now at time zone 'Africa/Cairo')::time < ep.quiet_hours_end
      )
    );
end;
$$;

-- ============================================================================
-- P1-10: Marketing campaigns, segments, scheduled messages (FR-A22, AT-55/AT-61)
-- ============================================================================
create table public.marketing_campaigns (
  id uuid primary key default gen_random_uuid(),
  title text not null check (btrim(title) <> ''),
  segment_filter jsonb not null default '{}'::jsonb,
  campaign_status text not null default 'DRAFT'
    check (campaign_status in ('DRAFT', 'PENDING_APPROVAL', 'APPROVED', 'SCHEDULED', 'SENT', 'CANCELLED')),
  estimated_cost_egp numeric(10, 2) not null default 0 check (estimated_cost_egp >= 0),
  created_by uuid not null references public.profiles(user_id),
  approved_by uuid references public.profiles(user_id),
  scheduled_for timestamptz,
  created_at timestamptz not null default clock_timestamp(),
  check (approved_by is null or approved_by <> created_by)
);

create index marketing_campaigns_created_by_idx on public.marketing_campaigns(created_by);
create index marketing_campaigns_approved_by_idx on public.marketing_campaigns(approved_by);

create table public.marketing_campaign_deliveries (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.marketing_campaigns(id) on delete cascade,
  user_id uuid not null references public.profiles(user_id),
  delivery_status text not null check (delivery_status in (
    'DRY_RUN', 'QUEUED', 'SUPPRESSED_NO_CONSENT', 'SUPPRESSED_QUIET_HOURS', 'SUPPRESSED_CAP', 'SENT'
  )),
  created_at timestamptz not null default clock_timestamp(),
  unique (campaign_id, user_id)
);

create index marketing_deliveries_user_idx on public.marketing_campaign_deliveries(user_id);

alter table public.marketing_campaigns enable row level security;
alter table public.marketing_campaign_deliveries enable row level security;
revoke all on public.marketing_campaigns, public.marketing_campaign_deliveries
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function command.admin_dry_run_campaign(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.dryRunCampaign';
  actor uuid := command._require_admin(scope, 'CMS_PUBLISH', true);
  campaign_id_val uuid := (req->>'aggregate_id')::uuid;
  req_id uuid := (req->>'request_id')::uuid;
  suppressed_count integer := 0;
  eligible_count integer := 0;
  audit_id uuid;
begin
  if not command._flag_enabled('marketing_campaigns') then
    perform public.raise_command_error('FEATURE_DISABLED', 'MARKETING_CAMPAIGNS_DISABLED');
  end if;
  if campaign_id_val is null or not exists (select 1 from public.marketing_campaigns where id = campaign_id_val) then
    perform public.raise_command_error('NOT_FOUND', 'CAMPAIGN_NOT_FOUND');
  end if;

  insert into public.marketing_campaign_deliveries(campaign_id, user_id, delivery_status)
  select
    campaign_id_val,
    ep.user_id,
    case
      when ep.marketing_opt_in is not true then 'SUPPRESSED_NO_CONSENT'
      when ep.weekly_marketing_cap <= 0 then 'SUPPRESSED_CAP'
      else 'DRY_RUN'
    end
  from public.engagement_preferences ep
  on conflict (campaign_id, user_id) do update
    set delivery_status = excluded.delivery_status;

  select
    count(*) filter (where delivery_status = 'DRY_RUN'),
    count(*) filter (where delivery_status <> 'DRY_RUN')
  into eligible_count, suppressed_count
  from public.marketing_campaign_deliveries
  where campaign_id = campaign_id_val;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'marketing_campaign', campaign_id_val,
    null, null, null,
    jsonb_build_object('eligible', eligible_count, 'suppressed', suppressed_count)
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', campaign_id_val, 'state', 'DRY_RUN',
    'version', 1, 'next_action', jsonb_build_object('eligible', eligible_count, 'suppressed', suppressed_count)::text,
    'audit_event_id', audit_id
  );
end;
$$;

create function command.admin_approve_marketing_campaign(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'admin.approveMarketingCampaign';
  actor uuid := command._require_admin(scope, 'CMS_PUBLISH', true);
  campaign_id_val uuid := (req->>'aggregate_id')::uuid;
  req_id uuid := (req->>'request_id')::uuid;
  camp public.marketing_campaigns;
  audit_id uuid;
begin
  if not command._flag_enabled('marketing_campaigns') then
    perform public.raise_command_error('FEATURE_DISABLED', 'MARKETING_CAMPAIGNS_DISABLED');
  end if;
  select * into camp from public.marketing_campaigns where id = campaign_id_val for update;
  if not found or camp.campaign_status not in ('DRAFT', 'PENDING_APPROVAL') then
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'CAMPAIGN_NOT_APPROVABLE');
  end if;
  if camp.created_by = actor then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'SELF_APPROVAL_NOT_ALLOWED');
  end if;

  update public.marketing_campaigns
  set campaign_status = 'APPROVED', approved_by = actor
  where id = campaign_id_val;

  audit_id := command._audit(
    req_id, actor, 'ADMIN', scope, 'marketing_campaign', campaign_id_val,
    null, null, null, jsonb_build_object('campaign_status', 'APPROVED')
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', campaign_id_val, 'state', 'APPROVED',
    'version', 1, 'next_action', null, 'audit_event_id', audit_id
  );
end;
$$;

-- ============================================================================
-- P1-11: Referral / ambassador program (FR-A23, AT-56, AT-61)
-- ============================================================================
create table public.referral_codes (
  code text primary key check (char_length(code) between 6 and 24),
  referrer_user_id uuid not null unique references public.profiles(user_id),
  terms_accepted_at timestamptz not null,
  max_rewards integer not null default 5 check (max_rewards between 1 and 20),
  created_at timestamptz not null default clock_timestamp()
);

create table public.referral_claims (
  id uuid primary key default gen_random_uuid(),
  code text not null references public.referral_codes(code),
  referrer_user_id uuid not null references public.profiles(user_id),
  referred_user_id uuid not null unique references public.profiles(user_id),
  device_fingerprint text not null check (btrim(device_fingerprint) <> ''),
  claim_status text not null default 'PENDING' check (claim_status in ('PENDING', 'QUALIFIED', 'REJECTED_FRAUD', 'REWARDED')),
  created_at timestamptz not null default clock_timestamp(),
  check (referrer_user_id <> referred_user_id)
);

create index referral_claims_code_idx on public.referral_claims(code);
create index referral_claims_referrer_idx on public.referral_claims(referrer_user_id);

alter table public.referral_codes enable row level security;
alter table public.referral_claims enable row level security;
revoke all on public.referral_codes, public.referral_claims
  from public, anon, authenticated, service_role, edge_command, edge_verification;

create function command.p1_claim_referral(req jsonb)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  scope constant text := 'referral.claim';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  req_id uuid := (req->>'request_id')::uuid;
  ref_code text := upper(btrim(coalesce(p->>'code', '')));
  device_fp text := btrim(coalesce(p->>'device_fingerprint', ''));
  code_row public.referral_codes;
  rewarded_count integer;
  claim_id uuid;
  audit_id uuid;
begin
  if not command._flag_enabled('verified_referral_program') then
    perform public.raise_command_error('FEATURE_DISABLED', 'REFERRAL_PROGRAM_DISABLED');
  end if;
  if ref_code = '' or device_fp = '' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_REFERRAL_CLAIM');
  end if;

  select * into code_row from public.referral_codes where code = ref_code for update;
  if not found then
    perform public.raise_command_error('NOT_FOUND', 'REFERRAL_CODE_NOT_FOUND');
  end if;
  if code_row.referrer_user_id = actor then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'SELF_REFERRAL_REJECTED');
  end if;

  if exists (
    select 1 from public.referral_claims rc
    where rc.referrer_user_id = code_row.referrer_user_id
      and rc.device_fingerprint = device_fp
  ) then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'DUPLICATE_DEVICE_REFERRAL');
  end if;

  select count(*) into rewarded_count
  from public.referral_claims
  where code = ref_code and claim_status in ('PENDING', 'QUALIFIED', 'REWARDED');
  if rewarded_count >= code_row.max_rewards then
    perform public.raise_command_error('QUOTA_EXCEEDED', 'REFERRAL_REWARD_LIMIT_REACHED');
  end if;

  insert into public.referral_claims(code, referrer_user_id, referred_user_id, device_fingerprint)
  values (ref_code, code_row.referrer_user_id, actor, device_fp)
  returning id into claim_id;

  audit_id := command._audit(
    req_id, actor, 'USER', scope, 'referral_claim', claim_id,
    null, null, null, jsonb_build_object('code', ref_code, 'claim_status', 'PENDING')
  );
  return jsonb_build_object(
    'request_id', req_id, 'entity_id', claim_id, 'state', 'PENDING',
    'version', 1, 'next_action', null, 'audit_event_id', audit_id
  );
end;
$$;

revoke all on function command.p1_redeem_loyalty_offer(jsonb),
  command.p1_toggle_brand_follow(jsonb),
  command.p1_select_digest_recipients(timestamptz),
  command.admin_dry_run_campaign(jsonb),
  command.admin_approve_marketing_campaign(jsonb),
  command.p1_claim_referral(jsonb)
  from public, anon, authenticated, service_role, edge_command, edge_verification;

grant execute on function command.p1_redeem_loyalty_offer(jsonb),
  command.p1_toggle_brand_follow(jsonb),
  command.p1_select_digest_recipients(timestamptz),
  command.admin_dry_run_campaign(jsonb),
  command.admin_approve_marketing_campaign(jsonb),
  command.p1_claim_referral(jsonb)
  to edge_command;
