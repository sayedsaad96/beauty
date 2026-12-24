begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

-- Run probes as real client roles while retaining pgTAP's privileges.
create function pg_temp.admin_probe(client_role name, statement text,
  out result_state text, out result_value text)
language plpgsql as $$
declare original_role name := current_user;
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

insert into auth.users (id, phone, raw_user_meta_data) values
 ('10500000-0000-4000-8000-000000000001', null, '{}'),
 ('10500000-0000-4000-8000-000000000002', null, '{}'),
 ('10500000-0000-4000-8000-000000000003', null, '{"role":"OWNER_SUPERADMIN","is_admin":true,"permissions":["AUDIT_READ"]}'),
 ('10500000-0000-4000-8000-000000000004', null, '{}');
insert into public.admin_staff_memberships (user_id, staff_role, status, created_by) values
 ('10500000-0000-4000-8000-000000000001', 'OWNER_SUPERADMIN', 'ACTIVE', null),
 ('10500000-0000-4000-8000-000000000002', 'TRUST_SAFETY', 'ACTIVE', '10500000-0000-4000-8000-000000000001'),
 ('10500000-0000-4000-8000-000000000004', 'OWNER_SUPERADMIN', 'ACTIVE', null);
insert into public.audit_events (request_id, actor_kind, action_code, target_type, target_id)
values ('10500000-0000-4000-8000-000000000101', 'SYSTEM', 'm105-test', 'TEST', '10500000-0000-4000-8000-000000000101');

select is((select count(*) from public.admin_permission_grants where user_id = '10500000-0000-4000-8000-000000000002' and revoked_at is null and permission in ('MODERATION_DECIDE', 'CASTING_REVIEW', 'ACCOUNT_RESTRICT', 'AUDIT_READ', 'RECOVERY_REVIEW')), 5::bigint, 'trust safety receives all five default grants');
-- A privileged fixture simulates a stale or misconfigured owner-only grant.
insert into public.admin_permission_grants (user_id, permission, granted_by)
values ('10500000-0000-4000-8000-000000000002', 'GRANTS_MANAGE', '10500000-0000-4000-8000-000000000001');
select is(enum_range(null::public.admin_staff_role)::text,
  '{OWNER_SUPERADMIN,TRUST_SAFETY}', 'the staff enum contains only V1 roles');

set local request.jwt.claim.sub = '10500000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"10500000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal1"}';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('AUDIT_READ')$$)), 'false', 'AT-57 owner at aal1 is denied');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select jsonb_array_length(public.admin_audit_search(p_action=>'m105-test'))$$)), '0', 'owner at aal1 cannot read audit');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select count(*) from public.v_admin_me$$)), '0', 'owner at aal1 cannot read the staff projection');
set local request.jwt.claims = '{"sub":"10500000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2"}';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('STAFF_MANAGE')$$)), 'true', 'owner at aal2 has implicit permissions');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('UNKNOWN_PERMISSION')$$)), 'false', 'implicit authority covers only known permissions');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select jsonb_array_length(public.admin_audit_search(p_action=>'m105-test'))$$)), '1', 'owner at aal2 can read audit');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select role from public.v_admin_me$$)), 'OWNER_SUPERADMIN', 'admin view identifies the current owner');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select aal from public.v_admin_me$$)), 'aal2', 'admin view reports verified assurance');

set local request.jwt.claim.sub = '10500000-0000-4000-8000-000000000002';
set local request.jwt.claims = '{"sub":"10500000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal2"}';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('AUDIT_READ')$$)), 'true', 'trust safety can use a default grant');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('GRANTS_MANAGE')$$)), 'false', 'trust safety cannot manage grants');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('SENSITIVE_REVEAL')$$)), 'false', 'sensitive reveal is not granted by default');
insert into public.admin_permission_grants (user_id, permission, granted_by)
values ('10500000-0000-4000-8000-000000000002', 'SENSITIVE_REVEAL', '10500000-0000-4000-8000-000000000001');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('SENSITIVE_REVEAL')$$)), 'true', 'a specific grant authorizes sensitive reveal');
select set_config('beauty.command_context', jsonb_build_object('principal_kind', 'authenticated', 'actor_id', '10500000-0000-4000-8000-000000000002', 'aal', 'aal2', 'scope', 'admin.test', 'transaction_id', pg_current_xact_id()::text)::text, true);
select throws_ok($$select command._require_admin('admin.test', 'GRANTS_MANAGE')$$, 'P0001', null, 'command helper denies owner-only grant for trust safety');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select 'AUDIT_READ' = any(permissions) from public.v_admin_me$$)), 'true', 'admin view includes effective grants');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select jsonb_array_length(public.admin_audit_search(p_action=>'m105-test'))$$)), '1', 'audit grant permits audit read');
update public.admin_permission_grants set revoked_at = now() where user_id = '10500000-0000-4000-8000-000000000002' and permission = 'AUDIT_READ';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('AUDIT_READ')$$)), 'false', 'grant revocation takes effect without a new JWT');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select jsonb_array_length(public.admin_audit_search(p_action=>'m105-test'))$$)), '0', 'revoked grant removes audit access');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select 'AUDIT_READ' = any(permissions) from public.v_admin_me$$)), 'false', 'admin view removes revoked permission');
select set_config('beauty.command_context', jsonb_build_object('principal_kind', 'authenticated', 'actor_id', '10500000-0000-4000-8000-000000000002', 'aal', 'aal2', 'scope', 'admin.test', 'transaction_id', pg_current_xact_id()::text)::text, true);
select throws_ok($$select command._require_admin('admin.test', 'AUDIT_READ')$$, 'P0001', null, 'command helper rechecks revoked grants');
update public.admin_staff_memberships set status = 'SUSPENDED' where user_id = '10500000-0000-4000-8000-000000000002';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('MODERATION_DECIDE')$$)), 'false', 'suspension immediately removes grant authority');
update public.admin_staff_memberships set status = 'REVOKED' where user_id = '10500000-0000-4000-8000-000000000002';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('MODERATION_DECIDE')$$)), 'false', 'revoked staff cannot authorize');

set local request.jwt.claim.sub = '10500000-0000-4000-8000-000000000003';
set local request.jwt.claims = '{"sub":"10500000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal2","user_metadata":{"role":"OWNER_SUPERADMIN","is_admin":true},"app_metadata":{"role":"OWNER_SUPERADMIN","permissions":["AUDIT_READ"]}}';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('AUDIT_READ')$$)), 'false', 'metadata and JWT claims cannot promote a non-staff user');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select count(*) from public.v_admin_me$$)), '0', 'non-staff receives no admin view row');
select is((select result_value from pg_temp.admin_probe('authenticated', $$select jsonb_array_length(public.admin_audit_search(p_action=>'m105-test'))$$)), '0', 'metadata spoof cannot read audit');
select is((select result_state from pg_temp.admin_probe('authenticated', $$insert into public.admin_staff_memberships (user_id, staff_role, status) values ('10500000-0000-4000-8000-000000000003', 'OWNER_SUPERADMIN', 'ACTIVE') returning user_id$$)), '42501', 'client cannot self-promote with raw membership write');
select is((select result_state from pg_temp.admin_probe('authenticated', $$insert into public.admin_permission_grants (user_id, permission) values ('10500000-0000-4000-8000-000000000002', 'AUDIT_READ') returning id$$)), '42501', 'client cannot insert permissions for an existing staff member');
select is((select result_state from pg_temp.admin_probe('authenticated', $$select count(*) from public.admin_staff_memberships$$)), '42501', 'authenticated role cannot read the raw staff table');
select is((select result_state from pg_temp.admin_probe('authenticated', $$select count(*) from public.admin_permission_grants$$)), '42501', 'authenticated role cannot read the raw grants table');
select ok(not has_function_privilege('anon', 'command._require_admin(text,text,boolean)', 'execute') and not has_function_privilege('authenticated', 'command._require_admin(text,text,boolean)', 'execute') and not has_function_privilege('edge_command', 'command._require_admin(text,text,boolean)', 'execute'), 'internal admin helper is not executable by clients or edge');

-- A role transition supplies the same default grants as a new membership.
update public.admin_staff_memberships set staff_role = 'TRUST_SAFETY' where user_id = '10500000-0000-4000-8000-000000000004';
select is((select count(*) from public.admin_permission_grants where user_id = '10500000-0000-4000-8000-000000000004' and revoked_at is null and permission in ('MODERATION_DECIDE', 'CASTING_REVIEW', 'ACCOUNT_RESTRICT', 'AUDIT_READ', 'RECOVERY_REVIEW')), 5::bigint, 'transition to trust safety installs default grants');

set local request.jwt.claim.sub = '10500000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"10500000-0000-4000-8000-000000000001","role":"anon","aal":"aal2"}';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('AUDIT_READ')$$)), 'false', 'anonymous JWT cannot use an owner subject');
set local request.jwt.claims = '{"sub":"10500000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal2","is_anonymous":true}';
select is((select result_value from pg_temp.admin_probe('authenticated', $$select authz.auth_admin_can('AUDIT_READ')$$)), 'false', 'an anonymous Auth account cannot use aal2 claims');
select ok((select result_state <> '00000' or result_value = 'false' from pg_temp.admin_probe('anon', $$select authz.auth_admin_can('AUDIT_READ')$$)), 'anonymous role cannot use an owner subject');
select isnt((select result_state from pg_temp.admin_probe('anon', $$select * from public.audit_events$$)), '00000', 'anonymous role cannot read audit');

-- Commands derive authority from transaction context, not JWT claims.
select set_config('beauty.command_context', jsonb_build_object('principal_kind', 'authenticated', 'actor_id', '10500000-0000-4000-8000-000000000001', 'aal', 'aal2', 'scope', 'admin.test', 'transaction_id', pg_current_xact_id()::text)::text, true);
select is(command._require_admin('admin.test', 'STAFF_MANAGE')::text, '10500000-0000-4000-8000-000000000001', 'command helper accepts verified owner context');
select throws_ok($$select command._require_admin('admin.test', 'STAFF_MANAGE', true)$$, 'P0001', 'RECENT_MFA_REQUIRED', 'sensitive actions require a verified MFA time');
select set_config('beauty.command_context', (current_setting('beauty.command_context')::jsonb ||
  jsonb_build_object('verified_mfa_time', clock_timestamp() - interval '6 minutes'))::text, true);
select throws_ok($$select command._require_admin('admin.test', 'STAFF_MANAGE', true)$$, 'P0001', 'RECENT_MFA_REQUIRED', 'expired MFA fails the sensitive action check');
select set_config('beauty.command_context', (current_setting('beauty.command_context')::jsonb ||
  jsonb_build_object('verified_mfa_time', clock_timestamp() + interval '1 minute'))::text, true);
select throws_ok($$select command._require_admin('admin.test', 'STAFF_MANAGE', true)$$, 'P0001', 'RECENT_MFA_REQUIRED', 'a future MFA time does not authorize the action');
select set_config('beauty.command_context', (current_setting('beauty.command_context')::jsonb ||
  jsonb_build_object('verified_mfa_time', clock_timestamp() - interval '1 minute'))::text, true);
select is(command._require_admin('admin.test', 'STAFF_MANAGE', true)::text,
  '10500000-0000-4000-8000-000000000001', 'recent MFA authorizes a sensitive action');
select set_config('beauty.command_context', jsonb_build_object('principal_kind', 'authenticated', 'actor_id', '10500000-0000-4000-8000-000000000001', 'aal', 'aal1', 'scope', 'admin.test', 'transaction_id', pg_current_xact_id()::text)::text, true);
select throws_ok($$select command._require_admin('admin.test', 'STAFF_MANAGE')$$, 'P0001', null, 'command helper denies aal1');
select set_config('beauty.command_context', jsonb_build_object('principal_kind', 'authenticated', 'actor_id', '10500000-0000-4000-8000-000000000001', 'aal', 'aal2', 'scope', 'other', 'transaction_id', pg_current_xact_id()::text)::text, true);
select throws_ok($$select command._require_admin('admin.test', 'STAFF_MANAGE')$$, 'P0001', null, 'command helper denies mismatched scope');
select set_config('beauty.command_context', jsonb_build_object('principal_kind', 'authenticated', 'actor_id', '10500000-0000-4000-8000-000000000001', 'aal', 'aal2', 'scope', 'admin.test', 'transaction_id', '0')::text, true);
select throws_ok($$select command._require_admin('admin.test', 'STAFF_MANAGE')$$, 'P0001', null, 'command helper denies stale context');
select set_config('beauty.command_context', jsonb_build_object('principal_kind', 'authenticated', 'actor_id', '10500000-0000-4000-8000-000000000002', 'aal', 'aal2', 'scope', 'admin.test', 'transaction_id', pg_current_xact_id()::text)::text, true);
select throws_ok($$select command._require_admin('admin.test', 'MODERATION_DECIDE')$$, 'P0001', null, 'command helper rechecks revoked staff');
select set_config('beauty.command_context', '', true);
select throws_ok($$select command._require_admin('admin.test', 'AUDIT_READ')$$, 'P0001', null, 'JWT cannot substitute for command context');

select * from finish();
rollback;
