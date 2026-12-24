begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select has_extension('pgcrypto');
select has_extension('btree_gist');
select has_extension('pg_trgm');
select has_extension('unaccent');
select has_extension('pg_cron');

select is(public.ar_normalize('إِسْرَاء'), 'اسراء', 'strips Arabic marks and normalizes alif');
select is(public.ar_normalize('  مكياج  العروسة  '), 'مكياج العروسه', 'normalizes whitespace and taa marbuta');
select is(public.ar_normalize('أإآ ى ة ؤ ئ ء'), 'ااا ي ه و ي ء', 'normalizes letters and preserves standalone hamza');
select is(public.ar_normalize('١٢٣٤٥٦٧٨٩٠ ABC تـَ'), '1234567890 abc ت', 'normalizes digits, Latin case, tatweel and marks');
select is(public.ar_normalize(null), null::text, 'null remains null');
select ok((select provolatile = 'i' and proisstrict and not prosecdef and proconfig @> array['search_path=""'] from pg_proc where oid = 'public.ar_normalize(text)'::regprocedure), 'normalizer is immutable, strict, invoker, with empty search_path');
select ok(not has_schema_privilege('anon', 'command', 'usage') and not has_schema_privilege('authenticated', 'command', 'usage'), 'clients lack command schema usage');
select ok(not has_schema_privilege('anon', 'private', 'usage') and not has_schema_privilege('authenticated', 'private', 'usage'), 'clients lack private schema usage');
select ok(not has_schema_privilege('anon', 'authz', 'usage')
  and not has_schema_privilege('authenticated', 'authz', 'create')
  and has_schema_privilege('authenticated', 'authz', 'usage') = coalesce(
    has_function_privilege('authenticated', to_regprocedure('authz.auth_admin_can(text)'), 'execute'), false),
  'authenticated authz usage is paired with the caller-scoped RLS helper when installed');
select ok(has_schema_privilege('edge_command', 'command', 'usage') and not has_schema_privilege('edge_command', 'command', 'create'), 'edge role has only command schema usage');
select ok(not has_schema_privilege('edge_command', 'private', 'usage') and not has_schema_privilege('edge_command', 'authz', 'usage'), 'edge role lacks private and authz usage');
select ok((select not rolcanlogin and not rolinherit from pg_roles where rolname = 'edge_command'), 'edge role is NOLOGIN NOINHERIT');
with discovery as (
  select exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = 'search_catalog'
  ) as enabled
)
select ok(
  not exists (
    select 1 from pg_proc p,
      lateral aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) acl
    where p.oid = 'public.ar_normalize(text)'::regprocedure
      and acl.grantee = 0 and acl.privilege_type = 'EXECUTE'
  )
  and not has_function_privilege('edge_command', 'public.ar_normalize(text)', 'execute')
  and not has_function_privilege('service_role', 'public.ar_normalize(text)', 'execute')
  and has_function_privilege('anon', 'public.ar_normalize(text)', 'execute') = discovery.enabled
  and has_function_privilege('authenticated', 'public.ar_normalize(text)', 'execute') = discovery.enabled,
  'normalizer is granted only to discovery callers after search is installed'
) from discovery;
select ok(not has_function_privilege('anon', 'public.raise_command_error(text,text)', 'execute') and not has_function_privilege('authenticated', 'public.raise_command_error(text,text)', 'execute') and not has_function_privilege('edge_command', 'public.raise_command_error(text,text)', 'execute'), 'error helper is not directly executable by clients or edge role');
select ok(not (select prosecdef from pg_proc where oid = 'public.raise_command_error(text,text)'::regprocedure), 'error helper is security invoker');

create table public.m0_07_probe_table (id integer);
create sequence public.m0_07_probe_sequence;
create function public.m0_07_probe_function() returns integer language sql as 'select 1';
create table private.m0_07_probe_private (id integer);
create function command.m0_07_probe_internal() returns integer language sql as 'select 1';
select ok(not has_table_privilege('anon', 'public.m0_07_probe_table', 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER') and not has_table_privilege('authenticated', 'public.m0_07_probe_table', 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER'), 'new public tables do not grant client access');
select ok(not has_sequence_privilege('anon', 'public.m0_07_probe_sequence', 'USAGE, SELECT, UPDATE') and not has_sequence_privilege('authenticated', 'public.m0_07_probe_sequence', 'USAGE, SELECT, UPDATE'), 'new public sequences do not grant client access');
select ok(not has_function_privilege('anon', 'public.m0_07_probe_function()', 'execute') and not has_function_privilege('authenticated', 'public.m0_07_probe_function()', 'execute'), 'new public functions do not grant client execute');
select ok(not has_table_privilege('service_role', 'public.m0_07_probe_table', 'SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER') and not has_sequence_privilege('service_role', 'public.m0_07_probe_sequence', 'USAGE, SELECT, UPDATE') and not has_function_privilege('service_role', 'public.m0_07_probe_function()', 'execute'), 'new public objects do not grant service_role defaults');
select ok(not has_table_privilege('edge_command', 'private.m0_07_probe_private', 'select') and not has_function_privilege('edge_command', 'command.m0_07_probe_internal()', 'execute'), 'edge role cannot read private table or execute internal helper');
create function pg_temp.capture_error() returns text language plpgsql as $$
declare error_detail text; error_message text; error_state text;
begin
  perform public.raise_command_error('EXAMPLE_CODE', 'example.message');
  return 'did not raise';
exception when others then
  get stacked diagnostics error_state = returned_sqlstate, error_message = message_text, error_detail = pg_exception_detail;
  return error_state || '|' || error_message || '|' || error_detail;
end;
$$;
select is(pg_temp.capture_error(), 'P0001|example.message|EXAMPLE_CODE', 'error helper preserves SQLSTATE, message and detail');
select * from finish();
rollback;
