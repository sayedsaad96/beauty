-- M10-07: Privacy retention & lifecycle jobs (NFR-15, NFR-16, FR-S12, FR-V02).
-- AT-34, AT-36.
-- Safe policy defaults stored in app_config (client_visible = false); final legal
-- retention periods remain subject to OD-04 / OD-07.

insert into public.app_config (key, value, value_type, description, client_visible) values
  ('home_address_retention_days', '30'::jsonb, 'number', 'Days after terminal booking before home address details are blanked', false),
  ('account_deletion_grace_days', '14'::jsonb, 'number', 'Grace period days before DELETION_PENDING profiles are anonymized', false)
on conflict (key) do nothing;

-- Blanks home-visit private address fields for terminal bookings past policy
-- retention window when no OPEN/UNDER_REVIEW dispute is active.
create function command.blank_expired_home_addresses()
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  retention_days numeric;
  affected integer;
begin
  perform command._require_dispatch_job();
  retention_days := command._booking_config_nonnegative('home_address_retention_days', 30);

  with eligible as (
    select b.id
    from public.service_bookings b
    join public.booking_private_details d on d.booking_id = b.id
    where b.booking_status in (
      'COMPLETED',
      'CANCELLED_BY_CLIENT',
      'CANCELLED_BY_BUSINESS',
      'REJECTED',
      'EXPIRED',
      'NO_SHOW'
    )
      and coalesce(b.completed_at, b.scheduled_end_at) <= clock_timestamp() - make_interval(days => retention_days::integer)
      and (d.address_text is not null or d.address_notes is not null or d.contact_phone_e164 is not null)
      and not exists (
        select 1 from public.booking_disputes disp
        where disp.booking_id = b.id
          and disp.dispute_status in ('OPEN', 'UNDER_REVIEW')
      )
    for update of d skip locked
  )
  update public.booking_private_details d
  set address_text = null,
      address_notes = null,
      contact_phone_e164 = null
  from eligible e
  where d.booking_id = e.id;

  get diagnostics affected = row_count;
  return affected;
end;
$$;

-- Anonymizes profiles marked DELETION_PENDING past the configured grace period,
-- revoking push devices while preserving immutable booking/agreement/audit history.
create function command.process_pending_deletions()
returns integer language plpgsql security definer set search_path = ''
as $$
declare
  grace_days numeric;
  affected integer := 0;
  prof record;
begin
  perform command._require_dispatch_job();
  grace_days := command._booking_config_nonnegative('account_deletion_grace_days', 14);

  for prof in
    select p.user_id, p.version
    from public.profiles p
    where p.account_status = 'DELETION_PENDING'
      and p.phone_e164 is not null
      and exists (
        select 1 from public.audit_events a
        where a.target_type = 'profile'
          and a.target_id = p.user_id
          and a.action_code = 'account.requestDeletion'
          and a.created_at <= clock_timestamp() - make_interval(days => grace_days::integer)
      )
    for update of p skip locked
  loop
    update public.profiles
    set display_name = 'حساب محذوف',
        phone_e164 = null,
        avatar_media_id = null
    where user_id = prof.user_id;

    update private.push_devices
    set revoked_at = clock_timestamp()
    where user_id = prof.user_id
      and revoked_at is null;

    perform command._audit(
      gen_random_uuid(),
      null,
      'SYSTEM',
      'privacy.anonymizeDeletedProfile',
      'profile',
      prof.user_id,
      'ACCOUNT_DELETION_GRACE_ELAPSED',
      null,
      jsonb_build_object('state', 'DELETION_PENDING', 'version', prof.version),
      jsonb_build_object('state', 'ANONYMIZED', 'version', prof.version + 1)
    );

    affected := affected + 1;
  end loop;

  return affected;
end;
$$;

-- Owner/staff-mediated export assembly for V1 manual fulfillment (requires AAL2
-- + SENSITIVE_REVEAL + recent MFA). Returns only the requester's own records.
create function command.assemble_export_package(p_request_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := command._require_admin('privacy.assembleExportPackage', 'SENSITIVE_REVEAL', true);
  req_row private.account_data_export_requests;
  bundle jsonb;
begin
  if p_request_id is null then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_EXPORT_REQUEST_ID');
  end if;

  select * into req_row
  from private.account_data_export_requests
  where id = p_request_id
  for update;

  if not found then
    perform public.raise_command_error('NOT_FOUND', 'EXPORT_REQUEST_NOT_FOUND');
  end if;

  select jsonb_build_object(
    'export_request_id', req_row.id,
    'generated_at', clock_timestamp(),
    'profile', (
      select jsonb_build_object(
        'display_name', p.display_name,
        'account_status', p.account_status,
        'created_at', p.created_at
      )
      from public.profiles p
      where p.user_id = req_row.user_id
    ),
    'consents', coalesce((
      select jsonb_agg(jsonb_build_object(
        'consent_type', c.consent_type,
        'granted', c.granted,
        'granted_at', c.granted_at,
        'revoked_at', c.revoked_at
      ))
      from public.user_consents c
      where c.user_id = req_row.user_id
    ), '[]'::jsonb),
    'bookings_count', (
      select count(*) from public.service_bookings b where b.client_user_id = req_row.user_id
    ),
    'saves_count', (
      select count(*) from public.user_saves s where s.user_id = req_row.user_id
    ),
    'reports_count', (
      select count(*) from public.content_reports r where r.reporter_user_id = req_row.user_id
    )
  ) into bundle;

  update private.account_data_export_requests
  set fulfilled_at = coalesce(fulfilled_at, clock_timestamp())
  where id = req_row.id;

  perform command._audit(
    gen_random_uuid(),
    actor,
    'ADMIN',
    'privacy.assembleExportPackage',
    'account_data_export_request',
    req_row.id,
    'USER_DATA_EXPORT_FULFILLED',
    null,
    null,
    jsonb_build_object('state', 'FULFILLED')
  );

  return bundle;
end;
$$;

revoke all on function command.blank_expired_home_addresses(),
  command.process_pending_deletions(),
  command.assemble_export_package(uuid)
  from public, anon, authenticated, service_role, edge_command;

grant execute on function command.blank_expired_home_addresses(),
  command.process_pending_deletions(),
  command.assemble_export_package(uuid)
  to edge_command;
