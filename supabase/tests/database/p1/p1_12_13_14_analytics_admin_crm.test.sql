-- P1-12, P1-13, P1-14 pgTAP verification (AT-15, AT-34, AT-60, AT-61 P1 parts).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select is(
  (select count(*)::integer from public.feature_flags
   where key in ('advanced_analytics', 'p1_admin_roles_sso', 'crm_bulk_import')
     and enabled = true),
  0,
  'AT-15 AT-34 AT-60 AT-61 analytics/admin/CRM P1 flags default OFF across all environments'
);

select has_table('public', 'p1_admin_role_capabilities', 'AT-60 p1_admin_role_capabilities table exists');
select has_table('public', 'admin_action_requests', 'AT-60 admin_action_requests dual-approval table exists');
select has_table('public', 'crm_import_batches', 'AT-15 crm_import_batches table exists');
select has_table('public', 'crm_account_link_requests', 'AT-34 crm_account_link_requests table exists');

select is(
  (select count(*)::integer from public.p1_admin_role_capabilities
   where permission_code in ('STAFF_MANAGE', 'SENSITIVE_REVEAL')),
  0,
  'AT-60 extended P1 admin roles never receive STAFF_MANAGE or SENSITIVE_REVEAL by default'
);

select is(
  (select count(*)::integer from pg_class
   where oid in (
     'public.p1_admin_role_capabilities'::regclass,
     'public.admin_action_requests'::regclass,
     'public.crm_import_batches'::regclass,
     'public.crm_account_link_requests'::regclass
   ) and not relrowsecurity),
  0,
  'AT-15 AT-34 AT-60 all analytics/admin/CRM P1 tables enforce RLS'
);

select has_function('command', 'admin_request_dual_action', array['jsonb'], 'AT-60 dual approval request command exists');
select has_function('command', 'admin_approve_dual_action', array['jsonb'], 'AT-60 dual approval confirm command exists');
select has_function('command', 'p1_import_crm_batch', array['jsonb'], 'AT-15 CRM bulk import command exists');
select has_function('command', 'p1_confirm_crm_account_link', array['jsonb'], 'AT-34 CRM consent link command exists');

select * from finish();
rollback;
