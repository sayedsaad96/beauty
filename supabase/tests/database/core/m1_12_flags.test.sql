begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();
insert into public.feature_flags (key, environment, enabled, stage, client_visible) values
 ('m1_12_probe', 'dev', true, 'P1', false),
 ('m1_12_probe', 'prod', false, 'P1', false);
select is(command._flag_enabled('m1_12_probe'), false, 'unconfigured installation fails closed');
insert into private.flag_installation (singleton, environment) values (true, 'dev');
select is(command._flag_enabled('m1_12_probe'), true, 'enabled flag uses installation environment');
select is(command._flag_enabled('missing'), false, 'unknown flag fails closed');
update private.flag_installation set environment = 'prod';
select is(command._flag_enabled('m1_12_probe'), false, 'other environment cannot enable flag');
select ok(not has_table_privilege('edge_command', 'private.flag_installation', 'UPDATE'), 'gateway cannot change installation environment');
select ok(not has_function_privilege('authenticated', 'command._flag_enabled(text)', 'EXECUTE'), 'client cannot execute private flag lookup');
-- A test-only command exercises the same SQL error contract as real commands.
create function pg_temp.gated_command() returns text language plpgsql as $$
begin
  if not command._flag_enabled('m1_12_probe') then
    perform public.raise_command_error('FEATURE_DISABLED', 'COMMAND_FEATURE_DISABLED');
  end if;
  return 'executed';
end;
$$;
create function pg_temp.gated_result() returns text language plpgsql as $$
begin
  return pg_temp.gated_command();
exception when others then
  return sqlerrm;
end;
$$;
select ok(position('FEATURE_DISABLED' in pg_temp.gated_result()) > 0, 'disabled command returns feature disabled');
update private.flag_installation set environment = 'dev';
select is(pg_temp.gated_result(), 'executed', 'enabled command executes');
update public.feature_flags set enabled = false where key = 'm1_12_probe' and environment = 'dev';
select ok(position('FEATURE_DISABLED' in pg_temp.gated_result()) > 0, 'server toggle immediately disables command');
select * from finish();
rollback;


