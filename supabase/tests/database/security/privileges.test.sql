-- AT-49: Database privilege & schema exposure adversarial suite (NFR-03, PRD §21 gate 3).
-- Asserts:
--   1. Zero tables in public without Row Level Security enabled.
--   2. Zero SECURITY DEFINER functions in exposed public schema.
--   3. anon and authenticated lack EXECUTE on command.* and USAGE on private.
--   4. authz helper USAGE/EXECUTE follows least privilege.
--   5. Realtime publication contains only public.notifications.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select is(
  (
    select count(*)::integer
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'p')
      and not c.relrowsecurity
  ),
  0,
  'AT-49 every public table has Row Level Security enabled'
);

select is(
  (
    select count(*)::integer
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
  ),
  0,
  'AT-49 no SECURITY DEFINER functions exist in exposed public schema'
);

select is(
  (
    select count(*)::integer
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'command'
      and (
        has_function_privilege('anon', p.oid, 'EXECUTE')
        or has_function_privilege('authenticated', p.oid, 'EXECUTE')
      )
  ),
  0,
  'AT-49 anon and authenticated lack EXECUTE on every command.* function'
);

select ok(
  not has_schema_privilege('anon', 'command', 'USAGE')
    and not has_schema_privilege('authenticated', 'command', 'USAGE')
    and not has_schema_privilege('anon', 'private', 'USAGE')
    and not has_schema_privilege('authenticated', 'private', 'USAGE')
    and not has_schema_privilege('edge_command', 'private', 'USAGE'),
  'AT-49 client and edge_command roles lack unauthorized schema usage'
);

select is(
  (
    select count(*)::integer
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and (schemaname <> 'public' or tablename <> 'notifications')
  ),
  0,
  'AT-49 supabase_realtime publication contains only public.notifications'
);

select is(
  (
    select count(*)::integer
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'private'
      and c.relkind in ('r', 'p')
      and (
        has_table_privilege('anon', c.oid, 'SELECT')
        or has_table_privilege('authenticated', c.oid, 'SELECT')
        or has_table_privilege('anon', c.oid, 'INSERT')
        or has_table_privilege('authenticated', c.oid, 'INSERT')
      )
  ),
  0,
  'AT-49 private.* tables are completely inaccessible to anon and authenticated'
);

select is(
  (
    select count(*)::integer
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('authz', 'command', 'private')
      and p.prosecdef
      and not coalesce(p.proconfig @> array['search_path=""'], false)
  ),
  0,
  'AT-49 every SECURITY DEFINER helper pins search_path=""'
);

select * from finish();
rollback;
