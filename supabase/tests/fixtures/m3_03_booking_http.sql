do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The booking preview fixture requires a local test database';
  end if;
end $$;
insert into public.brands(id,brand_type,name,slug,brand_status) values ('33000000-0000-4000-8000-000000000001','BEAUTY_CENTER','Preview','preview-brand','PUBLISHED');
insert into public.branches(id,brand_id,name,timezone) values ('33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000001','Main','Africa/Cairo');
insert into public.branch_working_hours(branch_id,weekday,opens_at,closes_at) select '33000000-0000-4000-8000-000000000002',i,'09:00','17:00' from generate_series(0,6) i;
insert into public.service_categories(id,slug,name_ar,icon_key) values ('33000000-0000-4000-8000-000000000003','preview','Preview','test');
insert into public.services(id,brand_id,category_id,name) values ('33000000-0000-4000-8000-000000000004','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000003','Makeup');
insert into public.policies(id,brand_id) values ('33000000-0000-4000-8000-000000000005','33000000-0000-4000-8000-000000000001');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes,max_quantity,policy_id) values ('33000000-0000-4000-8000-000000000006','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000004',100,60,array['IN_BRANCH']::public.location_mode[],2,'33000000-0000-4000-8000-000000000005');
insert into public.resources(id,brand_id,branch_id,resource_type,name,capacity_units) values ('33000000-0000-4000-8000-000000000007','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','PERSON','Artist',1);
insert into public.resource_capacity_rules(brand_id,branch_id,branch_service_id,resource_type,units_per_quantity) values ('33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','33000000-0000-4000-8000-000000000006','PERSON',1);


