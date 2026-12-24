do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'Settings fixtures require a disposable local database';
  end if;
end;
$$;

insert into private.flag_installation(environment) values ('dev');
insert into public.feature_flags(id,key,environment,enabled,stage,client_visible) values
  ('91100000-0000-4000-8000-000000000120','model_registration_enabled','dev',true,'P0_CONFIG',true),
  ('91100000-0000-4000-8000-000000000121','PAID_SUBSCRIPTIONS','dev',false,'BILLING_GATED',true),
  ('91100000-0000-4000-8000-000000000122','model_registration_enabled','staging',true,'P0_CONFIG',true);
\ir ../../seed/config_defaults.sql
