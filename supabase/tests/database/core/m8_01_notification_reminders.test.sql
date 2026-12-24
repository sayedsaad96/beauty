begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql
\ir ../../fixtures/m6_05_castings_http.sql
\ir ../../fixtures/m6_12_phone_share_http.sql
\ir ../../fixtures/m6_14_reviews_http.sql

select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job','job','jobs.dispatch',
  'scope','jobs.dispatch','transaction_id',pg_current_xact_id()::text)::text,true);

update public.service_bookings set booking_status='AWAITING_DEPOSIT',deposit_hold_expires_at=now()+interval '5 minutes'
where code='lifecycle-unknown';
insert into public.app_config(key,value,value_type,description)
values ('collaboration_session_reminder_lead_minutes','6000','number','Fixture');
update public.engagement_preferences set collaboration_operational=false
where user_id='60500000-0000-4000-8000-000000000002';
insert into public.collaboration_deliverables(agreement_id,deliverable_type,quantity,due_at,owed_by)
values ('61200000-0000-4000-8000-000000000031','PHOTO',1,now()+interval '2 hours','BRAND');
select command._recompute_collab_review_gate('61400000-0000-4000-8000-000000000036',now());
select is(command.queue_due_notifications(),5,'queue finds one reminder for each current deadline and the review opening');
select is(command.queue_due_notifications(),0,'same reminders are not enqueued twice');

-- Rescheduling after enqueue invalidates the old date at delivery.
update public.service_bookings set scheduled_start_at=now()+interval '3 days',
  scheduled_end_at=now()+interval '3 days 1 hour' where code='lifecycle-complete';
create temp table dispatch_reminders as
select (e->>'id')::uuid id,(e->>'claim_token')::uuid token from jsonb_array_elements(command.claim_outbox_batch()) e;
select command.deliver_outbox_event(id,token,false) from dispatch_reminders;
select is((select count(*) from public.notifications where template_key='booking_reminder'),0::bigint,
  'outdated reminder is suppressed after reschedule');
select is((select count(*) from public.notifications where template_key='booking_deposit_hold_expiring'),2::bigint,
  'deposit expiry reaches the booking client and its authorized brand owner');
select is((select count(*) from public.notifications where template_key='collaboration_session_reminder'),2::bigint,
  'the brand and one opted-in model receive the scheduled session notice');
select is((select count(*) from public.notifications where template_key='collaboration_session_reminder'
  and user_id='60500000-0000-4000-8000-000000000002'),0::bigint,'opting out suppresses collaboration operational notices');
select is((select count(*) from public.notifications where template_key='collaboration_deliverable_due'
  and target_id='61200000-0000-4000-8000-000000000031'),2::bigint,'deliverable reminder links only to its agreement');
select is((select count(*) from public.notifications where template_key='collaboration_review_available'
  and target_id='61400000-0000-4000-8000-000000000036'),2::bigint,'an open review gate notifies both eligible parties');

insert into public.moderation_cases(id,case_code,category,severity,target_type,target_id,subject_user_id)
values ('81400000-0000-4000-8000-000000000001','REMINDER-CASE','REPORT','HIGH','USER',
  '3a000000-0000-4000-8000-000000000002','3a000000-0000-4000-8000-000000000002');
insert into public.content_reports(reporter_user_id,target_type,target_id,reason_code,note,moderation_case_id,report_status)
values ('3a000000-0000-4000-8000-000000000001','USER','3a000000-0000-4000-8000-000000000002','HARASSMENT',
  'Synthetic private statement','81400000-0000-4000-8000-000000000001','LINKED_TO_CASE');
update public.moderation_cases set case_status='DECIDED',decision_code='WARNING',decided_at=now()
where id='81400000-0000-4000-8000-000000000001';
select is((select report_status::text from public.content_reports where moderation_case_id='81400000-0000-4000-8000-000000000001'),
  'CLOSED','a decided case updates the reporter status');
select is((select count(*) from public.notifications where template_key='safety_case_decided'),2::bigint,
  'case outcome reaches reporter and subject');
select ok(not exists (select 1 from public.notifications where template_key='safety_case_decided'
  and to_jsonb(notifications)::text like '%private statement%'),'case statements never appear in notice records');

update public.profiles set account_status='RESTRICTED' where user_id='3a000000-0000-4000-8000-000000000002';
set local role authenticated;
set local request.jwt.claim.sub='3a000000-0000-4000-8000-000000000002';
select is((select count(*) from public.notifications where template_key='safety_case_decided'),1::bigint,
  'restricted users can see their own safety decisions');
reset role;
select ok(not has_function_privilege('authenticated','command.queue_due_notifications()','EXECUTE'),
  'only the background job queues reminder events');
select * from finish();
rollback;
