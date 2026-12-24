begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
create function pg_temp.probe(client_role name, statement text, out result_state text, out result_value text) language plpgsql as $$
declare original_role name := current_user;
begin
 execute format('set local role %I', client_role);
 begin execute statement into result_value; result_state := '00000';
 exception when others then get stacked diagnostics result_state = returned_sqlstate; end;
 execute format('set local role %I', original_role);
end $$;
insert into auth.users(id,raw_user_meta_data) values ('10000000-0000-4000-8000-000000000001','{}'),('10000000-0000-4000-8000-000000000002','{}');
insert into public.brands(id,brand_type,name,slug,brand_status) values ('20000000-0000-4000-8000-000000000001','MAKEUP_ARTIST','Brand','brand-one','PUBLISHED'),('20000000-0000-4000-8000-000000000002','MAKEUP_ARTIST','Other','brand-two','PUBLISHED');
insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status) values
 ('30000000-0000-4000-8000-000000000001','BRAND','20000000-0000-4000-8000-000000000001','private-media','brand/a/full','brand/a/thumb','image/webp',100,100,100,'READY'),
 ('30000000-0000-4000-8000-000000000002','USER','10000000-0000-4000-8000-000000000002','private-media','user/b/full','user/b/thumb','image/webp',100,100,100,'READY');
insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes) values
 ('30000000-0000-4000-8000-000000000003','BRAND','20000000-0000-4000-8000-000000000001','private-media','brand/c/full','brand/c/thumb','image/webp',100);
select throws_ok($$update public.media_assets set status='READY' where id='30000000-0000-4000-8000-000000000003'$$,'23514',null,'finalization requires validated dimensions');
insert into public.portfolio_items(id,brand_id,media_asset_id,public_path,publish_status) values ('40000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001',null,'DRAFT');
insert into public.rights_evidence(id,portfolio_item_id,kind,declaration_doc_version,all_subjects_consented,photographer_rights_declared) values ('60000000-0000-4000-8000-000000000001','40000000-0000-4000-8000-000000000001','SELF_DECLARATION','v1',true,true);
update public.portfolio_items set rights_evidence_id='60000000-0000-4000-8000-000000000001', publish_status='PUBLISHED', public_path='50000000-0000-4000-8000-000000000001' where id='40000000-0000-4000-8000-000000000001';
select is((select result_value from pg_temp.probe('anon','select count(*)::text from public.v_public_portfolio')), '1', 'anonymous view exposes published item with rights');
select is((select result_value from pg_temp.probe('anon','select count(*)::text from public.public_portfolio_projection')), '1', 'direct projection has the same safe row');
insert into storage.objects(bucket_id,name) values
 ('public-portfolio','50000000-0000-4000-8000-000000000001/full.webp'),
 ('public-portfolio','50000000-0000-4000-8000-000000000099/full.webp');
select is((select result_value from pg_temp.probe('anon',$$select count(*)::text from storage.objects where bucket_id='public-portfolio'$$)), '1', 'storage list exposes published generations only');
select ok(not (select bookable_now from public.v_public_portfolio), 'unlinked item is not bookable');
insert into public.service_categories(id,slug,name_ar,icon_key) values ('70000000-0000-4000-8000-000000000001','media-test','Test','test');
insert into public.branches(id,brand_id,name) values ('80000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','Branch'),('80000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','Other');
insert into public.services(id,brand_id,category_id,name) values ('90000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','70000000-0000-4000-8000-000000000001','Service'),('90000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','70000000-0000-4000-8000-000000000001','Other');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes) values ('a0000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','80000000-0000-4000-8000-000000000001','90000000-0000-4000-8000-000000000001',10,30,array['IN_BRANCH']::public.location_mode[]),('a0000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','80000000-0000-4000-8000-000000000002','90000000-0000-4000-8000-000000000002',10,30,array['IN_BRANCH']::public.location_mode[]);
select throws_ok($$insert into public.portfolio_service_links values ('40000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000002')$$,'23514',null,'cross-brand links are rejected');
insert into public.portfolio_service_links values ('40000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000001');
select ok((select bookable_now from public.v_public_portfolio),'active linked branch service is bookable');
select is((select linked_services->0->'branch_ids'->>0 from public.v_public_portfolio),
 '80000000-0000-4000-8000-000000000001', 'linked services include their publishable branch IDs');
update public.branches set status='INACTIVE' where id='80000000-0000-4000-8000-000000000001';
select ok(not (select bookable_now from public.v_public_portfolio),'branch deactivation refreshes bookability');
update public.rights_evidence set all_subjects_consented=false where id='60000000-0000-4000-8000-000000000001';
select is((select count(*)::int from public.v_public_portfolio),0,'withdrawal removes projection transactionally');
select is((select result_value from pg_temp.probe('anon',$$select count(*)::text from storage.objects where bucket_id='public-portfolio'$$)), '0', 'withdrawn generation stops appearing in storage lists');
select is((select count(*)::int from private.portfolio_publication_cleanup where public_path='50000000-0000-4000-8000-000000000001'),1,'withdrawal queues exact generation');
update public.rights_evidence set all_subjects_consented=true where id='60000000-0000-4000-8000-000000000001';
update public.portfolio_items set publish_status='PUBLISHED', public_path='50000000-0000-4000-8000-000000000002' where id='40000000-0000-4000-8000-000000000001';
update public.brands set brand_status='PAUSED' where id='20000000-0000-4000-8000-000000000001';
select is((select count(*)::int from public.v_public_portfolio),0,'paused brand removes projection');
update public.brands set brand_status='PUBLISHED' where id='20000000-0000-4000-8000-000000000001';
update public.portfolio_items set publish_status='REMOVED_BY_MODERATION' where id='40000000-0000-4000-8000-000000000001';
select is((select count(*)::int from public.v_public_portfolio),0,'moderated item disappears');
select is((select publish_status::text from public.portfolio_items where id='40000000-0000-4000-8000-000000000001'),'REMOVED_BY_MODERATION','withdrawal preserves the moderation status');
select throws_ok($$update public.profiles set avatar_media_id='30000000-0000-4000-8000-000000000002' where user_id='10000000-0000-4000-8000-000000000001'$$,'23514',null,'another user asset cannot be assigned as avatar');
select is((select count(*)::int from storage.buckets where id in ('public-portfolio','public-platform','private-media','model-media')),4,'four approved buckets exist');
select is((select count(*)::int from storage.buckets where id like '%selfie%'),0,'no selfie bucket exists');
insert into storage.objects(bucket_id,name) values ('private-media','private'),('public-portfolio','public');
select is((select result_value from pg_temp.probe('anon',$$select count(*)::text from storage.objects where bucket_id='private-media'$$)),'0','anon cannot list private objects');
select is((select result_state from pg_temp.probe('authenticated',$$insert into storage.objects(bucket_id,name) values ('private-media','forged')$$)),'42501','client cannot write private objects directly');
select is((select result_state from pg_temp.probe('authenticated',$$insert into storage.objects(bucket_id,name) values ('public-portfolio','forged')$$)),'42501','client cannot write public objects');
select * from finish();
rollback;



