do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'The review fixture requires a disposable local database';
  end if;
end;
$$;

-- These are dedicated agreements on top of the local M6-05 identities.
insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,
  venue_name,venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,
  visibility,casting_status,published_at)
select ('61400000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid,
  '60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021',
  '60300000-0000-4000-8000-000000000001','Synthetic review casting','Synthetic','EDITORIAL',
  'STUDIO','Test studio','Synthetic address','60300000-0000-4000-8000-000000000005',
  now()-make_interval(days=>age)-interval '2 hours',now()-make_interval(days=>age),
  2,'TFP','Synthetic terms','INVITE_ONLY','PUBLISHED',now()-make_interval(days=>age+1)
from (values (1,1),(2,16),(3,40),(4,30),(5,40),(6,1)) data(n,age);

insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at,session_status,completed_at)
select ('61400000-0000-4000-8000-' || lpad((n+10)::text,12,'0'))::uuid,c.id,c.brand_id,
  c.branch_id,c.starts_at,c.ends_at,
  case when n in (1,5) then 'SCHEDULED'::public.session_status else 'SESSION_COMPLETED' end,
  case when n not in (1,5) then c.ends_at + interval '1 hour' end
from generate_series(1,6) n join public.castings c
  on c.id=('61400000-0000-4000-8000-' || lpad(n::text,12,'0'))::uuid;

insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status)
select ('61400000-0000-4000-8000-' || lpad((n+20)::text,12,'0'))::uuid,
  ('61400000-0000-4000-8000-' || lpad((case when n=7 then 1 else n end)::text,12,'0'))::uuid,
  case when n=7 then '60500000-0000-4000-8000-000000000002'::uuid else '60500000-0000-4000-8000-000000000001' end,
  'INVITED','ACCEPTED' from generate_series(1,7) n;

insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id)
select ('61400000-0000-4000-8000-' || lpad((n+30)::text,12,'0'))::uuid,s.id,s.casting_id,
  app.id,app.model_user_id,s.brand_id
from generate_series(1,7) n join public.casting_applications app
  on app.id=('61400000-0000-4000-8000-' || lpad((n+20)::text,12,'0'))::uuid
join public.collaboration_sessions s on s.casting_id=app.casting_id;

insert into public.agreement_versions(id,agreement_id,version_no,terms,created_by)
select ('61400000-0000-4000-8000-' || lpad((n+50)::text,12,'0'))::uuid,
  ('61400000-0000-4000-8000-' || lpad((n+30)::text,12,'0'))::uuid,1,
  '{"compensation":{"type":"TFP","amount":null},"deliverables":[]}',
  '60300000-0000-4000-8000-000000000001'
from generate_series(1,7) n;

insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
select v.id,p.party,case when p.party='MODEL' then a.model_user_id else v.created_by end
from public.agreement_versions v join public.collaboration_agreements a on a.id=v.agreement_id
cross join (values ('BRAND'),('MODEL')) p(party)
where v.id::text like '61400000-%';

update public.collaboration_agreements a set active_version_id=v.id,confirmed_version_id=v.id,
  confirmed_at=s.starts_at-interval '1 day',
  agreement_status=case when a.id='61400000-0000-4000-8000-000000000037'
    then 'CANCELLED'::public.agreement_status else 'CONFIRMED' end
from public.agreement_versions v join public.collaboration_agreements a2 on a2.id=v.agreement_id
join public.collaboration_sessions s on s.id=a2.session_id
where v.agreement_id=a.id and v.id::text like '61400000-%';

insert into public.agreement_fulfillments(agreement_id,fulfillment_status)
select a.id,case when a.id in ('61400000-0000-4000-8000-000000000033','61400000-0000-4000-8000-000000000034')
  then 'DISPUTED'::public.fulfillment_status when a.id='61400000-0000-4000-8000-000000000036'
  then 'FULFILLED' else 'OPEN' end
from public.collaboration_agreements a where a.id::text like '61400000-%';

insert into public.agreement_payment_summaries(agreement_id,payment_status)
select a.id,case when a.id='61400000-0000-4000-8000-000000000032'
  then 'AWAITING_PAYMENT'::public.payment_status else 'NOT_APPLICABLE' end
from public.collaboration_agreements a where a.id::text like '61400000-%';
insert into public.fulfillment_events(agreement_id,event_type,actor_user_id,created_at)
values ('61400000-0000-4000-8000-000000000036','FULFILLED',
  '60300000-0000-4000-8000-000000000001',now()-interval '20 hours');

insert into public.agreement_disputes(id,agreement_id,opened_by,reason_code,affects_reviews,created_at)
values
  ('61400000-0000-4000-8000-000000000073','61400000-0000-4000-8000-000000000033',
    '60500000-0000-4000-8000-000000000001','DELIVERY_REVIEW',true,now()-interval '39 days'),
  ('61400000-0000-4000-8000-000000000074','61400000-0000-4000-8000-000000000034',
    '60500000-0000-4000-8000-000000000001','GENERAL_ISSUE',false,now()-interval '29 days');

update public.model_profiles set eligibility_state='ELIGIBLE'
where user_id in ('60500000-0000-4000-8000-000000000001','60500000-0000-4000-8000-000000000002');
