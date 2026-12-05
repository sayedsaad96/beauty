begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select ok(has_function_privilege('edge_command', 'command.reserve_sms_otp(text,text,text)', 'execute')
  and not has_function_privilege('authenticated', 'command.reserve_sms_otp(text,text,text)', 'execute')
  and not has_function_privilege('anon', 'command.reserve_sms_otp(text,text,text)', 'execute'),
  'the SMS quota entry point is granted only to the Edge command role');
select throws_ok($$select command.reserve_sms_otp(repeat('a',64), null, repeat('b',64))$$,
  'P0001', 'SMS_HOOK_CONTEXT_REQUIRED', 'missing provider context cannot spend a quota');
select set_config('beauty.command_context', jsonb_build_object('principal_kind','authenticated',
  'provider','supabase_auth','scope','auth.send_sms','transaction_id',pg_current_xact_id()::text)::text,true);
select throws_ok($$select command.reserve_sms_otp(repeat('a',64), null, repeat('b',64))$$,
  'P0001', 'SMS_HOOK_CONTEXT_REQUIRED', 'authenticated contexts cannot authorize the Auth hook');
select set_config('beauty.command_context', jsonb_build_object('principal_kind','provider',
  'provider','supabase_auth','scope','auth.send_sms','transaction_id','0')::text,true);
select throws_ok($$select command.reserve_sms_otp(repeat('a',64), null, repeat('b',64))$$,
  'P0001', 'SMS_HOOK_CONTEXT_REQUIRED', 'a stale provider context is rejected');
select set_config('beauty.command_context', jsonb_build_object('principal_kind','provider',
  'provider','supabase_auth','scope','auth.send_sms','transaction_id',pg_current_xact_id()::text)::text,true);
select throws_ok($$select command.reserve_sms_otp('+201012345678', null, repeat('b',64))$$,
  'P0001', 'INVALID_SMS_QUOTA_KEY', 'phone numbers are never accepted as bucket keys');

select lives_ok($$select command.reserve_sms_otp(repeat('a',64), null, lpad(to_hex(i),64,'0'))
  from generate_series(1,5) as i$$, 'five requests for one phone are admitted without device metadata');
select throws_ok($$select command.reserve_sms_otp(repeat('a',64), null, lpad(to_hex(6),64,'0'))$$,
  'P0001', 'RATE_LIMIT_EXCEEDED', 'AT-42 the sixth phone request in the same hour is denied');
select throws_ok($$select command.reserve_sms_otp(repeat('c',64), null, lpad(to_hex(1),64,'0'))$$,
  'P0001', 'SMS_EVENT_ALREADY_CLAIMED', 'a duplicate event is rejected before spending another quota');
select lives_ok($$select command.reserve_sms_otp(lpad(to_hex(i),64,'0'), repeat('d',64), lpad(to_hex(i + 30),64,'0'))
  from generate_series(10,19) as i$$, 'ten requests to different phones from the same device are admitted');
select throws_ok($$select command.reserve_sms_otp(repeat('c',64), repeat('d',64), lpad(to_hex(20),64,'0'))$$,
  'P0001', 'RATE_LIMIT_EXCEEDED', 'AT-42 the eleventh request from one device is denied');
select is((select count(*) from private.rate_limit_buckets where bucket_key = 'auth.sms.phone:' || repeat('c',64)),
  0::bigint, 'device rejection and duplicate events do not debit the new phone');
select is((select count(*) from private.sms_otp_receipts where event_key = lpad(to_hex(20),64,'0')),
  0::bigint, 'device rejection rolls back the replay receipt');

insert into public.app_config (key, value, value_type, description, client_visible)
values ('otp_max_per_phone_per_hour', '1', 'number', 'test cap', false)
on conflict (key) do update set value = excluded.value;
select lives_ok($$select command.reserve_sms_otp(repeat('c',64), null, lpad(to_hex(20),64,'0'))$$,
  'the configured phone limit allows one request and a prior quota failure leaves its event reusable');
select throws_ok($$select command.reserve_sms_otp(repeat('c',64), null, lpad(to_hex(21),64,'0'))$$,
  'P0001', 'RATE_LIMIT_EXCEEDED', 'operator changes to the phone cap take effect immediately');
update public.app_config set value = '1.5' where key = 'otp_max_per_phone_per_hour';
select throws_ok($$select command.reserve_sms_otp(repeat('e',64), null, lpad(to_hex(22),64,'0'))$$,
  'P0001', 'SMS_QUOTA_INVALID', 'invalid quota configuration fails closed');

select * from finish();
rollback;
