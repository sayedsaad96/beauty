\ir m6_03_brand_trust_http.sql

insert into auth.users (id) values
  ('60400000-0000-4000-8000-000000000001'), ('60400000-0000-4000-8000-000000000002'),
  ('60400000-0000-4000-8000-000000000003');
insert into public.areas (id,parent_id,level,name_ar)
values ('60400000-0000-4000-8000-000000000030','60300000-0000-4000-8000-000000000005','CITY','مدينة اختبار');
update public.brands set trust_status='ACTIVE' where id='60300000-0000-4000-8000-000000000011';
update public.brands set trust_status='PENDING_REVIEW' where id='60300000-0000-4000-8000-000000000012';
insert into public.model_profiles(user_id,display_name,directory_visible,area_id,work_types,compensation_preference)
values
  ('60400000-0000-4000-8000-000000000001','A model',true,'60400000-0000-4000-8000-000000000030',array['EDITORIAL'],'PAID'),
  ('60400000-0000-4000-8000-000000000002','B model',true,null,array['BRIDAL'],'TFP'),
  ('60400000-0000-4000-8000-000000000003','Hidden model',false,null,'{}',null);
insert into public.model_open_calls(model_user_id,project_types,area_ids,availability_note,compensation_type,is_active)
values ('60400000-0000-4000-8000-000000000001',array['HAIR'],array['60400000-0000-4000-8000-000000000030']::uuid[],
  'Evenings','NEGOTIABLE',true);
insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
values ('60400000-0000-4000-8000-000000000010','MODEL','60400000-0000-4000-8000-000000000001',
   'model-media','directory/full','directory/thumb','image/webp',100,100,100,'READY'),
  ('60400000-0000-4000-8000-000000000011','MODEL','60400000-0000-4000-8000-000000000001',
   'model-media','directory/hidden-full','directory/hidden-thumb','image/webp',100,100,100,'READY');
update public.model_profiles set profile_photo_media_id='60400000-0000-4000-8000-000000000010'
where user_id='60400000-0000-4000-8000-000000000001';
insert into public.model_portfolio_items(model_user_id,media_asset_id,is_hidden) values
 ('60400000-0000-4000-8000-000000000001','60400000-0000-4000-8000-000000000010',false),
 ('60400000-0000-4000-8000-000000000001','60400000-0000-4000-8000-000000000011',true);

