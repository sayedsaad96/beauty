-- Load after the booking preview fixture on a disposable local database.
do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The booking request fixture requires a local test database';
  end if;
end $$;

insert into auth.users(id,phone) values
 ('35000000-0000-4000-8000-000000000001','+201012345678'),
 ('35000000-0000-4000-8000-000000000002','+201012345679'),
 ('35000000-0000-4000-8000-000000000003','+201012345680');
update public.profiles set display_name='Local client' where user_id='35000000-0000-4000-8000-000000000001';
insert into public.brand_memberships(id,brand_id,user_id,member_role,status) values
 ('35000000-0000-4000-8000-000000000011','33000000-0000-4000-8000-000000000001','35000000-0000-4000-8000-000000000002','OWNER','ACTIVE'),
 ('35000000-0000-4000-8000-000000000012','33000000-0000-4000-8000-000000000001','35000000-0000-4000-8000-000000000003','MANAGER','ACTIVE');
insert into public.branch_permissions(membership_id,branch_id,permission)
values ('35000000-0000-4000-8000-000000000012','33000000-0000-4000-8000-000000000002','MANUAL_BOOKING_CREATE');

insert into public.services(id,brand_id,category_id,name)
values ('35000000-0000-4000-8000-000000000021','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000003','Deposit makeup');
insert into public.branch_services(id,brand_id,branch_id,service_id,price_amount,duration_min,location_modes,deposit_mode,deposit_value,hold_policy,policy_id)
values ('35000000-0000-4000-8000-000000000022','33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','35000000-0000-4000-8000-000000000021',150,60,
 array['IN_BRANCH']::public.location_mode[],'FIXED',50,'HOLD_ON_DEPOSIT','33000000-0000-4000-8000-000000000005');
insert into public.resource_capacity_rules(brand_id,branch_id,branch_service_id,resource_type,units_per_quantity)
values ('33000000-0000-4000-8000-000000000001','33000000-0000-4000-8000-000000000002','35000000-0000-4000-8000-000000000022','PERSON',1);
