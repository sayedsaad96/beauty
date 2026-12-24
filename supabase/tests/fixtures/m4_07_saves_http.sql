do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The saves integration fixture requires a local test database';
  end if;
end $$;

insert into auth.users (id) values
  ('47000000-0000-4000-8000-000000000001'),
  ('47000000-0000-4000-8000-000000000002');
insert into public.brands (id, brand_type, name, slug, brand_status, published_at)
values ('47000000-0000-4000-8000-000000000011', 'BEAUTY_CENTER', 'Save integration brand', 'local-save-brand', 'PUBLISHED', now());
