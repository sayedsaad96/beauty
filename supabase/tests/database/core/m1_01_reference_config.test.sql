begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

-- Run the probe as the client role and evaluate the assertion as the suite
-- owner. This requires no client grants on pgTAP or its temporary tables.
create function pg_temp.reference_probe(client_role name, statement text,
  out result_state text, out result_value text)
language plpgsql
as $$
declare
  original_role name := current_user;
begin
  execute format('set local role %I', client_role);
  begin
    execute statement into result_value;
    result_state := '00000';
  exception when others then
    get stacked diagnostics result_state = returned_sqlstate;
  end;
  execute format('set local role %I', original_role);
end;
$$;

set local beauty.seed_environment = 'local';
\ir ../../../seed/areas_egypt.sql
\ir ../../../seed/config_defaults.sql
\ir ../../../seed/legal_documents_drafts.sql
select is((select count(*) from public.areas where level = 'GOVERNORATE'),27::bigint,'all Egyptian governorates are seeded');
select is((select count(*) from public.areas where level = 'CITY'),24::bigint,'pilot cities are seeded');
select is((select count(*) from public.areas where level = 'DISTRICT'),62::bigint,'pilot districts are seeded');
select is((select count(*) from public.service_categories),5::bigint,'five categories are seeded');
select is((select count(*) from public.app_config),28::bigint,'booking, retention, trust, moderation, billing and health defaults are present');
select is((select count(*) from public.feature_flags where environment = 'dev'),7::bigint,'local seeds seven dev flags');
select is((select count(*) from public.legal_documents where version = 1 and status = 'PUBLISHED'),6::bigint,'local seeds six notices');
select ok((select bool_and(body_md like '%OD-07%') from public.legal_documents),'legal notices are marked as drafts');
select ok((select count(distinct g.id) = 3 from public.areas g join public.areas c on c.parent_id = g.id and c.level = 'CITY' join public.areas d on d.parent_id = c.id and d.level = 'DISTRICT' where g.level = 'GOVERNORATE' and g.name_norm in (public.ar_normalize('القاهرة'),public.ar_normalize('الجيزة'),public.ar_normalize('الإسكندرية'))),'Cairo, Giza and Alexandria have city and district coverage');
select ok(exists(select 1 from public.eligibility_policies where version = 1 and status = 'APPROVED' and legal_ref = 'OD-01 pending' and rules @> '{"min_registration_age":18,"contract_age_rule":"UNRESOLVED_18_20_BLOCKED"}'::jsonb),'interim eligibility preserves unresolved age rule');
select ok(exists(select 1 from public.feature_flags where key = 'first_casting_review_required' and environment = 'dev' and enabled and locked_reason is not null),'first casting review is enabled and locked');
\ir ../../../seed/areas_egypt.sql
\ir ../../../seed/config_defaults.sql
\ir ../../../seed/legal_documents_drafts.sql
select is((select count(*) from public.areas where level = 'GOVERNORATE'),27::bigint,'area seed is idempotent');
select is((select count(*) from public.service_categories),5::bigint,'category seed is idempotent');
select is((select count(*) from public.app_config),28::bigint,'config seed is idempotent');
select is((select count(*) from public.feature_flags where environment = 'dev'),7::bigint,'flag seed is idempotent');
select is((select count(*) from public.legal_documents where version = 1),6::bigint,'legal seed is idempotent');
-- Operator changes survive replay, while each environment receives its own flags.
update public.app_config set value = '48'::jsonb where key = 'booking_request_ttl_hours';
\ir ../../../seed/config_defaults.sql
select is((select value from public.app_config where key = 'booking_request_ttl_hours'),'48'::jsonb,'replay preserves operator config changes');
set local beauty.seed_environment = 'prod';
\ir ../../../seed/config_defaults.sql
select is((select count(*) from public.feature_flags where environment = 'prod'),7::bigint,'production gets seven flags');
delete from public.feature_flags where environment = 'prod';
set local beauty.seed_environment = 'staging';
\ir ../../../seed/config_defaults.sql
\ir ../../../seed/legal_documents_drafts.sql
select is((select count(*) from public.feature_flags where environment = 'staging'),7::bigint,'staging gets seven flags');
select is((select count(*) from public.legal_documents where version = 1),6::bigint,'staging legal seed is idempotent');
set local beauty.seed_environment = 'local';
select ok((select count(*) = 11 and bool_and(c.relrowsecurity) from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'public' and c.relname in ('areas','service_categories','legal_documents','app_config','feature_flags','eligibility_policies','public_areas','public_categories','public_legal_documents','public_flags','public_config')),'source and projection tables enable RLS');
select ok((select count(*) = 5 and bool_and(c.reloptions @> array['security_invoker=true']) from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'public' and c.relname in ('v_public_areas','v_public_categories','v_public_legal_documents','v_public_flags','v_public_config')),'public views are security invoker');
select ok(not exists(select 1 from information_schema.columns where table_schema = 'public' and table_name in ('public_flags','public_config','v_public_flags','v_public_config') and column_name in ('updated_by','updated_at','description','locked_reason','client_visible')),'public config and flags omit internal fields');
select ok((select count(*) = 2 and bool_and(column_default = 'false') from information_schema.columns where table_schema = 'public' and table_name in ('app_config','feature_flags') and column_name = 'client_visible'),'client visibility defaults to false');
insert into public.areas (level,name_ar,is_active,sort) values ('GOVERNORATE','اختبار منطقة',true,9999);
insert into public.areas (parent_id,level,name_ar,is_active,sort) select id,'CITY','اختبار مدينة',true,9999 from public.areas where name_ar = 'اختبار منطقة';
insert into public.areas (parent_id,level,name_ar,is_active,sort) select id,'DISTRICT','اختبار حي',true,9999 from public.areas where name_ar = 'اختبار مدينة';
select throws_ok($$insert into public.areas (level,name_ar,is_active,sort) values ('GOVERNORATE','إختبار منطقة',true,9999)$$,'23505',null,'normalized root names are unique');
select throws_ok($$insert into public.areas (parent_id,level,name_ar,is_active,sort) select id,'CITY','إختبار مدينة',true,9999 from public.areas where name_ar = 'اختبار منطقة'$$,'23505',null,'normalized sibling names are unique');
select throws_ok($$insert into public.areas (parent_id,level,name_ar) select id,'DISTRICT','اختبار تابع' from public.areas where name_ar = 'اختبار منطقة'$$,
  '23503', null, 'a district cannot use a governorate as its parent');
insert into public.service_categories (slug,name_ar,icon_key,sort,is_active) values ('test-category','اختبار','test',9999,true);
insert into public.legal_documents (doc_type,version,locale,body_md,status) values ('TERMS',999,'ar','test draft','DRAFT');
insert into public.app_config (key,value,value_type,description,client_visible) values ('test_visible','1'::jsonb,'number','test',true),('test_hidden','2'::jsonb,'number','test',false);
insert into public.feature_flags (key,environment,enabled,stage,client_visible) values ('test_visible','dev',true,'P0_CONFIG',true),('test_hidden','dev',true,'P0_CONFIG',false);
insert into public.app_config (key,value,value_type,description) values ('test_default_hidden','1'::jsonb,'number','Visibility fixture');
insert into public.feature_flags (key,environment,enabled,stage) values ('test_default_hidden','dev',true,'P0_CONFIG');
select throws_ok($$update public.feature_flags set enabled = false where key = 'first_casting_review_required' and environment = 'dev'$$,'23514',null,'AT-58 locked first casting review cannot be disabled');
select throws_ok($$update public.feature_flags set enabled = true where key = 'PAID_SUBSCRIPTIONS' and environment = 'dev'$$,
  '23514', null, 'paid subscriptions stay off for V1');
select is((select result_state from pg_temp.reference_probe('anon', $$select 1 from public.public_areas,public.public_categories,public.public_legal_documents,public.public_flags,public.public_config limit 1$$)), '00000', 'anon reads projections');
select is((select result_state from pg_temp.reference_probe('anon', $$select 1 from public.v_public_areas,public.v_public_categories,public.v_public_legal_documents,public.v_public_flags,public.v_public_config limit 1$$)), '00000', 'anon reads views');
select is((select result_state from pg_temp.reference_probe('anon', $$select 1 from public.areas$$)), '42501', 'anon cannot read raw areas');
select is((select result_state from pg_temp.reference_probe('anon', $$select 1 from public.service_categories$$)), '42501', 'anon cannot read raw categories');
select is((select result_state from pg_temp.reference_probe('anon', $$select 1 from public.legal_documents$$)), '42501', 'anon cannot read raw legal documents');
select is((select result_state from pg_temp.reference_probe('anon', $$select 1 from public.app_config$$)), '42501', 'anon cannot read raw config');
select is((select result_state from pg_temp.reference_probe('anon', $$select 1 from public.feature_flags$$)), '42501', 'anon cannot read raw flags');
select is((select result_state from pg_temp.reference_probe('anon', $$select 1 from public.eligibility_policies$$)), '42501', 'anon cannot read raw eligibility policies');
select is((select result_state from pg_temp.reference_probe('anon', $$delete from public.public_areas$$)), '42501', 'anon cannot write area projection');
select is((select result_state from pg_temp.reference_probe('anon', $$delete from public.public_categories$$)), '42501', 'anon cannot write category projection');
select is((select result_state from pg_temp.reference_probe('anon', $$delete from public.public_legal_documents$$)), '42501', 'anon cannot write legal projection');
select is((select result_state from pg_temp.reference_probe('anon', $$delete from public.public_flags$$)), '42501', 'anon cannot write flag projection');
select is((select result_state from pg_temp.reference_probe('anon', $$delete from public.public_config$$)), '42501', 'anon cannot write config projection');
select is((select result_state from pg_temp.reference_probe('anon', $$delete from public.areas$$)), '42501', 'anon cannot write raw data');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_areas where name_ar in ('اختبار منطقة','اختبار مدينة','اختبار حي')$$)), '3', 'published area hierarchy is visible');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_categories where slug = 'test-category'$$)), '1', 'active category is visible');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_legal_documents where version = 999$$)), '0', 'draft legal document is hidden');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_config where key = 'test_visible'$$)), '1', 'client-visible config is published');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_config where key = 'test_hidden'$$)), '0', 'private config is hidden');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_config where key = 'test_default_hidden'$$)), '0', 'config is hidden by default');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_flags where key = 'test_default_hidden'$$)), '0', 'flag is hidden by default');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_flags where key = 'test_visible'$$)), '1', 'client-visible flag is published');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_flags where key = 'test_hidden'$$)), '0', 'private flag is hidden');
update public.areas set is_active = false where name_ar = 'اختبار منطقة';
update public.service_categories set name_ar = 'اختبار معدل' where slug = 'test-category';
update public.legal_documents set status = 'PUBLISHED',published_at = now() where version = 999;
update public.app_config set value = '3'::jsonb where key = 'test_visible';
update public.feature_flags set enabled = false where key = 'test_visible';
select is((select result_state from pg_temp.reference_probe('authenticated', $$select 1 from public.public_areas,public.public_categories,public.public_legal_documents,public.public_flags,public.public_config limit 1$$)), '00000', 'authenticated reads projections');
select is((select result_state from pg_temp.reference_probe('authenticated', $$select 1 from public.v_public_areas,public.v_public_categories,public.v_public_legal_documents,public.v_public_flags,public.v_public_config limit 1$$)), '00000', 'authenticated reads views');
select is((select result_state from pg_temp.reference_probe('authenticated', $$select 1 from public.areas$$)), '42501', 'authenticated cannot read raw areas');
select is((select result_state from pg_temp.reference_probe('authenticated', $$select 1 from public.service_categories$$)), '42501', 'authenticated cannot read raw categories');
select is((select result_state from pg_temp.reference_probe('authenticated', $$select 1 from public.legal_documents$$)), '42501', 'authenticated cannot read raw legal documents');
select is((select result_state from pg_temp.reference_probe('authenticated', $$select 1 from public.eligibility_policies$$)), '42501', 'authenticated cannot read raw eligibility policies');
select is((select result_state from pg_temp.reference_probe('authenticated', $$delete from public.public_areas$$)), '42501', 'authenticated cannot write area projection');
select is((select result_state from pg_temp.reference_probe('authenticated', $$delete from public.public_categories$$)), '42501', 'authenticated cannot write category projection');
select is((select result_state from pg_temp.reference_probe('authenticated', $$delete from public.public_legal_documents$$)), '42501', 'authenticated cannot write legal projection');
select is((select result_state from pg_temp.reference_probe('authenticated', $$delete from public.public_flags$$)), '42501', 'authenticated cannot write flag projection');
select is((select result_state from pg_temp.reference_probe('authenticated', $$select 1 from public.app_config$$)), '42501', 'authenticated cannot read raw config');
select is((select result_state from pg_temp.reference_probe('authenticated', $$select 1 from public.feature_flags$$)), '42501', 'authenticated cannot read raw flags');
select is((select result_state from pg_temp.reference_probe('authenticated', $$delete from public.public_config$$)), '42501', 'authenticated cannot write projection');
select is((select result_state from pg_temp.reference_probe('authenticated', $$delete from public.areas$$)), '42501', 'authenticated cannot write raw data');
select is((select result_value from pg_temp.reference_probe('authenticated', $$select count(*) from public.v_public_areas where name_ar in ('اختبار منطقة','اختبار مدينة','اختبار حي')$$)), '0', 'inactive ancestor hides descendants');
select is((select result_value from pg_temp.reference_probe('authenticated', $$select name_ar from public.v_public_categories where slug = 'test-category'$$)), 'اختبار معدل', 'category update reaches projection');
select is((select result_value from pg_temp.reference_probe('authenticated', $$select count(*) from public.v_public_legal_documents where version = 999$$)), '1', 'published legal document becomes visible');
select is((select result_value from pg_temp.reference_probe('authenticated', $$select value from public.v_public_config where key = 'test_visible'$$)), '3', 'config update reaches projection');
select is((select result_value from pg_temp.reference_probe('authenticated', $$select enabled from public.v_public_flags where key = 'test_visible'$$)), 'false', 'flag update reaches projection');
update public.areas set is_active = true where name_ar = 'اختبار منطقة';
update public.service_categories set is_active = false where slug = 'test-category';
update public.legal_documents set status = 'RETIRED' where version = 999;
update public.app_config set client_visible = false where key = 'test_visible';
update public.feature_flags set client_visible = false where key = 'test_visible';

select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_areas where name_ar in ('اختبار منطقة','اختبار مدينة','اختبار حي')$$)), '3', 'reactivating ancestor restores descendants');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_categories where slug = 'test-category'$$)), '0', 'inactive category is withdrawn');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_legal_documents where version = 999$$)), '0', 'retired legal document is withdrawn');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_config where key = 'test_visible'$$)), '0', 'config withdrawal is immediate');
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_flags where key = 'test_visible'$$)), '0', 'flag withdrawal is immediate');
delete from public.app_config where key = 'max_image_edge_px';
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.public_config where key = 'max_image_edge_px'$$)),
  '0', 'deleting a source row also removes its projection');
-- Catalog services now reference categories. Exercise withdrawal with an isolated source row.
update public.service_categories set is_active = true where slug = 'test-category';
delete from public.service_categories where slug = 'test-category';
select is((select result_value from pg_temp.reference_probe('anon', $$select count(*) from public.v_public_categories where slug = 'test-category'$$)),
  '0', 'deleting a category withdraws its public projection');
select * from finish();
rollback;
