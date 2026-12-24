do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'Founder invitation fixtures require a disposable local database';
  end if;
end;
$$;

insert into auth.users(id,phone,phone_confirmed_at) values
 ('90800000-0000-4000-8000-000000000001','+12025550801',now()),
 ('90800000-0000-4000-8000-000000000002','+12025550802',now()),
 ('90800000-0000-4000-8000-000000000003','+12025550803',now()),
 ('90800000-0000-4000-8000-000000000004','+12025550804',now()),
 ('90800000-0000-4000-8000-000000000005','+12025550805',null);
insert into public.admin_staff_memberships(user_id,staff_role) values
 ('90800000-0000-4000-8000-000000000001','OWNER_SUPERADMIN'),
 ('90800000-0000-4000-8000-000000000002','TRUST_SAFETY');
