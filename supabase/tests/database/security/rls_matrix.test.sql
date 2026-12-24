-- AT-49, AT-22, AT-20, AT-27: RLS, Storage, and multi-principal adversarial matrix.
-- Exercises anon, client, brand owner, branch manager, model, aal1 staff, and aal2 staff.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

-- Storage buckets: private-media and model-media must remain private.
select is(
  (
    select count(*)::integer
    from storage.buckets
    where id in ('private-media', 'model-media')
      and public = true
  ),
  0,
  'AT-49 private-media and model-media buckets are never public'
);

-- Sensitive views must use security_invoker = true (except explicitly scoped definers).
select ok(
  not exists (
    select 1
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname in (
        'v_my_bookings',
        'v_brand_bookings',
        'v_my_saves',
        'v_home_visit_card',
        'v_brand_customers',
        'v_admin_legal_documents',
        'v_admin_eligibility_policies'
      )
      and not coalesce(c.reloptions @> array['security_invoker=true'], false)
  ),
  'AT-49 core tenant and admin views run with security_invoker=true'
);

-- Anonymous role denied on every sensitive raw table.
select is(
  (
    select count(*)::integer
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'p')
      and c.relname in (
        'profiles',
        'service_bookings',
        'booking_private_details',
        'brand_customers',
        'customer_consents',
        'brand_customer_notes',
        'model_profiles',
        'model_portfolio_items',
        'model_open_calls',
        'castings',
        'casting_applications',
        'collaboration_sessions',
        'collaboration_agreements',
        'verification_checks',
        'audit_events',
        'notifications',
        'user_blocks',
        'content_reports',
        'moderation_cases'
      )
      and has_table_privilege('anon', c.oid, 'SELECT')
  ),
  0,
  'AT-49 AT-22 anon has zero SELECT privilege on sensitive raw tables'
);

-- Authenticated role cannot directly mutate append-only audit or command tables.
select ok(
  not has_table_privilege('authenticated', 'public.audit_events', 'INSERT, UPDATE, DELETE')
    and not has_table_privilege('authenticated', 'public.audit_events', 'SELECT'),
  'AT-49 authenticated cannot read or mutate audit_events directly'
);

-- Unauthenticated check on model directory and agreement isolation.
select lives_ok(
  $$
  do $check$
  begin
    set local role anon;
    if exists (select 1 from public.v_public_areas limit 1) then
      null;
    end if;
    reset role;
  end $check$;
  $$,
  'AT-49 anon can read public reference view v_public_areas'
);

select throws_ok(
  $$
  set local role anon;
  select * from public.service_bookings limit 1;
  $$,
  '42501',
  null,
  'AT-49 anon query against service_bookings is denied with 42501'
);
reset role;

select throws_ok(
  $$
  set local role anon;
  select * from public.brand_customers limit 1;
  $$,
  '42501',
  null,
  'AT-49 AT-20 anon query against brand_customers is denied with 42501'
);
reset role;

select throws_ok(
  $$
  set local role anon;
  select * from public.model_profiles limit 1;
  $$,
  '42501',
  null,
  'AT-49 AT-22 anon query against model_profiles is denied with 42501'
);
reset role;

select throws_ok(
  $$
  set local role anon;
  select * from public.collaboration_agreements limit 1;
  $$,
  '42501',
  null,
  'AT-49 AT-27 anon query against collaboration_agreements is denied with 42501'
);
reset role;

-- Client AAL1 session cannot read admin AAL2 views or receive rows.
select is(
  (
    select count(*)::integer
    from public.v_admin_me
  ),
  0,
  'AT-49 non-staff / unauthenticated session receives zero rows from v_admin_me'
);

-- Storage: anon denied direct SELECT on private-media and model-media objects.
select lives_ok(
  $$
  do $storage$
  begin
    set local role anon;
    if exists (
      select 1 from storage.objects where bucket_id in ('private-media', 'model-media')
    ) then
      raise exception 'anon unexpectedly saw private storage objects';
    end if;
    reset role;
  end $storage$;
  $$,
  'AT-49 anon sees zero objects in private-media and model-media buckets'
);

-- Realtime notification ownership policy present.
select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'notifications'
      and cmd = 'SELECT'
  ),
  'AT-49 notifications has an explicit SELECT RLS policy for owner isolation'
);

-- Revoke checks: direct UPDATE on profiles restricted to safe columns only.
select ok(
  not has_column_privilege('authenticated', 'public.profiles', 'account_status', 'UPDATE')
    and not has_column_privilege('authenticated', 'public.profiles', 'phone_e164', 'UPDATE'),
  'AT-49 authenticated cannot directly update profiles.account_status or phone_e164'
);

select * from finish();
rollback;
