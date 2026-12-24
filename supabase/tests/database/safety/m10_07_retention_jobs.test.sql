-- AT-34, AT-36: Privacy retention, address blanking, deletion anonymization, and
-- export assembly authorization tests.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select ok(
  exists (
    select 1 from public.app_config
    where key = 'home_address_retention_days' and not client_visible
  ),
  'AT-34 home_address_retention_days config exists and is server-only'
);

select ok(
  exists (
    select 1 from public.app_config
    where key = 'account_deletion_grace_days' and not client_visible
  ),
  'AT-34 account_deletion_grace_days config exists and is server-only'
);

select ok(
  not has_function_privilege('anon', 'command.blank_expired_home_addresses()', 'execute')
    and not has_function_privilege('authenticated', 'command.blank_expired_home_addresses()', 'execute')
    and has_function_privilege('edge_command', 'command.blank_expired_home_addresses()', 'execute'),
  'AT-34 blank_expired_home_addresses is restricted to edge_command'
);

select ok(
  not has_function_privilege('anon', 'command.process_pending_deletions()', 'execute')
    and not has_function_privilege('authenticated', 'command.process_pending_deletions()', 'execute')
    and has_function_privilege('edge_command', 'command.process_pending_deletions()', 'execute'),
  'AT-34 process_pending_deletions is restricted to edge_command'
);

select ok(
  not has_function_privilege('anon', 'command.assemble_export_package(uuid)', 'execute')
    and not has_function_privilege('authenticated', 'command.assemble_export_package(uuid)', 'execute')
    and has_function_privilege('edge_command', 'command.assemble_export_package(uuid)', 'execute'),
  'AT-34 assemble_export_package is restricted to edge_command'
);

-- Verification selfies / media never enter any public storage bucket (AT-36).
select is(
  (
    select count(*)::integer
    from storage.buckets
    where id ilike '%verif%' or id ilike '%selfie%' or id ilike '%liveness%'
  ),
  0,
  'AT-36 no verification or selfie storage bucket exists in platform storage'
);

-- Calling retention jobs without dispatch context must fail closed.
select throws_ok(
  $$ select command.blank_expired_home_addresses(); $$,
  null,
  null,
  'AT-34 blank_expired_home_addresses fails closed without jobs.dispatch context'
);

select throws_ok(
  $$ select command.process_pending_deletions(); $$,
  null,
  null,
  'AT-34 process_pending_deletions fails closed without jobs.dispatch context'
);

select * from finish();
rollback;
