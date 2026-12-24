do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'Emergency fixtures require a disposable local database';
  end if;
end;
$$;

update private.editorial_placement_controls set id='91300000-0000-4000-8000-000000000030'
where placement='HOME_HERO';
insert into auth.users(id) values ('91300000-0000-4000-8000-000000000032');
insert into public.admin_staff_memberships(user_id,staff_role)
values ('91300000-0000-4000-8000-000000000032','OWNER_SUPERADMIN');
insert into public.audit_events(request_id,actor_user_id,actor_kind,action_code,target_type,target_id,reason_text,before)
values (gen_random_uuid(),'90900000-0000-4000-8000-000000000001','ADMIN','admin.reviewRecovery','legacy',
  '91300000-0000-4000-8000-000000000033','synthetic-private-notes',
  '{"phone":"+12025559130","evidence":"private-document","crm":"private-record"}');
