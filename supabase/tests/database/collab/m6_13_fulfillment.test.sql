begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
set local beauty.seed_environment = 'local';
select no_plan();
grant execute on all functions in schema extensions to authenticated;
\ir ../../fixtures/m6_05_castings_http.sql

create function pg_temp.id(n integer) returns uuid language sql immutable as $$
  select ('61300000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.owner_id() returns uuid language sql immutable as $$
  select '60300000-0000-4000-8000-000000000001'::uuid;
$$;
create function pg_temp.model_id(n integer) returns uuid language sql immutable as $$
  select ('60500000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.request(actor uuid, scope text, target uuid, expected integer, payload jsonb, aal text)
returns jsonb language plpgsql as $$
begin
  perform set_config('beauty.command_context',jsonb_build_object(
    'principal_kind','authenticated','actor_id',actor,'aal',aal,'scope',scope,'verified_mfa_time',
    case when aal='aal2' then to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') end,
    'transaction_id',pg_current_xact_id()::text)::text,true);
  return jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',expected,'payload',payload);
end;
$$;
create function pg_temp.invoke(actor uuid, scope text,target uuid,payload jsonb,aal text default 'aal1')
returns jsonb language plpgsql as $$
declare
  fn text;
  aggregate_version integer;
  req jsonb;
  response jsonb;
begin
  fn:=case scope when 'completeSession' then 'collaboration_complete_session'
    when 'paymentEvent' then 'collaboration_payment_event'
    when 'submitDeliverable' then 'collaboration_submit_deliverable'
    when 'acknowledgeDeliverable' then 'collaboration_acknowledge_deliverable'
    when 'openDispute' then 'collaboration_open_dispute'
    when 'resolveDispute' then 'admin_resolve_dispute' end;
  if scope = 'completeSession' then
    select version into strict aggregate_version from public.collaboration_sessions where id=target;
  else
    select version into strict aggregate_version from public.collaboration_agreements where id=target;
  end if;
  req:=pg_temp.request(actor,case when scope='resolveDispute' then 'admin.' else 'collaboration.' end || scope,
    target,aggregate_version,payload,aal);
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

insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
select pg_temp.id(n),'60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021',
  pg_temp.owner_id(),'M6-13 synthetic casting','Synthetic','EDITORIAL','STUDIO','Test studio','Synthetic address',
  '60300000-0000-4000-8000-000000000005',starts_at,starts_at+interval '2 hours',
  3,'TFP','Synthetic terms','PUBLIC_PROFESSIONAL','PUBLISHED',now()
from (values (1,now()+interval '3 days'),(2,now()-interval '1 day'),(3,now()+interval '7 days'),
  (4,now()-interval '2 days'),(5,now()-interval '3 days')) f(n,starts_at);
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
select pg_temp.id(n+10),c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at
from generate_series(1,5) n join public.castings c on c.id=pg_temp.id(n);
insert into public.session_resource_requirements(session_id,brand_id,branch_id,resource_id,units)
select id,brand_id,branch_id,'60500000-0000-4000-8000-000000000020',1 from public.collaboration_sessions;

create function pg_temp.seed_agreement(n integer,casting_no integer,model_no integer,confirmed boolean,payer text default null)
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
  if payer is not null then
    terms := terms || jsonb_build_object('compensation',jsonb_build_object('type','PAID','payer',payer,
      'payee',case payer when 'MODEL' then 'BRAND' else 'MODEL' end,'amount',400,'currency','EGP','due_at',c.ends_at),
      'deliverables','[]'::jsonb);
  end if;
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
    insert into public.agreement_payment_summaries(agreement_id,payment_status)
    values (pg_temp.id(n),case when payer is null then 'NOT_APPLICABLE'::public.payment_status else 'AWAITING_PAYMENT' end);
    if payer is null then
      insert into public.collaboration_deliverables(agreement_id,deliverable_type,quantity,owed_by,due_at)
      values (pg_temp.id(n),'PHOTO',2,'BRAND',c.ends_at+interval '3 days');
    end if;
  end if;
end;
$$;
select pg_temp.seed_agreement(31,1,1,true);
select pg_temp.seed_agreement(32,1,2,true);
select pg_temp.seed_agreement(33,1,3,true);
select pg_temp.seed_agreement(34,2,1,true,'BRAND');
select pg_temp.seed_agreement(35,3,1,true);
select pg_temp.seed_agreement(36,3,2,false);
select pg_temp.seed_agreement(37,4,1,true,'MODEL');
select pg_temp.seed_agreement(38,5,1,true);
select pg_temp.seed_agreement(39,2,2,true,'BRAND');
select command._reserve_resources(jsonb_build_array(jsonb_build_object('resource_id',rr.resource_id,'units',rr.units,
  'start_at',s.starts_at,'end_at',s.ends_at)),'CONFIRMED_SESSION',null,'SESSION_REQUIREMENT',s.id)
from public.collaboration_sessions s join public.session_resource_requirements rr on rr.session_id=s.id;


select ok(has_function_privilege('edge_command','command.collaboration_submit_deliverable(jsonb)','execute')
  and not has_function_privilege('authenticated','command.collaboration_submit_deliverable(jsonb)','execute')
  and not has_function_privilege('anon','command.admin_resolve_dispute(jsonb)','execute')
  and not has_table_privilege('authenticated','public.agreement_payment_events','insert'),
  'clients cannot execute private RPCs or write the payment ledger directly');

create function pg_temp.fulfillment(n integer) returns text language sql stable as $$
  select fulfillment_status::text from public.agreement_fulfillments where agreement_id=pg_temp.id(n);
$$;
create function pg_temp.pay(actor uuid, n integer, event_name text, note text default null)
returns jsonb language sql as $$
  select pg_temp.invoke(actor,'paymentEvent',pg_temp.id(n),jsonb_strip_nulls(jsonb_build_object('event',event_name,'reason_text',note)));
$$;
create function pg_temp.admin_id() returns uuid language sql immutable as $$
  select '60300000-0000-4000-8000-000000000003'::uuid;
$$;
create function pg_temp.manager_id() returns uuid language sql immutable as $$
  select '60300000-0000-4000-8000-000000000004'::uuid;
$$;
create function pg_temp.dispute_action(actor uuid,n integer,reason text,action text,code text default null,
  outcome text default null,refund boolean default null,level text default 'aal2')
returns jsonb language sql as $$
  select pg_temp.invoke(actor,'resolveDispute',pg_temp.id(n),jsonb_strip_nulls(jsonb_build_object(
    'action',action,'dispute_id',d.id,'resolution_code',code,'agreement_outcome',outcome,'request_refund',refund,
    'reason_text',case when action='RESOLVE' then 'Synthetic decision' end)),level)
  from public.agreement_disputes d where d.agreement_id=pg_temp.id(n) and d.reason_code=reason;
$$;
create function pg_temp.delivery(actor uuid, n integer, scope text, fields jsonb) returns jsonb language sql as $$
  select pg_temp.invoke(actor,scope,pg_temp.id(n),fields || jsonb_build_object('deliverable_id',id))
  from public.collaboration_deliverables where agreement_id=pg_temp.id(n) and deliverable_type='PHOTO';
$$;

-- AT-28: payment-first and session-first use the same condition.
select is(pg_temp.pay(pg_temp.model_id(1),34,'MARKED_SENT') #>> '{error,code}','FORBIDDEN_SCOPE','payee cannot mark sent');
select is(pg_temp.pay(pg_temp.owner_id(),34,'RECEIVED_CONFIRMED') #>> '{error,code}','FORBIDDEN_SCOPE','payer cannot confirm receipt');
select is(pg_temp.pay(pg_temp.model_id(1),34,'RECEIVED_CONFIRMED') #>> '{error,code}','ILLEGAL_TRANSITION','payee cannot confirm before sent');
select is(pg_temp.pay(pg_temp.model_id(2),34,'RECEIVED_CONFIRMED') #>> '{error,code}','FORBIDDEN_SCOPE','another model cannot act for the payee');
select is(pg_temp.pay(pg_temp.manager_id(),34,'MARKED_SENT') #>> '{error,code}','FORBIDDEN_SCOPE','casting access does not grant finance access');
insert into public.branches(id,brand_id,name,area_id)
values (pg_temp.id(90),'60300000-0000-4000-8000-000000000011','Separate finance branch',
  '60300000-0000-4000-8000-000000000005');
insert into public.branch_permissions(membership_id,branch_id,permission)
select id,pg_temp.id(90),'COLLAB_FINANCE_ACK' from public.brand_memberships
where user_id=pg_temp.manager_id() and brand_id='60300000-0000-4000-8000-000000000011';
select is(pg_temp.pay(pg_temp.manager_id(),34,'MARKED_SENT') #>> '{error,code}','FORBIDDEN_SCOPE','finance access in another branch cannot act');
update public.branch_permissions set branch_id='60300000-0000-4000-8000-000000000021'
where permission='COLLAB_FINANCE_ACK' and membership_id in (select id from public.brand_memberships where user_id=pg_temp.manager_id());
select is((pg_temp.pay(pg_temp.manager_id(),34,'MARKED_SENT')->>'next_action')::jsonb->>'payment_wording',
  'إقرار يدوي','finance delegate can mark sent as a manual acknowledgement');
select is(pg_temp.pay(pg_temp.owner_id(),34,'MARKED_SENT') #>> '{error,code}','ILLEGAL_TRANSITION','new command cannot duplicate the same payment transition');
select is(pg_temp.pay(pg_temp.model_id(1),34,'RECEIVED_CONFIRMED')->>'state','RECEIVED_CONFIRMED','payee confirms receipt');
select is(pg_temp.fulfillment(34),'OPEN','cash alone does not fulfill a scheduled session');
select is((select amount::integer from public.agreement_payment_events where agreement_id=pg_temp.id(34)
  and event_type='MARKED_SENT'),400,'ledger amount comes from the confirmed terms');
select is(pg_temp.invoke(pg_temp.owner_id(),'completeSession',pg_temp.id(12),'{}')->>'state',
  'SESSION_COMPLETED','brand completes payment-first session using M6-11');
select is(pg_temp.fulfillment(34),'FULFILLED','payment-first cash-only fulfillment follows completion');
select is((select count(*) from public.fulfillment_events where agreement_id=pg_temp.id(34) and event_type='FULFILLED'),
  1::bigint,'the derived fulfillment transition is recorded once');
select is(pg_temp.invoke(pg_temp.owner_id(),'completeSession',pg_temp.id(14),'{}')->>'state','SESSION_COMPLETED','brand completes session-first agreement');
select is(pg_temp.fulfillment(37),'OPEN','completed cash-only session without receipt remains open');
select is(pg_temp.pay(pg_temp.model_id(1),37,'MARKED_SENT')->>'state','MARKED_SENT','signed terms can have a model payer');
select is(pg_temp.pay(pg_temp.model_id(1),37,'RECEIVED_CONFIRMED') #>> '{error,code}','FORBIDDEN_SCOPE','model payer cannot confirm its own payment');
select is(pg_temp.pay(pg_temp.owner_id(),37,'RECEIVED_CONFIRMED')->>'state','RECEIVED_CONFIRMED','brand payee can confirm receipt');
select is(pg_temp.fulfillment(37),'FULFILLED','session-first cash-only fulfillment follows receipt');

-- AT-29: role separation and delivery state transitions.
select is(pg_temp.delivery(pg_temp.model_id(1),38,'submitDeliverable','{"url":"https://files.example/photo"}')#>>'{error,code}',
  'FORBIDDEN_SCOPE','receiver cannot submit the owed deliverable');
select is(pg_temp.delivery(pg_temp.owner_id(),38,'submitDeliverable','{"url":"http://files.example/photo"}')#>>'{error,code}',
  'VALIDATION_ERROR','non-HTTPS delivery is rejected');
select is(pg_temp.delivery(pg_temp.owner_id(),38,'submitDeliverable','{"url":"https://"}')#>>'{error,code}',
  'VALIDATION_ERROR','HTTPS URL requires a host');
select is(pg_temp.delivery(pg_temp.owner_id(),38,'submitDeliverable','{"url":"https://files.example/photo?share=1"}')->>'state',
  'LINK_SUBMITTED','owing party submits an HTTPS delivery');
select is(pg_temp.delivery(pg_temp.owner_id(),38,'acknowledgeDeliverable','{"decision":"RECEIVED"}')#>>'{error,code}',
  'FORBIDDEN_SCOPE','owing party cannot accept its own delivery');
select is(pg_temp.delivery(pg_temp.model_id(1),38,'acknowledgeDeliverable','{"decision":"WAIVED"}')#>>'{error,code}',
  'ILLEGAL_TRANSITION','waiver applies before submission');
select is(pg_temp.delivery(pg_temp.model_id(1),38,'acknowledgeDeliverable','{"decision":"REVISION_REQUESTED","revision_note":"Please revise the crop"}')->>'state',
  'REVISION_REQUESTED','receiving party can request revision');
select is(pg_temp.delivery(pg_temp.owner_id(),38,'submitDeliverable','{"url":"https://files.example/photo-v2"}')->>'state',
  'LINK_SUBMITTED','owing party can resubmit after revision');
select is(pg_temp.fulfillment(38),'OPEN','submitted deliverable leaves a scheduled session open');
select is(pg_temp.invoke(pg_temp.owner_id(),'completeSession',pg_temp.id(15),'{}')->>'state','SESSION_COMPLETED','brand completes delivery session');
select is(pg_temp.fulfillment(38),'DELIVERY_PENDING','completion waits for acceptance of submitted work');
select is(pg_temp.delivery(pg_temp.model_id(1),38,'acknowledgeDeliverable','{"decision":"RECEIVED"}')->>'state',
  'RECEIVED','receiver acknowledges revised delivery');
select is(pg_temp.fulfillment(38),'FULFILLED','accepted delivery and a completed TFP session fulfill without cash');
select is(pg_temp.delivery(pg_temp.model_id(3),33,'acknowledgeDeliverable','{"decision":"WAIVED"}')->>'state',
  'WAIVED','receiver may waive an undelivered item');
select is(pg_temp.fulfillment(33),'OPEN','waiver alone cannot fulfill a scheduled session');

-- Disputes block fulfillment and preserve capacity until an authorized decision.
select is(pg_temp.pay(pg_temp.owner_id(),39,'MARKED_SENT')->>'state','MARKED_SENT','payment dispute starts after sent');
select is(pg_temp.pay(pg_temp.owner_id(),39,'DISPUTED','No payment found')#>>'{error,code}','FORBIDDEN_SCOPE','payer cannot dispute receipt');
select is(pg_temp.pay(pg_temp.model_id(2),39,'DISPUTED','No payment found')->>'state','DISPUTED','payee can dispute a sent payment');
select is(pg_temp.fulfillment(39),'DISPUTED','payment dispute affects fulfillment');
select ok((select affects_reviews and not affects_capacity from public.agreement_disputes
  where agreement_id=pg_temp.id(39) and dispute_status='OPEN'),'payment dispute freezes review and keeps the agreement capacity state');
update public.agreement_disputes set created_at=now()-interval '31 days'
where agreement_id=pg_temp.id(39) and reason_code='PAYMENT_DISPUTED';
set local role authenticated;
set local request.jwt.claim.sub='60300000-0000-4000-8000-000000000003';
set local request.jwt.claims='{"sub":"60300000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal2"}';
select ok((select escalation_due and age_seconds>=30*86400 from public.v_admin_disputes
  where kind='COLLABORATION' and aggregate_id='61300000-0000-4000-8000-000000000039'),
  'collaboration dispute queue marks cases older than the configured threshold');
reset role;
set local request.jwt.claims='{}';
select is(pg_temp.dispute_action(pg_temp.admin_id(),39,'PAYMENT_DISPUTED','RESOLVE','MUTUAL',null,true)#>>'{error,code}',
  'ILLEGAL_TRANSITION','a dispute must enter review before resolution');
select is(pg_temp.dispute_action(pg_temp.admin_id(),39,'PAYMENT_DISPUTED','START_REVIEW',null,null,null,'aal1')#>>'{error,code}',
  'MFA_REQUIRED','admin requires AAL2');
select is(pg_temp.dispute_action(pg_temp.owner_id(),39,'PAYMENT_DISPUTED','START_REVIEW')#>>'{error,code}',
  'FORBIDDEN_SCOPE','brand participant cannot administer disputes');
insert into public.admin_staff_memberships(user_id,staff_role) values (pg_temp.model_id(2),'TRUST_SAFETY');
select is(pg_temp.dispute_action(pg_temp.model_id(2),39,'PAYMENT_DISPUTED','START_REVIEW')#>>'{error,message}',
  'DISPUTE_REPORTER_CANNOT_DECIDE','moderator cannot review her own report');
select is(pg_temp.dispute_action(pg_temp.admin_id(),39,'PAYMENT_DISPUTED','START_REVIEW')->>'state','UNDER_REVIEW','authorized staff can begin review');
select is(pg_temp.dispute_action(pg_temp.admin_id(),39,'PAYMENT_DISPUTED','RESOLVE','MUTUAL',null,true)->>'state',
  'RESOLVED','staff can resolve and authorize a manual refund');
select is(pg_temp.fulfillment(39),'CLOSED_BY_RESOLUTION','closing the last dispute closes fulfillment by resolution');
select ok(exists(select 1 from public.audit_events where action_code='admin.resolveDispute' and target_id=pg_temp.id(39)
  and reason_code='MUTUAL' and reason_text='Synthetic decision'),'collaboration resolution includes its reason in the audit log');
select ok(not exists(select 1 from public.agreement_payment_events where agreement_id=pg_temp.id(39)
  and event_type='RECEIVED_CONFIRMED'),'dispute resolution does not create a payment receipt');
select is(pg_temp.pay(pg_temp.model_id(2),39,'REFUNDED')#>>'{error,code}','FORBIDDEN_SCOPE','refund recipient must be the original payer');
select is(pg_temp.pay(pg_temp.owner_id(),39,'REFUNDED')->>'state','REFUNDED','original payer acknowledges the authorized refund');

select is(pg_temp.invoke(pg_temp.model_id(1),'openDispute',pg_temp.id(31),
  '{"reason_code":"SESSION_CONTEST","reason_text":"Contest","affects_reviews":true,"affects_capacity":true}')->>'state',
  'OPEN','model can open a capacity dispute on her own agreement');
select is((select agreement_status::text from public.collaboration_agreements where id=pg_temp.id(31)),
  'DISPUTED','capacity dispute marks the agreement disputed');
select ok((select command._agreement_occupies_seat(a) from public.collaboration_agreements a where id=pg_temp.id(31)),
  'opening dispute does not release the confirmed seat');
select is(pg_temp.dispute_action(pg_temp.admin_id(),31,'SESSION_CONTEST','START_REVIEW')->>'state','UNDER_REVIEW','staff reviews shared-session dispute');
select is(pg_temp.dispute_action(pg_temp.admin_id(),31,'SESSION_CONTEST','RESOLVE','UPHELD_MODEL','CANCEL')->>'state',
  'RESOLVED','capacity resolution can cancel participation');
select ok(not exists(select 1 from public.model_busy_slots where agreement_id=pg_temp.id(31) and status='ACTIVE')
  and exists(select 1 from public.resource_reservations where source_id=pg_temp.id(11) and reservation_status='ACTIVE'),
  'cancellation releases only this model and preserves capacity for other active participants');
select is(pg_temp.invoke(pg_temp.model_id(1),'openDispute',pg_temp.id(35),
  '{"reason_code":"ATTENDANCE","reason_text":"Contest","affects_reviews":true,"affects_capacity":true}')->>'state',
  'OPEN','last participant can open dispute');
select is(pg_temp.dispute_action(pg_temp.admin_id(),35,'ATTENDANCE','START_REVIEW')->>'state','UNDER_REVIEW','staff reviews last-participant dispute');
select is(pg_temp.dispute_action(pg_temp.admin_id(),35,'ATTENDANCE','RESOLVE','UPHELD_MODEL','CANCEL')->>'state',
  'RESOLVED','authorized outcome cancels the last participant');
select ok(not exists(select 1 from public.resource_reservations where source_id=pg_temp.id(13) and reservation_status='ACTIVE'),
  'canceling last active participant releases the shared reservation');

select is(pg_temp.invoke(pg_temp.model_id(2),'openDispute',pg_temp.id(32),
  '{"reason_code":"USAGE","reason_text":"Contest","affects_reviews":true,"affects_capacity":false}')->>'state',
  'OPEN','another confirmed agreement can independently enter dispute');
select is(pg_temp.delivery(pg_temp.model_id(2),32,'openDispute',
  '{"reason_code":"PHOTO_DEFECT","reason_text":"Quality","affects_reviews":false,"affects_capacity":false}')->>'state',
  'OPEN','a separate dispute can target a particular deliverable');
select is((select deliverable_status::text from public.collaboration_deliverables where agreement_id=pg_temp.id(32)),
  'DISPUTED','the linked deliverable is disputed');
select is(pg_temp.dispute_action(pg_temp.admin_id(),32,'PHOTO_DEFECT','START_REVIEW')->>'state','UNDER_REVIEW','staff opens one of the two reviews');
select is(pg_temp.dispute_action(pg_temp.admin_id(),32,'PHOTO_DEFECT','RESOLVE','INSUFFICIENT_EVIDENCE')->>'state',
  'REJECTED','insufficient evidence rejects the dispute using the explicit resolution code');
select is(pg_temp.fulfillment(32),'DISPUTED','another open dispute keeps fulfillment disputed');
select ok(exists(select 1 from public.agreement_disputes where agreement_id=pg_temp.id(32)
  and affects_reviews and dispute_status='OPEN'),'other affecting dispute remains open for the review gate');

set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_agreement_disputes where reason_code='SESSION_CONTEST'),0::bigint,
  'another model cannot read an agreement dispute in the same session');
select ok(exists(select 1 from public.v_agreement_disputes
  where reason_code='PAYMENT_DISPUTED' and resolution_reason='Synthetic decision'),
  'authorized model can read the outcome of her own dispute');
reset role;

select * from finish();
rollback;
