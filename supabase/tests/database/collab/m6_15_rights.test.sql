begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions,public,pg_catalog;
set local beauty.seed_environment = 'local';
select no_plan();
grant execute on all functions in schema extensions to anon,authenticated;
\ir ../../../seed/plans.sql
\ir ../../fixtures/m6_05_castings_http.sql
\ir ../../fixtures/m6_12_phone_share_http.sql
\ir ../../fixtures/m6_15_rights_http.sql

create function pg_temp.item(n integer) returns uuid language sql immutable as $$
  select ('61500000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.agreement(n integer) returns uuid language sql immutable as $$
  select ('61200000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.actor(who text) returns uuid language sql immutable as $$
  select case who when 'brand' then '60300000-0000-4000-8000-000000000001'::uuid
    when 'outside' then '60300000-0000-4000-8000-000000000002'::uuid
    when 'staff' then '60300000-0000-4000-8000-000000000003'::uuid
    when 'manager' then '60300000-0000-4000-8000-000000000004'::uuid
    when 'one' then '60500000-0000-4000-8000-000000000001'::uuid
    when 'two' then '60500000-0000-4000-8000-000000000002'::uuid end;
$$;
grant execute on function pg_temp.item(integer),pg_temp.agreement(integer),pg_temp.actor(text) to anon,authenticated;
create function pg_temp.context(who text, scope text, aal text) returns void language plpgsql as $$
begin
  perform set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
    'actor_id',pg_temp.actor(who),'aal',aal,'scope',scope,'verified_mfa_time',
    case when aal='aal2' then to_char(clock_timestamp() at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.MS"Z"') end,
    'transaction_id',pg_current_xact_id()::text)::text,true);
end;
$$;
create function pg_temp.invoke(who text,scope text,target uuid,payload jsonb,aal text default 'aal1')
returns jsonb language plpgsql as $$
declare
  v integer;
  request jsonb;
  code text;
begin
  perform pg_temp.context(who,scope,aal);
  if scope='portfolio.publish' or payload->>'action'<>'WITHDRAW' then
    select version into strict v from public.portfolio_items where id=target;
  else
    select version into strict v from public.collaboration_agreements where id=target;
  end if;
  request:=jsonb_build_object('command',scope,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',v,'payload',payload);
  if scope='portfolio.publish' then return command.portfolio_publish_prepare(request); end if;
  return command.rights_change_or_report(request);
exception when sqlstate 'P0001' then
  get stacked diagnostics code=pg_exception_detail;
  return jsonb_build_object('error',jsonb_build_object('code',code,'message',sqlerrm));
end;
$$;
create function pg_temp.declare_subjects(who text,n integer,models uuid[]) returns jsonb language sql as $$
  select pg_temp.invoke(who,'rights.changeOrReport',pg_temp.item(n),jsonb_build_object(
    'action','DECLARE_SUBJECTS','session_id',pg_temp.agreement(21),'model_user_ids',models));
$$;
create function pg_temp.prepare(n integer,versions uuid[],photographer boolean default true)
returns jsonb language sql as $$
  select pg_temp.invoke('brand','portfolio.publish',pg_temp.item(n),jsonb_build_object('source','COLLABORATION',
    'agreement_version_ids',versions,'photographer_rights_declared',photographer));
$$;
create function pg_temp.commit_publication(operation_id uuid) returns jsonb language plpgsql as $$
declare code text;
begin
  perform pg_temp.context('brand','portfolio.publish','aal1');
  return command.portfolio_publish_commit(operation_id);
exception when sqlstate 'P0001' then
  get stacked diagnostics code=pg_exception_detail;
  return jsonb_build_object('error',jsonb_build_object('code',code,'message',sqlerrm));
end;
$$;

select ok(has_function_privilege('edge_command','command.rights_change_or_report(jsonb)','execute')
  and not has_function_privilege('authenticated','command.rights_change_or_report(jsonb)','execute')
  and not has_table_privilege('authenticated','public.agreement_rights_withdrawals','insert')
  and not has_table_privilege('anon','private.collaboration_media_subjects','select'),
  'clients cannot write rights directly or read private asset subjects');
select is(pg_temp.declare_subjects('outside',31,array[pg_temp.actor('one')])#>>'{error,code}',
  'FORBIDDEN_SCOPE','another brand cannot declare subjects on this item');
select is(pg_temp.declare_subjects('manager',31,array[pg_temp.actor('one')])#>>'{error,code}',
  'FORBIDDEN_SCOPE','a branch manager without MEDIA_MANAGE cannot declare subjects');
select is(pg_temp.declare_subjects('brand',31,array[pg_temp.actor('one'),pg_temp.actor('two')])->>'state',
  'SUBJECTS_DECLARED','authorized brand binds a two-person asset to its session');
set local role authenticated;
set local request.jwt.claim.sub='60300000-0000-4000-8000-000000000001';
select is((select cardinality(model_user_ids) from public.v_collaboration_media_subjects where media_asset_id=pg_temp.item(11)),2,
  'media manager can reload the asset subject roster');
set local request.jwt.claim.sub='60300000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_collaboration_media_subjects where media_asset_id=pg_temp.item(11)),0::bigint,
  'a different brand cannot read the subject roster');
reset role;
select is(pg_temp.declare_subjects('brand',32,array[pg_temp.actor('one')])#>>'{error,message}',
  'COLLABORATION_SUBJECTS_ALREADY_BOUND','a duplicate portfolio item cannot omit a previously declared model');
select is(pg_temp.invoke('brand','portfolio.publish',pg_temp.item(32),
  '{"legal_document_id":"20800000-0000-4000-8000-000000000051","all_subjects_consented":true,"photographer_rights_declared":true}')
  #>>'{error,message}','COLLABORATION_RIGHTS_REQUIRED','a registered asset cannot use the self-declaration path in another item');
select is(pg_temp.prepare(31,array[pg_temp.agreement(51)])#>>'{error,code}',
  'CONTENT_RIGHTS_DENIED','AT-08 one signed agreement cannot cover two pictured models');
select is(pg_temp.prepare(31,array[pg_temp.agreement(51),pg_temp.agreement(52)])#>>'{error,code}',
  'CONTENT_RIGHTS_DENIED','AT-08 both pictured models must grant the exact portfolio scope');
select is(pg_temp.prepare(31,array[pg_temp.agreement(51),pg_temp.item(62)])#>>'{error,code}',
  'CONTENT_RIGHTS_DENIED','a signed replacement does not count before it is the confirmed version');
select is(pg_temp.prepare(31,array[pg_temp.agreement(51),pg_temp.agreement(51)])#>>'{error,code}',
  'VALIDATION_ERROR','duplicate version identifiers cannot pad the coverage count');
select is(pg_temp.prepare(31,array[pg_temp.agreement(51),pg_temp.item(62)],false)#>>'{error,code}',
  'VALIDATION_ERROR','photographer declaration is mandatory even with model approvals');
select ok(not command._rights_allow_publish(array[pg_temp.agreement(51)],'PAID_ADVERTISING'),
  'portfolio consent never implies paid advertising');
select ok(private.collaboration_rights_time_allowed('{"starts_at":"2026-01-01T00:00:00Z","expires_at":"2026-02-01T00:00:00Z"}',
  '2026-01-31 23:59:59+00') and not private.collaboration_rights_time_allowed('{"expires_at":"2026-02-01T00:00:00Z"}',
  '2026-02-01 00:00:00+00') and not private.collaboration_rights_time_allowed('{"platform":"other"}','2026-01-01 00:00:00+00'),
  'rights windows include their start, exclude their expiry and reject unsupported limits');
update public.collaboration_agreements set confirmed_version_id=pg_temp.item(62),active_version_id=pg_temp.item(62),version=version+1
where id=pg_temp.agreement(32);
select is(pg_temp.prepare(31,array[pg_temp.agreement(51),pg_temp.agreement(52)])#>>'{error,code}',
  'CONTENT_RIGHTS_DENIED','superseded evidence is refused after confirming a new version');

create temp table group_lease as select pg_temp.prepare(31,array[pg_temp.item(62),pg_temp.agreement(51)]) body;
select is((select pg_temp.commit_publication((body->>'operationId')::uuid)->>'state' from group_lease),
  'PUBLISHED','the full set of currently confirmed rights can publish');
set local role anon;
select is((select count(*) from public.v_public_portfolio where id=pg_temp.item(31)),1::bigint,
  'authorized group publication appears to anonymous portfolio readers');
reset role;
select ok((select e.kind='AGREEMENT_RIGHTS' and cardinality(e.agreement_version_ids)=2 and e.photographer_rights_declared
  from public.rights_evidence e join public.portfolio_items p on p.rights_evidence_id=e.id
  where p.id=pg_temp.item(31)),'published item retains all confirmed version evidence');

select is(pg_temp.declare_subjects('brand',32,array[pg_temp.actor('two'),pg_temp.actor('one')])->>'state',
  'SUBJECTS_DECLARED','the same immutable asset roster can be reused without order dependence');
create temp table inflight_lease as select pg_temp.prepare(32,array[pg_temp.agreement(51),pg_temp.item(62)]) body;
select ok((select body ? 'operationId' from inflight_lease),'a second lease has copied or is about to copy its generation');
select is(pg_temp.invoke('brand','rights.changeOrReport',pg_temp.agreement(31),
  '{"action":"WITHDRAW","scope":"PORTFOLIO","reason_text":"Synthetic"}')#>>'{error,code}',
  'FORBIDDEN_SCOPE','the brand cannot withdraw for a model');
select is(pg_temp.invoke('two','rights.changeOrReport',pg_temp.agreement(31),
  '{"action":"WITHDRAW","scope":"PORTFOLIO","reason_text":"Synthetic"}')#>>'{error,code}',
  'FORBIDDEN_SCOPE','the second model cannot alter the first model’s rights');
select is(pg_temp.invoke('one','rights.changeOrReport',pg_temp.agreement(31),
  '{"action":"WITHDRAW","scope":"SOCIAL_MEDIA","reason_text":"Synthetic"}')->>'state',
  'WITHDRAWN','consent for separate scopes can be withdrawn independently');
select is((select publish_status::text from public.portfolio_items where id=pg_temp.item(31)),'PUBLISHED',
  'withdrawing social media consent leaves the portfolio scope active');
create temp table withdrawal as select pg_temp.invoke('one','rights.changeOrReport',pg_temp.agreement(31),
  '{"action":"WITHDRAW","scope":"PORTFOLIO","reason_text":"Synthetic"}') body;
select is((select body->>'state' from withdrawal),'WITHDRAWN','the rights holder can withdraw the portfolio scope');
select is((select body#>>'{cleanup_generations,0}' from withdrawal),(select body->>'publicationKey' from group_lease),
  'withdrawal returns only the exact formerly exposed generation to the Edge worker');
set local role anon;
select is((select count(*) from public.v_public_portfolio where id=pg_temp.item(31)),0::bigint,
  'withdrawal removes the group image from anonymous reads immediately');
reset role;
select ok((select p.publish_status='HIDDEN' and p.public_path is null and p.rights_evidence_id is not null
  from public.portfolio_items p where p.id=pg_temp.item(31))
  and exists(select 1 from public.media_assets where id=pg_temp.item(11) and status='READY'),
  'withdrawal preserves the private original and linked rights evidence');
select ok(exists(select 1 from public.agreement_rights_withdrawals where agreement_id=pg_temp.agreement(31)
  and agreement_version_id=pg_temp.agreement(51) and scope='PORTFOLIO')
  and exists(select 1 from public.agreement_rights where agreement_version_id=pg_temp.agreement(51)
    and scope='PORTFOLIO' and allowed),'the signed grant remains immutable with a versioned withdrawal trail');
select is((select pg_temp.commit_publication((body->>'operationId')::uuid)#>>'{error,code}' from inflight_lease),
  'CONTENT_RIGHTS_DENIED','copy in flight cannot commit after a rights withdrawal');
select pg_temp.context('brand','portfolio.publish','aal1');
select command.portfolio_publish_reconcile((body->>'operationId')::uuid) from inflight_lease;
select is((select count(*) from private.portfolio_publication_cleanup where public_path in (
  (select body->>'publicationKey' from group_lease),(select body->>'publicationKey' from inflight_lease))
  and completed_at is null),2::bigint,'both the old publication and abandoned copy are queued by generation');
select is(pg_temp.prepare(31,array[pg_temp.agreement(51),pg_temp.item(62)])#>>'{error,code}',
  'CONTENT_RIGHTS_DENIED','a new publish request cannot bypass a withdrawal');
insert into public.agreement_versions(id,agreement_id,version_no,terms,created_by)
values (pg_temp.item(65),pg_temp.agreement(31),2,'{}',pg_temp.actor('brand'));
insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
values (pg_temp.item(65),'MODEL',pg_temp.actor('one')),(pg_temp.item(65),'BRAND',pg_temp.actor('brand'));
insert into public.agreement_rights(agreement_version_id,scope,allowed) values (pg_temp.item(65),'PORTFOLIO',true);
update public.collaboration_agreements set confirmed_version_id=pg_temp.item(65),active_version_id=pg_temp.item(65),version=version+1
where id=pg_temp.agreement(31);
select ok(not command._rights_allow_publish(array[pg_temp.item(65)],'PORTFOLIO'),
  'a later agreement version carrying old terms cannot silently restore the model’s withdrawn scope');

select is(pg_temp.declare_subjects('brand',33,array[pg_temp.actor('two')])->>'state','SUBJECTS_DECLARED',
  'a separate asset can depict only the second model');
create temp table solo_lease as select pg_temp.prepare(33,array[pg_temp.item(62)]) body;
select is((select pg_temp.commit_publication((body->>'operationId')::uuid)->>'state' from solo_lease),
  'PUBLISHED','the unrelated image still has valid portfolio rights');
create temp table filed as select pg_temp.invoke('outside','rights.changeOrReport',pg_temp.item(33),
  '{"action":"REPORT","reason_text":"Synthetic claim"}') body;
select is((select body->>'state' from filed),'REPORTED','a public rights complaint opens a report');
select is((select c.category::text from public.moderation_cases c join private.portfolio_rights_reports r on r.case_id=c.id
  where r.item_id=pg_temp.item(33)),'RIGHTS','report creates a rights moderation case and evidence link');
select is((select publish_status::text from public.portfolio_items where id=pg_temp.item(33)),'PUBLISHED',
  'filing a report alone does not remove the publication');
create function pg_temp.settle(who text, decision text,aal text) returns jsonb language sql as $$
  select pg_temp.invoke(who,'rights.changeOrReport',pg_temp.item(33),jsonb_build_object(
    'action','RESOLVE_REPORT','case_id',r.case_id,'decision',decision,'reason_text','Synthetic decision'),aal)
  from private.portfolio_rights_reports r where item_id=pg_temp.item(33);
$$;
select is(pg_temp.settle('staff','UPHOLD','aal1')#>>'{error,code}','MFA_REQUIRED','a moderation decision requires AAL2');
select is(pg_temp.settle('outside','UPHOLD','aal2')#>>'{error,code}','FORBIDDEN_SCOPE','reporter privileges do not confer moderation access');
select is(pg_temp.settle('staff','UPHOLD','aal2')->>'state','UPHELD','an authorized moderator upholds the rights claim');
select is((select publish_status::text from public.portfolio_items where id=pg_temp.item(33)),
  'REMOVED_BY_MODERATION','upheld claim removes the affected item and prevents ordinary republishing');
select ok(exists(select 1 from private.portfolio_publication_cleanup where public_path=(select body->>'publicationKey' from solo_lease)),
  'upheld claim schedules both public renditions for deletion');

select is(pg_temp.declare_subjects('brand',34,array[pg_temp.actor('two')])->>'state','SUBJECTS_DECLARED','another asset has independent evidence');
create temp table current_lease as select pg_temp.prepare(34,array[pg_temp.item(62)]) body;
select is((select pg_temp.commit_publication((body->>'operationId')::uuid)->>'state' from current_lease),'PUBLISHED','valid current version can publish another asset');
update public.collaboration_agreements set confirmed_version_id=pg_temp.item(63),active_version_id=pg_temp.item(63),version=version+1
where id=pg_temp.agreement(32);
set local role anon;
select is((select count(*) from public.v_public_portfolio where id=pg_temp.item(34)),0::bigint,
  'superseding the source version immediately filters it from public reads');
reset role;
select set_config('beauty.command_context',jsonb_build_object('principal_kind','system_job','job','portfolio.cleanup',
  'scope','portfolio.cleanup','transaction_id',pg_current_xact_id()::text)::text,true);
select ok(command.portfolio_cleanup_pending(50) ? (select body->>'publicationKey' from current_lease),
  'cleanup claims the superseded publication generation');
select is((select publish_status::text from public.portfolio_items where id=pg_temp.item(34)),'HIDDEN',
  'cleanup reconciles the portfolio item after its evidence is superseded');

select * from finish();
rollback;
