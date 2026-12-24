do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The brand trust fixture requires a local test database';
  end if;
end $$;

insert into auth.users (id, phone, phone_confirmed_at, created_at) values
  ('60300000-0000-4000-8000-000000000001', '+12025550131', now(), now()-interval '30 days'),
  ('60300000-0000-4000-8000-000000000002', '+12025550132', now(), now()-interval '30 days'),
  ('60300000-0000-4000-8000-000000000003', null, null, now()),
  ('60300000-0000-4000-8000-000000000004', null, null, now());
insert into public.admin_staff_memberships (user_id, staff_role)
values ('60300000-0000-4000-8000-000000000003','TRUST_SAFETY');
insert into public.areas (id,level,name_ar)
values ('60300000-0000-4000-8000-000000000005','GOVERNORATE','منطقة اختبار');
insert into public.service_categories (id,slug,name_ar,icon_key)
values ('60300000-0000-4000-8000-000000000006','trust-test-category','اختبار','test');
insert into public.brands (id,brand_type,name,slug,description,whatsapp_e164)
values ('60300000-0000-4000-8000-000000000011','BEAUTY_CENTER','Trust Fixture One','trust-fixture-one','Test profile','+201012345678'),
  ('60300000-0000-4000-8000-000000000012','BEAUTY_CENTER','Trust Fixture Two','trust-fixture-two','Test profile','+201012345679');
insert into public.brand_memberships (brand_id,user_id,member_role,status) values
  ('60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000001','OWNER','ACTIVE'),
  ('60300000-0000-4000-8000-000000000012','60300000-0000-4000-8000-000000000002','OWNER','ACTIVE'),
  ('60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000004','MANAGER','ACTIVE');

insert into public.media_assets (id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
select gen_random_uuid(),'BRAND',id,'private-media','trust-logo/'||slug||'/full','trust-logo/'||slug||'/thumb',
  'image/webp',100,100,100,'READY' from public.brands where slug in ('trust-fixture-one','trust-fixture-two');
update public.brands b set logo_media_id = a.id
from public.media_assets a where a.owner_id = b.id and a.path_full like 'trust-logo/%';

insert into public.branches (id,brand_id,name,area_id) values
  ('60300000-0000-4000-8000-000000000021','60300000-0000-4000-8000-000000000011','Branch One','60300000-0000-4000-8000-000000000005'),
  ('60300000-0000-4000-8000-000000000022','60300000-0000-4000-8000-000000000012','Branch Two','60300000-0000-4000-8000-000000000005');
insert into public.services (id,brand_id,name,category_id) values
  ('60300000-0000-4000-8000-000000000031','60300000-0000-4000-8000-000000000011','Service One','60300000-0000-4000-8000-000000000006'),
  ('60300000-0000-4000-8000-000000000032','60300000-0000-4000-8000-000000000012','Service Two','60300000-0000-4000-8000-000000000006');
insert into public.policies (id,brand_id) values
  ('60300000-0000-4000-8000-000000000041','60300000-0000-4000-8000-000000000011'),
  ('60300000-0000-4000-8000-000000000042','60300000-0000-4000-8000-000000000012');
insert into public.branch_services (brand_id,branch_id,service_id,policy_id,price_amount,duration_min,location_modes) values
  ('60300000-0000-4000-8000-000000000011','60300000-0000-4000-8000-000000000021','60300000-0000-4000-8000-000000000031',
   '60300000-0000-4000-8000-000000000041',100,30,array['IN_BRANCH']::public.location_mode[]),
  ('60300000-0000-4000-8000-000000000012','60300000-0000-4000-8000-000000000022','60300000-0000-4000-8000-000000000032',
   '60300000-0000-4000-8000-000000000042',100,30,array['IN_BRANCH']::public.location_mode[]);

insert into public.media_assets (id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
select gen_random_uuid(),'BRAND','60300000-0000-4000-8000-000000000011','private-media',
  'trust-sample/'||n||'/full','trust-sample/'||n||'/thumb','image/webp',100,100,100,'READY' from generate_series(1,3) n;
insert into public.portfolio_items (id,brand_id,media_asset_id,title)
select gen_random_uuid(),owner_id,id,'Synthetic portfolio photo'
from public.media_assets where owner_id = '60300000-0000-4000-8000-000000000011' and path_full like 'trust-sample/%';
insert into public.rights_evidence (portfolio_item_id,kind,declaration_doc_version,all_subjects_consented,photographer_rights_declared)
select id,'SELF_DECLARATION','v1',true,true from public.portfolio_items
where brand_id = '60300000-0000-4000-8000-000000000011';
update public.portfolio_items p set rights_evidence_id = r.id, publish_status = 'PUBLISHED', public_path = gen_random_uuid()::text
from public.rights_evidence r where r.portfolio_item_id = p.id and p.brand_id = '60300000-0000-4000-8000-000000000011';
