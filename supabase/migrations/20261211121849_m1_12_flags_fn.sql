-- Set exactly once for each installation by a database operator before enabling
-- gated commands. An absent installation row deliberately disables all flags.
create table private.flag_installation (
  singleton boolean primary key default true check (singleton),
  environment text not null check (environment in ('dev', 'staging', 'prod'))
);
revoke all on private.flag_installation from public, anon, authenticated, service_role, edge_command;

create function command._flag_enabled(flag_key text)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select coalesce((
    select f.enabled
    from private.flag_installation i
    join public.feature_flags f on f.environment = i.environment
    where i.singleton and f.key = flag_key
  ), false);
$$;
revoke all on function command._flag_enabled(text) from public, anon, authenticated, service_role, edge_command;
