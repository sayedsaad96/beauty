do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'The rebooking fixture requires a disposable local database';
  end if;
end;
$$;

-- Leave enough ordinary casting quota for several independent rebook scenarios.
insert into public.benefit_bundles(id,code,version,status,limits,approved_at)
values ('61600000-0000-4000-8000-000000000060','SYNTHETIC_REBOOK',1,'APPROVED',
  '{"portfolio_published_max":12,"branches_max":2,"managers_max":1,"castings_published_per_month":15,"insights_level":"BASIC"}',
  now());
insert into public.promotion_grants(target_type,target_id,benefit_bundle_id,bundle_version,starts_at,expires_at,reason,source,idempotency_key)
values ('BRAND','60300000-0000-4000-8000-000000000011','61600000-0000-4000-8000-000000000060',1,
  now()-interval '1 day',now()+interval '1 day','Synthetic rebook test','MANUAL_ADMIN','61600000-0000-4000-8000-000000000061');
insert into public.app_config(key,value,value_type,description)
values ('invites_per_brand_per_day_new','30','number','Synthetic rebook integration quota')
on conflict (key) do update set value=excluded.value;

insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
values ('61600000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000011',
  '60300000-0000-4000-8000-000000000021','60300000-0000-4000-8000-000000000001','Past shoot','Synthetic session',
  'EDITORIAL','STUDIO','Studio','Synthetic location','60300000-0000-4000-8000-000000000005',
  now()-interval '10 days 2 hours',now()-interval '10 days',2,'PAID','Original draft amount',
  'INVITE_ONLY','CLOSED',now()-interval '14 days');
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at,session_status,completed_at)
select '61600000-0000-4000-8000-000000000021',c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at,
  'SESSION_COMPLETED',c.ends_at+interval '1 hour' from public.castings c
where c.id='61600000-0000-4000-8000-000000000011';
insert into public.session_resource_requirements(session_id,brand_id,branch_id,resource_id,units)
values ('61600000-0000-4000-8000-000000000021','60300000-0000-4000-8000-000000000011',
  '60300000-0000-4000-8000-000000000021','60500000-0000-4000-8000-000000000020',1);

insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status) values
  ('61600000-0000-4000-8000-000000000041','61600000-0000-4000-8000-000000000011',
    '60500000-0000-4000-8000-000000000001','INVITED','ACCEPTED'),
  ('61600000-0000-4000-8000-000000000042','61600000-0000-4000-8000-000000000011',
    '60500000-0000-4000-8000-000000000002','INVITED','ACCEPTED');
update public.casting_applications set created_at=now()-interval '14 days'
where casting_id='61600000-0000-4000-8000-000000000011';
insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id)
select f.agreement_id::uuid,s.id,s.casting_id,a.id,a.model_user_id,s.brand_id
from (values
  ('61600000-0000-4000-8000-000000000031','61600000-0000-4000-8000-000000000041'),
  ('61600000-0000-4000-8000-000000000032','61600000-0000-4000-8000-000000000042')
) f(agreement_id,application_id)
join public.casting_applications a on a.id=f.application_id::uuid
join public.collaboration_sessions s on s.casting_id=a.casting_id;

select command._collaboration_write_version(a.id,'60300000-0000-4000-8000-000000000001',
  jsonb_build_object('model_window',jsonb_build_object('starts_at',s.starts_at,'ends_at',s.ends_at),
    'venue',jsonb_build_object('type',c.venue_type,'name',c.venue_name,'address_text',c.venue_address_text),
    'compensation',jsonb_build_object('type','PAID','payer','BRAND','payee','MODEL','amount',640,'currency','EGP',
      'due_at',s.ends_at+interval '2 days'),
    'deliverables',jsonb_build_array(jsonb_build_object('type','PHOTO','quantity',2,'owed_by','BRAND',
      'due_at',s.ends_at+interval '3 days')),
    'responsibilities',jsonb_build_object('brand',jsonb_build_array('Synthetic draft suggestion'),'model','[]'::jsonb),
    'rights',jsonb_build_array(jsonb_build_object('scope','PORTFOLIO','allowed',true,'limits','{}'::jsonb),
      jsonb_build_object('scope','PAID_ADVERTISING','allowed',true,'limits','{}'::jsonb))))
from public.collaboration_agreements a join public.collaboration_sessions s on s.id=a.session_id
join public.castings c on c.id=a.casting_id where a.id::text like '61600000-%';
insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
select a.active_version_id,p.party,case when p.party='MODEL' then a.model_user_id else '60300000-0000-4000-8000-000000000001'::uuid end
from public.collaboration_agreements a cross join (values ('BRAND'),('MODEL')) p(party) where a.id::text like '61600000-%';
update public.collaboration_agreements set confirmed_version_id=active_version_id,confirmed_at=now()-interval '12 days',
  agreement_status='CONFIRMED' where id::text like '61600000-%';
insert into public.phone_share_consents(agreement_id,party_user_id)
select a.id,a.model_user_id from public.collaboration_agreements a where a.id::text like '61600000-%';
insert into public.agreement_payment_summaries(agreement_id,payment_status)
select a.id,'RECEIVED_CONFIRMED' from public.collaboration_agreements a where a.id::text like '61600000-%';
insert into public.agreement_fulfillments(agreement_id,fulfillment_status)
select a.id,'FULFILLED' from public.collaboration_agreements a where a.id::text like '61600000-%';
insert into public.collaboration_deliverables(agreement_id,deliverable_type,quantity,owed_by,deliverable_status,external_url)
select a.id,'PHOTO',2,'BRAND','RECEIVED','https://files.example/synthetic-old' from public.collaboration_agreements a
where a.id::text like '61600000-%';

update public.model_profiles set eligibility_state='ELIGIBLE'
where user_id in ('60500000-0000-4000-8000-000000000001','60500000-0000-4000-8000-000000000002');
