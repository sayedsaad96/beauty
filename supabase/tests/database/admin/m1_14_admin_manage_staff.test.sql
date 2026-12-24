begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
select has_function('command', 'admin_manage_staff', array['jsonb'], 'staff management command exists');
create function pg_temp.ctx(actor uuid, aal text, mfa timestamptz) returns text language sql as $$
  select set_config('beauty.command_context', jsonb_build_object('principal_kind','authenticated',
    'actor_id',actor,'aal',aal,'scope','admin.manageStaff','transaction_id',pg_current_xact_id()::text,
    'verified_mfa_time',case when mfa is null then null else to_char(mfa at time zone 'UTC','YYYY-MM-DD"T"HH24:MI:SS"Z"') end)::text,true)
$$;
create function pg_temp.req(target uuid, key uuid, payload jsonb, expected integer default null)
returns jsonb language sql as $$ select jsonb_build_object('command','admin.manageStaff','request_id',key,
  'idempotency_key',key,'aggregate_id',target,'expected_version',expected,'payload',payload) $$;
insert into auth.users(id,raw_user_meta_data) values
 ('11400000-0000-4000-8000-000000000001','{}'),
 ('11400000-0000-4000-8000-000000000002','{}'),
 ('11400000-0000-4000-8000-000000000003','{}');
insert into public.admin_staff_memberships(user_id,staff_role,status) values
 ('11400000-0000-4000-8000-000000000001','OWNER_SUPERADMIN','ACTIVE'),
 ('11400000-0000-4000-8000-000000000002','OWNER_SUPERADMIN','ACTIVE'),
 ('11400000-0000-4000-8000-000000000003','TRUST_SAFETY','ACTIVE');
select pg_temp.ctx('11400000-0000-4000-8000-000000000001','aal2',now());
create temp table first_response as select command.admin_manage_staff(pg_temp.req(
 '11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000101',
 '{"action":"grantPermission","reason_code":"SUPPORT","permission":"SENSITIVE_REVEAL"}')) as response;
select ok(exists(select 1 from public.admin_permission_grants where user_id='11400000-0000-4000-8000-000000000003' and permission='SENSITIVE_REVEAL' and revoked_at is null), 'owner can explicitly grant sensitive reveal');
select is(command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000101','{"action":"grantPermission","reason_code":"SUPPORT","permission":"SENSITIVE_REVEAL"}')), (select response from first_response), 'replay returns stored result');
select is((select count(*) from public.audit_events where request_id='11400000-0000-4000-8000-000000000101'),1::bigint,'replay does not duplicate audit');
select is((select reason_code from public.audit_events where request_id='11400000-0000-4000-8000-000000000101'),'SUPPORT','audit records required reason');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000101','{"action":"revokePermission","reason_code":"SUPPORT","permission":"SENSITIVE_REVEAL"}'))$$,'P0001','IDEMPOTENCY_KEY_REUSED','idempotency key rejects changed request');
select lives_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000102','{"action":"revokePermission","reason_code":"REVIEW","permission":"SENSITIVE_REVEAL"}'))$$,'owner can revoke allowed permission');
select ok(not exists(select 1 from public.admin_permission_grants where user_id='11400000-0000-4000-8000-000000000003' and permission='SENSITIVE_REVEAL' and revoked_at is null),'revocation removes active permission');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000103','{"action":"grantPermission","reason_code":"X","permission":"STAFF_MANAGE"}'))$$,'P0001','INVALID_STAFF_PERMISSION','owner-only permission cannot be delegated');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000104','{"action":"suspend","reason_code":" "}'))$$,'P0001','INVALID_STAFF_ACTION','blank reason rejected');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000105','{"action":"suspend","reason_code":"X"}',1))$$,'P0001','VERSION_CONFLICT','stale expected version is rejected');
insert into public.account_restrictions(subject_type,subject_id,scope,reason_code) values ('USER','11400000-0000-4000-8000-000000000002','ACCOUNT','TEST');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000001','11400000-0000-4000-8000-000000000115','{"action":"suspend","reason_code":"ROTATION"}'))$$,'P0001','LAST_OWNER_REQUIRED','restricted owner is not an effective successor');
delete from public.account_restrictions where subject_id='11400000-0000-4000-8000-000000000002';
select lives_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000002','11400000-0000-4000-8000-000000000106','{"action":"setRole","reason_code":"ROTATION","staff_role":"TRUST_SAFETY"}'))$$,'owner can demote a second owner');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000001','11400000-0000-4000-8000-000000000107','{"action":"suspend","reason_code":"ROTATION"}'))$$,'P0001','LAST_OWNER_REQUIRED','last owner cannot be suspended');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000001','11400000-0000-4000-8000-000000000108','{"action":"setRole","reason_code":"ROTATION","staff_role":"TRUST_SAFETY"}'))$$,'P0001','LAST_OWNER_REQUIRED','last owner cannot be demoted');
select lives_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000109','{"action":"suspend","reason_code":"INVESTIGATION"}'))$$,'owner may suspend trust safety');
select is((select status from public.admin_staff_memberships where user_id='11400000-0000-4000-8000-000000000003'),'SUSPENDED','suspension persists');
select pg_temp.ctx('11400000-0000-4000-8000-000000000002','aal2',now());
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000110','{"action":"suspend","reason_code":"X"}'))$$,'P0001','ADMIN_PERMISSION_REQUIRED','trust safety cannot manage staff');
select pg_temp.ctx('11400000-0000-4000-8000-000000000001','aal1',null);
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000111','{"action":"suspend","reason_code":"X"}'))$$,'P0001','MFA_REQUIRED','aal1 is rejected');
select pg_temp.ctx('11400000-0000-4000-8000-000000000001','aal2',now()-interval '6 minutes');
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000112','{"action":"suspend","reason_code":"X"}'))$$,'P0001','RECENT_MFA_REQUIRED','expired MFA is rejected');
select ok(not has_function_privilege('authenticated','command.admin_manage_staff(jsonb)','execute') and not has_function_privilege('anon','command.admin_manage_staff(jsonb)','execute') and has_function_privilege('edge_command','command.admin_manage_staff(jsonb)','execute'),'only Edge can execute entry point');
select pg_temp.ctx('11400000-0000-4000-8000-000000000001','aal2',now());
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000113','{"action":"suspend","reason_code":"personal information"}'))$$,'P0001','INVALID_STAFF_ACTION','reason code rejects free text');
update public.admin_staff_memberships set status='REVOKED' where user_id='11400000-0000-4000-8000-000000000003';
select throws_ok($$select command.admin_manage_staff(pg_temp.req('11400000-0000-4000-8000-000000000003','11400000-0000-4000-8000-000000000114','{"action":"suspend","reason_code":"REVIEW"}'))$$,'P0001','STAFF_REVOKED','revoked staff cannot be changed into suspended');
select * from finish();
rollback;



