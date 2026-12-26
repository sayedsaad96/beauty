-- Forward-only migration: narrow authenticated read views for app/DB compatibility,
-- booking hold expiry & refund eligibility, and default-OFF P1 read views.
-- Security invariant: zero SECURITY DEFINER functions in public; all helpers live in authz.*
-- with fixed search_path, narrow grants, and security_invoker + security_barrier views.

-- 1. Verification status for the signed-in user only (no raw table select).
create function authz._my_verification_status()
returns table (
  result public.verification_result,
  checked_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $projection$
  select vc.result, vc.checked_at, vc.expires_at, vc.created_at
  from public.verification_checks vc
  where vc.subject_user_id = (select auth.uid())
    and (select authz.auth_is_active());
$projection$;
revoke all on function authz._my_verification_status()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._my_verification_status() to authenticated;

create or replace view public.v_my_verification_status
with (security_invoker = true, security_barrier = true) as
select * from authz._my_verification_status();
revoke all on public.v_my_verification_status
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_my_verification_status to authenticated;

-- 2. Brand ownership recovery status for the requester only (no raw table select).
create function authz._my_ownership_recovery_requests()
returns table (
  id uuid,
  brand_id uuid,
  status text,
  decided_at timestamptz,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $projection$
  select r.id, r.brand_id, r.status, r.decided_at, r.created_at
  from public.brand_ownership_recovery_requests r
  where r.requester_user_id = (select auth.uid())
    and (select authz.auth_is_active());
$projection$;
revoke all on function authz._my_ownership_recovery_requests()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._my_ownership_recovery_requests() to authenticated;

create or replace view public.v_my_ownership_recovery_requests
with (security_invoker = true, security_barrier = true) as
select * from authz._my_ownership_recovery_requests();
revoke all on public.v_my_ownership_recovery_requests
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_my_ownership_recovery_requests to authenticated;

-- 3. Expose deposit_hold_expires_at and refund_eligible_on_cancel on booking views.
-- Keep original 30 columns (and customer_phone at position 31 on v_brand_bookings)
-- strictly in place so CREATE OR REPLACE VIEW only appends trailing columns.
create function authz.booking_refund_eligible_on_cancel(
  p_policy_id uuid,
  p_policy_version integer,
  p_booking_status text
)
returns boolean
language sql stable security definer set search_path = '' as $fn$
  select p_booking_status in ('CANCELLED_BY_CLIENT', 'CANCELLED_BY_BUSINESS')
    and exists (
      select 1
      from public.policies p
      where p.id = p_policy_id
        and p.version = p_policy_version
        and p.refund_rules #> array['on_cancellation', p_booking_status] = 'true'::jsonb
    );
$fn$;
revoke all on function authz.booking_refund_eligible_on_cancel(uuid, integer, text)
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz.booking_refund_eligible_on_cancel(uuid, integer, text) to authenticated;

create or replace view public.v_my_bookings with (security_invoker = true) as
select
  b.id,
  b.code,
  b.brand_id,
  b.branch_id,
  b.client_user_id,
  b.brand_customer_id,
  b.booking_status,
  b.booking_origin,
  b.external_channel,
  b.customer_relationship,
  b.location_mode,
  b.client_area_id,
  b.scheduled_start_at,
  b.scheduled_end_at,
  b.currency,
  b.subtotal_snapshot,
  b.travel_fee_snapshot,
  b.total_snapshot,
  b.policy_id,
  b.policy_version,
  b.requires_approval_snapshot,
  b.request_expires_at,
  b.created_via,
  b.created_by_user_id,
  b.rebook_of_booking_id,
  b.completed_at,
  b.client_completion_ack_at,
  b.review_eligible_at,
  b.version,
  b.created_at,
  b.deposit_hold_expires_at
from public.service_bookings b
where b.client_user_id = (select auth.uid());

create or replace view public.v_brand_bookings with (security_invoker = true) as
select
  b.id,
  b.code,
  b.brand_id,
  b.branch_id,
  b.client_user_id,
  b.brand_customer_id,
  b.booking_status,
  b.booking_origin,
  b.external_channel,
  b.customer_relationship,
  b.location_mode,
  b.client_area_id,
  b.scheduled_start_at,
  b.scheduled_end_at,
  b.currency,
  b.subtotal_snapshot,
  b.travel_fee_snapshot,
  b.total_snapshot,
  b.policy_id,
  b.policy_version,
  b.requires_approval_snapshot,
  b.request_expires_at,
  b.created_via,
  b.created_by_user_id,
  b.rebook_of_booking_id,
  b.completed_at,
  b.client_completion_ack_at,
  b.review_eligible_at,
  b.version,
  b.created_at,
  authz.crm_booking_phone(b.brand_id, b.branch_id, b.brand_customer_id) as customer_phone,
  b.deposit_hold_expires_at,
  authz.booking_refund_eligible_on_cancel(b.policy_id, b.policy_version, b.booking_status) as refund_eligible_on_cancel
from public.service_bookings b
where authz.booking_brand_access(b.id, 'BOOKINGS_VIEW');

revoke all on public.v_my_bookings, public.v_brand_bookings
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_my_bookings, public.v_brand_bookings to authenticated;

-- 4. P1 flag-gated read views (all return 0 rows while their respective flag is OFF).

create function authz._p1_loyalty_offers()
returns table (
  id uuid,
  brand_id uuid,
  funding_source text,
  title text,
  discount_egp numeric(10, 2),
  budget_egp numeric(10, 2),
  spent_egp numeric(10, 2),
  max_per_user integer,
  is_review_reward boolean,
  valid_from timestamptz,
  valid_until timestamptz,
  offer_status text
)
language sql stable security definer set search_path = '' as $projection$
  select
    o.id,
    o.brand_id,
    o.funding_source,
    o.title,
    o.discount_egp,
    o.budget_egp,
    o.spent_egp,
    o.max_per_user,
    o.is_review_reward,
    o.valid_from,
    o.valid_until,
    o.offer_status
  from public.loyalty_offers o
  where command._flag_enabled('loyalty_offers')
    and (select authz.auth_is_active())
    and o.offer_status = 'ACTIVE'
    and o.is_review_reward = false;
$projection$;
revoke all on function authz._p1_loyalty_offers()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._p1_loyalty_offers() to authenticated;

create or replace view public.v_p1_loyalty_offers
with (security_invoker = true, security_barrier = true) as
select * from authz._p1_loyalty_offers();
revoke all on public.v_p1_loyalty_offers
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_p1_loyalty_offers to authenticated;

create function authz._my_referral_program()
returns table (
  referral_code text,
  used_count bigint,
  max_rewards integer,
  terms_accepted boolean
)
language sql stable security definer set search_path = '' as $projection$
  select
    rc.code as referral_code,
    (
      select count(*)::bigint
      from public.referral_claims cl
      where cl.code = rc.code
        and cl.claim_status in ('PENDING', 'QUALIFIED', 'REWARDED')
    ) as used_count,
    rc.max_rewards,
    (rc.terms_accepted_at is not null) as terms_accepted
  from public.referral_codes rc
  where command._flag_enabled('verified_referral_program')
    and (select authz.auth_is_active())
    and rc.referrer_user_id = (select auth.uid());
$projection$;
revoke all on function authz._my_referral_program()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._my_referral_program() to authenticated;

create or replace view public.v_my_referral_program
with (security_invoker = true, security_barrier = true) as
select * from authz._my_referral_program();
revoke all on public.v_my_referral_program
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_my_referral_program to authenticated;

create function authz._admin_cms_schedule_reviews()
returns table (
  id uuid,
  collection_id uuid,
  review_state text,
  scheduled_publish_at timestamptz,
  submitted_by uuid,
  approved_by uuid,
  reason_text text,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $projection$
  select
    r.id,
    r.collection_id,
    r.review_state,
    r.scheduled_publish_at,
    r.submitted_by,
    r.approved_by,
    r.reason_text,
    r.created_at
  from public.cms_schedule_reviews r
  where command._flag_enabled('cms_scheduling')
    and (select authz.auth_admin_can('CMS_PUBLISH'))
  order by r.created_at desc;
$projection$;
revoke all on function authz._admin_cms_schedule_reviews()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._admin_cms_schedule_reviews() to authenticated;

create or replace view public.v_admin_cms_schedule_reviews
with (security_invoker = true, security_barrier = true) as
select * from authz._admin_cms_schedule_reviews();
revoke all on public.v_admin_cms_schedule_reviews
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_admin_cms_schedule_reviews to authenticated;

create function authz._admin_marketing_campaigns()
returns table (
  id uuid,
  title text,
  segment_filter jsonb,
  campaign_status text,
  estimated_cost_egp numeric(10, 2),
  created_by uuid,
  approved_by uuid,
  scheduled_for timestamptz,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $projection$
  select
    c.id,
    c.title,
    c.segment_filter,
    c.campaign_status,
    c.estimated_cost_egp,
    c.created_by,
    c.approved_by,
    c.scheduled_for,
    c.created_at
  from public.marketing_campaigns c
  where command._flag_enabled('marketing_campaigns')
    and (select authz.auth_admin_can('CMS_PUBLISH'))
  order by c.created_at desc;
$projection$;
revoke all on function authz._admin_marketing_campaigns()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._admin_marketing_campaigns() to authenticated;

create or replace view public.v_admin_marketing_campaigns
with (security_invoker = true, security_barrier = true) as
select * from authz._admin_marketing_campaigns();
revoke all on public.v_admin_marketing_campaigns
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_admin_marketing_campaigns to authenticated;

create function authz._admin_action_requests()
returns table (
  id uuid,
  action_type text,
  payload jsonb,
  estimated_cost_egp numeric(10, 2),
  cost_cap_egp numeric(10, 2),
  requested_by uuid,
  approved_by uuid,
  request_status text,
  reason_text text,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $projection$
  select
    r.id,
    r.action_type,
    r.payload,
    r.estimated_cost_egp,
    r.cost_cap_egp,
    r.requested_by,
    r.approved_by,
    r.request_status,
    r.reason_text,
    r.created_at
  from public.admin_action_requests r
  where command._flag_enabled('p1_admin_roles_sso')
    and (select authz.auth_admin_can('GRANTS_MANAGE'))
  order by r.created_at desc;
$projection$;
revoke all on function authz._admin_action_requests()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._admin_action_requests() to authenticated;

create or replace view public.v_admin_action_requests
with (security_invoker = true, security_barrier = true) as
select * from authz._admin_action_requests();
revoke all on public.v_admin_action_requests
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_admin_action_requests to authenticated;

create function authz._brand_crm_account_link_requests()
returns table (
  id uuid,
  brand_id uuid,
  brand_customer_id uuid,
  client_user_id uuid,
  initiated_by text,
  otp_verified_at timestamptz,
  consent_granted boolean,
  link_status text,
  created_at timestamptz
)
language sql stable security definer set search_path = '' as $projection$
  select
    lr.id,
    c.brand_id,
    lr.brand_customer_id,
    lr.client_user_id,
    lr.initiated_by,
    lr.otp_verified_at,
    lr.consent_granted,
    lr.link_status,
    lr.created_at
  from public.crm_account_link_requests lr
  join public.brand_customers c on c.id = lr.brand_customer_id
  where command._flag_enabled('crm_bulk_import')
    and authz.auth_brand_can(c.brand_id, null, 'CRM_VIEW')
  order by lr.created_at desc;
$projection$;
revoke all on function authz._brand_crm_account_link_requests()
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant execute on function authz._brand_crm_account_link_requests() to authenticated;

create or replace view public.v_brand_crm_account_link_requests
with (security_invoker = true, security_barrier = true) as
select * from authz._brand_crm_account_link_requests();
revoke all on public.v_brand_crm_account_link_requests
  from public, anon, authenticated, service_role, edge_command, edge_verification;
grant select on public.v_brand_crm_account_link_requests to authenticated;
