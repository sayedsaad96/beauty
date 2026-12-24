begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant usage on schema extensions to anon,authenticated;
grant execute on all functions in schema extensions to anon,authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m9_07_cms_http.sql
create function pg_temp.cms_ctx(actor uuid,scope text,aal text default 'aal2') returns text language sql as $$
 select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',actor,'scope',scope,'aal',aal,
   'verified_mfa_time',case when aal='aal2' then to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') end,
   'transaction_id',pg_current_xact_id()::text)::text,true); $$;
create function pg_temp.cms_req(cmd text,target uuid,ver integer,p jsonb) returns jsonb language sql as $$
 select jsonb_build_object('command',cmd,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),'aggregate_id',target,'expected_version',ver,'payload',p); $$;
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000002','admin.upsertEditorial');
select throws_ok($$select command.admin_upsert_editorial(pg_temp.cms_req('admin.upsertEditorial',null,null,'{"title":"Hero","placement":"HOME_HERO","cover_media_id":"90700000-0000-4000-8000-000000000010","items":[]}'::jsonb))$$,'P0001','ADMIN_PERMISSION_REQUIRED','moderation authority cannot edit CMS');
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.upsertEditorial');
create temp table draft as select command.admin_upsert_editorial(pg_temp.cms_req('admin.upsertEditorial',null,null,'{"title":"M9 Hero","placement":"HOME_HERO","cover_media_id":"90700000-0000-4000-8000-000000000010","items":[]}'::jsonb)) result;
select is((select result->>'state' from draft),'DRAFT','owner creates editorial draft');
select ok(not exists(select 1 from public.v_public_home_content where title='M9 Hero'),'draft stays private');
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.publishEditorial');
select throws_ok($$select command.admin_publish_editorial(pg_temp.cms_req('admin.publishEditorial',(select (result->>'entity_id')::uuid from draft),(select (result->>'version')::int from draft),'{"rights_verified":false,"reason_text":"Missing proof"}'::jsonb))$$,'P0001','CONTENT_RIGHTS_DENIED','publication requires verified rights');
select is(command.admin_publish_editorial(pg_temp.cms_req('admin.publishEditorial',(select (result->>'entity_id')::uuid from draft),(select (result->>'version')::int from draft),'{"rights_verified":true,"reason_text":"Rights verified"}'::jsonb))->>'state','PUBLISHED','verified ready platform media can be published');
set local role anon;
select ok(exists(select 1 from public.public_home_content_for_area(null) where title='M9 Hero' and cover_public_bucket='public-platform'
  and cover_public_path='cms/'||repeat('a',64)||'.webp'),'published editorial is visible through the guest Home RPC');
reset role;
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.upsertEditorial');
select is(command.admin_upsert_editorial(pg_temp.cms_req('admin.upsertEditorial',(select (result->>'entity_id')::uuid from draft),2,
  '{"sort":5,"visible":false,"reason_text":"Hide slot"}'))->>'version','3','placement controls update a published item version');
select ok(not exists(select 1 from public.v_public_home_content where title='M9 Hero'),'hidden placement disappears from Home');
select is(command.admin_upsert_editorial(pg_temp.cms_req('admin.upsertEditorial',(select (result->>'entity_id')::uuid from draft),3,
  '{"visible":true,"reason_text":"Show slot"}'))->>'state','PUBLISHED','visibility restores the published slot without an edit');
select is((select sort from public.v_public_home_content where title='M9 Hero'),5,'restored slot retains its ordering');
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.archiveEditorial');
select is(command.admin_archive_editorial(pg_temp.cms_req('admin.archiveEditorial',(select (result->>'entity_id')::uuid from draft),4,'{"reason_text":"Campaign ended"}'::jsonb))->>'state','ARCHIVED','owner archives editorial');
select ok(not exists(select 1 from public.v_public_home_content where title='M9 Hero'),'archived editorial is removed from public home');
select ok(exists(select 1 from public.audit_events where action_code in ('admin.publishEditorial','admin.archiveEditorial')),'CMS publication changes are audited');

select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.manageCategories');
create temp table category as select command.admin_manage_categories(pg_temp.cms_req('admin.manageCategories',null,null,
  '{"slug":"cms-test-category","name_ar":"فئة اختبار","icon_key":"test","sort":4,"reason_text":"Catalog reviewed"}')) result;
select is((select sort from public.v_public_categories where slug='cms-test-category'),4,'category order reaches the guest catalog');
select is(command.admin_manage_categories(pg_temp.cms_req('admin.manageCategories',(select (result->>'entity_id')::uuid from category),1,
  '{"slug":"cms-test-category","name_ar":"فئة اختبار","icon_key":"test","sort":4,"is_active":false,"reason_text":"Category disabled"}'))->>'state',
  'INACTIVE','category can be disabled');
select ok(not exists(select 1 from public.v_public_categories where slug='cms-test-category'),'inactive category is removed from the guest catalog');

select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.manageAreas');
create temp table area as select command.admin_manage_areas(pg_temp.cms_req('admin.manageAreas',null,null,
  '{"level":"GOVERNORATE","name_ar":"محافظة الاختبار","reason_text":"Coverage approved"}')) result;
select ok(exists(select 1 from public.v_public_areas where id=(select (result->>'entity_id')::uuid from area)),
  'new area is available in the guest reference list');
select is(command.admin_manage_areas(pg_temp.cms_req('admin.manageAreas',(select (result->>'entity_id')::uuid from area),1,
  '{"level":"GOVERNORATE","name_ar":"محافظة الاختبار","is_active":false,"reason_text":"Coverage paused"}'))->>'state',
  'INACTIVE','reference area can be disabled');
select ok(not exists(select 1 from public.v_public_areas where id=(select (result->>'entity_id')::uuid from area)),
  'inactive area leaves the guest reference list');

insert into public.brands(id,brand_type,name,slug,brand_status)
values ('90700000-0000-4000-8000-000000000020','BEAUTY_CENTER','Synthetic CMS partner','cms-test-partner','PUBLISHED');
insert into public.brand_memberships(brand_id,user_id,member_role,status)
values ('90700000-0000-4000-8000-000000000020','90700000-0000-4000-8000-000000000003','OWNER','ACTIVE');
insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
values ('90700000-0000-4000-8000-000000000021','BRAND','90700000-0000-4000-8000-000000000020','private-media',
  'cms-test-partner/full','cms-test-partner/thumb','image/webp',10,1,1,'READY');
insert into public.portfolio_items(id,brand_id,media_asset_id,title)
values ('90700000-0000-4000-8000-000000000022','90700000-0000-4000-8000-000000000020','90700000-0000-4000-8000-000000000021','Licensed look');
insert into public.rights_evidence(id,portfolio_item_id,kind,declaration_doc_version,all_subjects_consented,photographer_rights_declared)
values ('90700000-0000-4000-8000-000000000023','90700000-0000-4000-8000-000000000022','SELF_DECLARATION','1',true,true);
update public.portfolio_items set publish_status='PUBLISHED',published_at=now(),
  rights_evidence_id='90700000-0000-4000-8000-000000000023',public_path='90700000-0000-4000-8000-000000000024'
where id='90700000-0000-4000-8000-000000000022';

select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.upsertEditorial');
create temp table licensed_draft as select command.admin_upsert_editorial(pg_temp.cms_req('admin.upsertEditorial',null,null,
  '{"title":"Licensed hero","placement":"HOME_HERO","cover_portfolio_item_id":"90700000-0000-4000-8000-000000000022"}')) result;
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.publishEditorial');
select throws_ok($$select command.admin_publish_editorial(pg_temp.cms_req('admin.publishEditorial',
  (select (result->>'entity_id')::uuid from licensed_draft),1,'{"rights_verified":true,"reason_text":"CMS approval alone"}'))$$,
  'P0001','CONTENT_RIGHTS_DENIED','CMS attestation cannot substitute for the brand license');
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000003','brand.setEditorialLicense','aal1');
select is(command.brand_set_editorial_license(pg_temp.cms_req('brand.setEditorialLicense','90700000-0000-4000-8000-000000000022',1,
  '{"action":"GRANT","rights_verified":true,"reason_text":"Licensed by brand"}'))->>'state','GRANTED','brand owner licenses the current publication');
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.publishEditorial');
select is(command.admin_publish_editorial(pg_temp.cms_req('admin.publishEditorial',
  (select (result->>'entity_id')::uuid from licensed_draft),1,'{"rights_verified":true,"reason_text":"License inspected"}'))->>'state',
  'PUBLISHED','licensed published portfolio media can be used as a cover');
set local role anon;
select ok(exists(select 1 from public.public_home_content_for_area(null) where title='Licensed hero'
  and cover_public_bucket='public-portfolio' and cover_public_path='90700000-0000-4000-8000-000000000024/full'),
  'guest Home reads only the current licensed public rendition');
reset role;
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000003','brand.setEditorialLicense','aal1');
select is(command.brand_set_editorial_license(pg_temp.cms_req('brand.setEditorialLicense','90700000-0000-4000-8000-000000000022',2,
  '{"action":"REVOKE","reason_text":"Editorial rights withdrawn"}'))->>'state','REVOKED','brand owner revokes the CMS license');
set local role anon;
select ok(not exists(select 1 from public.public_home_content_for_area(null) where title='Licensed hero'),
  'revocation immediately removes the dependent hero');
reset role;
select command.brand_set_editorial_license(pg_temp.cms_req('brand.setEditorialLicense','90700000-0000-4000-8000-000000000022',3,
  '{"action":"GRANT","rights_verified":true,"reason_text":"New editorial license"}'));
set local role anon;
select ok(not exists(select 1 from public.public_home_content_for_area(null) where title='Licensed hero'),
  'a new license does not resurrect content approved under a revoked license');
reset role;

select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.platformMedia.requestUpload');
create temp table upload as select command.platform_media_request_upload(
  pg_temp.cms_req('admin.platformMedia.requestUpload',null,null,'{"mime":"image/webp","bytes":42}')) result;
select is((select result->>'state' from upload),'UPLOADING','platform WebP is staged privately through the owner command');
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.platformMedia.finalize');
select is(command.platform_media_finalize(pg_temp.cms_req('admin.platformMedia.finalize',
  (select (result->>'entity_id')::uuid from upload),null,'{}'),
  jsonb_build_object('valid',true,'hash',repeat('b',64),'width',1,'height',1))->>'state','READY','verified platform asset can be finalized');
select pg_temp.cms_ctx('90700000-0000-4000-8000-000000000001','admin.platformMedia.publish');
create temp table platform_operation as select command.platform_media_publish_prepare(pg_temp.cms_req('admin.platformMedia.publish',
  (select (result->>'entity_id')::uuid from upload),null,'{"rights_attested":true,"rights_attestation":"Synthetic rights"}')) result;
select throws_ok($$select command.platform_media_publish_commit(
  (select (result->>'operation_id')::uuid from platform_operation))$$,
  'P0001','PLATFORM_MEDIA_PUBLIC_COPY_REQUIRED','staged media cannot be published until the checked copy exists');
insert into storage.objects(bucket_id,name) values ('public-platform','cms/'||repeat('b',64)||'.webp');
select is(command.platform_media_publish_commit((select (result->>'operation_id')::uuid from platform_operation))->>'state',
  'PUBLISHED','platform publication commits only after finding the verified public copy');
select * from finish();
rollback;
