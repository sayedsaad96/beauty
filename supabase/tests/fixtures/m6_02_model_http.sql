do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The model integration fixture requires a local test database';
  end if;
end $$;

\ir ../../seed/config_defaults.sql
insert into private.flag_installation (environment) values ('dev') on conflict (singleton) do nothing;
insert into auth.users (id, phone, phone_confirmed_at) values
  ('60220000-0000-4000-8000-000000000001', '+12025550121', now()),
  ('60220000-0000-4000-8000-000000000002', '+12025550122', now());
insert into public.legal_documents (id, doc_type, version, locale, body_md, status, published_at)
values ('60220000-0000-4000-8000-000000000010', 'TERMS', 602, 'ar', 'Synthetic terms', 'PUBLISHED', now());
