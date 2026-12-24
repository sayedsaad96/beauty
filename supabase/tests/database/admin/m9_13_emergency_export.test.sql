begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant usage on schema extensions to authenticated;
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m9_09_promotions_http.sql
\ir ../../../seed/config_defaults.sql
insert into private.flag_installation(singleton,environment) values(true,'dev');

create function pg_temp.uid(n integer) returns uuid language sql immutable as $$
  select ('90900000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid;
$$;
create function pg_temp.login(n integer,aal text default 'aal2') returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub',pg_temp.uid(n)::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',pg_temp.uid(n),'role','authenticated','aal',aal)::text,true);
end;
$$;
create function pg_temp.ctx(scope text,n integer default 1,age interval default interval '0') returns void language plpgsql as $$
begin
  perform set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated','actor_id',pg_temp.uid(n),
    'scope',scope,'aal','aal2','verified_mfa_time',to_char((clock_timestamp()-age) at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"'),
    'transaction_id',pg_current_xact_id()::text)::text,true);
end;
$$;
create function pg_temp.req(cmd text,target uuid,v integer,payload jsonb) returns jsonb language sql as $$
  select jsonb_build_object('command',cmd,'request_id',gen_random_uuid(),'idempotency_key',gen_random_uuid(),
    'aggregate_id',target,'expected_version',v,'payload',payload);
$$;

grant execute on function pg_temp.uid(integer),pg_temp.login(integer,text) to authenticated;

create function pg_temp.emergency(action text,target uuid,v integer default 1) returns jsonb language sql as $$
  select pg_temp.req('admin.emergencyWithdraw',target,v,jsonb_build_object('action',action,'reason_text','Incident review'));
$$;
create function pg_temp.issue(batch integer) returns jsonb language sql as $$
  select command.admin_issue_founder_invite(pg_temp.req('admin.issueFounderInvite',null,null,
    jsonb_build_object('seat_limit',2,'expires_at','2100-01-01T00:00:00Z','target_role','BEAUTY_CENTER',
      'invitation_batch_id',pg_temp.uid(batch))));
$$;
create function pg_temp.claim(inv jsonb) returns jsonb language sql as $$
  select command.founder_claim_invite(pg_temp.req('founder.claimInvite',null,null,
    jsonb_build_object('code',(inv->>'next_action')::jsonb->>'code','target_role','BEAUTY_CENTER')));
$$;

select pg_temp.ctx('admin.issueFounderInvite');
create temp table invites as select n,pg_temp.issue(case when n<3 then 30 else 31 end) inv from generate_series(1,4) n;
select pg_temp.ctx('founder.claimInvite',2);
create temp table activated as select pg_temp.claim(inv) result from invites where n=1;
insert into public.promotion_grants(id,target_type,target_id,benefit_bundle_id,bundle_version,starts_at,expires_at,
  reason,source,invite_claim_id,issued_by,idempotency_key)
values(pg_temp.uid(40),'BRAND',pg_temp.uid(10),pg_temp.uid(20),2,now(),now()+interval '10 days','Pilot','FOUNDER_INVITE',
  (select (result->>'entity_id')::uuid from activated),pg_temp.uid(1),gen_random_uuid()),
  (pg_temp.uid(41),'BRAND',pg_temp.uid(11),pg_temp.uid(20),2,now(),now()+interval '10 days','Pilot','MANUAL_ADMIN',
  null,pg_temp.uid(1),gen_random_uuid());

-- A confirmed collaboration for the claimed brand must outlive the campaign.
insert into public.areas(id,level,name_ar) values(pg_temp.uid(50),'GOVERNORATE','اختبار');
insert into public.branches(id,brand_id,name,area_id) values(pg_temp.uid(51),pg_temp.uid(10),'Studio',pg_temp.uid(50));
insert into public.model_profiles(user_id,display_name) values(pg_temp.uid(3),'Model');
insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
values(pg_temp.uid(52),pg_temp.uid(10),pg_temp.uid(51),pg_temp.uid(2),'Casting','Fixture','EDITORIAL','STUDIO',
  'Studio','Professional location',pg_temp.uid(50),now()+interval '2 days',now()+interval '2 days 4 hours',
  1,'PAID','Per model','PUBLIC_PROFESSIONAL','PUBLISHED',now());
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
select pg_temp.uid(53),id,brand_id,branch_id,starts_at,ends_at from public.castings where id=pg_temp.uid(52);
insert into public.casting_applications(id,casting_id,model_user_id,origin,application_status)
values(pg_temp.uid(54),pg_temp.uid(52),pg_temp.uid(3),'INVITED','ACCEPTED');
insert into public.collaboration_agreements(id,session_id,casting_id,application_id,model_user_id,brand_id)
values(pg_temp.uid(55),pg_temp.uid(53),pg_temp.uid(52),pg_temp.uid(54),pg_temp.uid(3),pg_temp.uid(10));
insert into public.agreement_versions(id,agreement_id,version_no,terms,created_by)
values(pg_temp.uid(56),pg_temp.uid(55),1,'{}',pg_temp.uid(2));
update public.collaboration_agreements set agreement_status='CONFIRMED',confirmed_at=now(),
  active_version_id=pg_temp.uid(56),confirmed_version_id=pg_temp.uid(56) where id=pg_temp.uid(55);

insert into public.editorial_collections(id,title,placement,status,visible,rights_verified,published_at)
values(pg_temp.uid(60),'Original','HOME_HERO','PUBLISHED',true,true,now()),
  (pg_temp.uid(61),'Unrelated','HOME_BANNER','PUBLISHED',true,true,now());
insert into public.feature_flags(key,environment,enabled,stage,client_visible)
values('model_registration_enabled','staging',true,'P0_CONFIG',true);

insert into auth.users(id,phone,phone_confirmed_at) values(pg_temp.uid(5),'+12025550905',now());
select pg_temp.ctx('brand.requestOwnershipRecovery',5);
create temp table recovery as select command.brand_request_ownership_recovery(pg_temp.req('brand.requestOwnershipRecovery',null,null,
  '{"brand_slug":"m9-09-owner","evidence_refs":[{"type":"BRAND_OWNERSHIP","reference":"Private marker A"},
    {"type":"PREVIOUS_BRAND_CONTROL","reference":"Private marker B"}]}')) result;
select ok(not has_function_privilege('authenticated','command.admin_emergency_withdraw(jsonb)','EXECUTE'),
  'no direct emergency command privilege for clients');
set local role authenticated;
select pg_temp.login(2);
select ok(not exists(select from public.v_admin_emergency_targets)
  and not exists(select from public.v_admin_recovery_review_queue),'ordinary accounts cannot list staff controls');
select pg_temp.login(3);
select ok(not exists(select from public.v_admin_emergency_targets),'Trust Safety cannot list emergency targets');
select is(public.admin_restricted_export_preview('AUDIT'),null::jsonb,'Trust Safety cannot preview restricted exports');
select ok((select q.can_review and q.review_step='FIRST' and cardinality(q.evidence_types)=2
  and to_jsonb(q)::text !~ 'Private marker|12025550905|evidence_refs|claimed_new_phone'
  from public.v_admin_recovery_review_queue q where brand_id=pg_temp.uid(11)),
  'reviewer sees only evidence categories and no personal references');
select pg_temp.login(1,'aal1');
select ok(not exists(select from public.v_admin_emergency_targets)
  and not exists(select from public.v_admin_recovery_review_queue),'Owner requires AAL2 for staff views');
select pg_temp.login(1);
select is((select can_review from public.v_admin_recovery_review_queue where brand_id=pg_temp.uid(11)),false,
  'current brand owner cannot review own recovery');
select is((select count(*) from public.v_admin_emergency_targets where action='DISABLE_FLAG'),1::bigint,
  'only the installed registration flag is eligible');
select is(public.admin_restricted_export_preview('COUNTS')->'fields','["metric","total"]'::jsonb,
  'Owner sees only export field names and counts in the preview');
reset role;
select throws_ok($$update public.brand_ownership_recovery_requests set first_reviewer_id=owner_at_submission
  where brand_id=pg_temp.uid(11)$$,'23514',null,'database excludes the submitted owner from review');
select throws_ok($$update public.brand_ownership_recovery_requests set first_reviewer_id=pg_temp.uid(3),
  second_reviewer_id=pg_temp.uid(3) where brand_id=pg_temp.uid(11)$$,'23514',null,
  'database rejects identical recovery reviewers');
select pg_temp.ctx('admin.reviewRecovery',3);
select is(command.admin_review_recovery(pg_temp.req('admin.reviewRecovery',(select (result->>'entity_id')::uuid from recovery),1,
  '{"step":"FIRST","decision":"APPROVE","reason_code":"EVIDENCE_VERIFIED"}'))->>'state',
  'PENDING_SECOND_REVIEW','the first independent review leaves recovery pending');
select throws_ok($$select command.admin_review_recovery(pg_temp.req('admin.reviewRecovery',
  (select (result->>'entity_id')::uuid from recovery),2,'{"step":"SECOND","decision":"APPROVE","reason_code":"EVIDENCE_VERIFIED"}'))$$,
  'P0001','RECOVERY_REVIEWER_CONFLICT','the first reviewer cannot make the second approval');
set local role authenticated;
select pg_temp.login(3);
select ok((select not can_review and review_step='SECOND' from public.v_admin_recovery_review_queue where brand_id=pg_temp.uid(11)),
  'first reviewer cannot act on the second review in the queue');
select ok(public.admin_audit_search(p_action=>'admin.reviewRecovery')->0 @>
  '{"before":{"state":"SUBMITTED","version":1},"after":{"state":"PENDING_SECOND_REVIEW","step":"FIRST","decision":"APPROVE","version":2}}',
  'the audit projection contains the recovery state transition');
reset role;

create temp table batch as select pg_temp.emergency('WITHDRAW_FOUNDER_BATCH',pg_temp.uid(30),null) req;
select pg_temp.ctx('admin.emergencyWithdraw',2);
select throws_ok('select command.admin_emergency_withdraw(req) from batch','P0001','ADMIN_PERMISSION_REQUIRED','ordinary account denied');
select pg_temp.ctx('admin.emergencyWithdraw',3);
select throws_ok('select command.admin_emergency_withdraw(req) from batch','P0001','ADMIN_PERMISSION_REQUIRED','Trust Safety denied');
select pg_temp.ctx('admin.emergencyWithdraw',1,interval '6 minutes');
select throws_ok('select command.admin_emergency_withdraw(req) from batch','P0001','RECENT_MFA_REQUIRED','stale MFA denied');
select pg_temp.ctx('admin.emergencyWithdraw');
select throws_ok($$select command.admin_emergency_withdraw(jsonb_set(req,'{payload,reason_text}','" "')) from batch$$,
  'P0001','INVALID_EMERGENCY_ACTION','reason is mandatory');
create temp table withdrawn as select command.admin_emergency_withdraw(req) result from batch;
select is((select command.admin_emergency_withdraw(jsonb_set(req,'{request_id}',to_jsonb(gen_random_uuid()))) from batch),
  (select result from withdrawn),'batch replay returns original receipt');
select is((select count(*) from public.campaign_invites where invitation_batch_id=pg_temp.uid(30) and invite_status='REVOKED'
  and revoked_at is not null),2::bigint,'both selected invites withdrawn');
select ok(exists(select from public.campaign_invite_claims where id=(select (result->>'entity_id')::uuid from activated)
  and activated_at is not null) and exists(select from public.promotion_grants where id=pg_temp.uid(40) and grant_status='ACTIVE')
  and exists(select from public.collaboration_agreements where id=pg_temp.uid(55) and agreement_status='CONFIRMED'
    and confirmed_version_id=pg_temp.uid(56)), 'withdrawal preserves activation, linked grant and signed collaboration');
select is((select count(*) from public.audit_events where target_id=pg_temp.uid(30) and action_code='admin.emergencyWithdraw'
  and reason_text='Incident review' and after->>'affected_invites'='2'),1::bigint,'one reasoned batch audit despite replay');
select pg_temp.ctx('admin.issueFounderInvite');
select throws_ok('select pg_temp.issue(30)','P0001','FOUNDER_BATCH_WITHDRAWN','withdrawn batch stays closed to future issuance');
select pg_temp.ctx('admin.emergencyWithdraw');
select is((select command.admin_emergency_withdraw(pg_temp.emergency('REVOKE_FOUNDER_INVITE',(inv->>'entity_id')::uuid))->>'state'
  from invites where n=3),'REVOKED','one link withdrawn');
select pg_temp.ctx('founder.claimInvite',2);
select is((select count(*) from invites where n in (2,3) and pg_temp.claim(inv)#>>'{error,message_key}'='FOUNDER_INVITE_REVOKED'),
  2::bigint,'both batch and individual revocations reject new claims');
select is((select invite_status::text from public.campaign_invites where id=(select (inv->>'entity_id')::uuid from invites where n=4)),
  'ACTIVE','sibling link still active');

select pg_temp.ctx('admin.emergencyWithdraw');
select throws_ok($$select command.admin_emergency_withdraw(pg_temp.emergency('REVOKE_PROMO_GRANT',pg_temp.uid(40),2))$$,
  'P0001','VERSION_CONFLICT','grant version checked before mutation');
select is(command.admin_emergency_withdraw(pg_temp.emergency('REVOKE_PROMO_GRANT',pg_temp.uid(40)))->>'state',
  'REVOKED','linked grant can be explicitly revoked');
select is((select grant_status::text from public.promotion_grants where id=pg_temp.uid(41)),'ACTIVE','other grant untouched');
select throws_ok($$select command.admin_emergency_withdraw(pg_temp.emergency('REVOKE_PROMO_GRANT',pg_temp.uid(41))
  || '{"aggregate_id":null}')$$,'P0001','INVALID_EMERGENCY_ACTION','bulk revoke denied');

set local role authenticated;
select pg_temp.login(2);
select is((select title from public.public_home_projection where id=pg_temp.uid(60)),'Original','hero starts visible');
reset role;
create temp table hero as select id from private.editorial_placement_controls where placement='HOME_HERO';
select is((select command.admin_emergency_withdraw(pg_temp.emergency('PAUSE_CMS_PLACEMENT',id))->>'state' from hero),
  'PAUSED','hero paused');
set local role authenticated;
select is((select array_agg(title) from public.public_home_projection where id in (pg_temp.uid(60),pg_temp.uid(61))),
  array['Unrelated'],'pausing hero leaves the banner visible');
reset role;
select ok((select status='PUBLISHED' and visible and version=1 from public.editorial_collections where id=pg_temp.uid(60)),
  'pause keeps original content published and unchanged');
select throws_ok($$select command.admin_emergency_withdraw(pg_temp.emergency('RESUME_CMS_PLACEMENT',id)) from hero$$,
  'P0001','VERSION_CONFLICT','stale placement revision denied');
select is((select command.admin_emergency_withdraw(pg_temp.emergency('RESUME_CMS_PLACEMENT',id,2))->>'state' from hero),
  'ACTIVE','placement resumed');
set local role authenticated;
select is((select title from public.public_home_projection where id=pg_temp.uid(60)),'Original','original visible after resume');
reset role;
select throws_ok($$select command.admin_emergency_withdraw(pg_temp.emergency('DISABLE_FLAG',id))
  from public.feature_flags where key='model_registration_enabled' and environment='staging'$$,
  'P0001','EMERGENCY_FLAG_NOT_ALLOWED','cannot disable registration in another environment');
select throws_ok($$select command.admin_emergency_withdraw(pg_temp.emergency('DISABLE_FLAG',id))
  from public.feature_flags where key='first_casting_review_required' and environment='dev'$$,
  'P0001','EMERGENCY_FLAG_NOT_ALLOWED','cannot disable safety gate');
select is((select command.admin_emergency_withdraw(pg_temp.emergency('DISABLE_FLAG',id))->>'state'
  from public.feature_flags where key='model_registration_enabled' and environment='dev'),'DISABLED','installed registration disabled');
select ok(not command._flag_enabled('model_registration_enabled') and
  (select enabled from public.feature_flags where key='model_registration_enabled' and environment='staging'),
  'runtime registration switch follows only installed environment');
select is((select count(*) from public.audit_events where action_code='admin.emergencyWithdraw'
  and actor_user_id=pg_temp.uid(1) and reason_text='Incident review'),6::bigint,'all six successful actions audited once');

-- Legacy audit data may contain arbitrary text even in metadata.
insert into public.audit_events(request_id,actor_user_id,actor_kind,action_code,target_type,target_id,reason_text,before,after)
select gen_random_uuid(),pg_temp.uid(1),'ADMIN',action,'PrivateCRM',pg_temp.uid(2),'PrivateReason',
  '{"phone":"+12025550902"}','{"evidence_refs":["PrivateEvidence"],"note":"PrivateCRM"}'
from (values('admin.reviewRecovery'),('PrivateAction')) v(action);
select ok(not has_table_privilege('authenticated','private.restricted_exports','SELECT')
  and not has_function_privilege('authenticated','command.admin_download_restricted_export(uuid,text)','EXECUTE')
  and not has_function_privilege('authenticated','command.admin_export_restricted(jsonb)','EXECUTE'),
  'clients cannot bypass export command or fetch stored snapshots directly');
create temp table export_requests as select k,pg_temp.req('admin.exportRestricted',null,null,
  jsonb_build_object('kind',k,'reason_text','Incident summary')) req from (values('AUDIT'),('COUNTS')) v(k);
select pg_temp.ctx('admin.exportRestricted',2);
select throws_ok('select command.admin_export_restricted(req) from export_requests','P0001','ADMIN_PERMISSION_REQUIRED',
  'ordinary account cannot issue exports');
select pg_temp.ctx('admin.exportRestricted',3);
select throws_ok('select command.admin_export_restricted(req) from export_requests','P0001','OWNER_REQUIRED',
  'AUDIT_READ alone cannot issue exports');
select pg_temp.ctx('admin.exportRestricted',1,interval '6 minutes');
select throws_ok('select command.admin_export_restricted(req) from export_requests','P0001','RECENT_MFA_REQUIRED',
  'issuance requires fresh MFA');
select pg_temp.ctx('admin.exportRestricted');
select throws_ok($$select command.admin_export_restricted(jsonb_set(req,'{payload,kind}','"CRM"')) from export_requests$$,
  'P0001','INVALID_RESTRICTED_EXPORT_REQUEST','CRM export refused');
create temp table issued as select k,req,command.admin_export_restricted(req) result from export_requests;
select ok((select bool_and(command.admin_export_restricted(req)=result) from issued),'idempotent issuance returns same signed paths');
create temp table links as select k,(result->>'entity_id')::uuid id,
  split_part((result->>'next_action')::jsonb->>'download_path','signature=',2) signature,
  ((result->>'next_action')::jsonb->>'expires_at')::timestamptz expires_at from issued;
select ok((select bool_and(signature ~ '^[0-9a-f]{64}$' and expires_at>clock_timestamp()
  and expires_at<=clock_timestamp()+interval '10 minutes') from links),'both links are signed and short lived');
select is((select count(*) from public.audit_events where action_code='admin.exportRestricted'
  and reason_text='Incident summary'),2::bigint,'one audit per issuance');
select pg_temp.ctx('admin.downloadRestrictedExport',1,interval '6 minutes');
select throws_ok('select command.admin_download_restricted_export(id,signature) from links','P0001','RECENT_MFA_REQUIRED',
  'download rechecks MFA');
insert into auth.users(id,phone,phone_confirmed_at) values(pg_temp.uid(4),'+12025550904',now());
insert into public.admin_staff_memberships(user_id,staff_role) values(pg_temp.uid(4),'OWNER_SUPERADMIN');
select pg_temp.ctx('admin.downloadRestrictedExport',4);
select throws_ok('select command.admin_download_restricted_export(id,signature) from links','P0001','RESTRICTED_EXPORT_OWNER_REQUIRED',
  'even a second Owner cannot use the first Owner link');
select pg_temp.ctx('admin.downloadRestrictedExport');
select throws_ok($$select command.admin_download_restricted_export(id,repeat('0',64)) from links$$,
  'P0001','RESTRICTED_EXPORT_SIGNATURE_INVALID','tampered link denied');
create temp table downloaded as select k,command.admin_download_restricted_export(id,signature) body from links;
select ok((select body->'records' @> '[{"action_code":"admin.reviewRecovery","reason_present":true}]'
  and body::text !~ 'Private|12025550902|evidence_refs|90900000' from downloaded where k='AUDIT'),
  'known action retained while arbitrary metadata, phone, CRM, evidence, reasons and ids are excluded');
select ok((select jsonb_array_length(body->'totals')>0 and not exists(select from jsonb_array_elements(body->'totals') r
  where r-array['metric','total']<>'{}' or jsonb_typeof(r->'total')<>'number') from downloaded where k='COUNTS'),
  'counts export contains only aggregate metrics');
select is((select count(*) from public.audit_events where action_code='admin.downloadRestrictedExport'),2::bigint,
  'only successful downloads produce download receipts');
update private.restricted_exports set issued_at=now()-interval '11 minutes',expires_at=now()-interval '1 minute'
  where id in (select id from links);
select throws_ok('select command.admin_download_restricted_export(id,signature) from links','P0001','RESTRICTED_EXPORT_EXPIRED',
  'expired links rejected');

select * from finish();
rollback;
