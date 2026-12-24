begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
select ok(has_function_privilege('anon','public.ar_normalize(text)','execute') and has_function_privilege('anon','extensions.similarity(text,text)','execute') and has_function_privilege('anon','extensions.similarity_op(text,text)','execute'),'anonymous search has the required function privileges');
grant execute on all functions in schema extensions to anon;
insert into public.areas(id,level,name_ar) values ('11000000-0000-4000-8000-000000000001','GOVERNORATE','Area one'),('11000000-0000-4000-8000-000000000002','GOVERNORATE','Area two');
insert into public.service_categories(id,slug,name_ar,icon_key) values ('11000000-0000-4000-8000-000000000011','search-one','One','one'),('11000000-0000-4000-8000-000000000012','search-two','Two','two');
insert into public.brands(id,brand_type,name,slug,brand_status,published_at) values
 ('11000000-0000-4000-8000-000000000021','BEAUTY_CENTER','مكياج عروسة','search-one','PUBLISHED','2025-01-01'),
 ('11000000-0000-4000-8000-000000000022','BEAUTY_CENTER','إيمان علي','search-two','PUBLISHED','2025-02-01'),
 ('11000000-0000-4000-8000-000000000023','BEAUTY_CENTER','مكياج عروسة','search-draft','DRAFT','2025-03-01');
insert into public.branches(id,brand_id,name,area_id,accepts_home_service) values
 ('11000000-0000-4000-8000-000000000031','11000000-0000-4000-8000-000000000021','One','11000000-0000-4000-8000-000000000001',true),
 ('11000000-0000-4000-8000-000000000032','11000000-0000-4000-8000-000000000021','Two','11000000-0000-4000-8000-000000000002',false),
 ('11000000-0000-4000-8000-000000000033','11000000-0000-4000-8000-000000000021','Three','11000000-0000-4000-8000-000000000001',false);
insert into public.coverage_zones(branch_id,area_id) values ('11000000-0000-4000-8000-000000000031','11000000-0000-4000-8000-000000000002');
insert into public.services(id,brand_id,category_id,name) values
 ('11000000-0000-4000-8000-000000000041','11000000-0000-4000-8000-000000000021','11000000-0000-4000-8000-000000000011','إطلالة عروس'),
 ('11000000-0000-4000-8000-000000000042','11000000-0000-4000-8000-000000000021','11000000-0000-4000-8000-000000000012','شعر');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes,requires_approval,deposit_mode,deposit_value) values
 ('11000000-0000-4000-8000-000000000051','11000000-0000-4000-8000-000000000021','11000000-0000-4000-8000-000000000031','11000000-0000-4000-8000-000000000041',100,30,array['IN_BRANCH','CLIENT_HOME']::public.location_mode[],true,'FIXED',10),
 ('11000000-0000-4000-8000-000000000052','11000000-0000-4000-8000-000000000021','11000000-0000-4000-8000-000000000032','11000000-0000-4000-8000-000000000042',300,30,array['IN_BRANCH']::public.location_mode[],false,'NONE',0),
 ('11000000-0000-4000-8000-000000000053','11000000-0000-4000-8000-000000000021','11000000-0000-4000-8000-000000000033','11000000-0000-4000-8000-000000000041',150,30,array['IN_BRANCH']::public.location_mode[],false,'NONE',0);
insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status) values ('11000000-0000-4000-8000-000000000061','BRAND','11000000-0000-4000-8000-000000000021','private-media','search/full','search/thumb','image/webp',100,100,100,'READY');
insert into public.portfolio_items(id,brand_id,media_asset_id,title,publish_status,category_id) values ('11000000-0000-4000-8000-000000000062','11000000-0000-4000-8000-000000000021','11000000-0000-4000-8000-000000000061','إطلالة جميلة','DRAFT','11000000-0000-4000-8000-000000000011');
insert into public.rights_evidence(id,portfolio_item_id,kind,declaration_doc_version,all_subjects_consented,photographer_rights_declared) values ('11000000-0000-4000-8000-000000000063','11000000-0000-4000-8000-000000000062','SELF_DECLARATION','v1',true,true);
insert into public.portfolio_service_links values ('11000000-0000-4000-8000-000000000062','11000000-0000-4000-8000-000000000051');
update public.portfolio_items set rights_evidence_id='11000000-0000-4000-8000-000000000063',publish_status='PUBLISHED',public_path='11000000-0000-4000-8000-000000000064' where id='11000000-0000-4000-8000-000000000062';
set local role anon;
select is((select count(*) from public.search_catalog(q=>'مكياج عروسه',kind=>'BRAND')),1::bigint,'AT-01 ta marbuta normalization and draft exclusion');
select is((select count(*) from public.search_catalog(q=>'ايمان علي',kind=>'BRAND')),1::bigint,'AT-01 hamza and ya normalization');
select is((select count(*) from public.search_catalog(kind=>'BRAND',area_id=>'11000000-0000-4000-8000-000000000002',location_mode=>'CLIENT_HOME',category_id=>'11000000-0000-4000-8000-000000000011',price_max=>100)),1::bigint,'AT-02 home coverage matches the offering');
select is((select count(*) from public.search_catalog(kind=>'BRAND',area_id=>'11000000-0000-4000-8000-000000000002',location_mode=>'IN_BRANCH',category_id=>'11000000-0000-4000-8000-000000000011')),0::bigint,'AT-02 filters cannot combine different offerings');
select is((select min_price from public.search_catalog(kind=>'BRAND') where ref_id='11000000-0000-4000-8000-000000000021'),100::numeric,'brand minimum price');
select is((select max_price from public.search_catalog(kind=>'BRAND') where ref_id='11000000-0000-4000-8000-000000000021'),300::numeric,'brand maximum price');
select ok((select requires_deposit and requires_approval and verified_rating_average is null and verified_rating_count is null from public.search_catalog(kind=>'BRAND') where ref_id='11000000-0000-4000-8000-000000000021'),'booking flags and withheld ratings');
select is((select count(*) from public.search_catalog(kind=>'BRAND',"limit"=>1)),1::bigint,'page size applied');
select isnt((select ref_id from public.search_catalog(kind=>'BRAND',"limit"=>1)),(select ref_id from public.search_catalog(kind=>'BRAND',"limit"=>1,cursor=>(select next_cursor from public.search_catalog(kind=>'BRAND',"limit"=>1)))), 'cursor advances without duplicate');
select is((select count(*) from public.search_catalog(kind=>'LOOK',area_id=>'11000000-0000-4000-8000-000000000002',location_mode=>'CLIENT_HOME',category_id=>'11000000-0000-4000-8000-000000000011',price_max=>100)),1::bigint,'linked public offering filters a look');
select is((select count(*) from public.search_catalog(kind=>'SERVICE',category_id=>'11000000-0000-4000-8000-000000000011')),1::bigint,'a service offered at multiple branches appears once');
select is((select max_price from public.search_catalog(kind=>'SERVICE') where ref_id='11000000-0000-4000-8000-000000000041'),150::numeric,'service price range uses only its branch offerings');
select is((select look_public_path from public.search_catalog(kind=>'LOOK')),'11000000-0000-4000-8000-000000000064','lookup provides the current public photo generation');
reset role;
delete from public.portfolio_service_links where portfolio_item_id='11000000-0000-4000-8000-000000000062';
set local role anon;
select is((select count(*) from public.search_catalog(kind=>'LOOK',category_id=>'11000000-0000-4000-8000-000000000011')),1::bigint,'a public look still matches its category without a booking link');
reset role;
update public.rights_evidence set all_subjects_consented=false where id='11000000-0000-4000-8000-000000000063';
set local role anon;
select is((select count(*) from public.search_catalog(kind=>'LOOK')),0::bigint,'rights withdrawal removes look immediately');
reset role;
insert into public.brands(id,brand_type,name,slug,brand_status) select gen_random_uuid(),'BEAUTY_CENTER','Page test','search-page-'||n,'PUBLISHED' from generate_series(1,35) n;
set local role anon;
select is((select count(*) from public.search_catalog(kind=>'BRAND',"limit"=>100)),30::bigint,'page size is capped at 30');
reset role;
-- Controlled plan check: force index consideration on the same indexed
-- trigram predicate used by search_catalog; production costs depend on volume.
set local enable_seqscan=off;
create function pg_temp.search_plan() returns text language plpgsql as $$
declare line text; result text:=''; begin
 for line in execute $plan$explain select * from public.search_documents where text_norm like 'مكياج%' or text_norm operator(extensions.%) 'مكياج'$plan$ loop result:=result||line; end loop;
 return result;
end $$;
select matches(pg_temp.search_plan(),'search_documents_text_trgm','trigram predicate can use GIN index');
update public.brands set brand_status='PAUSED' where id='11000000-0000-4000-8000-000000000021';
set local role anon;
select is((select count(*) from public.search_catalog(q=>'مكياج عروسه')),0::bigint,'AT-01 pause immediately withdraws all results');
reset role;
select * from finish();
rollback;
