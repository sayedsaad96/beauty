begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
create function pg_temp.ctx(actor uuid, scope text) returns text language sql as $$ select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',actor,'aal','aal1','scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true) $$;
create function pg_temp.req(n text,k uuid,id uuid,v integer,p jsonb) returns jsonb language sql as $$ select jsonb_build_object('command',n,'request_id','20800000-0000-4000-8000-000000000090','idempotency_key',k,'aggregate_id',id,'expected_version',v,'payload',p) $$;
insert into auth.users(id) values ('20800000-0000-4000-8000-000000000001'),('20800000-0000-4000-8000-000000000002');
insert into public.brands(id,brand_type,name,slug) values ('20800000-0000-4000-8000-000000000010','BEAUTY_CENTER','Portfolio','portfolio-test');
insert into public.brand_memberships(brand_id,user_id,member_role,status) values ('20800000-0000-4000-8000-000000000010','20800000-0000-4000-8000-000000000001','OWNER','ACTIVE');
insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status) values ('20800000-0000-4000-8000-000000000020','BRAND','20800000-0000-4000-8000-000000000010','private-media','test/full','test/thumb','image/jpeg',2,1,1,'READY');
select pg_temp.ctx('20800000-0000-4000-8000-000000000001','portfolio.upsertItem');
create temp table draft as select command.portfolio_upsert_item(pg_temp.req('portfolio.upsertItem','20800000-0000-4000-8000-000000000030',null,null,'{"brand_id":"20800000-0000-4000-8000-000000000010","media_asset_id":"20800000-0000-4000-8000-000000000020","title":"A","caption":null,"category_id":null,"sort":0}')) r;
select is((select r->>'state' from draft),'DRAFT','new item is a draft');
select is(command.portfolio_upsert_item(pg_temp.req('portfolio.upsertItem','20800000-0000-4000-8000-000000000030',null,null,'{"brand_id":"20800000-0000-4000-8000-000000000010","media_asset_id":"20800000-0000-4000-8000-000000000020","title":"A","caption":null,"category_id":null,"sort":0}')),(select r from draft),'draft replay returns same result');
select pg_temp.ctx('20800000-0000-4000-8000-000000000002','portfolio.upsertItem');
select throws_ok($$select command.portfolio_upsert_item(pg_temp.req('portfolio.upsertItem','20800000-0000-4000-8000-000000000031',null,null,'{"brand_id":"20800000-0000-4000-8000-000000000010","media_asset_id":"20800000-0000-4000-8000-000000000020","title":"A","caption":null,"category_id":null,"sort":0}'))$$,'P0001','MEDIA_MANAGE_REQUIRED','other user cannot edit brand');
select throws_ok($$select command.portfolio_cleanup_pending(10)$$,'P0001','PORTFOLIO_CLEANUP_JOB_REQUIRED','user cannot inspect cleanup queue');
select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job','job','portfolio.cleanup','scope','portfolio.cleanup','transaction_id',pg_current_xact_id()::text)::text,true);
insert into private.portfolio_publication_cleanup(public_path) values ('50800000-0000-4000-8000-000000000001');
select is(command.portfolio_cleanup_pending(10),'["50800000-0000-4000-8000-000000000001"]'::jsonb,'worker receives captured key');
select command.portfolio_cleanup_complete('50800000-0000-4000-8000-000000000001');
select is(command.portfolio_cleanup_pending(10),'[]'::jsonb,'completed generation no longer queued');
\ir ../../../seed/plans.sql
insert into public.legal_documents(id,doc_type,version,locale,body_md,status,published_at) values ('20800000-0000-4000-8000-000000000040','RIGHTS_DECLARATION',1,'ar','rights','PUBLISHED',now());
select pg_temp.ctx('20800000-0000-4000-8000-000000000001','portfolio.publish');
select throws_ok($$select command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000045',(select (r->>'entity_id')::uuid from draft),1,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}'))$$,'P0001','RIGHTS_CONSENT_REQUIRED','publication requires accepted legal document');
insert into public.user_consents(user_id,consent_type,legal_document_id,granted,granted_at,source) values ('20800000-0000-4000-8000-000000000001','RIGHTS_DECLARATION','20800000-0000-4000-8000-000000000040',true,now(),'test');
select pg_temp.ctx('20800000-0000-4000-8000-000000000001','portfolio.publish');
create temp table lease as select command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000041',(select (r->>'entity_id')::uuid from draft),1,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}')) r;
select ok((select (r->>'publicationKey')::uuid is not null from lease),'authorized lease captures opaque generation');
select throws_ok($$select command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000041',(select (r->>'entity_id')::uuid from draft),1,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}'))$$,'P0001','PUBLICATION_IN_PROGRESS','duplicate copier blocked');
select is(command.portfolio_publish_commit((select (r->>'operationId')::uuid from lease))->>'state','PUBLISHED','commit exposes authorized generation');
select is((command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000041',(select (r->>'entity_id')::uuid from draft),1,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}'))->'result'->>'state'),'PUBLISHED','completed operation replay returns result');
select command.portfolio_publish_reconcile((select (r->>'operationId')::uuid from lease));
select ok(not exists(select 1 from private.portfolio_publication_cleanup where public_path=(select r->>'publicationKey' from lease)),'lost commit response does not queue live generation');
select pg_temp.ctx('20800000-0000-4000-8000-000000000001','portfolio.hide');
create temp table hidden as select command.portfolio_hide(pg_temp.req('portfolio.hide','20800000-0000-4000-8000-000000000042',(select (r->>'entity_id')::uuid from draft),2,'{}')) r;
select is((select r->>'cleanup_generation' from hidden),(select r->>'publicationKey' from lease),'hide captures exact old key');
select ok(exists(select 1 from private.portfolio_publication_cleanup where public_path=(select r->>'publicationKey' from lease)),'hide queues generation atomically');
select pg_temp.ctx('20800000-0000-4000-8000-000000000001','portfolio.publish');
create temp table stale as select command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000043',(select (r->>'entity_id')::uuid from draft),3,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}')) r;
update public.portfolio_items set version=version+1 where id=(select (r->>'entity_id')::uuid from draft);
select throws_ok($$select command.portfolio_publish_commit((select (r->>'operationId')::uuid from stale))$$,'P0001','VERSION_CONFLICT','changed item cannot be published after copy');
select command.portfolio_publish_reconcile((select (r->>'operationId')::uuid from stale));
select ok(exists(select 1 from private.portfolio_publication_cleanup where public_path=(select r->>'publicationKey' from stale)),'failed commit queues captured key');
select throws_ok($$select command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000043',(select (r->>'entity_id')::uuid from draft),4,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}'))$$,'P0001','IDEMPOTENCY_KEY_REUSED','abandoned operation preserves fingerprint');
create temp table rights_lease as select command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000044',(select (r->>'entity_id')::uuid from draft),4,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}')) r;
update public.rights_evidence set all_subjects_consented=false where id=(select evidence_id from private.portfolio_publish_operations where id=(select (r->>'operationId')::uuid from rights_lease));
select throws_ok($$select command.portfolio_publish_commit((select (r->>'operationId')::uuid from rights_lease))$$,'P0001','INVALID_RIGHTS_DECLARATION','withdrawn rights block commit');
update private.portfolio_publish_operations set expires_at=now()-interval '1 minute' where id=(select (r->>'operationId')::uuid from rights_lease);
select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job','job','portfolio.cleanup','scope','portfolio.cleanup','transaction_id',pg_current_xact_id()::text)::text,true);
select ok(command.portfolio_cleanup_pending(100) ? (select r->>'publicationKey' from rights_lease),'worker queues expired copied generation');
select pg_temp.ctx('20800000-0000-4000-8000-000000000001','portfolio.publish');
create temp table consent_lease as select command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000046',(select (r->>'entity_id')::uuid from draft),4,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}')) r;
update public.user_consents set revoked_at=now() where user_id='20800000-0000-4000-8000-000000000001' and consent_type='RIGHTS_DECLARATION';
select throws_ok($$select command.portfolio_publish_commit((select (r->>'operationId')::uuid from consent_lease))$$,'P0001','RIGHTS_CONSENT_REQUIRED','consent withdrawal blocks commit');
update public.user_consents set revoked_at=null where user_id='20800000-0000-4000-8000-000000000001' and consent_type='RIGHTS_DECLARATION';
insert into public.portfolio_items(brand_id,media_asset_id,publish_status) select '20800000-0000-4000-8000-000000000010','20800000-0000-4000-8000-000000000020','PUBLISHED' from generate_series(1,12);
select throws_ok($$select command.portfolio_publish_commit((select (r->>'operationId')::uuid from consent_lease))$$,'P0001','QUOTA_EXCEEDED','quota is rechecked after copying');
select throws_ok($$select command.portfolio_publish_prepare(pg_temp.req('portfolio.publish','20800000-0000-4000-8000-000000000047',(select (r->>'entity_id')::uuid from draft),4,'{"legal_document_id":"20800000-0000-4000-8000-000000000040","all_subjects_consented":true,"photographer_rights_declared":true}'))$$,'P0001','QUOTA_EXCEEDED','free published quota blocks new publication');
select * from finish(); rollback;






