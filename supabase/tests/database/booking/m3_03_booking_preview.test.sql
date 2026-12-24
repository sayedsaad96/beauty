begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
insert into public.brands(id,brand_type,name,slug,brand_status) values ('33000000-0000-4000-8000-000000000001','BEAUTY_CENTER','Preview','preview-brand','PUBLISHED');
insert into public.branches(id,brand_id,name,timezone) values ('33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000001','Main','Africa/Cairo');
insert into public.branch_working_hours(branch_id,weekday,opens_at,closes_at) select '33000000-0000-4000-8000-000000000002',i,'09:00','17:00' from generate_series(0,6) i;
insert into public.service_categories(id,slug,name_ar,icon_key) values ('33000000-0000-4000-8000-000000000003','preview','Preview','test');
insert into public.services(id,brand_id,category_id,name) values ('33000000-0000-4000-8000-000000000004','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000003','Makeup');
insert into public.policies(id,brand_id) values ('33000000-0000-4000-8000-000000000005','33000000-0000-4000-8000-000000000001');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes,max_quantity,policy_id) values ('33000000-0000-4000-8000-000000000006','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000004',100,60,array['IN_BRANCH']::public.location_mode[],2,'33000000-0000-4000-8000-000000000005');
insert into public.resources(id,brand_id,branch_id,resource_type,name,capacity_units) values ('33000000-0000-4000-8000-000000000007','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','PERSON','Artist',1);
insert into public.resource_capacity_rules(brand_id,branch_id,branch_service_id,resource_type,units_per_quantity) values ('33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000006','PERSON',1);
select is(command._plan_itinerary('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":2,"execution_mode":"PARALLEL","schedule_group":0}]','2030-01-01 10:00Z',false,0,now()),null::jsonb,'parallel quantity cannot share a capacity one resource');
select is(command._plan_itinerary('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":2,"execution_mode":"PARALLEL","schedule_group":0}]','2030-01-01 10:00Z',true,0,now())->>'plan_kind','SEQUENTIAL_ALTERNATIVE','sequential alternative available');
select is((command._quote('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":2,"execution_mode":"PARALLEL","schedule_group":0}]','IN_BRANCH',null)->>'total')::numeric,200::numeric,'quote totals quantities');
select ok(jsonb_array_length(command._candidate_slots('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":2,"execution_mode":"PARALLEL","schedule_group":0}]','2030-01-01',0,now()))>0,'preview returns slots');
update public.resources set capacity_units=2 where id='33000000-0000-4000-8000-000000000007';
insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,is_exclusive,reservation_kind,source_type,source_id) values
 ('33000000-0000-4000-8000-000000000007','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002',1,'2030-01-01 10:00Z','2030-01-01 12:00Z',false,'CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid()),
 ('33000000-0000-4000-8000-000000000007','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002',1,'2030-01-01 11:00Z','2030-01-01 13:00Z',false,'CONFIRMED_BOOKING','BOOKING_ALLOCATION',gen_random_uuid());
select ok(not command._preview_fits('33000000-0000-4000-8000-000000000007',1,'2030-01-01 11:30Z','2030-01-01 12:30Z','[]',now()),'capacity sweep rejects partial overlap peak');
select ok(command._preview_fits('33000000-0000-4000-8000-000000000007',1,'2030-01-01 12:00Z','2030-01-01 13:00Z','[]',now()),'capacity sweep accepts half-open boundary');
insert into public.time_blocks(brand_id,branch_id,resource_id,start_at,end_at,reason_code) values ('33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000007','2030-01-02 10:00Z','2030-01-02 11:00Z','BREAK');
select ok(not command._preview_fits('33000000-0000-4000-8000-000000000007',1,'2030-01-02 10:30Z','2030-01-02 11:30Z','[]',now()),'resource time blocks are respected');
select set_config('beauty.command_context',jsonb_build_object('principal_kind','anonymous','scope','booking.preview','transaction_id',pg_current_xact_id()::text)::text,true);
create temp table preview_result as select command.booking_preview('{"command":"booking.preview","request_id":"33000000-0000-4000-8000-000000000011","idempotency_key":"33000000-0000-4000-8000-000000000012","aggregate_id":null,"expected_version":null,"payload":{"branch_id":"33000000-0000-4000-8000-000000000002","items":[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":2,"execution_mode":"PARALLEL","schedule_group":0}],"location_mode":"IN_BRANCH","date":"2030-01-01"}}') as response;
select is((select response->>'state' from preview_result),'AVAILABLE','anonymous preview command succeeds');
select is((select (response->>'next_action')::jsonb->>'branch_timezone' from preview_result),'Africa/Cairo','response includes branch timezone');
select ok(not ((select (response->>'next_action')::jsonb->'slots'->0 from preview_result) ? 'allocations'),'guest response hides resource allocation');
select is((select length((response->>'next_action')::jsonb->'quote'->>'quote_hash') from preview_result),64,'quote has deterministic hash');
select is((select has_function_privilege('authenticated','command.booking_preview(jsonb)','execute')),false,'authenticated cannot bypass gateway');
insert into public.areas(id,level,name_ar) values ('33000000-0000-4000-8000-000000000020','GOVERNORATE','Preview area');
update public.branches set accepts_home_service=true where id='33000000-0000-4000-8000-000000000002';
update public.branch_services set location_modes=array['IN_BRANCH','CLIENT_HOME']::public.location_mode[] where id='33000000-0000-4000-8000-000000000006';
insert into public.coverage_zones(branch_id,area_id,travel_fee_amount,travel_buffer_min) values ('33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000020',25,15);
select is((command._quote('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]','CLIENT_HOME','33000000-0000-4000-8000-000000000020')->>'total')::numeric,125::numeric,'home travel fee included');
select throws_ok($$select command._quote('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]','CLIENT_HOME',null)$$,'P0001',null,'missing coverage rejected');
select is(command._quote('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]','CLIENT_HOME','33000000-0000-4000-8000-000000000020')->>'quote_hash',command._quote('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]','CLIENT_HOME','33000000-0000-4000-8000-000000000020')->>'quote_hash','quote hash stable');
create temp table transition_day as select day::date d from generate_series('2030-01-01'::timestamp,'2030-12-30'::timestamp,interval '1 day') day where ((day+interval '1 day') at time zone 'Africa/Cairo') - (day at time zone 'Africa/Cairo') <> interval '1 day' limit 1;
select ok(exists(select 1 from transition_day),'Cairo transition fixture found');
select is((select jsonb_array_length(command._candidate_slots('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]',d,0,'2029-01-01')) from transition_day),29,'DST transition day retains every quarter-hour daytime slot');
update public.branch_services set prep_buffer_min=10,cleanup_buffer_min=5 where id='33000000-0000-4000-8000-000000000006';
create temp table buffered_plan as select command._plan_itinerary('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]','2030-02-01 10:00Z',false,15,now()) plan;
select is((select (plan->'items'->0->>'start_at')::timestamptz from buffered_plan),'2030-02-01 10:25Z'::timestamptz,'prep and travel buffers precede service');
select is((select (plan->'allocations'->0->>'end_at')::timestamptz from buffered_plan),'2030-02-01 11:45Z'::timestamptz,'cleanup and travel buffers reserve resource');
select is((select (plan->'allocations'->0->>'start_at')::timestamptz from buffered_plan),'2030-02-01 10:00Z'::timestamptz,'allocation includes prep and travel');
select ok(not command._preview_fits('33000000-0000-4000-8000-000000000007',1,'2030-03-01 10:30Z','2030-03-01 11:30Z','[{"resource_id":"33000000-0000-4000-8000-000000000007","units":2,"start_at":"2030-03-01 10:00Z","end_at":"2030-03-01 11:00Z"}]',now()),'combined planned allocations respect capacity');
select ok(not exists(select 1 from jsonb_array_elements(command._candidate_slots('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]','2030-02-01',0,'2030-02-01 07:05Z')) x where (x->>'occupied_start_at')::timestamptz<'2030-02-01 07:05Z'), 'no slot starts preparation in the past');
select ok(not exists(select 1 from jsonb_array_elements(command._candidate_slots('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"SEQUENTIAL","schedule_group":0}]','2030-02-01',0,'2029-01-01')) x where extract(minute from ((x->>'start_at_utc')::timestamptz at time zone 'Africa/Cairo'))::integer%15<>0), 'service starts on grid with preparation');
insert into public.resources(id,brand_id,branch_id,resource_type,name,capacity_units) values ('33000000-0000-4000-8000-000000000008','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','PERSON','Second',1);
select ok(command._plan_itinerary('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":12,"execution_mode":"SEQUENTIAL","schedule_group":0}]','2030-02-01 10:00Z',false,0,now()) is not null,'many easy choices do not hit the actual attempt budget');
insert into public.resources(brand_id,branch_id,resource_type,name,capacity_units) select '33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','PERSON','Extra '||i,1 from generate_series(1,5) i;
select throws_ok($$select command._plan_itinerary('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":9,"execution_mode":"PARALLEL","schedule_group":0}]','2030-02-01 10:00Z',false,0,now())$$,'P0001',null,'shared attempt budget bounds symmetric impossible search');
insert into public.services(id,brand_id,category_id,name) values ('33000000-0000-4000-8000-000000000009','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000003','Hair');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,prep_buffer_min,location_modes,policy_id) values ('33000000-0000-4000-8000-00000000000a','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000009',100,60,0,array['IN_BRANCH']::public.location_mode[],'33000000-0000-4000-8000-000000000005');
create temp table different_prep as select command._plan_itinerary('33000000-0000-4000-8000-000000000002','[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":1,"execution_mode":"PARALLEL","schedule_group":0},{"branch_service_id":"33000000-0000-4000-8000-00000000000a","quantity":1,"execution_mode":"PARALLEL","schedule_group":0}]'::jsonb,'2030-02-01 10:00Z',false,0,now()) plan;
select is((select plan->'items'->0->>'start_at' from different_prep),(select plan->'items'->1->>'start_at' from different_prep),'parallel services begin together despite different preparation buffers');
insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,is_exclusive,reservation_kind,reservation_status,hold_expires_at,source_type,source_id) values ('33000000-0000-4000-8000-000000000007','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002',2,'2030-04-01 10:00Z','2030-04-01 11:00Z',false,'TEMP_HOLD','ACTIVE',now()-interval '1 minute','BOOKING_ALLOCATION',gen_random_uuid());
select ok(command._preview_fits('33000000-0000-4000-8000-000000000007',2,'2030-04-01 10:00Z','2030-04-01 11:00Z','[]',now()),'expired active hold does not consume preview capacity');
update public.branch_working_hours set opens_at='07:00', closes_at='23:00'
where branch_id='33000000-0000-4000-8000-000000000002' and weekday=extract(dow from date '2030-02-01');
create temp table selected_plan as select
 '33000000-0000-4000-8000-000000000002'::uuid as branch,
 '[{"branch_service_id":"33000000-0000-4000-8000-000000000006","quantity":2,"execution_mode":"PARALLEL","schedule_group":0}]'::jsonb as items;
select is((select jsonb_array_length(command._candidate_slots(branch,items,'2030-02-01',0,'2029-01-01')) from selected_plan),
  40,'the guest preview still caps a long day at forty slots');
select is((select (command._candidate_slots(branch,items,'2030-02-01',0,'2029-01-01','2030-02-01 17:00Z','REQUESTED')->0->>'start_at_utc')::timestamptz from selected_plan),
  '2030-02-01 17:00Z'::timestamptz,'request replans its selected slot beyond the preview page');
select is((select command._candidate_slots(branch,items,'2030-02-01',0,'2029-01-01','2030-02-01 17:00Z','SEQUENTIAL_ALTERNATIVE')->0->>'plan_kind' from selected_plan),
  'SEQUENTIAL_ALTERNATIVE','an explicitly selected sequential layout is preserved when parallel is possible');
select * from finish(); rollback;









