begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment = 'local';
\ir ../../fixtures/m6_05_castings_http.sql

create function pg_temp.agreement_id(n integer) returns uuid language sql immutable as $$
  select ('60700000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;
$$;
grant execute on function pg_temp.agreement_id(integer) to authenticated;
insert into auth.users (id) values (pg_temp.agreement_id(3));
insert into public.model_profiles (user_id,display_name) values (pg_temp.agreement_id(3),'Third model');
insert into public.branches (id,brand_id,name,area_id) values
  (pg_temp.agreement_id(4),'60300000-0000-4000-8000-000000000011','Another branch','60300000-0000-4000-8000-000000000005');
insert into public.branch_permissions (membership_id,branch_id,permission)
select id,'60300000-0000-4000-8000-000000000021','COLLAB_CASTING_WRITE' from public.brand_memberships
where user_id='60300000-0000-4000-8000-000000000004';

insert into public.castings (id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
select pg_temp.agreement_id(n),'60300000-0000-4000-8000-000000000011',
  case when n=10 then '60300000-0000-4000-8000-000000000021'::uuid else pg_temp.agreement_id(4) end,
  '60300000-0000-4000-8000-000000000001',
  'Agreement fixture','Synthetic casting','EDITORIAL','STUDIO','Shared studio','Professional location',
  '60300000-0000-4000-8000-000000000005',now()+interval '2 days',now()+interval '2 days 4 hours',
  2,'PAID','Per model','PUBLIC_PROFESSIONAL','PUBLISHED',now()
from generate_series(10,11) n;
insert into public.collaboration_sessions (id,casting_id,brand_id,branch_id,starts_at,ends_at)
select pg_temp.agreement_id(n+10),c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at
from generate_series(10,11) n join public.castings c on c.id=pg_temp.agreement_id(n);
insert into public.casting_applications (id,casting_id,model_user_id,origin,application_status) values
  (pg_temp.agreement_id(31),pg_temp.agreement_id(10),'60500000-0000-4000-8000-000000000001','INVITED','ACCEPTED'),
  (pg_temp.agreement_id(32),pg_temp.agreement_id(10),'60500000-0000-4000-8000-000000000002','INVITED','ACCEPTED'),
  (pg_temp.agreement_id(33),pg_temp.agreement_id(10),pg_temp.agreement_id(3),'INVITED','ACCEPTED'),
  (pg_temp.agreement_id(34),pg_temp.agreement_id(11),'60500000-0000-4000-8000-000000000001','INVITED','OFFERED');
insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id)
select pg_temp.agreement_id(n+10),pg_temp.agreement_id(case when n=34 then 21 else 20 end),ap.casting_id,ap.id,
  ap.model_user_id,'60300000-0000-4000-8000-000000000011'
from generate_series(31,34) n join public.casting_applications ap on ap.id=pg_temp.agreement_id(n);

insert into public.agreement_versions (id,agreement_id,version_no,terms,created_by)
select pg_temp.agreement_id(n+10),pg_temp.agreement_id(n),1,
  jsonb_build_object('compensation',jsonb_build_object('amount',(n-40)*100,'currency','EGP'),
    'private_note','Note for model '||(n-40)),
  '60300000-0000-4000-8000-000000000001'
from generate_series(41,44) n;
update public.collaboration_agreements a
set active_version_id=pg_temp.agreement_id(n+10),
  confirmed_version_id=case when n in (41,42) then pg_temp.agreement_id(n+10) end,
  confirmed_at=case when n in (41,42) then now() end,
  agreement_status=(case n when 41 then 'CONFIRMED' when 42 then 'DISPUTED' else 'DRAFT' end)::public.agreement_status
from generate_series(41,44) n where a.id=pg_temp.agreement_id(n);

insert into public.agreement_signatures (agreement_version_id,party,actor_user_id)
select a.active_version_id,'MODEL',a.model_user_id from public.collaboration_agreements a
where a.session_id=pg_temp.agreement_id(20);
insert into public.agreement_rights (agreement_version_id,scope)
select pg_temp.agreement_id(n),'PAID_ADVERTISING' from generate_series(51,53) n;
insert into public.agreement_rights (agreement_version_id,scope,allowed)
values (pg_temp.agreement_id(52),'PORTFOLIO',true);
insert into public.phone_share_consents (agreement_id,party_user_id)
select id,model_user_id from public.collaboration_agreements where session_id=pg_temp.agreement_id(20);
insert into public.model_busy_slots (agreement_id,model_user_id,period)
select a.id,a.model_user_id,tstzrange(s.starts_at+make_interval(mins=>(n-41)*30),
  s.starts_at+make_interval(mins=>(n-41)*30+60),'[)')
from generate_series(41,42) n
join public.collaboration_agreements a on a.id=pg_temp.agreement_id(n)
join public.collaboration_sessions s on s.id=a.session_id;
insert into public.agreement_payment_events (agreement_id,event_type,installment_no,amount,actor_user_id)
select pg_temp.agreement_id(n),'MARKED_SENT',1,(n-40)*100,'60300000-0000-4000-8000-000000000001'
from generate_series(41,43) n;
insert into public.agreement_payment_summaries (agreement_id,payment_status)
select pg_temp.agreement_id(n),'MARKED_SENT' from generate_series(41,43) n;
insert into public.collaboration_deliverables (agreement_id,deliverable_type,quantity,owed_by,external_url,revision_note)
select pg_temp.agreement_id(n),'PHOTO',1,'BRAND','https://example.invalid/model-'||n,'Revision '||n
from generate_series(41,43) n;
insert into public.agreement_fulfillments (agreement_id,fulfillment_status)
select pg_temp.agreement_id(n),'OPEN' from generate_series(41,43) n;
insert into public.fulfillment_events (agreement_id,event_type,actor_user_id,note)
select pg_temp.agreement_id(n),'SYNTHETIC','60300000-0000-4000-8000-000000000001','Fulfillment note '||n
from generate_series(41,43) n;
insert into public.agreement_disputes (agreement_id,opened_by,reason_code)
values (pg_temp.agreement_id(42),'60500000-0000-4000-8000-000000000002','SYNTHETIC');

select ok(not has_table_privilege('authenticated','public.agreement_versions','select')
  and not has_table_privilege('authenticated','public.collaboration_agreements','update')
  and not has_table_privilege('edge_command','public.phone_share_consents','select')
  and not has_table_privilege('anon','public.v_session_shared','select'),'AT-49 raw tables and guest access are denied');
select throws_ok($$update public.agreement_versions set terms='{}' where id=pg_temp.agreement_id(51)$$,
  '55000','agreement versions are immutable','AT-26 agreement terms cannot be overwritten');
select throws_ok($$delete from public.agreement_versions where id=pg_temp.agreement_id(54)$$,
  '55000','agreement versions are immutable','immutable versions cannot be deleted');
select throws_ok($$update public.fulfillment_events set note='Changed'$$,
  '55000','fulfillment events are append-only','fulfillment history cannot be rewritten');
select throws_ok($$update public.collaboration_agreements set active_version_id=pg_temp.agreement_id(52) where id=pg_temp.agreement_id(41)$$,
  '23503',null,'AT-26 active version cannot belong to a different model agreement');
select throws_ok($$update public.collaboration_agreements set confirmed_version_id=pg_temp.agreement_id(52) where id=pg_temp.agreement_id(41)$$,
  '23503',null,'confirmed version must belong to its own agreement');
select throws_ok($$update public.collaboration_agreements set application_id=pg_temp.agreement_id(34) where id=pg_temp.agreement_id(41)$$,
  '23503',null,'cross-casting application cannot be linked to a session agreement');
select is((select allowed from public.agreement_rights where agreement_version_id=pg_temp.agreement_id(51)),
  false,'AT-08 commercial rights default to denied');
select is(command._casting_occupied_seats(pg_temp.agreement_id(10)),2,
  'AT-26 confirmed dispute keeps a seat and unconfirmed draft uses none');
select throws_ok($$insert into public.model_busy_slots (agreement_id,model_user_id,period)
  select pg_temp.agreement_id(44),model_user_id,period from public.model_busy_slots where agreement_id=pg_temp.agreement_id(41)$$,
  '23P01',null,'AT-26 overlap is excluded even across different castings');
select lives_ok($$insert into public.model_busy_slots (agreement_id,model_user_id,period)
  select pg_temp.agreement_id(44),model_user_id,tstzrange(upper(period),upper(period)+interval '1 hour','[)')
  from public.model_busy_slots where agreement_id=pg_temp.agreement_id(41)$$,'a half-open adjacent window does not overlap');
select is(command._casting_occupied_seats(pg_temp.agreement_id(11)),0,'a slot alone cannot count as confirmed participation');

set local role authenticated;
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_model_agreements where session_id=pg_temp.agreement_id(20)),1::bigint,
  'AT-26 model sees exactly her own agreement in the shared session');
select is((select terms->'compensation'->>'amount' from public.v_agreement_versions where agreement_id=pg_temp.agreement_id(41)),
  '100','model sees her own compensation');
select is((select count(*) from public.v_agreement_versions where agreement_id=pg_temp.agreement_id(42)),0::bigint,
  'AT-26 model cannot read another model fee or terms notes');
select is((select count(*) from public.v_agreement_rights where agreement_version_id=pg_temp.agreement_id(52)),0::bigint,
  'AT-26 model cannot read another model rights');
select is((select count(*) from public.v_agreement_signatures where agreement_version_id=pg_temp.agreement_id(52)),0::bigint,
  'AT-26 model cannot read another model signatures');
select is((select count(*) from public.v_agreement_payment_events where agreement_id=pg_temp.agreement_id(42)),0::bigint,
  'AT-26 model cannot read another model payments');
select is((select count(*) from public.v_collaboration_deliverables where agreement_id=pg_temp.agreement_id(42)),0::bigint,
  'AT-26 model cannot read another model deliverable link or notes');
select is((select count(*) from public.v_fulfillment_events where agreement_id=pg_temp.agreement_id(42)),0::bigint,
  'AT-26 model cannot read another model fulfillment notes');
select is((select count(*) from public.v_agreement_disputes),0::bigint,'AT-26 model cannot read another model dispute');
select is((select count(*) from public.v_phone_share_consents where agreement_id=pg_temp.agreement_id(42)),0::bigint,
  'AT-26 model cannot read another model consent');
select is((select count(*) from public.v_model_busy_slots where agreement_id=pg_temp.agreement_id(42)),0::bigint,
  'AT-26 model cannot read another model availability');
select is((select count(*) from public.v_session_shared where session_id=pg_temp.agreement_id(20)),1::bigint,
  'shared session projection returns only the caller participation');
select is((select lower(own_slot)=starts_at and upper(own_slot)=starts_at+interval '1 hour'
  from public.v_session_shared where session_id=pg_temp.agreement_id(20)),true,'shared session reports only the caller slot');
select ok((select is_filled and occupied_seats=2 from public.v_model_castings where id=pg_temp.agreement_id(10)),
  'AT-26 model feed derives filled state from the shared seat count');
set local request.jwt.claim.sub = '60500000-0000-4000-8000-000000000002';
select is((select terms->'compensation'->>'amount' from public.v_agreement_versions where agreement_id=pg_temp.agreement_id(42)),
  '200','the second model can read her own disputed agreement');
set local request.jwt.claim.sub = '60700000-0000-4000-8000-000000000003';
select is((select count(*) from public.v_model_agreements),1::bigint,'third model sees only her own agreement');
select is((select own_slot from public.v_session_shared where session_id=pg_temp.agreement_id(20)),null::tstzrange,
  'the third model has no confirmed timeslot');
reset role;

set local role authenticated;
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_brand_session_agreements where session_id=pg_temp.agreement_id(20)),3::bigint,
  'authorized brand owner sees three independent agreements');
select is((select sum(amount) from public.v_agreement_payment_events),600::numeric,'owner can read payments');
select ok((select is_filled and occupied_seats=2 from public.v_brand_castings where id=pg_temp.agreement_id(10)),
  'brand and model casting views share seat semantics');
set local request.jwt.claim.sub = '60300000-0000-4000-8000-000000000004';
select is((select count(*) from public.v_brand_session_agreements),3::bigint,'assigned manager sees only the assigned session');
select is((select count(*) from public.v_agreement_versions where terms is not null),0::bigint,
  'AT-49 terms JSON cannot leak financial data to manager');
select is((select count(*) from public.v_agreement_payment_events),0::bigint,'AT-49 manager without finance does not read payments');
select is((select count(*) from public.v_phone_share_consents),0::bigint,'manager without contact access cannot read consent');
reset role;
insert into public.branch_permissions (membership_id,branch_id,permission)
select id,pg_temp.agreement_id(4),'COLLAB_FINANCE_ACK' from public.brand_memberships
where user_id='60300000-0000-4000-8000-000000000004';
set local role authenticated;
select is((select count(*) from public.v_agreement_payment_events),0::bigint,'finance grant on another branch cannot reveal payment');
reset role;
update public.branch_permissions set branch_id='60300000-0000-4000-8000-000000000021'
where permission='COLLAB_FINANCE_ACK' and branch_id=pg_temp.agreement_id(4);
set local role authenticated;
select is((select sum(amount) from public.v_agreement_payment_events),600::numeric,'finance grant for the assigned branch reveals payments');
reset role;
delete from public.branch_permissions where permission='COLLAB_CASTING_WRITE'
  and branch_id='60300000-0000-4000-8000-000000000021'
  and membership_id=(select id from public.brand_memberships where user_id='60300000-0000-4000-8000-000000000004');
set local role authenticated;
select is((select count(*) from public.v_brand_session_agreements),0::bigint,'revoked casting grant immediately removes agreement access');
select is((select count(*) from public.v_agreement_payment_events),3::bigint,'finance-only access remains limited to payment views');
reset role;
insert into public.branch_permissions (membership_id,branch_id,permission)
select id,'60300000-0000-4000-8000-000000000021','SIGN_COLLABORATION' from public.brand_memberships
where user_id='60300000-0000-4000-8000-000000000004';
set local role authenticated;
select is((select count(*) from public.v_brand_session_agreements),3::bigint,'a signing grant can read its branch agreements');
select is((select sum((terms->'compensation'->>'amount')::integer) from public.v_agreement_versions),600::bigint,
  'authorized signer with finance permission can read the agreed terms');
reset role;

update public.model_busy_slots set status='RELEASED' where agreement_id=pg_temp.agreement_id(42);
select is(command._casting_occupied_seats(pg_temp.agreement_id(10)),1,'AT-26 explicit release frees a disputed seat');
savepoint no_slot;
delete from public.model_busy_slots where agreement_id=pg_temp.agreement_id(41);
select is(command._casting_occupied_seats(pg_temp.agreement_id(10)),1,'missing slot alone cannot free a confirmed seat');
rollback to savepoint no_slot;
select throws_ok($$select command._casting_end(c,true) from public.castings c where c.id=pg_temp.agreement_id(10)$$,
  'P0001','CASTING_CANCEL_SESSION_REQUIRED','casting cancellation requires the agreement-aware session path');
savepoint released_slots;
update public.model_busy_slots set status='RELEASED' where agreement_id=pg_temp.agreement_id(41);
select is(command._casting_occupied_seats(pg_temp.agreement_id(10)),0,'all explicitly released seats are free');
select throws_ok($$select command._casting_end(c,true) from public.castings c where c.id=pg_temp.agreement_id(10)$$,
  'P0001','CASTING_CANCEL_SESSION_REQUIRED','released seats do not let casting cancellation bypass confirmation history');
rollback to savepoint released_slots;
select lives_ok($$select command._casting_end(c,true) from public.castings c where c.id=pg_temp.agreement_id(11)$$,
  'preconfirmation casting can still be cancelled');
select is((select agreement_status::text from public.collaboration_agreements where id=pg_temp.agreement_id(44)),
  'CANCELLED','casting cancellation cascades to an unconfirmed agreement');
select * from finish();
rollback;
