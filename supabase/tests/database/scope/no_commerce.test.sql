-- AT-63: Commerce exclusion verification (FR-SC01).
-- Verifies no tables, views, or materialized views in application schemas
-- match forbidden commerce entity names.
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select is(
  (
    select count(*)::integer
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname in ('public', 'private', 'command', 'authz')
      and c.relkind in ('r', 'p', 'v', 'm')
      and c.relname ~* '(^|[^a-z0-9])(shops?|carts?|checkouts?|sellers?|products?|orders?)([^a-z0-9]|$)'
  ),
  0,
  'AT-63 no commerce tables or views exist in application schemas'
);

select is(
  (
    select count(*)::integer
    from pg_namespace
    where nspname ~* '(^|[^a-z0-9])(shops?|carts?|checkouts?|sellers?|products?|orders?)([^a-z0-9]|$)'
  ),
  0,
  'AT-63 no commerce schemas exist'
);

select * from finish();
rollback;
