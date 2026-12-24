begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql

select throws_ok($$select command.materialize_notifications(gen_random_uuid(),gen_random_uuid())$$,
  'P0001','JOBS_DISPATCH_REQUIRED','notifications require the scoped worker context');
select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job',
  'job','jobs.dispatch','scope','jobs.dispatch','transaction_id',pg_current_xact_id()::text)::text,true);
select command._outbox('booking.confirmed','booking','3a000000-0000-4000-8000-000000000011',
  '{"client_user_id":"3a000000-0000-4000-8000-000000000002","address":"private"}');
select command._outbox('booking.confirmed','booking','3a000000-0000-4000-8000-000000000015','{}');

create temp table notification_claims as
select (x->>'id')::uuid as id,(x->>'claim_token')::uuid as token
from jsonb_array_elements(command.claim_outbox_batch()) x;
select command.materialize_notifications(id,gen_random_uuid()) from notification_claims;
select is((select count(*) from public.notifications),0::bigint,'invalid lease cannot write an inbox row');
select command.materialize_notifications(id,token) from notification_claims;
select command.materialize_notifications(id,token) from notification_claims;
select is((select count(*) from public.notifications where user_id='3a000000-0000-4000-8000-000000000001'),
  1::bigint,'a booking client sees a single notification after replay');
select is((select count(*) from public.notifications where user_id='3a000000-0000-4000-8000-000000000002'),
  0::bigint,'notification recipients ignore untrusted outbox payload fields');
select is((select count(*) from public.notifications n where target_id='3a000000-0000-4000-8000-000000000015'
  and user_id='3a000000-0000-4000-8000-000000000001'),0::bigint,'manual external booking has no client recipient');
select ok(exists(select 1 from public.notifications n join public.brand_memberships m on m.user_id=n.user_id
  where m.member_role='OWNER' and m.brand_id='33000000-0000-4000-8000-000000000001'),'owner receives brand booking events');
select ok(not has_table_privilege('anon','public.notifications','SELECT'),'inbox is private');
select ok(not has_column_privilege('authenticated','public.notifications','template_key','UPDATE'),
  'authenticated can only update read_at');
select ok(not has_function_privilege('authenticated','command.materialize_notifications(uuid,uuid)','EXECUTE'),
  'authenticated cannot execute worker function');
select ok(not exists (select 1 from pg_publication where pubname='supabase_realtime')
  or exists (select 1 from pg_publication_tables where pubname='supabase_realtime'
    and schemaname='public' and tablename='notifications'),'only the inbox table is added to Realtime');

set local role authenticated;
set local request.jwt.claim.sub='3a000000-0000-4000-8000-000000000001';
select is((select count(*) from public.notifications),1::bigint,'inbox RLS restricts reads to the owner');
update public.notifications set read_at=now();
select is((select count(*) from public.notifications where read_at is not null),1::bigint,'owner can mark read');
set local request.jwt.claim.sub='3a000000-0000-4000-8000-000000000002';
with changed as (update public.notifications set read_at=null returning id)
select is((select count(*) from changed),0::bigint,'other users cannot mark a notification unread');
reset role;
select * from finish();
rollback;
