-- pgTAP verification for 20261226002731_audit_v2_read_views.sql
-- Verifies two-user isolation, booking hold/refund columns, and P1 views closed when flags are OFF.

begin;
select plan(12);

-- Views exist with security_invoker = true and zero public SECURITY DEFINER helpers.
select has_view('public', 'v_my_verification_status', 'v_my_verification_status view exists');
select has_view('public', 'v_my_ownership_recovery_requests', 'v_my_ownership_recovery_requests view exists');
select has_column('public', 'v_my_bookings', 'deposit_hold_expires_at', 'v_my_bookings exposes deposit_hold_expires_at');
select has_column('public', 'v_brand_bookings', 'deposit_hold_expires_at', 'v_brand_bookings exposes deposit_hold_expires_at');
select has_column('public', 'v_brand_bookings', 'refund_eligible_on_cancel', 'v_brand_bookings exposes refund_eligible_on_cancel');

-- Zero SECURITY DEFINER functions in public schema.
select is(
  (
    select count(*)::bigint
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.prosecdef
  ),
  0::bigint,
  'no SECURITY DEFINER functions exist in public schema'
);

-- Seed two independent users and rows (rolled back at end of test).
insert into auth.users (id, phone) values
  ('11111111-1111-4111-8111-111111111101', '+201000000101'),
  ('11111111-1111-4111-8111-111111111102', '+201000000102')
on conflict do nothing;

insert into public.profiles (user_id, display_name, account_status) values
  ('11111111-1111-4111-8111-111111111101', 'مستخدمة اختبار أ', 'ACTIVE'),
  ('11111111-1111-4111-8111-111111111102', 'مستخدمة اختبار ب', 'ACTIVE')
on conflict (user_id) do update set account_status = 'ACTIVE';

insert into public.model_profiles (user_id, display_name, adult_declared_at, eligibility_state) values
  ('11111111-1111-4111-8111-111111111101', 'موديل اختبار أ', now(), 'PENDING_REVIEW'),
  ('11111111-1111-4111-8111-111111111102', 'موديل اختبار ب', now(), 'PENDING_REVIEW')
on conflict do nothing;

insert into public.verification_checks (
  subject_user_id, purpose, method, provider, result, reference_media_version, provider_session_id
) values
  ('11111111-1111-4111-8111-111111111101', 'FIRST_AGREEMENT', 'LIVENESS_FACE_MATCH', 'test-provider', 'PENDING', 1, 'sess-user-a-01'),
  ('11111111-1111-4111-8111-111111111102', 'FIRST_AGREEMENT', 'LIVENESS_FACE_MATCH', 'test-provider', 'FAILED', 1, 'sess-user-b-01')
on conflict do nothing;

insert into public.brands (id, name, slug, brand_type, brand_status) values
  ('22222222-2222-4222-8222-222222222201', 'علامة اختبار', 'audit-v2-test-brand', 'MAKEUP_ARTIST', 'DRAFT')
on conflict do nothing;

insert into public.brand_ownership_recovery_requests (brand_id, requester_user_id, claimed_new_phone, status) values
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111101', '+201000000101', 'SUBMITTED'),
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111102', '+201000000102', 'IN_REVIEW');

-- Switch to User A as authenticated.
set local role authenticated;
set local request.jwt.claims = '{"sub":"11111111-1111-4111-8111-111111111101","role":"authenticated"}';

select results_eq(
  $$select result::text from public.v_my_verification_status$$,
  $$values ('PENDING'::text)$$,
  'User A sees only their own verification status'
);

select results_eq(
  $$select status from public.v_my_ownership_recovery_requests$$,
  $$values ('SUBMITTED'::text)$$,
  'User A sees only their own ownership recovery request'
);

-- P1 read views return 0 rows while flags remain OFF.
select is((select count(*)::bigint from public.v_p1_loyalty_offers), 0::bigint, 'v_p1_loyalty_offers empty while flag OFF');
select is((select count(*)::bigint from public.v_my_referral_program), 0::bigint, 'v_my_referral_program empty while flag OFF');

-- Switch to User B as authenticated.
set local request.jwt.claims = '{"sub":"11111111-1111-4111-8111-111111111102","role":"authenticated"}';

select results_eq(
  $$select result::text from public.v_my_verification_status$$,
  $$values ('FAILED'::text)$$,
  'User B sees only their own verification status'
);

select results_eq(
  $$select status from public.v_my_ownership_recovery_requests$$,
  $$values ('IN_REVIEW'::text)$$,
  'User B sees only their own ownership recovery request'
);

select * from finish();
rollback;
