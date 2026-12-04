-- Shared extensions live outside the exposed application schema.
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists btree_gist with schema extensions;
create extension if not exists pg_trgm with schema extensions;
create extension if not exists unaccent with schema extensions;
-- pg_cron is non-relocatable and requires its native schema.
create extension if not exists pg_cron with schema pg_catalog;

create schema if not exists command;
create schema if not exists private;
create schema if not exists authz;
revoke all on schema command, private, authz from public, anon, authenticated;

create role edge_command nologin noinherit;
grant usage on schema command to edge_command;

-- Default privileges belong to the migration creator (postgres). PostgreSQL's
-- built-in PUBLIC EXECUTE default must be revoked globally for new functions;
-- a per-schema revoke cannot override a global grant.
alter default privileges for role postgres revoke execute on functions from public;
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated, service_role;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated, service_role;
alter default privileges for role postgres in schema public revoke execute on functions from anon, authenticated, service_role;
alter default privileges for role postgres in schema command revoke execute on functions from anon, authenticated, service_role, edge_command;
alter default privileges for role postgres in schema private revoke execute on functions from anon, authenticated, service_role, edge_command;
alter default privileges for role postgres in schema authz revoke execute on functions from anon, authenticated, service_role, edge_command;

create function public.ar_normalize(value text)
returns text
language sql
immutable
strict
security invoker
set search_path = ''
as $$
  select pg_catalog.btrim(
    pg_catalog.regexp_replace(
      pg_catalog.lower(
        pg_catalog.translate(
          pg_catalog.regexp_replace(value, U&'[\0640\064B-\065F\0670\06D6-\06ED]', '', 'g'),
          'أإآىةؤئ٠١٢٣٤٥٦٧٨٩',
          'ااايهوي0123456789'
        )
      ),
      '[[:space:]]+', ' ', 'g'
    )
  );
$$;
revoke all on function public.ar_normalize(text) from public, anon, authenticated, service_role, edge_command;

create function public.raise_command_error(code text, message_key text)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  raise exception using errcode = 'P0001', message = message_key, detail = code;
end;
$$;
revoke all on function public.raise_command_error(text, text) from public, anon, authenticated, service_role, edge_command;
