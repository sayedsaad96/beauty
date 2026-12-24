do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The share integration fixture requires a local test database';
  end if;
end $$;

insert into auth.users (id) values ('21000000-0000-4000-8000-000000000001');
insert into public.brands (id, brand_type, name, slug, brand_status, published_at)
values ('21000000-0000-4000-8000-000000000011', 'BEAUTY_CENTER', 'Share integration brand', 'local-share-brand', 'PUBLISHED', now());
insert into public.brand_memberships (brand_id, user_id, member_role, status)
values ('21000000-0000-4000-8000-000000000011', '21000000-0000-4000-8000-000000000001', 'OWNER', 'ACTIVE');
insert into public.app_config (key, value, value_type, description, client_visible)
values ('attribution_ttl_days', '7', 'number', 'Synthetic attribution TTL', false)
on conflict (key) do nothing;
