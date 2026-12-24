begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

-- AT-44 and AT-50
select ok(not has_function_privilege('authenticated', 'command.claim_outbox_batch()', 'EXECUTE'),
  'authenticated cannot claim private outbox rows');
select ok(not has_function_privilege('edge_command', 'private.enqueue_jobs_dispatch(text)', 'EXECUTE'),
  'edge role cannot read the cron credential');
select ok(not has_table_privilege('authenticated', 'net.http_request_queue', 'SELECT'),
  'authenticated cannot read queued cron headers');
select throws_ok($$select command.claim_outbox_batch()$$, 'P0001', 'JOBS_DISPATCH_REQUIRED',
  'a claim requires the scoped job context');
select is((select count(*)::int from cron.job where jobname in ('beauty-outbox-dispatch','beauty-expiration-sweep')
  and active and schedule='* * * * *'), 2, 'both jobs are scheduled each minute');
select set_config('beauty.command_context', jsonb_build_object(
  'principal_kind','system_job','job','jobs.dispatch','scope','jobs.dispatch',
  'transaction_id',pg_current_xact_id()::text)::text, true);

insert into private.outbox_events(event_type,aggregate_type,aggregate_id,payload)
select 'fixture.outbox','fixture',gen_random_uuid(),'{}'::jsonb from generate_series(1,51);
create temp table first_claim as select item from jsonb_array_elements(command.claim_outbox_batch()) item;
select is((select count(*)::int from first_claim), 50, 'the claim batch is capped at 50');
create temp table second_claim as select item from jsonb_array_elements(command.claim_outbox_batch()) item;
select is((select count(*)::int from second_claim), 1, 'a subsequent claim skips active leases');
select is((select count(*)::int from first_claim join second_claim using(item)), 0, 'the claims are disjoint');
create temp table disputed_claim as select (item->>'id')::uuid id, (item->>'claim_token')::uuid token
from first_claim limit 1;
update private.outbox_events set lease_expires_at=clock_timestamp() - interval '1 second'
where id=(select id from disputed_claim);
create temp table reclaimed as select (item->>'id')::uuid id, (item->>'claim_token')::uuid token,
  (item->>'attempts')::integer attempts from jsonb_array_elements(command.claim_outbox_batch()) item;
select is((select attempts from reclaimed), 2, 'an abandoned claim is counted and reclaimed');
select ok(not (select command.complete_outbox(id,token) from disputed_claim), 'a stale worker cannot finish a reclaimed event');
select ok((select command.fail_outbox(id,token,'TEST_RETRY') from reclaimed), 'a valid token can schedule a retry');
select ok((select status='PENDING' and available_at>clock_timestamp() and claim_token is null
  from private.outbox_events where id=(select id from reclaimed)), 'retry waits for its backoff');
update private.outbox_events set attempts=7, available_at=clock_timestamp()
where id=(select id from reclaimed);
create temp table final_claim as select (item->>'id')::uuid id, (item->>'claim_token')::uuid token
from jsonb_array_elements(command.claim_outbox_batch()) item;
select ok((select command.fail_outbox(id,token,'TEST_DEAD') from final_claim), 'the eighth failure is recorded');
select is((select status from private.outbox_events where id=(select id from final_claim)), 'DEAD',
  'after eight attempts the event is dead-lettered');
select ok((select command.complete_outbox((item->>'id')::uuid,(item->>'claim_token')::uuid) from second_claim),
  'a valid claim can complete');
select ok((select command.complete_outbox((item->>'id')::uuid,(item->>'claim_token')::uuid) from second_claim),
  'same-token acknowledgement is replayable');

set local beauty.seed_environment = 'local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql
\ir ../../../seed/plans.sql
insert into public.promotion_grants (target_type,target_id,benefit_bundle_id,bundle_version,
  starts_at,expires_at,reason,source,idempotency_key)
select 'BRAND','33000000-0000-4000-8000-000000000001',id,version,
  now()-interval '1 day',now()+interval '2 days','Local reminder fixture','MANUAL_ADMIN',gen_random_uuid()
from public.benefit_bundles where code='FREE';
update public.service_bookings set booking_status='REQUESTED',request_expires_at=clock_timestamp()-interval '1 minute'
where code='lifecycle-unknown';
update public.service_bookings set booking_status='AWAITING_DEPOSIT',deposit_hold_expires_at=clock_timestamp()-interval '1 minute'
where code='lifecycle-manual';
insert into private.rate_limit_buckets (bucket_key,window_start,window_end,count) values
 ('jobs-expired',now()-interval '1 hour',now()-interval '1 minute',1),
 ('jobs-live',now(),now()+interval '1 hour',1);
insert into private.command_idempotency (actor_id,command,idempotency_key,request_fingerprint,response,created_at) values
 (gen_random_uuid(),'fixture.job',gen_random_uuid(),'fixture','{}',now()-interval '31 days'),
 (gen_random_uuid(),'fixture.job',gen_random_uuid(),'fixture','{}',now()-interval '29 days');
create temp table swept as select command.sweep_expirations() result;
select is((select result->>'requests_expired' from swept),'1','expired booking requests are swept');
select is((select result->>'holds_expired' from swept),'1','expired deposit holds are swept');
select is((select result->>'reviews_eligible' from swept),'1','due undisputed reviews become eligible');
select is((select result->>'rate_buckets_pruned' from swept),'1','only finished rate windows are pruned');
select is((select result->>'idempotency_pruned' from swept),'1','completed outcomes are retained for 30 days');
select is((select result->>'grant_reminders' from swept),'2','both due grant reminder thresholds are recorded');
create temp table repeated_sweep as select command.sweep_expirations() result;
select is((select result->>'requests_expired' from repeated_sweep),'0','a repeated sweep preserves the booking result');
select is((select result->>'grant_reminders' from repeated_sweep),'0','each grant reminder threshold is issued once per expiry');
update public.app_config set value='7'::jsonb where key='command_idempotency_retention_days';
select throws_ok($$select command.sweep_expirations()$$,'P0001','INVALID_IDEMPOTENCY_RETENTION',
  'retention cannot fall to the client retry window');

select * from finish();
rollback;
