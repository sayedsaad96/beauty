-- M6-09. A real provider is intentionally absent until OD-02 is approved.
-- FAKE_LOCAL is available only to synthetic local subjects.
create role edge_verification nologin noinherit;
grant usage on schema command to edge_verification;

create table private.local_verification_subjects (
  user_id uuid primary key references public.model_profiles(user_id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table private.local_verification_subjects enable row level security;
revoke all on private.local_verification_subjects from public, anon, authenticated, service_role, edge_command, edge_verification;

alter table private.webhook_inbox add column verification_check_id uuid
  references public.verification_checks(id) on delete set null;
alter table private.webhook_inbox add constraint webhook_inbox_check_required
  check (verification_check_id is null or processed_at is not null);
create index webhook_inbox_check_idx on private.webhook_inbox(verification_check_id);

create function command._verification_config(p_key text, p_default integer, p_minimum integer)
returns integer language sql stable set search_path = '' as $$
  select coalesce((
    select case when value_type='number' and (value #>> '{}') ~ '^[0-9]{1,9}$'
      then greatest(p_minimum,(value #>> '{}')::integer) end
    from public.app_config where key=p_key
  ),p_default);
$$;

create function command._require_verification_provider()
returns text language plpgsql security definer set search_path = '' as $$
declare ctx jsonb := nullif(current_setting('beauty.command_context',true),'')::jsonb;
declare provider text;
begin
  if jsonb_typeof(ctx) is distinct from 'object'
    or ctx->>'principal_kind' is distinct from 'provider'
    or ctx->>'scope' is distinct from 'verification.recordResult'
    or jsonb_typeof(ctx->'transaction_id') is distinct from 'string'
    or ctx->>'transaction_id' is distinct from pg_current_xact_id_if_assigned()::text
    or jsonb_typeof(ctx->'provider') is distinct from 'string' then
    perform public.raise_command_error('UNAUTHENTICATED','INVALID_VERIFICATION_PROVIDER_CONTEXT');
  end if;
  provider:=ctx->>'provider';
  if provider <> 'FAKE_LOCAL' or current_setting('beauty.seed_environment',true) is distinct from 'local' then
    perform public.raise_command_error('CONFIRMATION_BLOCKED','VERIFICATION_PROVIDER_NOT_APPROVED');
  end if;
  return provider;
end;
$$;

create function command._refresh_model_agreement_readiness(p_model uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare agreement_id uuid;
begin
  -- Lock every mutable affected agreement in a stable order. This avoids an
  -- in-flight approval observing a stale verification decision.
  for agreement_id in
    select a.id from public.collaboration_agreements a
    where a.model_user_id=p_model and a.agreement_status in ('AWAITING_APPROVALS','AWAITING_VERIFICATION','READY_TO_CONFIRM')
    order by a.id for update
  loop
    update public.collaboration_agreements a set agreement_status=next_status,
      version=a.version+1
    from lateral (select case when command._collaboration_ready_to_confirm(p_model)
      then 'READY_TO_CONFIRM'::public.agreement_status else 'AWAITING_VERIFICATION'::public.agreement_status end as next_status) readiness
    where a.id=agreement_id
      and a.agreement_status <> 'AWAITING_APPROVALS'
      and a.agreement_status is distinct from next_status
      and exists (select 1 from public.agreement_signatures s where s.agreement_version_id=a.active_version_id
        group by s.agreement_version_id having count(distinct s.party)=2);
  end loop;
end;
$$;

-- The effective readiness predicate is also the confirmation guard. A fake
-- result can never make a production agreement ready if local fixture rows
-- were accidentally retained after a restore.
create or replace function command._collaboration_ready_to_confirm(p_model uuid)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.model_profiles m join public.verification_checks v on v.subject_user_id=m.user_id
    where m.user_id=p_model and m.status='ACTIVE' and m.eligibility_state='ELIGIBLE'
      and v.result='PASSED' and v.checked_at <= statement_timestamp() and v.expires_at > statement_timestamp()
      and v.reference_media_version=m.profile_photo_version
      and v.provider='FAKE_LOCAL'
      and current_setting('beauty.seed_environment',true)='local'
      and exists(select 1 from private.local_verification_subjects s where s.user_id=m.user_id)
      and not exists (
        select 1 from public.verification_checks newer
        where newer.subject_user_id=v.subject_user_id
          and newer.reference_media_version=v.reference_media_version
          and newer.result in ('PASSED','FAILED','EXPIRED')
          and (coalesce(newer.checked_at,newer.created_at),newer.id) >
            (coalesce(v.checked_at,v.created_at),v.id)
      )
  );
$$;

create function private.expire_verification_on_model_change()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.profile_photo_version is distinct from old.profile_photo_version
    or new.eligibility_state is distinct from old.eligibility_state
    or new.status is distinct from old.status then
    if new.profile_photo_version is distinct from old.profile_photo_version then
      update public.verification_checks set result=case when result='PASSED'
          then 'EXPIRED'::public.verification_result else 'CANCELLED'::public.verification_result end
        where subject_user_id=new.user_id and result in ('PENDING','PASSED');
    end if;
    perform command._refresh_model_agreement_readiness(new.user_id);
  end if;
  return new;
end;
$$;
create trigger model_profile_verification_change after update of profile_photo_version, eligibility_state, status
on public.model_profiles for each row execute function private.expire_verification_on_model_change();

create index verification_checks_active_expiry_idx on public.verification_checks(expires_at,id)
where result='PASSED';

create function command.verification_expire_due()
returns integer language plpgsql security definer set search_path = '' as $$
declare changed integer:=0;
declare expired_subject record;
begin
  for expired_subject in
    with due as (
      select id from public.verification_checks where result='PASSED' and expires_at <= statement_timestamp()
      order by expires_at,id for update skip locked limit 500
    ), expired as (
      update public.verification_checks v set result='EXPIRED' from due where v.id=due.id
      returning v.subject_user_id
    ) select subject_user_id,count(*)::integer as checks from expired group by subject_user_id order by subject_user_id
  loop
    perform command._refresh_model_agreement_readiness(expired_subject.subject_user_id);
    changed:=changed+expired_subject.checks;
  end loop;
  return changed;
end;
$$;

-- Preserve the M3-11 job contract while extending its result with verification
-- expiry. The original implementation remains private and continues to guard
-- the dispatcher context itself.
alter function command.sweep_expirations() set schema private;
create function command.sweep_expirations()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare result jsonb;
begin
  result:=private.sweep_expirations();
  return result || jsonb_build_object('verification_expired',command.verification_expire_due());
end;
$$;
revoke all on function private.sweep_expirations() from public,anon,authenticated,service_role,edge_command,edge_verification;
revoke all on function command.sweep_expirations() from public,anon,authenticated,service_role,edge_command,edge_verification;
grant execute on function command.sweep_expirations() to edge_command;

create function command.verification_start(req jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare actor uuid := command._require_authenticated_actor('verification.start');
declare model public.model_profiles%rowtype;
declare receipt jsonb;
declare request_id uuid;
declare replay_key uuid;
declare check_id uuid;
declare provider_session_id text;
declare audit_id uuid;
declare local_day date := (statement_timestamp() at time zone 'Africa/Cairo')::date;
declare day_start timestamptz := local_day::timestamp at time zone 'Africa/Cairo';
declare fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
declare uuid_pattern constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
  if jsonb_typeof(req) is distinct from 'object' or not(req ?& fields) or req-fields <> '{}'::jsonb
    or req->>'command' is distinct from 'verification.start'
    or coalesce(req->>'request_id','') !~* uuid_pattern or coalesce(req->>'idempotency_key','') !~* uuid_pattern
    or req->'aggregate_id' <> 'null'::jsonb or req->'expected_version' <> 'null'::jsonb or req->'payload' <> '{}'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_VERIFICATION_START');
  end if;
  request_id:=(req->>'request_id')::uuid; replay_key:=(req->>'idempotency_key')::uuid;
  perform 1 from public.profiles where user_id=actor for no key update;
  perform command._assert_active_actor(actor);
  select * into model from public.model_profiles where user_id=actor for update;
  if not found or model.status <> 'ACTIVE' then perform public.raise_command_error('FORBIDDEN_SCOPE','MODEL_VERIFICATION_REQUIRED'); end if;
  if model.profile_photo_media_id is null then perform public.raise_command_error('CONFIRMATION_BLOCKED','VERIFICATION_REFERENCE_PHOTO_REQUIRED'); end if;
  if current_setting('beauty.seed_environment',true) is distinct from 'local'
    or not exists(select 1 from private.local_verification_subjects where user_id=actor) then
    perform public.raise_command_error('CONFIRMATION_BLOCKED','VERIFICATION_PROVIDER_NOT_APPROVED');
  end if;
  perform command._model_ready_photo(actor,model.profile_photo_media_id);
  receipt:=command._idempotency_begin(actor,'verification.start',replay_key,encode(sha256(convert_to(
    jsonb_build_array(req->'aggregate_id',req->'expected_version',req->'payload')::text,'UTF8')),'hex'));
  if receipt is not null then return receipt; end if;
  if (select count(*) from public.verification_checks where subject_user_id=actor and created_at>=day_start)
      >= command._verification_config('verification_attempts_per_day',3,1) then
    perform public.raise_command_error('RATE_LIMITED','VERIFICATION_ATTEMPTS_EXCEEDED');
  end if;
  update public.verification_checks set result='CANCELLED' where subject_user_id=actor and result='PENDING';
  provider_session_id:='fake-local:'||gen_random_uuid()::text;
  insert into public.verification_checks(subject_user_id,purpose,method,provider,reference_media_version,provider_session_id)
  values(actor,'FIRST_AGREEMENT','LIVENESS_FACE_MATCH','FAKE_LOCAL',model.profile_photo_version,provider_session_id) returning id into check_id;
  audit_id:=command._audit(request_id,actor,'USER','verification.start','verification_check',check_id,null,null,null,
    jsonb_build_object('result','PENDING','reference_media_version',model.profile_photo_version));
  receipt:=jsonb_build_object('request_id',request_id,'entity_id',check_id,'state','PENDING','version',1,
    'next_action',jsonb_build_object('provider_session_id',provider_session_id,
      'provider_payload',jsonb_build_object('provider','FAKE_LOCAL','reference_media_version',model.profile_photo_version))::text,
    'audit_event_id',audit_id);
  perform command._idempotency_end(actor,'verification.start',replay_key,receipt);
  return receipt;
end;
$$;

create function command.verification_record_result(payload jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare provider_name text := command._require_verification_provider();
declare check_row public.verification_checks%rowtype;
declare prior private.webhook_inbox%rowtype;
declare event_id text;
declare provider_session text;
declare payload_hash text;
declare outcome public.verification_result;
declare callback_checked_at timestamptz;
declare callback_expires_at timestamptz;
declare model public.model_profiles%rowtype;
declare subject_id uuid;
declare audit_id uuid;
declare timestamp_pattern constant text := '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]{1,6})?(Z|[+-][0-9]{2}:[0-9]{2})$';
begin
  if jsonb_typeof(payload) is distinct from 'object'
    or not(payload ?& array['external_event_id','provider_session_id','reference_media_version','result',
      'assurance_level','evidence_ref','checked_at','source_payload_sha256'])
    or payload-array['external_event_id','provider_session_id','reference_media_version','result',
      'assurance_level','evidence_ref','checked_at','source_payload_sha256'] <> '{}'::jsonb
    or jsonb_typeof(payload->'external_event_id') <> 'string' or length(btrim(payload->>'external_event_id')) not between 1 and 200
    or jsonb_typeof(payload->'provider_session_id') <> 'string' or length(btrim(payload->>'provider_session_id')) not between 1 and 200
    or jsonb_typeof(payload->'reference_media_version') <> 'number'
    or (case when jsonb_typeof(payload->'reference_media_version')='number' then
      (payload->>'reference_media_version')::numeric not between 1 and 2147483647
      or (payload->>'reference_media_version')::numeric <> trunc((payload->>'reference_media_version')::numeric)
      else true end)
    or coalesce(payload->>'result','') not in ('PASSED','FAILED')
    or (payload->'assurance_level' <> 'null'::jsonb and coalesce(payload->>'assurance_level','') !~ '^[A-Z0-9_]{1,64}$')
    or (payload->'evidence_ref' <> 'null'::jsonb and
      (length(payload->>'evidence_ref') > 256 or coalesce(payload->>'evidence_ref','') !~ '^[A-Za-z0-9._:-]+$'))
    or coalesce(payload->>'source_payload_sha256','') !~ '^[a-f0-9]{64}$'
    or jsonb_typeof(payload->'checked_at') <> 'string' or payload->>'checked_at' !~ timestamp_pattern then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_VERIFICATION_CALLBACK');
  end if;
  begin callback_checked_at:=(payload->>'checked_at')::timestamptz;
  exception when invalid_datetime_format or datetime_field_overflow or sqlstate '22009' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_VERIFICATION_CALLBACK');
  end;
  if callback_checked_at > statement_timestamp()+interval '5 minutes' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_VERIFICATION_CALLBACK');
  end if;
  event_id:=btrim(payload->>'external_event_id');
  provider_session:=btrim(payload->>'provider_session_id');
  payload_hash:=encode(sha256(convert_to(payload::text,'UTF8')),'hex');
  insert into private.webhook_inbox(provider,external_event_id,signature_valid,payload_hash)
    values(provider_name,event_id,true,payload_hash) on conflict(external_event_id) do nothing;
  if not found then
    select * into prior from private.webhook_inbox where external_event_id=event_id for update;
    if prior.provider<>provider_name or prior.payload_hash<>payload_hash or not prior.signature_valid then
      perform public.raise_command_error('VALIDATION_ERROR','VERIFICATION_EVENT_REUSED');
    end if;
    select * into check_row from public.verification_checks where id=prior.verification_check_id;
    return jsonb_build_object('entity_id',check_row.id,'state',check_row.result,'replayed',true);
  end if;
  -- Find the subject first, then use the collaboration lock and the model row
  -- before taking the check lock. This matches the photo-change trigger.
  select subject_user_id into subject_id from public.verification_checks
    where verification_checks.provider=provider_name and verification_checks.provider_session_id=provider_session;
  if not found then perform public.raise_command_error('NOT_FOUND','VERIFICATION_SESSION_NOT_FOUND'); end if;
  perform pg_catalog.pg_advisory_xact_lock(73024002);
  select * into model from public.model_profiles where user_id=subject_id for no key update;
  select * into check_row from public.verification_checks
    where verification_checks.provider=provider_name and verification_checks.provider_session_id=provider_session for update;
  if not found then perform public.raise_command_error('NOT_FOUND','VERIFICATION_SESSION_NOT_FOUND'); end if;
  if check_row.result <> 'PENDING' then perform public.raise_command_error('CONFLICT_RETRY','VERIFICATION_CHECK_NOT_PENDING'); end if;
  if not exists(select 1 from private.local_verification_subjects where user_id=check_row.subject_user_id) then
    perform public.raise_command_error('FORBIDDEN_SCOPE','FAKE_VERIFICATION_SUBJECT_DENIED');
  end if;
  outcome:=(payload->>'result')::public.verification_result;
  if check_row.reference_media_version <> model.profile_photo_version
    or check_row.reference_media_version <> (payload->>'reference_media_version')::integer then
    perform public.raise_command_error('CONFLICT_RETRY','VERIFICATION_REFERENCE_CHANGED');
  end if;
  if model.status <> 'ACTIVE' or model.profile_photo_media_id is null
    or check_row.created_at < statement_timestamp()-interval '30 minutes'
    or callback_checked_at < check_row.created_at-interval '1 minute' then
    perform public.raise_command_error('ILLEGAL_TRANSITION','VERIFICATION_SESSION_EXPIRED');
  end if;
  perform command._model_ready_photo(model.user_id,model.profile_photo_media_id);
  callback_checked_at:=least(callback_checked_at,statement_timestamp());
  callback_expires_at:=case when outcome='PASSED' then callback_checked_at+make_interval(days=>command._verification_config('verification_validity_days',365,1)) end;
  update public.verification_checks set result=outcome,assurance_level=nullif(btrim(payload->>'assurance_level'),''),
    evidence_ref=nullif(btrim(payload->>'evidence_ref'),''),checked_at=callback_checked_at,expires_at=callback_expires_at where id=check_row.id;
  update private.webhook_inbox set verification_check_id=check_row.id,processed_at=statement_timestamp()
    where webhook_inbox.provider=provider_name and webhook_inbox.external_event_id=event_id;
  perform command._refresh_model_agreement_readiness(check_row.subject_user_id);
  audit_id:=command._audit(gen_random_uuid(),null,'PROVIDER','verification.recordResult',
    'verification_check',check_row.id,null,null,jsonb_build_object('result','PENDING'),
    jsonb_build_object('result',outcome,'reference_media_version',check_row.reference_media_version));
  perform command._outbox(case when outcome='PASSED' then 'verification.succeeded' else 'verification.failed' end,
    'verification_check',check_row.id,jsonb_build_object('audit_event_id',audit_id,'subject_user_id',check_row.subject_user_id));
  return jsonb_build_object('entity_id',check_row.id,'state',outcome,'replayed',false);
end;
$$;

revoke all on function command._verification_config(text,integer,integer),command._require_verification_provider(),
  command._refresh_model_agreement_readiness(uuid),private.expire_verification_on_model_change(),
  command.verification_expire_due(),command.verification_start(jsonb),command.verification_record_result(jsonb)
  from public,anon,authenticated,service_role,edge_command,edge_verification;
grant execute on function command.verification_start(jsonb) to edge_command;
grant execute on function command.verification_record_result(jsonb) to edge_verification;
