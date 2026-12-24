do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'The phone-share fixture requires a disposable local database';
  end if;
end;
$$;

update auth.users set phone='+12025550181',phone_confirmed_at=now()
where id='60500000-0000-4000-8000-000000000001';
update auth.users set phone='+12025550182',phone_confirmed_at=now()
where id='60500000-0000-4000-8000-000000000002';

insert into public.branches(id,brand_id,name,area_id) values
  ('61200000-0000-4000-8000-000000000090','60300000-0000-4000-8000-000000000011',
    'Other contact branch','60300000-0000-4000-8000-000000000005');
insert into public.branch_permissions(membership_id,branch_id,permission)
select id,'61200000-0000-4000-8000-000000000090','COLLAB_CONTACT_VIEW' from public.brand_memberships
where user_id='60300000-0000-4000-8000-000000000004';

insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,
  venue_name,venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,
  visibility,casting_status,published_at)
values
  ('61200000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021',
    '60300000-0000-4000-8000-000000000001','Synthetic contact casting','Synthetic','EDITORIAL','STUDIO',
    'Test studio','Synthetic location','60300000-0000-4000-8000-000000000005',now()+interval '3 days',
    now()+interval '3 days 2 hours',3,'PAID','Test fee','INVITE_ONLY','PUBLISHED',now()),
  ('61200000-0000-4000-8000-000000000012','60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021',
    '60300000-0000-4000-8000-000000000001','Synthetic unsigned casting','Synthetic','EDITORIAL','STUDIO',
    'Test studio','Synthetic location','60300000-0000-4000-8000-000000000005',now()+interval '5 days',
    now()+interval '5 days 2 hours',1,'PAID','Test fee','INVITE_ONLY','PUBLISHED',now());
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
select case when c.id='61200000-0000-4000-8000-000000000011'
    then '61200000-0000-4000-8000-000000000021'::uuid else '61200000-0000-4000-8000-000000000022'::uuid end,
  c.id,c.brand_id,c.branch_id,c.starts_at,c.ends_at from public.castings c
where c.id in ('61200000-0000-4000-8000-000000000011','61200000-0000-4000-8000-000000000012');
insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status) values
  ('61200000-0000-4000-8000-000000000041','61200000-0000-4000-8000-000000000011',
    '60500000-0000-4000-8000-000000000001','INVITED','ACCEPTED'),
  ('61200000-0000-4000-8000-000000000042','61200000-0000-4000-8000-000000000011',
    '60500000-0000-4000-8000-000000000002','INVITED','ACCEPTED'),
  ('61200000-0000-4000-8000-000000000043','61200000-0000-4000-8000-000000000012',
    '60500000-0000-4000-8000-000000000001','INVITED','OFFERED');
insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id)
select f.agreement_id::uuid,s.id,s.casting_id,a.id,a.model_user_id,s.brand_id
from (values
  ('61200000-0000-4000-8000-000000000031','61200000-0000-4000-8000-000000000041'),
  ('61200000-0000-4000-8000-000000000032','61200000-0000-4000-8000-000000000042'),
  ('61200000-0000-4000-8000-000000000033','61200000-0000-4000-8000-000000000043')) f(agreement_id,application_id)
join public.casting_applications a on a.id=f.application_id::uuid
join public.collaboration_sessions s on s.casting_id=a.casting_id;
insert into public.agreement_versions(id,agreement_id,version_no,terms,created_by) values
  ('61200000-0000-4000-8000-000000000051','61200000-0000-4000-8000-000000000031',1,'{}','60300000-0000-4000-8000-000000000001'),
  ('61200000-0000-4000-8000-000000000052','61200000-0000-4000-8000-000000000032',1,'{}','60300000-0000-4000-8000-000000000001');
insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
select v.id,p.party,case when p.party='MODEL' then a.model_user_id else a_owner end
from public.agreement_versions v join public.collaboration_agreements a on a.id=v.agreement_id
cross join (values ('BRAND'),('MODEL')) p(party)
cross join (values ('60300000-0000-4000-8000-000000000001'::uuid)) b(a_owner)
where v.id in ('61200000-0000-4000-8000-000000000051','61200000-0000-4000-8000-000000000052');
update public.collaboration_agreements a set agreement_status='CONFIRMED',
  active_version_id=v.id,confirmed_version_id=v.id,confirmed_at=now()
from public.agreement_versions v where v.agreement_id=a.id
  and v.id in ('61200000-0000-4000-8000-000000000051','61200000-0000-4000-8000-000000000052');
