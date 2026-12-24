begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql

insert into auth.users(id,raw_user_meta_data) values ('80700000-0000-4000-8000-000000000001','{}');
insert into public.admin_staff_memberships(user_id,staff_role,status)
values ('80700000-0000-4000-8000-000000000001','OWNER_SUPERADMIN','ACTIVE');
update public.profiles set is_test=true where user_id='3a000000-0000-4000-8000-000000000002';

select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job','job','jobs.dispatch',
  'scope','jobs.dispatch','transaction_id',pg_current_xact_id()::text)::text,true);
select command._outbox('booking.confirmed','booking','3a000000-0000-4000-8000-000000000011',
  '{"phone":"+201234567890","name":"Fixture","address":"Synthetic address"}');
create temp table fact_claim as
select (x->>'id')::uuid id,(x->>'claim_token')::uuid token from jsonb_array_elements(command.claim_outbox_batch()) x
where x->>'event_type'='booking.confirmed';
select ok((select not command.deliver_outbox_event(id,gen_random_uuid(),false) from fact_claim),
  'stale claim cannot write analytics or notifications');
select ok((select command.deliver_outbox_event(id,token,false) from fact_claim),'worker records confirmed booking and inbox atomically');
select ok((select command.deliver_outbox_event(id,token,false) from fact_claim),'repeat acknowledgement succeeds');
select is((select count(*) from private.retention_event_facts where event_name='booking_confirmed'),1::bigint,
  'repeat or stale acknowledgement does not duplicate facts');
select ok((select length(encode(actor_ref,'hex'))=64 and not is_test from private.retention_event_facts
  where event_name='booking_confirmed'),'facts store a keyed actor reference rather than identity or payload');

select private.write_retention_fact('booking_confirmed','35000000-0000-4000-8000-000000000001',
  'CLIENT',gen_random_uuid(),now()-interval '70 days');
select private.write_retention_fact('booking_confirmed','35000000-0000-4000-8000-000000000001',
  'CLIENT',gen_random_uuid(),now()-interval '66 days');
select private.write_retention_fact('booking_confirmed','3a000000-0000-4000-8000-000000000002',
  'CLIENT',gen_random_uuid(),now()-interval '70 days');
select private.write_retention_fact('promo_grant_issued','35000000-0000-4000-8000-000000000002',
  'PROFESSIONAL',gen_random_uuid(),now());

set local role authenticated;
set local request.jwt.claim.sub='3a000000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"3a000000-0000-4000-8000-000000000001","aal":"aal1","role":"authenticated"}';
select is((select count(*) from public.v_admin_role_retention_weekly),0::bigint,'normal account cannot see cohort metrics');
select ok(not exists(select 1 from public.v_public_config where key='retention_actor_salt'),'actor key is not client-readable');
set local request.jwt.claim.sub='80700000-0000-4000-8000-000000000001';
set local request.jwt.claims='{"sub":"80700000-0000-4000-8000-000000000001","aal":"aal2","role":"authenticated"}';
select is((select sum(cohort_size)::bigint from public.v_admin_role_retention_weekly where actor_role='CLIENT'),
  2::bigint,'two production clients contribute cohorts and the fixture account is excluded');
select is((select sum(clients_repeat_60d)::bigint from public.v_admin_role_retention_weekly),1::bigint,
  'a second confirmed booking counts as a 60-day repeat for a mature cohort');
select is((select sum(returned_7d)::bigint from public.v_admin_role_retention_weekly),1::bigint,
  'a later meaningful action counts in the seven-day window');
select is((select count(*) from public.v_admin_role_retention_weekly where actor_role='PROFESSIONAL'),0::bigint,
  'grant issuance is excluded from meaningful cohort activity');
reset role;
select ok(not has_table_privilege('authenticated','private.retention_event_facts','SELECT'),
  'even reporting staff use aggregates rather than access to individual facts');
select * from finish();
rollback;
