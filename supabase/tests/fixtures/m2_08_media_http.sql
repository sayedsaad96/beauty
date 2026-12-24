-- For a fresh local test database with seed/plans.sql already loaded.
do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The media integration fixture requires a local test database';
  end if;
  if not exists (select 1 from public.pricing_plans where code='FREE') then
    raise exception 'Load seed/plans.sql before the media integration fixture';
  end if;
end $$;

insert into auth.users (id) values
  ('20800000-0000-4000-8000-000000000001'),
  ('20800000-0000-4000-8000-000000000002');

insert into public.legal_documents (id, doc_type, version, locale, body_md, status, published_at)
values ('20800000-0000-4000-8000-000000000051', 'RIGHTS_DECLARATION', 1, 'ar', 'Synthetic declaration', 'PUBLISHED', now());

insert into public.brands (id, brand_type, name, slug, brand_status, published_at) values
  ('20800000-0000-4000-8000-000000000011', 'BEAUTY_CENTER', 'First media brand', 'local-first-media-brand', 'PUBLISHED', now()),
  ('20800000-0000-4000-8000-000000000012', 'BEAUTY_CENTER', 'Second media brand', 'local-second-media-brand', 'PUBLISHED', now());

insert into public.brand_memberships (brand_id, user_id, member_role, status) values
  ('20800000-0000-4000-8000-000000000011', '20800000-0000-4000-8000-000000000001', 'OWNER', 'ACTIVE'),
  ('20800000-0000-4000-8000-000000000012', '20800000-0000-4000-8000-000000000002', 'OWNER', 'ACTIVE');

insert into public.subscription_states (brand_id, plan_id, state)
select b.id, p.id, 'FREE' from public.brands b cross join public.pricing_plans p
where p.code='FREE' and b.id in ('20800000-0000-4000-8000-000000000011', '20800000-0000-4000-8000-000000000012');

insert into public.user_consents (user_id, consent_type, legal_document_id, granted, granted_at, source) values
  ('20800000-0000-4000-8000-000000000001', 'RIGHTS_DECLARATION', '20800000-0000-4000-8000-000000000051', true, now(), 'local fixture'),
  ('20800000-0000-4000-8000-000000000002', 'RIGHTS_DECLARATION', '20800000-0000-4000-8000-000000000051', true, now(), 'local fixture');
