begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();

insert into public.brands(id,brand_type,name,slug)
values ('30400000-0000-4000-8000-000000000001','BEAUTY_CENTER','Reservations','reservation-core');
insert into public.branches(id,brand_id,name) values
  ('30400000-0000-4000-8000-000000000011','30400000-0000-4000-8000-000000000001','Main'),
  ('30400000-0000-4000-8000-000000000012','30400000-0000-4000-8000-000000000001','Another');
insert into public.resources(id,brand_id,branch_id,resource_type,name,capacity_units) values
  ('30400000-0000-4000-8000-000000000021','30400000-0000-4000-8000-000000000001','30400000-0000-4000-8000-000000000011','AGGREGATE','Two units',2),
  ('30400000-0000-4000-8000-000000000022','30400000-0000-4000-8000-000000000001','30400000-0000-4000-8000-000000000011','PERSON','One unit',1),
  ('30400000-0000-4000-8000-000000000023','30400000-0000-4000-8000-000000000001','30400000-0000-4000-8000-000000000011','CHAIR','Another unit',1),
  ('30400000-0000-4000-8000-000000000024','30400000-0000-4000-8000-000000000001','30400000-0000-4000-8000-000000000012','CHAIR','Different branch',1);

create function pg_temp.res_id(p_number integer) returns uuid language sql immutable as $$
  select ('30400000-0000-4000-8000-' || lpad(p_number::text,12,'0'))::uuid
$$;
create function pg_temp.allocation(p_resource integer,p_start text,p_end text,p_units integer default 1)
returns jsonb language sql immutable as $$
  select jsonb_build_array(jsonb_build_object('resource_id',pg_temp.res_id(p_resource),
    'units',p_units,'start_at',p_start,'end_at',p_end))
$$;
create function pg_temp.reserve(p_source integer,p_allocations jsonb) returns jsonb language sql as $$
  select command._reserve_resources(p_allocations,'CONFIRMED_BOOKING',null,'BOOKING_ALLOCATION',pg_temp.res_id(p_source))
$$;

select ok(not has_function_privilege('authenticated',
  'command._reserve_resources(jsonb,public.reservation_kind,timestamptz,text,uuid)','execute'),
  'the allocation helper is reserved for trusted SQL commands');
select ok(not has_function_privilege('edge_command','command._consume_hold(text,uuid)','execute'),
  'Edge cannot inject a raw hold conversion');
select throws_ok($$select pg_temp.reserve(100,'[]')$$,'P0001','INVALID_RESERVATION_ALLOCATIONS','empty allocation rejected');
select throws_ok($$select pg_temp.reserve(100,pg_temp.allocation(21,'2100-01-01 11:00Z','2100-01-01 10:00Z'))$$,
  'P0001','INVALID_RESERVATION_ALLOCATIONS','negative interval rejected');
select throws_ok($$select pg_temp.reserve(100,pg_temp.allocation(21,'2100-01-01 10:00Z','2100-01-01 11:00Z') || pg_temp.allocation(24,'2100-01-01 10:00Z','2100-01-01 11:00Z'))$$,
  'P0001','RESOURCE_UNAVAILABLE','one allocation batch cannot span branches');

select lives_ok($$select pg_temp.reserve(101,pg_temp.allocation(21,'2100-01-01 10:00Z','2100-01-01 12:00Z'))$$,'first interval');
select lives_ok($$select pg_temp.reserve(102,pg_temp.allocation(21,'2100-01-01 11:00Z','2100-01-01 13:00Z'))$$,'second overlapping interval fits capacity two');
select throws_ok($$select pg_temp.reserve(103,pg_temp.allocation(21,'2100-01-01 11:30Z','2100-01-01 12:30Z'))$$,
  'P0001','RESOURCE_CAPACITY_EXCEEDED','partial overlap with peak three is unavailable');
select lives_ok($$select pg_temp.reserve(104,pg_temp.allocation(21,'2100-01-01 12:00Z','2100-01-01 13:00Z'))$$,'half-open boundary allows the new interval beginning at noon');
select throws_ok($$select pg_temp.reserve(104,pg_temp.allocation(21,'2100-01-01 14:00Z','2100-01-01 15:00Z'))$$,
  'P0001','SOURCE_ALREADY_RESERVED','an active source cannot be reserved twice');

select lives_ok($$select pg_temp.reserve(105,pg_temp.allocation(21,'2100-01-02 10:00Z','2100-01-02 12:00Z'))$$,'existing interval spans both requested intervals');
select is(jsonb_array_length(pg_temp.reserve(106,pg_temp.allocation(21,'2100-01-02 10:00Z','2100-01-02 10:30Z') || pg_temp.allocation(21,'2100-01-02 10:45Z','2100-01-02 11:00Z'))),2,
  'a matching existing interval is counted only once and both requested IDs are returned');
select throws_ok($$select pg_temp.reserve(107,pg_temp.allocation(21,'2100-01-03 10:00Z','2100-01-03 12:00Z',2) || pg_temp.allocation(21,'2100-01-03 10:45Z','2100-01-03 11:00Z'))$$,
  'P0001','RESOURCE_CAPACITY_EXCEEDED','combined proposed intervals count toward peak demand');
select lives_ok($$select pg_temp.reserve(108,pg_temp.allocation(22,'2100-01-03 11:00Z','2100-01-03 12:00Z'))$$,'reserve exclusive resource');
select throws_ok($$select pg_temp.reserve(109,pg_temp.allocation(23,'2100-01-03 11:00Z','2100-01-03 12:00Z') || pg_temp.allocation(22,'2100-01-03 11:15Z','2100-01-03 11:45Z'))$$,
  'P0001','RESOURCE_CAPACITY_EXCEEDED','one conflicting allocation rejects the whole batch');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.res_id(109)),0::bigint,
  'no reservation was left on the otherwise free resource');

create temporary table active_hold as
select command._reserve_resources(pg_temp.allocation(23,'2100-01-04 10:00Z','2100-01-04 11:00Z') || pg_temp.allocation(22,'2100-01-04 10:00Z','2100-01-04 11:00Z'),
  'TEMP_HOLD',clock_timestamp()+interval '5 minutes','BOOKING_ALLOCATION',pg_temp.res_id(110)) as rows;
select is((select rows->0->>'resource_id' from active_hold),pg_temp.res_id(23)::text,'output preserves input order');
create temporary table consumed as
select command._consume_hold('BOOKING_ALLOCATION',pg_temp.res_id(110)) as result;
select is((select result->>'state' from consumed),'CONSUMED','live hold becomes confirmed');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.res_id(110) and reservation_status='CONSUMED'),2::bigint,'the original hold rows are preserved as history');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.res_id(110) and reservation_status='ACTIVE' and reservation_kind='CONFIRMED_BOOKING'),2::bigint,'both confirmed intervals are inserted together');
select is((select count(*) from consumed c cross join lateral jsonb_array_elements(c.result->'reservations') x
  join public.resource_reservations old_r on old_r.id=(x->>'previous_reservation_id')::uuid
  join public.resource_reservations new_r on new_r.id=(x->>'reservation_id')::uuid and new_r.resource_id=old_r.resource_id),2::bigint,'callers can relink each allocation to its replacement reservation');

insert into public.resource_reservations(resource_id,brand_id,branch_id,units,start_at,end_at,is_exclusive,reservation_kind,hold_expires_at,source_type,source_id)
select r.id,r.brand_id,r.branch_id,1,'2100-01-05 10:00Z','2100-01-05 11:00Z',true,'TEMP_HOLD',now()-interval '1 minute','BOOKING_ALLOCATION',pg_temp.res_id(111)
from public.resources r where r.id in(pg_temp.res_id(22),pg_temp.res_id(23));
select is(command._expire_stale_holds(array[pg_temp.res_id(22)]),1,'a resource sweep can expire part of the source');
select is(command._consume_hold('BOOKING_ALLOCATION',pg_temp.res_id(111))->>'state','HOLD_EXPIRED','partially swept source expires as one outcome');
select is(command._consume_hold('BOOKING_ALLOCATION',pg_temp.res_id(111))->>'state','HOLD_EXPIRED','already swept source stays expired');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.res_id(111) and reservation_status='EXPIRED'),2::bigint,'no confirmed row was created for a partially swept source');

select command._reserve_resources(pg_temp.allocation(23,'2100-01-06 10:00Z','2100-01-06 11:00Z'),
  'TEMP_HOLD',clock_timestamp()+interval '5 minutes','BOOKING_ALLOCATION',pg_temp.res_id(112));
insert into public.time_blocks(brand_id,branch_id,start_at,end_at,reason_code)
values(pg_temp.res_id(1),pg_temp.res_id(11),'2100-01-06 10:30Z','2100-01-06 11:30Z','BREAK');
select throws_ok($$select command._consume_hold('BOOKING_ALLOCATION',pg_temp.res_id(112))$$,
  'P0001','RESOURCE_TIME_BLOCKED','confirmation rechecks a new branch-wide block');
select is((select reservation_status::text from public.resource_reservations where source_id=pg_temp.res_id(112)),
  'ACTIVE','failed conversion restores the original hold');
select throws_ok($$select pg_temp.reserve(113,pg_temp.allocation(22,'2100-01-06 11:00Z','2100-01-06 12:00Z'))$$,
  'P0001','RESOURCE_TIME_BLOCKED','new reservation also respects a branch-wide block');

select command._reserve_resources(pg_temp.allocation(23,'2100-01-07 10:00Z','2100-01-07 11:00Z'),
  'CONFIRMED_SESSION',null,'SESSION_REQUIREMENT',pg_temp.res_id(110));
select is(command._release_reservations('BOOKING_ALLOCATION',pg_temp.res_id(110),'RELEASED'),2,'release affects active booking reservations');
select is((select reservation_status::text from public.resource_reservations where source_type='SESSION_REQUIREMENT' and source_id=pg_temp.res_id(110)),
  'ACTIVE','same source UUID in a different source kind is untouched');
select is(command._release_reservations('BOOKING_ALLOCATION',pg_temp.res_id(110),'RELEASED'),0,'release can be retried without duplicating changes');

select * from finish();
rollback;
