begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
insert into public.brands(id,brand_type,name,slug,brand_status) values ('33000000-0000-4000-8000-000000000001','BEAUTY_CENTER','Preview','preview-brand','PUBLISHED');
insert into public.branches(id,brand_id,name,timezone) values ('33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000001','Main','Africa/Cairo');
insert into public.branch_working_hours(branch_id,weekday,opens_at,closes_at) select '33000000-0000-4000-8000-000000000002',i,'09:00','17:00' from generate_series(0,6) i;
insert into public.service_categories(id,slug,name_ar,icon_key) values ('33000000-0000-4000-8000-000000000003','preview','Preview','test');
insert into public.services(id,brand_id,category_id,name) values ('33000000-0000-4000-8000-000000000004','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000003','Makeup');
insert into public.policies(id,brand_id,deposit_instructions_text) values ('33000000-0000-4000-8000-000000000005','33000000-0000-4000-8000-000000000001','Transfer instructions');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes,max_quantity,policy_id) values ('33000000-0000-4000-8000-000000000006','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000004',100,60,array['IN_BRANCH']::public.location_mode[],2,'33000000-0000-4000-8000-000000000005');
insert into public.resources(id,brand_id,branch_id,resource_type,name,capacity_units) values ('33000000-0000-4000-8000-000000000007','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','PERSON','Artist',1);
insert into public.resource_capacity_rules(brand_id,branch_id,branch_service_id,resource_type,units_per_quantity) values ('33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000006','PERSON',1);
insert into auth.users(id,phone,raw_user_meta_data) values ('35000000-0000-4000-8000-000000000001','+201234567890','{}'),('35000000-0000-4000-8000-000000000002',null,'{}');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values ('35000000-0000-4000-8000-000000000003','33000000-0000-4000-8000-000000000001','35000000-0000-4000-8000-000000000002','OWNER','ACTIVE');
select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','scope','booking.request','transaction_id',pg_current_xact_id()::text,'actor_id','35000000-0000-4000-8000-000000000001','aal','aal1')::text,true);
select set_config('request.jwt.claim.sub','35000000-0000-4000-8000-000000000001',true);
create temp table req as select jsonb_build_object('command','booking.request','request_id','35000000-0000-4000-8000-000000000004','idempotency_key','35000000-0000-4000-8000-000000000005','aggregate_id',null,'expected_version',null,'payload',jsonb_build_object('branch_id','33000000-0000-4000-8000-000000000002','items','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]'::jsonb,'location_mode','IN_BRANCH','start_at_utc','2030-01-01T08:00:00Z','plan_kind','REQUESTED','quote_hash',command._quote('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]','IN_BRANCH',null)->>'quote_hash')) as v;
create temp table reply as select command.booking_request(v,null) v from req;
select is((select v->>'state' from reply),'CONFIRMED','client booking confirmed');
select is((select count(*)::int from public.booking_items),1,'booking item created');
select is((select count(*)::int from public.booking_item_allocations where resource_reservation_id is not null),1,'resource allocation linked');
select is((select command.booking_request(v,null)->>'entity_id' from req),(select v->>'entity_id' from reply),'idempotent replay');
select is((select count(*)::int from public.service_bookings),1,'replay did not create second booking');
select ok(not has_function_privilege('authenticated','command.booking_request(jsonb,jsonb)','execute'),'only gateway may execute');
-- A stale quote is a stored, replayable business error and cannot create a booking.
update public.branch_services set price_amount=120 where id='33000000-0000-4000-8000-000000000006';
create temp table stale as select jsonb_set(v,'{idempotency_key}','"35000000-0000-4000-8000-000000000006"') v from req;
select is((select command.booking_request(v,null)->'error'->>'message_key' from stale),'QUOTE_CHANGED','stale quote rejected');
select is((select ((command.booking_request(v,null)->>'next_action')::jsonb->>'total')::numeric from stale),120::numeric,'fresh quote returned on replay');
select is((select count(*)::int from public.service_bookings),1,'stale quote writes no booking');
-- Manual actor uses its own scope; shared phone never links the external identity.
insert into auth.users(id,raw_user_meta_data) values ('35000000-0000-4000-8000-000000000007','{}');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values ('35000000-0000-4000-8000-000000000008','33000000-0000-4000-8000-000000000001','35000000-0000-4000-8000-000000000007','MANAGER','ACTIVE');
insert into public.branch_permissions(membership_id,branch_id,permission) values ('35000000-0000-4000-8000-000000000008','33000000-0000-4000-8000-000000000002','MANUAL_BOOKING_CREATE');
update public.branch_services set deposit_mode='FIXED',deposit_value=25 where id='33000000-0000-4000-8000-000000000006';
select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','scope','booking.request','transaction_id',pg_current_xact_id()::text,'actor_id','35000000-0000-4000-8000-000000000007','aal','aal1')::text,true);
select set_config('request.jwt.claim.sub','',true);
create temp table manual_req as select jsonb_set(jsonb_set(jsonb_set(jsonb_set(v,'{idempotency_key}','"35000000-0000-4000-8000-000000000009"'),'{payload,start_at_utc}','"2030-01-01T10:00:00Z"'),'{payload,quote_hash}',to_jsonb(command._quote('33000000-0000-4000-8000-000000000002',v->'payload'->'items','IN_BRANCH',null)->>'quote_hash')),'{payload,manual}','{"external_channel":"PHONE","display_name":"External","phone_e164":"+201234567890","deposit_verified":true}') v from req;
select throws_ok($$select command.booking_request(jsonb_set(v,'{payload,manual,external_channel}','"INVALID"'),null) from manual_req$$,'P0001','INVALID_MANUAL_BOOKING','invalid external channel rejected');
select throws_ok($$select command.booking_request(v,null) from manual_req$$,'P0001','DEPOSITS_VERIFY_REQUIRED','unprivileged manager cannot verify deposit');
select is((select count(*)::int from public.service_bookings),1,'denied deposit writes no booking');
insert into public.branch_permissions(membership_id,branch_id,permission) values ('35000000-0000-4000-8000-000000000008','33000000-0000-4000-8000-000000000002','DEPOSITS_VERIFY');
create temp table manual_reply as select command.booking_request(v,null) v from manual_req;
select is((select v->>'state' from manual_reply),'CONFIRMED','authorized manual verified booking confirmed');
select is((select deposit_status from public.booking_deposits where booking_id=(select (v->>'entity_id')::uuid from manual_reply)),'VERIFIED_MANUALLY','verified deposit snapshot recorded');
select is((select instructions_snapshot from public.booking_deposits where booking_id=(select (v->>'entity_id')::uuid from manual_reply)),'Transfer instructions','deposit instructions snapshotted');
select is((select booking_origin from public.service_bookings where id=(select (v->>'entity_id')::uuid from manual_reply)),'MANUAL_EXTERNAL','manual origin derived');
select is((select count(*)::int from public.brand_customers where phone_e164='+201234567890'),2,'same-phone client and external records remain separate');
select is((select count(*)::int from public.booking_events where event_type='DEPOSIT_VERIFIED'),1,'verification event recorded');
select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','scope','booking.request','transaction_id',pg_current_xact_id()::text,'actor_id','35000000-0000-4000-8000-000000000001','aal','aal1')::text,true);
select set_config('request.jwt.claim.sub','35000000-0000-4000-8000-000000000001',true);
create temp table hold_req as select jsonb_set(jsonb_set(jsonb_set(v,'{idempotency_key}','"35000000-0000-4000-8000-000000000010"'),'{payload,start_at_utc}','"2030-01-01T12:00:00Z"'),'{payload,quote_hash}',to_jsonb(command._quote('33000000-0000-4000-8000-000000000002',v->'payload'->'items','IN_BRANCH',null)->>'quote_hash')) v from req;
create temp table hold_reply as select command.booking_request(v,null) v from hold_req;
select is((select v->>'state' from hold_reply),'AWAITING_DEPOSIT','required unverified deposit creates hold');
select is((select reservation_kind::text from public.resource_reservations where source_id=(select (v->>'entity_id')::uuid from hold_reply)),'TEMP_HOLD','deposit hold reserves capacity');
update public.branch_services set requires_approval=true where id='33000000-0000-4000-8000-000000000006';
create temp table approval_req as select jsonb_set(jsonb_set(jsonb_set(v,'{idempotency_key}','"35000000-0000-4000-8000-000000000011"'),'{payload,start_at_utc}','"2030-01-01T14:00:00Z"'),'{payload,quote_hash}',to_jsonb(command._quote('33000000-0000-4000-8000-000000000002',v->'payload'->'items','IN_BRANCH',null)->>'quote_hash')) v from req;
create temp table approval_reply as select command.booking_request(v,null) v from approval_req;
select is((select v->>'state' from approval_reply),'REQUESTED','approval request precedes deposit hold');
select is((select count(*)::int from public.resource_reservations where source_id=(select (v->>'entity_id')::uuid from approval_reply)),0,'approval request does not reserve');
select ok((select request_expires_at>now() from public.service_bookings where id=(select (v->>'entity_id')::uuid from approval_reply)),'request has expiry');
select is((select booking_origin from public.service_bookings where id=(select (v->>'entity_id')::uuid from approval_reply)),'UNKNOWN','missing attribution falls back to unknown');
select throws_ok($$select command.booking_request(jsonb_set(v,'{payload,booking_origin}','"MANUAL_EXTERNAL"'),null) from req$$,'P0001','INVALID_BOOKING','caller cannot supply origin');
select throws_ok($$select command.booking_request(jsonb_set(v,'{payload,address_text}','"private address"'),null) from req$$,'P0001','INVALID_HOME_DETAILS','home details rejected for in-branch booking');
create temp table spoof_req as select jsonb_set(jsonb_set(v,'{idempotency_key}','"35000000-0000-4000-8000-000000000012"'),'{payload,start_at_utc}','"2030-01-02T08:00:00Z"') v from approval_req;
create temp table spoof_reply as select command.booking_request(v,jsonb_build_object('brand_id','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','kind','DISCOVERY','issued_at',extract(epoch from now())::bigint-10,'expires_at',extract(epoch from now())::bigint+100)) v from spoof_req;
select is((select booking_origin from public.service_bookings where id=(select (v->>'entity_id')::uuid from spoof_reply)),'UNKNOWN','cross-brand attribution fails closed');
select ok(not exists(select 1 from public.audit_events where after::text like '%private address%') and not exists(select 1 from private.outbox_events where payload::text like '%private address%'),'private details absent from audit and outbox');
insert into public.areas(id,level,name_ar) values ('35000000-0000-4000-8000-000000000015','GOVERNORATE','Home area');
update public.branches set accepts_home_service=true where id='33000000-0000-4000-8000-000000000002';
insert into public.coverage_zones(branch_id,area_id) values ('33000000-0000-4000-8000-000000000002','35000000-0000-4000-8000-000000000015');
update public.branch_services set location_modes=array['IN_BRANCH','CLIENT_HOME']::public.location_mode[] where id='33000000-0000-4000-8000-000000000006';
create temp table home_req as select jsonb_set(jsonb_set(jsonb_set(jsonb_set(jsonb_set(jsonb_set(v,'{idempotency_key}','"35000000-0000-4000-8000-000000000016"'),'{payload,start_at_utc}','"2030-01-03T08:00:00Z"'),'{payload,location_mode}','"CLIENT_HOME"'),'{payload,client_area_id}','"35000000-0000-4000-8000-000000000015"'),'{payload,address_text}','"secret home address"'),'{payload,quote_hash}',to_jsonb(command._quote('33000000-0000-4000-8000-000000000002',v->'payload'->'items','CLIENT_HOME','35000000-0000-4000-8000-000000000015')->>'quote_hash')) v from req;
create temp table home_reply as select command.booking_request(v,null) v from home_req;
select is((select address_text from public.booking_private_details where booking_id=(select (v->>'entity_id')::uuid from home_reply)),'secret home address','home address stored privately');
select ok(not exists(select 1 from public.audit_events where after::text like '%secret home address%') and not exists(select 1 from private.outbox_events where payload::text like '%secret home address%'),'home address excluded from audit and outbox');
create temp table multi_req as select jsonb_set(jsonb_set(jsonb_set(jsonb_set(v,'{idempotency_key}','"35000000-0000-4000-8000-000000000017"'),'{payload,start_at_utc}','"2030-01-04T08:00:00Z"'),'{payload,items}',jsonb_build_array(v->'payload'->'items'->0,v->'payload'->'items'->0)),'{payload,quote_hash}',to_jsonb(command._quote('33000000-0000-4000-8000-000000000002',jsonb_build_array(v->'payload'->'items'->0,v->'payload'->'items'->0),'IN_BRANCH',null)->>'quote_hash')) v from req;
create temp table multi_reply as select command.booking_request(v,jsonb_build_object('brand_id','33000000-0000-4000-8000-000000000001','kind','DISCOVERY','issued_at',extract(epoch from now())::bigint-10,'expires_at',extract(epoch from now())::bigint+100)) v from multi_req;
select is((select booking_origin from public.service_bookings where id=(select (v->>'entity_id')::uuid from multi_reply)),'MARKETPLACE_DISCOVERY','verified discovery claims apply to matching brand');
select is((select count(*)::int from public.booking_items where booking_id=(select (v->>'entity_id')::uuid from multi_reply)),2,'multiple input lines snapshotted');
select is((select count(distinct schedule_group_id)::int from public.booking_items where booking_id=(select (v->>'entity_id')::uuid from multi_reply)),1,'same scheduling group retained');
select is((select count(*)::int from public.booking_items where booking_id=(select (v->>'entity_id')::uuid from multi_reply) and predecessor_item_id is not null),1,'sequential predecessor retained');
update public.branches set status='INACTIVE' where id='33000000-0000-4000-8000-000000000002';
select is((select command.booking_request(v,null)->>'entity_id' from req),(select v->>'entity_id' from reply),'client replay survives branch pause');
select * from finish();
rollback;









