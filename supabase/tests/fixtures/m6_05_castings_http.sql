\ir m6_03_brand_trust_http.sql
\ir ../../seed/plans.sql

update public.brands set trust_status = 'ACTIVE' where id = '60300000-0000-4000-8000-000000000011';
insert into public.subscription_states(brand_id,plan_id,state)
select '60300000-0000-4000-8000-000000000011', p.id, 'FREE' from public.pricing_plans p where p.code = 'FREE';
insert into public.resources(id,brand_id,branch_id,resource_type,name,capacity_units) values
  ('60500000-0000-4000-8000-000000000020','60300000-0000-4000-8000-000000000011',
    '60300000-0000-4000-8000-000000000021','STUDIO','Synthetic studio',1),
  ('60500000-0000-4000-8000-000000000021','60300000-0000-4000-8000-000000000012',
    '60300000-0000-4000-8000-000000000022','STUDIO','Other studio',1);
insert into auth.users(id) values
  ('60500000-0000-4000-8000-000000000001'),('60500000-0000-4000-8000-000000000002');
insert into public.model_profiles(user_id,display_name) values
  ('60500000-0000-4000-8000-000000000001','Invited model'),
  ('60500000-0000-4000-8000-000000000002','Other model');
