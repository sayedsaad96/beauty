-- Insert-only reference data. OD-11 must be resolved before approving Pro.
insert into public.pricing_plans (code,audience,status) values
  ('FREE','BRAND','ACTIVE'), ('PROFESSIONAL_PRO','BRAND','ACTIVE')
on conflict (code) do nothing;

insert into public.benefit_bundles (code,version,status,limits,approved_at) values
  ('FREE',1,'APPROVED','{"portfolio_published_max":12,"branches_max":2,"managers_max":1,"castings_published_per_month":2,"insights_level":"BASIC"}',now()),
  ('PRO',1,'DRAFT','{"portfolio_published_max":60,"branches_max":5,"managers_max":5,"castings_published_per_month":10,"insights_level":"EXTENDED_90D"}',null)
on conflict (code,version) do nothing;

insert into public.plan_entitlements (plan_id,benefit_bundle_id)
select p.id,b.id from public.pricing_plans p join public.benefit_bundles b
  on b.version=1 and b.code=case when p.code='FREE' then 'FREE' else 'PRO' end
where p.code in ('FREE','PROFESSIONAL_PRO')
on conflict (plan_id) do nothing;
