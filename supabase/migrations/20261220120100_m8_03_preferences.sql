create function command.retention_update_preferences(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope constant text := 'retention.updatePreferences';
  actor uuid := command._require_authenticated_actor(scope);
  p jsonb := req->'payload';
  fields constant text[] := array['booking_transactional','safety_alerts','collaboration_operational',
    'marketing_opt_in','rebook_reminders_opt_in','quiet_hours_start','quiet_hours_end','weekly_marketing_cap','analytics'];
  flag text;
  req_id uuid;
  idem uuid;
  expected integer;
  current_row public.engagement_preferences%rowtype;
  quiet_start time;
  quiet_end time;
  audit_id uuid;
  version_now integer;
  result jsonb;
begin
  if jsonb_typeof(req) is distinct from 'object'
    or req->>'command' is distinct from scope or req->'aggregate_id' is distinct from 'null'::jsonb
    or jsonb_typeof(p) is distinct from 'object' or p='{}'::jsonb or p-fields<>'{}'::jsonb
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string'
    or jsonb_typeof(req->'expected_version') is distinct from 'number'
    or coalesce(req->>'expected_version','') !~ '^[1-9][0-9]{0,9}$'
    or (req->>'expected_version')::numeric > 2147483647 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREFERENCES');
  end if;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  expected := (req->>'expected_version')::integer;

  foreach flag in array fields[1:5] loop
    if p ? flag and jsonb_typeof(p->flag) <> 'boolean' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREFERENCES');
    end if;
  end loop;
  if p @> '{"booking_transactional":false}' or p @> '{"safety_alerts":false}' then
    perform public.raise_command_error('VALIDATION_ERROR','MANDATORY_NOTIFICATION_PREFERENCES');
  end if;

  if (p ? 'quiet_hours_start') <> (p ? 'quiet_hours_end') then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_QUIET_HOURS');
  end if;
  if p ? 'quiet_hours_start' and p->'quiet_hours_start' <> 'null'::jsonb then
    if coalesce(p->>'quiet_hours_start','') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
      or coalesce(p->>'quiet_hours_end','') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
      or p->>'quiet_hours_start'=p->>'quiet_hours_end' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_QUIET_HOURS');
    end if;
    quiet_start := (p->>'quiet_hours_start')::time;
    quiet_end := (p->>'quiet_hours_end')::time;
  elsif p ? 'quiet_hours_end' and p->'quiet_hours_end' <> 'null'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_QUIET_HOURS');
  end if;
  if p ? 'weekly_marketing_cap' and p->'weekly_marketing_cap' <> 'null'::jsonb and (
    jsonb_typeof(p->'weekly_marketing_cap') <> 'number' or p->>'weekly_marketing_cap' !~ '^[0-9]{1,10}$'
    or (p->>'weekly_marketing_cap')::numeric > 2147483647
  ) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREFERENCES');
  end if;
  if p ? 'analytics' and (
    jsonb_typeof(p->'analytics') <> 'object'
    or jsonb_typeof(p->'analytics'->'enabled') is distinct from 'boolean'
    or (p->'analytics')-array['enabled','legal_document_id'] <> '{}'::jsonb
    or ((p->'analytics'->>'enabled')::boolean
      and jsonb_typeof(p->'analytics'->'legal_document_id') is distinct from 'string')
    or (not (p->'analytics'->>'enabled')::boolean and p->'analytics' ? 'legal_document_id')
  ) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_ANALYTICS_CONSENT');
  end if;

  result := command._idempotency_begin(actor,scope,idem,
    encode(sha256(convert_to(jsonb_build_array(expected,p)::text,'UTF8')),'hex'));
  if result is not null then return result; end if;

  perform 1 from public.profiles where user_id=actor for no key update;
  perform command._assert_active_actor(actor);
  select * into current_row from public.engagement_preferences where user_id=actor for update;
  if current_row.version is distinct from expected then
    perform public.raise_command_error('VERSION_CONFLICT','PREFERENCES_VERSION_CHANGED');
  end if;
  perform command._rate_limit(scope || ':' || actor::text,60,60);

  if p ? 'analytics' then
    update public.user_consents set revoked_at=clock_timestamp()
    where user_id=actor and consent_type='ANALYTICS' and granted and revoked_at is null;
    if (p->'analytics'->>'enabled')::boolean then
      perform command._accept_account_consents(actor,jsonb_build_array(jsonb_build_object(
        'consent_type','ANALYTICS','legal_document_id',p->'analytics'->'legal_document_id')));
    end if;
  end if;

  update public.engagement_preferences set
    collaboration_operational=coalesce((p->>'collaboration_operational')::boolean,current_row.collaboration_operational),
    marketing_opt_in=coalesce((p->>'marketing_opt_in')::boolean,current_row.marketing_opt_in),
    rebook_reminders_opt_in=coalesce((p->>'rebook_reminders_opt_in')::boolean,current_row.rebook_reminders_opt_in),
    quiet_hours_start=case when p ? 'quiet_hours_start' then quiet_start else current_row.quiet_hours_start end,
    quiet_hours_end=case when p ? 'quiet_hours_end' then quiet_end else current_row.quiet_hours_end end,
    weekly_marketing_cap=case when p ? 'weekly_marketing_cap' then (p->>'weekly_marketing_cap')::integer else current_row.weekly_marketing_cap end,
    updated_at=clock_timestamp(), version=version+1 where user_id=actor returning version into version_now;
  audit_id := command._audit(req_id,actor,'USER',scope,'engagement_preferences',actor,
    null,null,null,jsonb_build_object('version',version_now));
  result := jsonb_build_object('request_id',req_id,'entity_id',actor,'state','UPDATED',
    'version',version_now,'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_PREFERENCES');
  return null;
end;
$$;

revoke all on function command.retention_update_preferences(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.retention_update_preferences(jsonb) to edge_command;
