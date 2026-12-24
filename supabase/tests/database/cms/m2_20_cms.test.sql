begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
grant usage on schema extensions to anon;
grant execute on all functions in schema extensions to anon;
insert into public.areas(id,level,name_ar)
values ('00000000-0000-4000-8000-000000000010','GOVERNORATE','منطقة CMS');
insert into public.editorial_collections(id,title,placement,status,rights_verified,area_scope) values
 ('00000000-0000-4000-8000-000000000001','Global','HOME_HERO','PUBLISHED',true,'{}'),
 ('00000000-0000-4000-8000-000000000002','Draft','HOME_BANNER','DRAFT',true,'{}'),
 ('00000000-0000-4000-8000-000000000003','No rights','HOME_HERO','PUBLISHED',false,'{}'),
 ('00000000-0000-4000-8000-000000000004','Rail','COLLECTION','PUBLISHED',true,'{}'),
 ('00000000-0000-4000-8000-000000000005','Scoped','HOME_BANNER','PUBLISHED',true,array['00000000-0000-4000-8000-000000000010'::uuid]);
insert into public.service_categories(id,slug,name_ar,icon_key) values ('00000000-0000-4000-8000-000000000020','cms-test','Test','test');
insert into public.editorial_items(collection_id,item_type,item_id) values
 ('00000000-0000-4000-8000-000000000001','CATEGORY','00000000-0000-4000-8000-000000000020'),
 ('00000000-0000-4000-8000-000000000001','BRAND','00000000-0000-4000-8000-000000000099'),
 ('00000000-0000-4000-8000-000000000001','PLATFORM_MEDIA','00000000-0000-4000-8000-000000000098');
select ok(not has_table_privilege('anon','public.editorial_collections','SELECT'), 'anon cannot read raw collections');
select ok(not has_table_privilege('authenticated','public.editorial_items','SELECT'), 'authenticated cannot read raw items');
select ok(not has_table_privilege('authenticated','public.editorial_collections','INSERT'), 'authenticated cannot publish');
set local role anon;
select is((select count(*)::int from public.v_public_home_content),2,'only published, verified, non-rail content appears');
select is((select jsonb_array_length(items) from public.v_public_home_content where title='Global'),1,'only the public category resolves');
select is((select items->0->'data'->>'slug' from public.v_public_home_content where title='Global'),'cms-test','category resolves through public projection');
select is((select count(*)::int from public.public_home_item_projection),1,'direct item projection hides unpublished targets');
select is((select count(*)::int from public.public_home_content_for_area(null)),1,'no selected area sees global content only');
select is((select count(*)::int from public.public_home_content_for_area('00000000-0000-4000-8000-000000000010')),2,'selected area sees matching content');
select is((select count(*)::int from public.public_home_content_for_area('00000000-0000-4000-8000-000000000011')),1,'other area cannot see scoped content via RPC');
reset role;
insert into private.flag_installation(singleton,environment) values(true,'dev') on conflict(singleton) do update set environment=excluded.environment;
insert into public.feature_flags(key,environment,enabled,stage,client_visible) values('editorial_collections_rail','dev',true,'P1',false)
 on conflict(key,environment) do update set enabled=true;
set local role anon;
select is((select count(*)::int from public.v_public_home_content),3,'enabled flag reveals rail');
reset role;
update public.service_categories set is_active=false where id='00000000-0000-4000-8000-000000000020';
set local role anon;
select is((select jsonb_array_length(items) from public.v_public_home_content where title='Global'),0,'withdrawn category disappears immediately');
reset role;
insert into public.media_assets (id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,content_hash,status) values
 ('00000000-0000-4000-8000-000000000098','PLATFORM','00000000-0000-4000-8000-000000000090','private-media','private/editorial/full','private/editorial/thumb','image/webp',32,10,10,repeat('a',64),'READY'),
 ('00000000-0000-4000-8000-000000000097','USER','00000000-0000-4000-8000-000000000091','private-media','private/user/full','private/user/thumb','image/webp',32,10,10,repeat('b',64),'READY');
insert into storage.objects (bucket_id,name) values
 ('public-platform','cms/' || repeat('a',64) || '.webp'),
 ('public-platform','cms/' || repeat('b',64) || '.webp');
insert into public.editorial_items (collection_id,item_type,item_id)
values ('00000000-0000-4000-8000-000000000001','PLATFORM_MEDIA','00000000-0000-4000-8000-000000000097');
update public.editorial_collections set cover_media_id='00000000-0000-4000-8000-000000000098' where title='Global';
set local role anon;
select is((select cover_public_path from public.v_public_home_content where title='Global'),
  'cms/' || repeat('a',64) || '.webp','cover resolves only to the designated public platform object');
select is((select items->0->'data'->>'public_path' from public.v_public_home_content where title='Global'),
  'cms/' || repeat('a',64) || '.webp','trusted platform item resolves without exposing private path');
select is((select jsonb_array_length(items) from public.v_public_home_content where title='Global'),1,
  'user-owned media stays hidden even if a corresponding public object exists');
reset role;
delete from storage.objects where bucket_id='public-platform' and name='cms/' || repeat('a',64) || '.webp';
set local role anon;
select ok((select cover_public_path is null and items='[]'::jsonb from public.v_public_home_content where title='Global'),
  'removed public copy withdraws the cover and item');
reset role;
update public.editorial_collections set rights_verified=false where title='Global';
set local role anon;
select is((select count(*)::int from public.v_public_home_content where title='Global'),0,'rights withdrawal removes content');
reset role;
select * from finish();
rollback;


