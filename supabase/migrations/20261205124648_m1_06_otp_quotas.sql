create table private.sms_otp_receipts (
  event_key text primary key check (event_key ~ '^[0-9a-f]{64}$'),
  expires_at timestamptz not null
);
create index sms_otp_receipts_expiry_idx on private.sms_otp_receipts (expires_at);
alter table private.sms_otp_receipts enable row level security;
revoke all on private.sms_otp_receipts from public, anon, authenticated, service_role, edge_command;

create function command._otp_quota(p_key text, p_default integer)
returns integer language plpgsql stable set search_path = ''
as $$
declare
  configured jsonb;
  quota numeric;
begin
  select config.value into configured from public.app_config as config where config.key = p_key;
  if not found then return p_default; end if;
  if jsonb_typeof(configured) is distinct from 'number' then
    perform public.raise_command_error('VALIDATION_ERROR', 'SMS_QUOTA_INVALID');
  end if;
  quota := configured::text::numeric;
  if quota <> trunc(quota) or quota < 1 or quota > 2147483647 then
    perform public.raise_command_error('VALIDATION_ERROR', 'SMS_QUOTA_INVALID');
  end if;
  return quota::integer;
end;
$$;

create function command.reserve_sms_otp(p_phone_key text, p_device_key text, p_event_key text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  ctx jsonb;
  checked_at timestamptz := clock_timestamp();
begin
  begin
    ctx := nullif(current_setting('beauty.command_context', true), '')::jsonb;
  exception when invalid_text_representation then
    perform public.raise_command_error('UNAUTHENTICATED', 'SMS_HOOK_CONTEXT_REQUIRED');
  end;
  if jsonb_typeof(ctx) is distinct from 'object'
    or ctx->>'principal_kind' is distinct from 'provider'
    or ctx->>'provider' is distinct from 'supabase_auth'
    or ctx->>'scope' is distinct from 'auth.send_sms'
    or jsonb_typeof(ctx->'transaction_id') is distinct from 'string'
    or ctx->>'transaction_id' is distinct from pg_current_xact_id_if_assigned()::text
    or ctx ?| array['actor_id', 'aal', 'verified_mfa_time', 'job'] then
    perform public.raise_command_error('UNAUTHENTICATED', 'SMS_HOOK_CONTEXT_REQUIRED');
  end if;
  if p_phone_key is null or p_phone_key !~ '^[0-9a-f]{64}$'
    or p_event_key is null or p_event_key !~ '^[0-9a-f]{64}$'
    or (p_device_key is not null and p_device_key !~ '^[0-9a-f]{64}$') then
    perform public.raise_command_error('VALIDATION_ERROR', 'INVALID_SMS_QUOTA_KEY');
  end if;

  delete from private.sms_otp_receipts as receipt where receipt.event_key in (
    select expired.event_key from private.sms_otp_receipts as expired
    where expired.expires_at < checked_at order by expired.expires_at limit 32 for update skip locked
  );
  -- Cover the entire acceptance window for a signature up to five minutes ahead.
  insert into private.sms_otp_receipts (event_key, expires_at)
  values (p_event_key, checked_at + interval '11 minutes') on conflict do nothing;
  if not found then
    perform public.raise_command_error('VALIDATION_ERROR', 'SMS_EVENT_ALREADY_CLAIMED');
  end if;

  perform command._rate_limit('auth.sms.phone:' || p_phone_key, 3600,
    command._otp_quota('otp_max_per_phone_per_hour', 5));
  if p_device_key is not null then
    perform command._rate_limit('auth.sms.device:' || p_device_key, 86400,
      command._otp_quota('otp_max_per_device_per_day', 10));
  end if;
end;
$$;

revoke all on function command._otp_quota(text, integer), command.reserve_sms_otp(text, text, text)
  from public, anon, authenticated, service_role, edge_command;
grant execute on function command.reserve_sms_otp(text, text, text) to edge_command;

comment on function command.reserve_sms_otp(text, text, text) is
  'Reserves a verified Supabase Send SMS event and atomically debits phone and optional device quotas using hashed keys.';
