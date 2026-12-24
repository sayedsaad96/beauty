begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to anon,authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql

create function pg_temp.review_context(actor uuid,scope text) returns text language sql
as $$ select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
  'actor_id',actor,'aal','aal1','scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true) $$;
create function pg_temp.review_req(scope text,target uuid,payload jsonb,idem uuid default gen_random_uuid()) returns jsonb language sql
as $$ select jsonb_build_object('command',scope,'payload',payload,'request_id',gen_random_uuid(),
  'idempotency_key',idem,'aggregate_id',target,'expected_version',null) $$;

update public.profiles set display_name='Nora Ahmad' where user_id='3a000000-0000-4000-8000-000000000001';
select command._recompute_review_eligibility('3a000000-0000-4000-8000-000000000014');
select pg_temp.review_context('3a000000-0000-4000-8000-000000000001','review.submitService');
select throws_ok($$select command.service_review_command(pg_temp.review_req('review.submitService',
  '3a000000-0000-4000-8000-000000000013','{"rating":5}'))$$,
  'P0001','SERVICE_REVIEW_NOT_ELIGIBLE','a completed booking with no acknowledgment inside the window is ineligible');
select throws_ok($$select command.service_review_command(pg_temp.review_req('review.submitService',
  '3a000000-0000-4000-8000-000000000015','{"rating":5}'))$$,
  'P0001','SERVICE_REVIEW_BOOKING_NOT_FOUND','manual booking is never a client-owned review source');

create temp table service_review_req as select pg_temp.review_req('review.submitService',
  '3a000000-0000-4000-8000-000000000014','{"rating":5,"body":"Synthetic review"}') req;
create temp table service_review_result as select command.service_review_command(req) response from service_review_req;
create function pg_temp.service_review_id() returns uuid language sql
as $$ select (response->>'entity_id')::uuid from service_review_result $$;
select is((select response->>'state' from service_review_result),'PUBLISHED','eligible owner can publish a verified rating');
select is((select command.service_review_command(req) from service_review_req),
  (select response from service_review_result),'same idempotency key replays the published review');
select throws_ok($$select command.service_review_command(pg_temp.review_req('review.submitService',
  '3a000000-0000-4000-8000-000000000014','{"rating":1}'))$$,
  'P0001','SERVICE_REVIEW_ALREADY_SUBMITTED','a second key cannot create another review for the same booking');
select pg_temp.review_context('3a000000-0000-4000-8000-000000000002','review.submitService');
select throws_ok($$select command.service_review_command(pg_temp.review_req('review.submitService',
  '3a000000-0000-4000-8000-000000000014','{"rating":1}'))$$,
  'P0001','SERVICE_REVIEW_BOOKING_NOT_FOUND','another account cannot review the booking');

select pg_temp.review_context('35000000-0000-4000-8000-000000000003','review.reply');
select throws_ok($$select command.service_review_command(pg_temp.review_req('review.reply',
  pg_temp.service_review_id(),'{"body":"Unauthorized reply"}'))$$,
  'P0001','SERVICE_REVIEW_REPLY_FORBIDDEN','manager without branch reply permission cannot reply');
select pg_temp.review_context('35000000-0000-4000-8000-000000000002','review.reply');
select is(command.service_review_command(pg_temp.review_req('review.reply',
  pg_temp.service_review_id(),'{"body":"Thank you"}'))->>'state','REPLIED','brand owner can add one reply');
select throws_ok($$select command.service_review_command(pg_temp.review_req('review.reply',
  pg_temp.service_review_id(),'{"body":"Another reply"}'))$$,
  'P0001','SERVICE_REVIEW_ALREADY_REPLIED','brand cannot publish two replies');

select pg_temp.review_context('3a000000-0000-4000-8000-000000000002','review.report');
select is(command.service_review_command(pg_temp.review_req('review.report',
  pg_temp.service_review_id(),'{"reason_code":"FAKE_REVIEW","note":"Synthetic report"}'))->>'state',
  'REPORTED','a signed-in user can report a published review');
select command.service_review_command(pg_temp.review_req('review.report',pg_temp.service_review_id(),'{"reason_code":"SPAM"}'));
select is((select count(*) from public.content_reports where target_id=pg_temp.service_review_id()),1::bigint,
  'multiple reports from the same user on the same review are merged');

set local role anon;
select is((select author_name from public.v_public_service_reviews),'Nora A.','public name includes only first name and last initial');
select is((select reply_body from public.v_public_service_reviews),'Thank you','public view displays the brand reply');
select is((select count(*) from public.v_public_brand_ratings),0::bigint,'public aggregate suppresses a small sample');
reset role;

update public.service_bookings set booking_status='COMPLETED',completed_at=now(),client_completion_ack_at=now()
where id in ('3a000000-0000-4000-8000-000000000011','3a000000-0000-4000-8000-000000000013');
select command._recompute_review_eligibility(id) from public.service_bookings
where id in ('3a000000-0000-4000-8000-000000000011','3a000000-0000-4000-8000-000000000013');
select pg_temp.review_context('3a000000-0000-4000-8000-000000000001','review.submitService');
select command.service_review_command(pg_temp.review_req('review.submitService',id,'{"rating":2}'))
from public.service_bookings where id in ('3a000000-0000-4000-8000-000000000011','3a000000-0000-4000-8000-000000000013');
set local role anon;
select is((select verified_rating_average from public.v_public_brand_ratings),3::numeric,'verified ratings average appears at the configured threshold');
select is((select verified_rating_count from public.search_catalog(q=>'Preview',kind=>'BRAND')),3::bigint,
  'catalog search returns verified brand ratings');
reset role;

update public.service_reviews set status='HIDDEN_BY_MODERATION' where id=pg_temp.service_review_id();
select is((select count(*) from public.v_public_service_reviews),2::bigint,'hidden review is absent from public projection');
select is((select count(*) from public.v_public_brand_ratings),0::bigint,'hidden review is excluded from public averages');
select ok(not has_table_privilege('authenticated','public.service_reviews','UPDATE'),
  'the brand has no direct edit or hide access');
select * from finish();
rollback;
