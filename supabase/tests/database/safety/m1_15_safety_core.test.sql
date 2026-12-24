begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
create function pg_temp.safety_probe(client_role name, statement text, out result_state text, out result_value text)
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
select has_table('public', 'content_reports', 'content reports exist');
select has_table('public', 'moderation_cases', 'moderation cases exist');
select has_view('public', 'v_my_reports', 'reporter status view exists');
select has_view('public', 'v_my_moderation_decisions', 'subject decisions view exists');
insert into auth.users (id, phone, raw_user_meta_data) values
 ('11500000-0000-4000-8000-000000000001', null, '{}'),
 ('11500000-0000-4000-8000-000000000002', null, '{}'),
 ('11500000-0000-4000-8000-000000000003', null, '{}'),
 ('11500000-0000-4000-8000-000000000004', null, '{}');
insert into public.admin_staff_memberships (user_id, staff_role, status) values
 ('11500000-0000-4000-8000-000000000003', 'TRUST_SAFETY', 'ACTIVE');
insert into public.moderation_cases (id, case_code, category, severity, target_type, target_id, subject_user_id, case_status, decision_code, decision_reason) values
 ('11500000-0000-4000-8000-000000000101', 'CASE-1', 'REPORT', 'HIGH', 'USER', '11500000-0000-4000-8000-000000000002', '11500000-0000-4000-8000-000000000002', 'DECIDED', 'WARNING', 'Decision reason'),
 ('11500000-0000-4000-8000-000000000102', 'CASE-2', 'REPORT', 'NORMAL', 'USER', '11500000-0000-4000-8000-000000000004', '11500000-0000-4000-8000-000000000004', 'IN_REVIEW', null, null);
insert into public.content_reports (id, reporter_user_id, target_type, target_id, reason_code, note, moderation_case_id) values
 ('11500000-0000-4000-8000-000000000201', '11500000-0000-4000-8000-000000000001', 'USER', '11500000-0000-4000-8000-000000000002', 'ABUSE', 'private reporter note', '11500000-0000-4000-8000-000000000101'),
 ('11500000-0000-4000-8000-000000000202', '11500000-0000-4000-8000-000000000004', 'USER', '11500000-0000-4000-8000-000000000002', 'ABUSE', 'other private note', null);
set local request.jwt.claim.sub = '11500000-0000-4000-8000-000000000001';
set local request.jwt.claims = '{"sub":"11500000-0000-4000-8000-000000000001","role":"authenticated","aal":"aal1"}';
select is((select result_value from pg_temp.safety_probe('authenticated', $$select count(*) from public.v_my_reports$$)), '1', 'reporter sees only own report');
select is((select result_value from pg_temp.safety_probe('authenticated', $$select report_status from public.v_my_reports$$)), 'SUBMITTED', 'reporter sees report status');
select is((select result_state from pg_temp.safety_probe('authenticated', $$select note from public.content_reports$$)), '42501', 'reporter cannot read report notes directly');
select is((select result_state from pg_temp.safety_probe('authenticated', $$select reporter_user_id from public.content_reports$$)), '42501', 'reporter cannot read reporter identities directly');
select is((select result_state from pg_temp.safety_probe('authenticated', $$update public.content_reports set report_status = 'CLOSED'$$)), '42501', 'reporter cannot mutate reports');
select is((select result_value from pg_temp.safety_probe('authenticated', $$select count(*) from public.v_my_moderation_decisions$$)), '0', 'reporter does not see subject decisions');
set local request.jwt.claim.sub = '11500000-0000-4000-8000-000000000002';
set local request.jwt.claims = '{"sub":"11500000-0000-4000-8000-000000000002","role":"authenticated","aal":"aal1"}';
select is((select result_value from pg_temp.safety_probe('authenticated', $$select decision_code from public.v_my_moderation_decisions$$)), 'WARNING', 'subject sees own finalized decision');
select is((select result_state from pg_temp.safety_probe('authenticated', $$select assigned_to from public.moderation_cases$$)), '42501', 'subject cannot read internal assignment');
set local request.jwt.claim.sub = '11500000-0000-4000-8000-000000000003';
set local request.jwt.claims = '{"sub":"11500000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal1"}';
select is((select result_value from pg_temp.safety_probe('authenticated', $$select count(*) from public.v_admin_content_reports$$)), '0', 'aal1 staff cannot read report queue');
set local request.jwt.claims = '{"sub":"11500000-0000-4000-8000-000000000003","role":"authenticated","aal":"aal2"}';
select is((select result_value from pg_temp.safety_probe('authenticated', $$select count(*) from public.v_admin_content_reports$$)), '2', 'authorized staff can read reports');
update public.admin_permission_grants set revoked_at = now()
where user_id='11500000-0000-4000-8000-000000000003' and permission='SENSITIVE_REVEAL';
select is((select result_value from pg_temp.safety_probe('authenticated', $$select count(reporter_user_id) from public.v_admin_content_reports$$)),
  '0','moderation permission alone masks reporter identities');
update public.admin_permission_grants set revoked_at = null
where user_id='11500000-0000-4000-8000-000000000003' and permission='SENSITIVE_REVEAL';
select is((select result_value from pg_temp.safety_probe('authenticated', $$select count(*) from public.v_admin_moderation_cases$$)), '2', 'authorized staff can read cases');
update public.admin_permission_grants set revoked_at = now() where user_id = '11500000-0000-4000-8000-000000000003' and permission = 'MODERATION_DECIDE';
select is((select result_value from pg_temp.safety_probe('authenticated', $$select count(*) from public.v_admin_content_reports$$)), '0', 'revoked moderation grant removes access');
select isnt((select result_state from pg_temp.safety_probe('anon', $$select * from public.v_my_reports$$)), '00000', 'anonymous role cannot read reports');
select is((select enum_range(null::public.moderation_category)::text), '{FIRST_CASTING_REVIEW,BRAND_TRUST_REVIEW,REPORT,RIGHTS,IMPERSONATION,PRIVACY,HOME_VISIT_SAFETY,APPEAL,OWNERSHIP_RECOVERY}', 'moderation categories match dictionary');
select is((select enum_range(null::public.severity)::text), '{CRITICAL,HIGH,MEDIUM,NORMAL}', 'severity values match dictionary');
select ok(not has_table_privilege('authenticated', 'public.content_reports', 'select'), 'authenticated cannot bypass report projection');
select ok(not has_table_privilege('authenticated', 'public.moderation_cases', 'select'), 'authenticated cannot bypass decision projection');
select ok((select reloptions @> array['security_invoker=true'] from pg_class where oid = 'public.v_my_reports'::regclass), 'report view uses invoker security');
select ok((select reloptions @> array['security_invoker=true'] from pg_class where oid = 'public.v_my_moderation_decisions'::regclass), 'decision view uses invoker security');
set local request.jwt.claim.sub = '11500000-0000-4000-8000-000000000004';
set local request.jwt.claims = '{"sub":"11500000-0000-4000-8000-000000000004","role":"authenticated","aal":"aal1"}';
select is((select result_value from pg_temp.safety_probe('authenticated', $$select count(*) from public.v_my_moderation_decisions$$)), '0', 'subject cannot see undecided case');
select * from finish();
rollback;

