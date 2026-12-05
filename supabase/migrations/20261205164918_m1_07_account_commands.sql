alter table private.push_devices add column version integer not null default 1 check (version > 0);

create function command._accept_account_consents(p_actor uuid, p_consents jsonb)
returns void language plpgsql set search_path = ''
as $$
declare
  entry jsonb;
  kind public.consent_type;
  seen public.consent_type[] := '{}';
  doc_id uuid;
  doc_kind public.legal_doc_type;
  document public.legal_documents%rowtype;
begin
  if jsonb_typeof(p_consents) is distinct from 'array' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_CONSENTS');
  end if;
  if jsonb_array_length(p_consents) not between 1 and 6 then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_CONSENTS');
  end if;

  -- Publication can insert a later version. Lock the catalogue during validation and consent writes.
  lock table public.legal_documents in share mode;
  for entry in select value from jsonb_array_elements(p_consents) loop
    if jsonb_typeof(entry) is distinct from 'object' or not (entry ?& array['consent_type', 'legal_document_id'])
      or entry - array['consent_type', 'legal_document_id'] <> '{}'::jsonb
      or coalesce(entry->>'consent_type', '') not in (
        'TERMS', 'PRIVACY', 'ADULT_DECLARATION', 'MARKETING', 'ANALYTICS', 'RIGHTS_DECLARATION'
      ) then
      perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_CONSENTS');
    end if;
    kind := (entry->>'consent_type')::public.consent_type;
    if kind = any(seen) then
      perform public.raise_command_error('VALIDATION_ERROR', 'DUPLICATE_CONSENT_TYPE');
    end if;
    seen := array_append(seen, kind);
    doc_id := null;
    if kind = 'ADULT_DECLARATION' then
      if jsonb_typeof(entry->'legal_document_id') is distinct from 'null' then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_ADULT_DECLARATION');
      end if;
    else
      if coalesce(entry->>'legal_document_id', '') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_LEGAL_DOCUMENT');
      end if;
      doc_id := (entry->>'legal_document_id')::uuid;
      doc_kind := case when kind in ('MARKETING', 'ANALYTICS') then 'PRIVACY'::public.legal_doc_type
        else kind::text::public.legal_doc_type end;
      select candidate.* into document from public.legal_documents as candidate
      where candidate.id = doc_id and candidate.doc_type = doc_kind and candidate.status = 'PUBLISHED';
      if not found then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_LEGAL_DOCUMENT');
      end if;
      if exists (
        select 1 from public.legal_documents as newer
        where newer.doc_type = document.doc_type and newer.locale = document.locale
          and newer.status = 'PUBLISHED' and newer.version > document.version
      ) then
        perform public.raise_command_error('VALIDATION_ERROR', 'LEGAL_DOCUMENT_VERSION_OUTDATED');
      end if;
    end if;

    insert into public.user_consents (user_id, consent_type, legal_document_id, granted, granted_at, source)
    values (p_actor, kind, doc_id, true, now(), 'account.acceptConsents');
  end loop;
end;
$$;

create function command._execute_account_command(p_request jsonb, p_scope text)
returns jsonb language plpgsql set search_path = ''
as $$
declare
  actor uuid := command._require_authenticated_actor(p_scope);
  fields constant text[] := array['command', 'request_id', 'idempotency_key', 'aggregate_id', 'expected_version', 'payload'];
  uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
  request_id uuid;
  idem_key uuid;
  aggregate_id uuid;
  expected_number numeric;
  expected_version integer;
  payload jsonb;
  fingerprint text;
  result jsonb;
  profile public.profiles%rowtype;
  device private.push_devices%rowtype;
  name_value text;
  target_id uuid := actor;
  target_type text := 'profile';
  target_version integer;
  target_state text;
  event_type text;
  audit_id uuid;
begin
  if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& fields)
    or p_request - fields <> '{}'::jsonb or p_request->>'command' is distinct from p_scope
    or coalesce(p_request->>'request_id', '') !~* uuid_pattern
    or coalesce(p_request->>'idempotency_key', '') !~* uuid_pattern
    or (jsonb_typeof(p_request->'aggregate_id') <> 'null' and p_request->>'aggregate_id' !~* uuid_pattern)
    or jsonb_typeof(p_request->'expected_version') not in ('number', 'null')
    or jsonb_typeof(p_request->'payload') is distinct from 'object' then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_COMMAND_ENVELOPE');
  end if;
  request_id := (p_request->>'request_id')::uuid;
  idem_key := (p_request->>'idempotency_key')::uuid;
  aggregate_id := (p_request->>'aggregate_id')::uuid;
  expected_number := (p_request->>'expected_version')::numeric;
  if expected_number < 1 or expected_number > 2147483647 or expected_number <> trunc(expected_number) then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_EXPECTED_VERSION');
  end if;
  expected_version := expected_number::integer;
  payload := p_request->'payload';

  if p_scope in ('account.registerPushDevice', 'account.unregisterPushDevice') then
    target_type := 'push_device';
  elsif aggregate_id is not null and aggregate_id <> actor then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'ACCOUNT_ACTOR_MISMATCH');
  end if;

  case p_scope
    when 'account.updateProfile' then
      name_value := regexp_replace(payload->>'display_name', '^[[:space:]]+|[[:space:]]+$', '', 'g');
      if jsonb_typeof(payload->'display_name') is distinct from 'string'
        or payload - 'display_name' <> '{}'::jsonb or char_length(name_value) not between 2 and 60 then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_DISPLAY_NAME');
      end if;
    when 'account.acceptConsents' then
      if payload - 'consents' <> '{}'::jsonb or not (payload ? 'consents') then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_CONSENTS');
      end if;
    when 'account.requestDeletion' then
      if payload <> '{}'::jsonb then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_DELETION_REQUEST');
      end if;
    when 'account.registerPushDevice' then
      if aggregate_id is not null or expected_version is not null
        or payload - array['token_ciphertext', 'token_fingerprint', 'platform', 'app_version'] <> '{}'::jsonb
        or coalesce(payload->>'token_fingerprint', '') !~ '^[0-9a-f]{64}$'
        or coalesce(payload->>'token_ciphertext', '') !~ '^01([0-9a-f]{2})+$'
        or length(payload->>'token_ciphertext') not between 60 and 32826
        or coalesce(payload->>'platform', '') not in ('android', 'ios')
        or coalesce(jsonb_typeof(payload->'app_version'), 'null') not in ('string', 'null')
        or char_length(payload->>'app_version') > 64 then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_PUSH_DEVICE');
      end if;
    when 'account.unregisterPushDevice' then
      if coalesce(payload->>'device_id', '') !~* uuid_pattern or payload - 'device_id' <> '{}'::jsonb then
        perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_PUSH_DEVICE');
      end if;
      target_id := (payload->>'device_id')::uuid;
      if aggregate_id is not null and aggregate_id <> target_id then
        perform public.raise_command_error('FORBIDDEN_SCOPE', 'PUSH_DEVICE_MISMATCH');
      end if;
    else
      perform public.raise_command_error('FORBIDDEN_SCOPE', 'ACCOUNT_COMMAND_NOT_ALLOWED');
  end case;

  -- AES-GCM uses a fresh nonce on each Edge attempt. The fingerprint identifies the plaintext token.
  fingerprint := encode(sha256(convert_to(jsonb_build_object('aggregate_id', aggregate_id,
    'expected_version', expected_version, 'payload', payload - 'token_ciphertext')::text, 'UTF8')), 'hex');
  result := command._idempotency_begin(actor, p_scope, idem_key, fingerprint);

  select p.* into profile from public.profiles as p join auth.users as u on u.id = p.user_id
  where p.user_id = actor and u.deleted_at is null for no key update of p;
  if not found then
    perform public.raise_command_error('FORBIDDEN_SCOPE', 'ACTOR_INACTIVE');
  end if;
  if p_scope = 'account.requestDeletion' and profile.account_status = 'DELETION_PENDING' then
    if result is not null then return result; end if;
    perform public.raise_command_error('ILLEGAL_TRANSITION', 'ACCOUNT_DELETION_ALREADY_PENDING');
  end if;
  perform command._assert_active_actor(actor);
  if result is not null then return result; end if;

  if target_type = 'profile' and expected_version is not null and expected_version <> profile.version then
    perform public.raise_command_error('VERSION_CONFLICT', 'VERSION_CONFLICT');
  end if;
  perform command._rate_limit(p_scope || ':' || actor::text, 60, 60);

  case p_scope
    when 'account.updateProfile' then
      update public.profiles set display_name = name_value where user_id = actor returning version into target_version;
      target_state := 'ACTIVE';
      event_type := 'ACCOUNT_PROFILE_UPDATED';
    when 'account.acceptConsents' then
      perform command._accept_account_consents(actor, payload->'consents');
      update public.profiles set version = version + 1 where user_id = actor returning version into target_version;
      target_state := 'ACCEPTED';
      event_type := 'ACCOUNT_CONSENTS_ACCEPTED';
    when 'account.requestDeletion' then
      update public.profiles set account_status = 'DELETION_PENDING' where user_id = actor returning version into target_version;
      target_state := 'DELETION_PENDING';
      event_type := 'ACCOUNT_DELETION_REQUESTED';
    when 'account.registerPushDevice' then
      insert into private.push_devices as registered (user_id, token_ciphertext, token_fingerprint, platform, app_version)
      values (actor, decode(payload->>'token_ciphertext', 'hex'), payload->>'token_fingerprint', payload->>'platform', payload->>'app_version')
      on conflict (token_fingerprint) do update set
        user_id = excluded.user_id, token_ciphertext = excluded.token_ciphertext,
        platform = excluded.platform, app_version = excluded.app_version,
        last_seen_at = now(), revoked_at = null, version = registered.version + 1
      returning registered.id, registered.version into target_id, target_version;
      target_state := 'REGISTERED';
      event_type := 'PUSH_DEVICE_REGISTERED';
    when 'account.unregisterPushDevice' then
      select registered.* into device from private.push_devices as registered
      where registered.id = target_id and registered.user_id = actor for no key update;
      if not found then
        perform public.raise_command_error('NOT_FOUND', 'PUSH_DEVICE_NOT_FOUND');
      end if;
      if expected_version is not null and expected_version <> device.version then
        perform public.raise_command_error('VERSION_CONFLICT', 'VERSION_CONFLICT');
      end if;
      target_version := device.version;
      if device.revoked_at is null then
        update private.push_devices set revoked_at = now(), version = version + 1
        where id = device.id returning version into target_version;
      end if;
      target_state := 'REVOKED';
      event_type := 'PUSH_DEVICE_REVOKED';
  end case;

  audit_id := command._audit(request_id, actor, 'USER', p_scope, target_type, target_id, null, null,
    null, jsonb_build_object('state', target_state, 'version', target_version));
  perform command._outbox(event_type, target_type, target_id, jsonb_build_object('audit_event_id', audit_id));
  result := jsonb_build_object('request_id', request_id, 'entity_id', target_id, 'state', target_state,
    'version', target_version, 'next_action', null, 'audit_event_id', audit_id);
  perform command._idempotency_end(actor, p_scope, idem_key, result);
  return result;
end;
$$;

create function command.account_update_profile(p_request jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_account_command(p_request, 'account.updateProfile'); $$;

create function command.account_accept_consents(p_request jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_account_command(p_request, 'account.acceptConsents'); $$;

create function command.account_request_deletion(p_request jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_account_command(p_request, 'account.requestDeletion'); $$;

create function command.account_register_push_device(p_request jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_account_command(p_request, 'account.registerPushDevice'); $$;

create function command.account_unregister_push_device(p_request jsonb)
returns jsonb language sql security definer set search_path = ''
as $$ select command._execute_account_command(p_request, 'account.unregisterPushDevice'); $$;

revoke all on function command._accept_account_consents(uuid, jsonb), command._execute_account_command(jsonb, text),
  command.account_update_profile(jsonb), command.account_accept_consents(jsonb),
  command.account_request_deletion(jsonb), command.account_register_push_device(jsonb), command.account_unregister_push_device(jsonb)
  from public, anon, authenticated, service_role, edge_command;
grant execute on function command.account_update_profile(jsonb), command.account_accept_consents(jsonb),
  command.account_request_deletion(jsonb), command.account_register_push_device(jsonb), command.account_unregister_push_device(jsonb)
  to edge_command;
