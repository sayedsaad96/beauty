do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'Promotion fixtures require a disposable local database';
  end if;
end;
$$;
\ir ../../seed/plans.sql

insert into auth.users(id,phone,phone_confirmed_at) values
 ('90900000-0000-4000-8000-000000000001','+12025550901',now()),
 ('90900000-0000-4000-8000-000000000002','+12025550902',now()),
 ('90900000-0000-4000-8000-000000000003','+12025550903',now());
insert into public.admin_staff_memberships(user_id,staff_role) values
 ('90900000-0000-4000-8000-000000000001','OWNER_SUPERADMIN'),
 ('90900000-0000-4000-8000-000000000003','TRUST_SAFETY');
insert into public.brands(id,brand_type,name,slug,brand_status) values
 ('90900000-0000-4000-8000-000000000010','BEAUTY_CENTER','Promo Brand','m9-09-promo','PUBLISHED'),
 ('90900000-0000-4000-8000-000000000011','BEAUTY_CENTER','Owner Brand','m9-09-owner','PUBLISHED');
insert into public.brand_memberships(brand_id,user_id,member_role,status) values
 ('90900000-0000-4000-8000-000000000010','90900000-0000-4000-8000-000000000002','OWNER','ACTIVE'),
 ('90900000-0000-4000-8000-000000000011','90900000-0000-4000-8000-000000000001','OWNER','ACTIVE');
insert into public.subscription_states(brand_id,plan_id)
select '90900000-0000-4000-8000-000000000010',p.id from public.pricing_plans p where p.code='FREE';

-- Test a distinct approved version. The seeded Pro v1 stays in DRAFT.
insert into public.benefit_bundles(id,code,version,status,limits,approved_at)
values ('90900000-0000-4000-8000-000000000020','PRO',2,'APPROVED',
  '{"portfolio_published_max":60,"branches_max":9,"managers_max":5,"castings_published_per_month":10,"insights_level":"EXTENDED_90D"}',now());
