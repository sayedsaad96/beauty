begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
insert into auth.users(id,raw_user_meta_data) values ('80100000-0000-4000-8000-000000000001','{}');
insert into private.push_devices(id,user_id,token_ciphertext,token_fingerprint,platform)
values ('80100000-0000-4000-8000-000000000002','80100000-0000-4000-8000-000000000001',
  decode('0100','hex'),'fixture','ANDROID');
select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job',
  'job','jobs.dispatch','scope','jobs.dispatch','transaction_id',pg_current_xact_id()::text)::text,true);
create temp table fixture_event as select command._outbox('fixture.push','fixture',gen_random_uuid(),'{}') id;
insert into public.notifications(user_id,event_id,category,template_key,target_type,target_id)
select '80100000-0000-4000-8000-000000000001',id,'BOOKING_TRANSACTIONAL','booking_confirmed','booking',gen_random_uuid()
from fixture_event;
select command.claim_outbox_batch();
select command.enqueue_notification_push(id,claim_token) from private.outbox_events where id in (select id from fixture_event);
select command.enqueue_notification_push(id,claim_token) from private.outbox_events where id in (select id from fixture_event);
select is((select count(*) from private.notification_push_attempts),1::bigint,'one entry per notification and device after replay');
select is((select count(*) from command.claim_notification_push()),1::bigint,'worker claims pending device once');
select is((select count(*) from command.claim_notification_push()),0::bigint,'a claim prevents duplicate external sends');
update private.push_devices set version=2 where token_fingerprint='fixture';
select command.revoke_notification_push_device('80100000-0000-4000-8000-000000000002',1);
select ok((select revoked_at is null from private.push_devices where token_fingerprint='fixture'),
  'provider result cannot revoke a newer device registration');
update private.push_devices set version=1 where token_fingerprint='fixture';
select command.revoke_notification_push_device('80100000-0000-4000-8000-000000000002',1);
select ok((select revoked_at is not null from private.push_devices where token_fingerprint='fixture'),
  'provider result can revoke its original registration');
select ok(not has_function_privilege('authenticated','command.claim_notification_push()','EXECUTE'),
  'device token claim is private');
select * from finish();
rollback;
