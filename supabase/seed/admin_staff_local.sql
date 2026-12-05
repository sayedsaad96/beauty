-- Run explicitly on a disposable local database, inside a transaction.
do $$
declare
  fixture record;
  owner_id constant uuid := '10500000-0000-4000-8000-000000000051';
  fixture_password text;
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local'
    or coalesce(host(inet_server_addr()), '127.0.0.1') not in ('127.0.0.1', '::1')
    or coalesce(host(inet_client_addr()), '127.0.0.1') not in ('127.0.0.1', '::1') then
    raise exception 'Admin fixtures require an explicitly selected local database';
  end if;

  fixture_password := current_setting('beauty.local_admin_seed_password', true);
  if fixture_password is null or octet_length(fixture_password) not between 12 and 72 then
    raise exception 'Set a 12 to 72 byte local admin fixture password in this transaction';
  end if;

  for fixture in
    select * from (values
      (owner_id, 'owner@beauty-admin.example', 'OWNER_SUPERADMIN'::public.admin_staff_role, null::uuid),
      ('10500000-0000-4000-8000-000000000052'::uuid, 'safety@beauty-admin.example', 'TRUST_SAFETY', owner_id)
    ) as accounts(id, email, staff_role, created_by)
  loop
    if exists (
      select 1 from auth.users as account
      where (account.id = fixture.id or lower(account.email) = fixture.email)
        and not (account.id = fixture.id and account.email is not distinct from fixture.email
          and account.raw_app_meta_data->>'beauty_local_fixture' is not distinct from 'm1_05_admin')
    ) then
      raise exception 'Conflicting local admin fixture identity';
    end if;

    insert into auth.users (
      id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, recovery_token, email_change, email_change_token_new,
      email_change_token_current, reauthentication_token
    ) values (
      fixture.id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      fixture.email, extensions.crypt(fixture_password, extensions.gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"],"beauty_local_fixture":"m1_05_admin"}',
      '{}', now(), now(), '', '', '', '', '', ''
    ) on conflict (id) do nothing;

    perform 1 from auth.users as account
    where account.id = fixture.id and account.email = fixture.email
      and account.raw_app_meta_data->>'beauty_local_fixture' = 'm1_05_admin'
    for update;
    if not found then
      raise exception 'Conflicting local admin fixture identity';
    end if;

    if exists (
      select 1 from auth.identities as identity
      where identity.provider = 'email' and identity.provider_id = fixture.id::text
        and identity.user_id <> fixture.id
    ) then
      raise exception 'Conflicting local admin fixture login';
    end if;

    insert into auth.identities (provider_id, user_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (fixture.id::text, fixture.id,
      jsonb_build_object('sub', fixture.id, 'email', fixture.email, 'email_verified', true),
      'email', now(), now(), now())
    on conflict (provider_id, provider) do nothing;

    insert into public.admin_staff_memberships (user_id, staff_role, created_by)
    values (fixture.id, fixture.staff_role, fixture.created_by)
    on conflict (user_id) do nothing;
  end loop;
end;
$$;
