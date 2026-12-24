-- Load after the booking preview and request fixtures on a disposable database.
do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The booking confirmation fixture requires a local test database';
  end if;
end $$;

insert into auth.users(id,phone) values ('36000000-0000-4000-8000-000000000004','+201012345681');
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values
 ('36000000-0000-4000-8000-000000000014','33000000-0000-4000-8000-000000000001','36000000-0000-4000-8000-000000000004','MANAGER','ACTIVE');
insert into public.branch_permissions(membership_id,branch_id,permission)
values ('36000000-0000-4000-8000-000000000014','33000000-0000-4000-8000-000000000002','BOOKINGS_MANAGE');

insert into public.services(id,brand_id,category_id,name) values
 ('36000000-0000-4000-8000-000000000021','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000003','Approval makeup'),
 ('36000000-0000-4000-8000-000000000022','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000003','Approval with deposit');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes,requires_approval,deposit_mode,deposit_value,hold_policy,policy_id) values
 ('36000000-0000-4000-8000-000000000031','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','36000000-0000-4000-8000-000000000021',150,60,array['IN_BRANCH']::public.location_mode[],true,'NONE',0,'NONE','33000000-0000-4000-8000-000000000005'),
 ('36000000-0000-4000-8000-000000000032','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','36000000-0000-4000-8000-000000000022',150,60,array['IN_BRANCH']::public.location_mode[],true,'FIXED',50,'HOLD_ON_DEPOSIT','33000000-0000-4000-8000-000000000005');
insert into public.resource_capacity_rules(brand_id,branch_id,branch_service_id,resource_type,units_per_quantity) values
 ('33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','36000000-0000-4000-8000-000000000031','PERSON',1),
 ('33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','36000000-0000-4000-8000-000000000032','PERSON',1);
