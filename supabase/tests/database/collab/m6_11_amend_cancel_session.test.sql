begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
set local beauty.seed_environment = 'local';
select no_plan();
grant execute on all functions in schema extensions to authenticated;
\ir ../../fixtures/m6_05_castings_http.sql

create function pg_temp.id(n integer) returns uuid language sql immutable as $$
  select ('61100000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.owner_id() returns uuid language sql immutable as $$
  select '60300000-0000-4000-8000-000000000001'::uuid;
$$;
create function pg_temp.model_id(n integer) returns uuid language sql immutable as $$
  select ('60500000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.request(actor uuid, scope text, target uuid, expected integer, payload jsonb)
returns jsonb language plpgsql as $$
begin
  perform set_config('beauty.command_context',jsonb_build_object(
    'principal_kind','authenticated','actor_id',actor,'aal','aal1','scope',scope,
    'transaction_id',pg_current_xact_id()::text)::text,true);
  return jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',expected,'payload',payload);
end;
$$;
create function pg_temp.invoke(actor uuid, scope text,target uuid,payload jsonb)
returns jsonb language plpgsql as $$
declare
  fn text;
  aggregate_version integer;
  req jsonb;
  response jsonb;
begin
  fn:=case scope when 'cancelAgreement' then 'collaboration_cancel_agreement'
    when 'cancelSession' then 'collaboration_cancel_session' when 'completeSession' then 'collaboration_complete_session'
    when 'amendAgreement' then 'collaboration_amend_agreement' when 'amendSession' then 'collaboration_amend_session' end;
  if scope in ('cancelAgreement','amendAgreement') then
    select version into strict aggregate_version from public.collaboration_agreements where id=target;
  else
    select version into strict aggregate_version from public.collaboration_sessions where id=target;
  end if;
  req:=pg_temp.request(actor,'collaboration.'||scope,target,aggregate_version,payload);
  execute format('select command.%I($1)',fn) into response using req;
  return response;
exception when sqlstate 'P0001' then
  get stacked diagnostics fn=pg_exception_detail;
  return jsonb_build_object('error',jsonb_build_object('code',fn,'message',sqlerrm));
end;
$$;

insert into auth.users(id) values(pg_temp.model_id(3));
insert into public.model_profiles(user_id,display_name) values(pg_temp.model_id(3),'Third synthetic model');
update public.model_profiles set eligibility_state='ELIGIBLE';
insert into private.local_verification_subjects(user_id)
select pg_temp.model_id(n) from generate_series(1,3) n;
insert into public.verification_checks(subject_user_id,purpose,method,provider,result,reference_media_version,
  provider_session_id,checked_at,expires_at)
select pg_temp.model_id(n),'FIRST_AGREEMENT','LIVENESS_FACE_MATCH','FAKE_LOCAL','PASSED',1,
  'm6-11-model-'||n,now()-interval '1 hour',now()+interval '30 days' from generate_series(1,3) n;

insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
select pg_temp.id(n),'60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021',
  pg_temp.owner_id(),'M6-11 synthetic casting','Synthetic','EDITORIAL','STUDIO','Test studio','Synthetic address',
  '60300000-0000-4000-8000-000000000005',starts_at,starts_at+interval '2 hours',
  3,'TFP','Synthetic terms','PUBLIC_PROFESSIONAL','PUBLISHED',now()
from (values (1,now()+interval '3 days'),(2,now()-interval '1 day'),(3,now()+interval '7 days')) f(n,starts_at);
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
select pg_temp.id(n+10),c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at
from generate_series(1,3) n join public.castings c on c.id=pg_temp.id(n);
insert into public.session_resource_requirements(session_id,brand_id,branch_id,resource_id,units)
select id,brand_id,branch_id,'60500000-0000-4000-8000-000000000020',1 from public.collaboration_sessions;

create function pg_temp.seed_agreement(n integer,casting_no integer,model_no integer,confirmed boolean)
returns void language plpgsql as $$
declare
  c public.castings%rowtype;
  version_id uuid;
  terms jsonb;
begin
  select * into strict c from public.castings where id=pg_temp.id(casting_no);
  insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status)
  values (pg_temp.id(n+20),c.id,pg_temp.model_id(model_no),'INVITED',
    case when confirmed then 'ACCEPTED'::public.application_status else 'OFFERED'::public.application_status end);
  insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id)
  values (pg_temp.id(n),pg_temp.id(casting_no+10),c.id,pg_temp.id(n+20),pg_temp.model_id(model_no),c.brand_id);
  terms:=jsonb_build_object(
    'model_window',jsonb_build_object('starts_at',c.starts_at+interval '15 minutes','ends_at',c.ends_at-interval '15 minutes'),
    'venue',jsonb_build_object('type',c.venue_type,'name',c.venue_name,'address_text',c.venue_address_text),
    'compensation',jsonb_build_object('type','TFP','payer',null,'payee',null,'amount',null,'currency',null,'due_at',null),
    'deliverables',jsonb_build_array(jsonb_build_object('type','PHOTO','quantity',2,'owed_by','BRAND','due_at',c.ends_at+interval '3 days')),
    'responsibilities',jsonb_build_object('brand','[]'::jsonb,'model','[]'::jsonb),'rights','[]'::jsonb);
  version_id:=command._collaboration_write_version(pg_temp.id(n),pg_temp.owner_id(),terms);
  if confirmed then
    insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
    values (version_id,'BRAND',pg_temp.owner_id()),(version_id,'MODEL',pg_temp.model_id(model_no));
    update public.collaboration_agreements set agreement_status='CONFIRMED',confirmed_version_id=version_id,
      confirmed_at=least(now(),c.starts_at-interval '1 day') where id=pg_temp.id(n);
    insert into public.model_busy_slots(agreement_id,model_user_id,period)
    values (pg_temp.id(n),pg_temp.model_id(model_no),
      tstzrange(c.starts_at+interval '15 minutes',c.ends_at-interval '15 minutes','[)'));
    insert into public.agreement_fulfillments(agreement_id) values (pg_temp.id(n));
    insert into public.agreement_payment_summaries(agreement_id,payment_status) values (pg_temp.id(n),'NOT_APPLICABLE');
    insert into public.collaboration_deliverables(agreement_id,deliverable_type,quantity,owed_by,due_at)
    values (pg_temp.id(n),'PHOTO',2,'BRAND',c.ends_at+interval '3 days');
  end if;
end;
$$;
select pg_temp.seed_agreement(31,1,1,true);
select pg_temp.seed_agreement(32,1,2,true);
select pg_temp.seed_agreement(33,1,3,true);
select pg_temp.seed_agreement(34,2,1,true);
select pg_temp.seed_agreement(35,3,1,true);
select pg_temp.seed_agreement(36,3,2,false);
select command._reserve_resources(jsonb_build_array(jsonb_build_object('resource_id',rr.resource_id,'units',rr.units,
  'start_at',s.starts_at,'end_at',s.ends_at)),'CONFIRMED_SESSION',null,'SESSION_REQUIREMENT',s.id)
from public.collaboration_sessions s join public.session_resource_requirements rr on rr.session_id=s.id;

create temp table before_amendment as
select a.id,a.confirmed_version_id,b.period from public.collaboration_agreements a
join public.model_busy_slots b on b.agreement_id=a.id;
create temp table before_session as
select s.id,s.starts_at,s.ends_at,r.id reservation_id from public.collaboration_sessions s
join public.resource_reservations r on r.source_id=s.id and r.reservation_status='ACTIVE';
create temp table before_deliverables as
select id,agreement_id from public.collaboration_deliverables;

select ok(has_function_privilege('edge_command','command.collaboration_cancel_agreement(jsonb)','execute')
  and not has_function_privilege('authenticated','command.collaboration_cancel_agreement(jsonb)','execute'),
  'lifecycle commands require the Edge role');
set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000003';
select is((select count(*) from public.v_collaboration_session_lifecycle),1::bigint,
  'model can read only the session version for her own participation');
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_collaboration_session_lifecycle),1::bigint,
  'an unsent agreement does not expose a second session through the lifecycle view');
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000004';
select is((select count(*) from public.v_collaboration_session_lifecycle),0::bigint,
  'member without branch scope cannot read versions');
reset role;

create temp table individual_proposal as
select pg_temp.invoke(pg_temp.owner_id(),'amendAgreement',a.id,jsonb_build_object('terms',
  jsonb_set(v.terms,'{model_window,starts_at}',to_jsonb(lower(old.period)+interval '5 minutes')))) receipt
from public.collaboration_agreements a join public.agreement_versions v on v.id=a.confirmed_version_id
join before_amendment old on old.id=a.id where a.id=pg_temp.id(31);
select ok(not (receipt ? 'error'),'brand can propose a new immutable individual agreement version') from individual_proposal;
select is((select a.confirmed_version_id from public.collaboration_agreements a where a.id=pg_temp.id(31)),
  (select confirmed_version_id from before_amendment where id=pg_temp.id(31)),
  'individual proposal keeps the original confirmed version while approval is missing');
select is((select period from public.model_busy_slots where agreement_id=pg_temp.id(31) and status='ACTIVE'),
  (select period from before_amendment where id=pg_temp.id(31)),'individual proposal does not move the active slot');
select ok(not (pg_temp.invoke(pg_temp.model_id(1),'amendAgreement',pg_temp.id(31),
  jsonb_build_object('agreement_version_id',(select id from public.agreement_versions where agreement_id=pg_temp.id(31) and version_no=2))) ? 'error'),
  'model can approve the exact replacement version');
select is((select lower(period) from public.model_busy_slots where agreement_id=pg_temp.id(31) and status='ACTIVE'),
  (select lower(period)+interval '5 minutes' from before_amendment where id=pg_temp.id(31)),
  'self-overlapping individual replacement succeeds under the approved terms');
select is((select confirmed_version_id from public.collaboration_agreements where id=pg_temp.id(32)),
  (select confirmed_version_id from before_amendment where id=pg_temp.id(32)),
  'an individual amendment leaves every other model version unchanged');
select is((select id from public.collaboration_deliverables where agreement_id=pg_temp.id(31)),
  (select id from before_deliverables where agreement_id=pg_temp.id(31)),
  'changing model time does not replace an unchanged deliverable');
create temp table cash_proposal as
select pg_temp.invoke(pg_temp.owner_id(),'amendAgreement',a.id,jsonb_build_object('terms',
  jsonb_set(v.terms,'{compensation}',jsonb_build_object('type','PAID','payer','BRAND','payee','MODEL',
    'amount',200,'currency','EGP','due_at',s.ends_at+interval '2 days')))) receipt
from public.collaboration_agreements a join public.agreement_versions v on v.id=a.confirmed_version_id
join public.collaboration_sessions s on s.id=a.session_id where a.id=pg_temp.id(31);
select ok(not (receipt ? 'error'),'another amendment can be proposed after the first applies') from cash_proposal;
select is((select payment_status::text from public.agreement_payment_summaries where agreement_id=pg_temp.id(31)),
  'NOT_APPLICABLE','pending cash terms do not change the existing payment obligation');
select is(pg_temp.invoke(pg_temp.model_id(1),'amendAgreement',pg_temp.id(31),
  jsonb_build_object('agreement_version_id',(select id from public.agreement_versions where agreement_id=pg_temp.id(31) and version_no=3)))->>'state',
  'CONFIRMED','model approves the new cash terms');
select is((select payment_status::text from public.agreement_payment_summaries where agreement_id=pg_temp.id(31)),
  'AWAITING_PAYMENT','applied cash terms change the pristine payment summary');

select is(pg_temp.invoke(pg_temp.owner_id(),'cancelAgreement',pg_temp.id(31),'{}') #>> '{error,code}',
  'VALIDATION_ERROR','agreement cancellation requires a reason');
select is(pg_temp.invoke(pg_temp.model_id(3),'cancelAgreement',pg_temp.id(31),'{"reason_code":"SYNTHETIC_REASON","reason_text":"Synthetic reason"}') #>> '{error,code}',
  'FORBIDDEN_SCOPE','a different model cannot cancel another agreement');
select is(pg_temp.invoke(pg_temp.model_id(1),'cancelAgreement',pg_temp.id(31),'{"reason_code":"SYNTHETIC_CANCEL","reason_text":"Synthetic cancellation"}')->>'state',
  'CANCELLED','model cancels her own confirmed participation');
select is((select count(*) from public.model_busy_slots where agreement_id=pg_temp.id(31) and status='ACTIVE'),0::bigint,
  'agreement cancellation releases only its model time');
select is((select count(*) from public.model_busy_slots where agreement_id in (pg_temp.id(32),pg_temp.id(33)) and status='ACTIVE'),
  2::bigint,'other participants retain their own model slots');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.id(11) and reservation_status='ACTIVE'),
  1::bigint,'shared resource stays reserved for the other participants');
update public.collaboration_agreements set agreement_status='DISPUTED' where id=pg_temp.id(32);
select is(pg_temp.invoke(pg_temp.model_id(2),'cancelAgreement',pg_temp.id(32),'{"reason_code":"SYNTHETIC_CANCEL","reason_text":"Synthetic cancellation"}') #>> '{error,code}',
  'ILLEGAL_TRANSITION','an unresolved disputed agreement cannot release its slot through cancellation');
select is(command._casting_occupied_seats(pg_temp.id(1)),2,'disputed participation still occupies a casting seat');
select is(pg_temp.invoke(pg_temp.owner_id(),'cancelSession',pg_temp.id(11),'{"reason_code":"SYNTHETIC_REASON","reason_text":"Synthetic reason"}') #>> '{error,code}',
  'ILLEGAL_TRANSITION','a whole-session cancellation cannot release an unresolved dispute');

select ok(pg_temp.invoke(pg_temp.owner_id(),'amendSession',s.id,jsonb_build_object(
  'starts_at',s.starts_at+interval '30 minutes','ends_at',s.ends_at+interval '30 minutes',
  'agreement_ids',jsonb_build_array(pg_temp.id(33)))) ? 'error',
  'a shared proposal must identify all affected participants including a dispute')
from before_session s where s.id=pg_temp.id(11);
create temp table session_proposal as
select pg_temp.invoke(pg_temp.owner_id(),'amendSession',s.id,jsonb_build_object(
  'starts_at',s.starts_at+interval '30 minutes','ends_at',s.ends_at+interval '30 minutes',
  'agreement_ids',jsonb_build_array(pg_temp.id(32),pg_temp.id(33)))) receipt
from before_session s where s.id=pg_temp.id(11);
select ok(not (receipt ? 'error'),'brand proposes a shared time change for every affected participant') from session_proposal;
set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000003';
select is((select count(*) from public.v_collaboration_pending_amendments),1::bigint,
  'a model sees only her own amendment vote');
select is((select agreement_id::text from public.v_collaboration_pending_amendments),
  '61100000-0000-4000-8000-000000000033','the model receives the exact agreement ID she can approve');
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000004';
select is((select count(*) from public.v_collaboration_pending_amendments),0::bigint,
  'a manager without branch scope cannot see pending amendments');
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_collaboration_pending_amendments),2::bigint,
  'the owning brand can see both affected agreements');
reset role;

create function pg_temp.session_approval(model_no integer) returns jsonb language sql as $$
  select jsonb_build_object('amendment_id',(receipt->>'next_action')::jsonb->>'amendment_id',
    'agreement_id',pg_temp.id(30+model_no),'agreement_version_id',v.id)
  from session_proposal cross join lateral (
    select id from public.agreement_versions where agreement_id=pg_temp.id(30+model_no) order by version_no desc limit 1
  ) v;
$$;
select is(pg_temp.invoke(pg_temp.model_id(3),'amendSession',pg_temp.id(11),pg_temp.session_approval(2)) #>> '{error,code}',
  'FORBIDDEN_SCOPE','a model cannot approve a shared amendment for another model');
select ok(not (pg_temp.invoke(pg_temp.model_id(3),'amendSession',pg_temp.id(11),pg_temp.session_approval(3)) ? 'error'),
  'one model approves her own replacement version');
select is((select starts_at from public.collaboration_sessions where id=pg_temp.id(11)),
  (select starts_at from before_session where id=pg_temp.id(11)),'shared session stays at the old time until the final approval');
select is((select confirmed_version_id from public.collaboration_agreements where id=pg_temp.id(33)),
  (select confirmed_version_id from before_amendment where id=pg_temp.id(33)),
  'a partial approval leaves the original signed version in force');

select command._reserve_resources(jsonb_build_array(jsonb_build_object(
  'resource_id','60500000-0000-4000-8000-000000000020','units',1,
  'start_at',s.ends_at+interval '5 minutes','end_at',s.ends_at+interval '25 minutes')),
  'CONFIRMED_BOOKING',null,'BOOKING_ALLOCATION',pg_temp.id(99))
from before_session s where s.id=pg_temp.id(11);
select is(pg_temp.invoke(pg_temp.model_id(2),'amendSession',pg_temp.id(11),pg_temp.session_approval(2)) #>> '{error,code}',
  'SLOT_UNAVAILABLE','an unrelated booking blocks the final time swap');
select is((select id from public.resource_reservations where source_id=pg_temp.id(11) and reservation_status='ACTIVE'),
  (select reservation_id from before_session where id=pg_temp.id(11)),
  'the failed swap preserves the original active studio reservation');
select is((select period from public.model_busy_slots where agreement_id=pg_temp.id(32) and status='ACTIVE'),
  (select period from before_amendment where id=pg_temp.id(32)),
  'the failed swap preserves the original disputed model slot');
select command._release_reservations('BOOKING_ALLOCATION',pg_temp.id(99),'RELEASED');
select ok(not (pg_temp.invoke(pg_temp.model_id(2),'amendSession',pg_temp.id(11),pg_temp.session_approval(2)) ? 'error'),
  'final approval can retry when the external booking is released');
select is((select starts_at from public.collaboration_sessions where id=pg_temp.id(11)),
  (select starts_at+interval '30 minutes' from before_session where id=pg_temp.id(11)),
  'all affected approvals apply the new shared time');
select is((select start_at from public.resource_reservations where source_id=pg_temp.id(11) and reservation_status='ACTIVE'),
  (select starts_at+interval '30 minutes' from before_session where id=pg_temp.id(11)),
  'self-overlapping shared replacement reserves the new studio interval');
select is((select lower(period) from public.model_busy_slots where agreement_id=pg_temp.id(32) and status='ACTIVE'),
  (select lower(period)+interval '30 minutes' from before_amendment where id=pg_temp.id(32)),
  'the disputed model only moves when she has approved the new terms');
select is((select agreement_status::text from public.collaboration_agreements where id=pg_temp.id(32)),
  'DISPUTED','shared amendment retains dispute status');
select is((select id from public.collaboration_deliverables where agreement_id=pg_temp.id(32)),
  (select id from before_deliverables where agreement_id=pg_temp.id(32)),
  'a shared time change does not recreate existing fulfillments or deliverables');
select is((select count(*) from public.collaboration_agreements where id in (pg_temp.id(32),pg_temp.id(33))
  and active_version_id=confirmed_version_id),2::bigint,'both accepted replacement versions become the confirmed versions together');
select is((select status from private.collaboration_session_amendments where session_id=pg_temp.id(11)),
  'APPLIED','applied proposal no longer appears in the pending read path');

select is(pg_temp.invoke(pg_temp.model_id(3),'cancelAgreement',pg_temp.id(33),'{"reason_code":"SYNTHETIC_WITHDRAWAL","reason_text":"Synthetic withdrawal"}')->>'state',
  'CANCELLED','remaining undisputed model may cancel');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.id(11) and reservation_status='ACTIVE'),
  1::bigint,'the sole disputed occupant still retains the shared studio');
-- Represent resolution by the later moderation workflow before exercising final cancellation.
update public.collaboration_agreements set agreement_status='CONFIRMED' where id=pg_temp.id(32);
select is(pg_temp.invoke(pg_temp.model_id(2),'cancelAgreement',pg_temp.id(32),'{"reason_code":"SYNTHETIC_WITHDRAWAL","reason_text":"Synthetic withdrawal"}')->>'state',
  'CANCELLED','last confirmed participant can cancel after dispute resolution');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.id(11) and reservation_status='ACTIVE'),
  0::bigint,'last confirmed cancellation releases the shared studio');

select is(pg_temp.invoke(pg_temp.owner_id(),'completeSession',pg_temp.id(11),'{}') #>> '{error,code}',
  'ILLEGAL_TRANSITION','a session cannot complete before it ends');
select is(pg_temp.invoke(pg_temp.owner_id(),'completeSession',pg_temp.id(12),'{}')->>'state',
  'SESSION_COMPLETED','brand records completion after the session ends');
select is((select fulfillment_status::text from public.agreement_fulfillments where agreement_id=pg_temp.id(34)),
  'DELIVERY_PENDING','completion leaves outstanding deliverables pending');
select is((select payment_status::text from public.agreement_payment_summaries where agreement_id=pg_temp.id(34)),
  'NOT_APPLICABLE','completion preserves the existing payment obligation');

select is(pg_temp.invoke(pg_temp.owner_id(),'cancelSession',pg_temp.id(13),'{}') #>> '{error,code}',
  'VALIDATION_ERROR','session cancellation requires a reason');
update auth.users set phone_confirmed_at=null where id=pg_temp.owner_id();
select is(pg_temp.invoke(pg_temp.owner_id(),'cancelSession',pg_temp.id(13),'{"reason_code":"VENUE_CLOSED","reason_text":"Venue closed"}') #>> '{error,code}',
  'FORBIDDEN_SCOPE','session cancellation requires a verified brand signer');
update auth.users set phone_confirmed_at=now() where id=pg_temp.owner_id();
create temp table cancel_request as
select pg_temp.request(pg_temp.owner_id(),'collaboration.cancelSession',s.id,s.version,
  '{"reason_code":"VENUE_CLOSED","reason_text":"Venue closed"}') body
from public.collaboration_sessions s where s.id=pg_temp.id(13);
create temp table cancelled_receipt as select command.collaboration_cancel_session(body) receipt from cancel_request;
select is((select receipt->>'state' from cancelled_receipt),'CANCELLED',
  'verified brand signer can cancel an undisputed scheduled session');
select is((select command.collaboration_cancel_session(body) from cancel_request),(select receipt from cancelled_receipt),
  'session cancellation retries reuse the original receipt');
select is((select count(*) from public.collaboration_agreements where session_id=pg_temp.id(13) and agreement_status='CANCELLED'),
  2::bigint,'session cancellation closes confirmed and unsigned agreements');
select is((select count(*) from public.model_busy_slots where agreement_id=pg_temp.id(35) and status='ACTIVE'),
  0::bigint,'session cancellation releases its model slot');
select is((select count(*) from public.resource_reservations where source_id=pg_temp.id(13) and reservation_status='ACTIVE'),
  0::bigint,'session cancellation releases its shared resource');

select * from finish();
rollback;
