begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

create function pg_temp.context_for(actor uuid, scope text) returns text language sql as $$
  select set_config('beauty.command_context', jsonb_build_object(
    'principal_kind', 'authenticated', 'actor_id', actor, 'aal', 'aal1',
    'scope', scope, 'transaction_id', pg_current_xact_id()::text)::text, true)
$$;
create function pg_temp.envelope(command_name text, key_id uuid, aggregate uuid, body jsonb)
returns jsonb language sql as $$
  select jsonb_build_object('command', command_name, 'request_id', gen_random_uuid(),
    'idempotency_key', key_id, 'aggregate_id', aggregate, 'expected_version', null, 'payload', body)
$$;
create function pg_temp.probe(statement text, out result_state text, out result_value jsonb)
returns record language plpgsql as $$
begin
  execute statement into result_value;
  result_state := '00000';
exception when others then
  get stacked diagnostics result_state = returned_sqlstate;
end
$$;

insert into auth.users (id, phone, raw_user_meta_data) values
 ('10700000-0000-4000-8000-000000000001', null, '{}'),
 ('10700000-0000-4000-8000-000000000002', null, '{}');
insert into public.legal_documents (id, doc_type, version, locale, body_md, status, published_at) values
 ('10700000-0000-4000-8000-000000000101', 'TERMS', 99001, 'ar', 'old', 'PUBLISHED', now() - interval '1 day'),
 ('10700000-0000-4000-8000-000000000102', 'TERMS', 99002, 'ar', 'latest', 'PUBLISHED', now()),
 ('10700000-0000-4000-8000-000000000103', 'PRIVACY', 99001, 'ar', 'privacy', 'PUBLISHED', now());

select pg_temp.context_for('10700000-0000-4000-8000-000000000001', 'account.updateProfile');
select lives_ok($$select command.account_update_profile(pg_temp.envelope('account.updateProfile', '10700000-0000-4000-8000-000000000201', null, '{"display_name":"  Test User  "}'))$$, 'profile update succeeds');
select is((select display_name from public.profiles where user_id = '10700000-0000-4000-8000-000000000001'), 'Test User', 'profile update saves display name');
select isnt((select result_state from pg_temp.probe($$select command.account_update_profile(pg_temp.envelope('account.updateProfile', '10700000-0000-4000-8000-000000000202', '10700000-0000-4000-8000-000000000002', '{"display_name":"Intruder"}'))$$)), '00000', 'profile update rejects another aggregate');

select pg_temp.context_for('10700000-0000-4000-8000-000000000001', 'account.acceptConsents');
select throws_ok($$select command.account_accept_consents(pg_temp.envelope('account.acceptConsents', '10700000-0000-4000-8000-000000000203', null, '{"consents":[{"consent_type":"TERMS","legal_document_id":"10700000-0000-4000-8000-000000000101"}]}'))$$,
  'P0001', 'LEGAL_DOCUMENT_VERSION_OUTDATED', 'superseded legal document is rejected');
select isnt((select result_state from pg_temp.probe($$select command.account_accept_consents(pg_temp.envelope('account.acceptConsents', '10700000-0000-4000-8000-000000000204', null, '{"consents":[{"consent_type":"TERMS","legal_document_id":"10700000-0000-4000-8000-000000000102"},{"consent_type":"TERMS","legal_document_id":"10700000-0000-4000-8000-000000000102"}]}'))$$)), '00000', 'duplicate consent types are rejected');
select isnt((select result_state from pg_temp.probe($$select command.account_accept_consents(pg_temp.envelope('account.acceptConsents', '10700000-0000-4000-8000-000000000205', null, '{"consents":[{"consent_type":"PRIVACY","legal_document_id":"10700000-0000-4000-8000-000000000103"},{"consent_type":"TERMS","legal_document_id":"10700000-0000-4000-8000-000000000101"}]}'))$$)), '00000', 'one invalid consent rejects the entire batch');
select is((select count(*) from public.user_consents where user_id = '10700000-0000-4000-8000-000000000001'), 0::bigint, 'invalid batches leave no partial consent records');
select lives_ok($$select command.account_accept_consents(pg_temp.envelope('account.acceptConsents', '10700000-0000-4000-8000-000000000206', null, '{"consents":[{"consent_type":"TERMS","legal_document_id":"10700000-0000-4000-8000-000000000102"},{"consent_type":"ADULT_DECLARATION","legal_document_id":null}]}'))$$, 'latest document and adult declaration are accepted together');
select ok(exists(select 1 from public.user_consents where user_id = '10700000-0000-4000-8000-000000000001' and consent_type = 'ADULT_DECLARATION' and legal_document_id is null and granted and granted_at is not null), 'adult declaration records granted timestamp without a document');
select ok(exists(select 1 from public.user_consents where user_id = '10700000-0000-4000-8000-000000000001' and consent_type = 'TERMS' and legal_document_id = '10700000-0000-4000-8000-000000000102' and granted), 'latest terms acceptance is recorded');

select pg_temp.context_for('10700000-0000-4000-8000-000000000001', 'account.registerPushDevice');
create temporary table registration as select command.account_register_push_device(pg_temp.envelope('account.registerPushDevice', '10700000-0000-4000-8000-000000000207', null, jsonb_build_object('token_fingerprint', repeat('a',64), 'token_ciphertext', '01' || repeat('ab',29), 'platform', 'android'))) as response;
select is(command.account_register_push_device(pg_temp.envelope('account.registerPushDevice', '10700000-0000-4000-8000-000000000207', null, jsonb_build_object('token_fingerprint', repeat('a',64), 'token_ciphertext', '01' || repeat('cd',29), 'platform', 'android'))), (select response from registration), 'push replay ignores randomized encrypted bytes');
select is((select user_id::text from private.push_devices where token_fingerprint = repeat('a',64)), '10700000-0000-4000-8000-000000000001', 'registration associates device with actor');
select is((select encode(token_ciphertext, 'hex') from private.push_devices where token_fingerprint = repeat('a',64)),
  '01' || repeat('ab',29), 'AT-40 retains the protected payload from the first submission');
select throws_ok($$select command.account_register_push_device(pg_temp.envelope('account.registerPushDevice', '10700000-0000-4000-8000-000000000211', null, '{"token":"plaintext-fixture","platform":"android"}'))$$,
  'P0001', 'INVALID_PUSH_DEVICE', 'AT-40 SQL rejects plaintext registration');
select ok(not has_function_privilege('authenticated','command.account_register_push_device(jsonb)','execute')
  and not has_function_privilege('edge_command','command._execute_account_command(jsonb,text)','execute')
  and has_function_privilege('edge_command','command.account_register_push_device(jsonb)','execute'),
  'only Edge is granted the explicit account entry point');
select pg_temp.context_for('10700000-0000-4000-8000-000000000002', 'account.registerPushDevice');
select lives_ok($$select command.account_register_push_device(pg_temp.envelope('account.registerPushDevice', '10700000-0000-4000-8000-000000000208', null, jsonb_build_object('token_fingerprint', repeat('a',64), 'token_ciphertext', '01' || repeat('ef',29), 'platform', 'android')))$$, 'another user can register the same device token');
select is((select user_id::text from private.push_devices where token_fingerprint = repeat('a',64)), '10700000-0000-4000-8000-000000000002', 'token transfer changes device owner');
select pg_temp.context_for('10700000-0000-4000-8000-000000000001', 'account.unregisterPushDevice');
select isnt((select result_state from pg_temp.probe($$select command.account_unregister_push_device(pg_temp.envelope('account.unregisterPushDevice', '10700000-0000-4000-8000-000000000209', null, jsonb_build_object('device_id', (select id from private.push_devices where token_fingerprint = repeat('a',64)))))$$)), '00000', 'previous owner cannot unregister transferred device');
select ok((select revoked_at is null from private.push_devices where token_fingerprint = repeat('a',64)), 'denied unregister leaves transferred device active');
select pg_temp.context_for('10700000-0000-4000-8000-000000000002', 'account.unregisterPushDevice');
select lives_ok($$select command.account_unregister_push_device(pg_temp.envelope('account.unregisterPushDevice', '10700000-0000-4000-8000-000000000212', null, jsonb_build_object('device_id', (select id from private.push_devices where token_fingerprint = repeat('a',64)))))$$,
  'AT-40 the current owner can revoke the device');
select ok((select revoked_at is not null from private.push_devices where token_fingerprint = repeat('a',64)), 'device revocation is persisted');

select pg_temp.context_for('10700000-0000-4000-8000-000000000001', 'account.requestDeletion');
create temporary table outbox_before_deletion as select count(*) as n from private.outbox_events;
create temporary table deletion as select command.account_request_deletion(pg_temp.envelope('account.requestDeletion', '10700000-0000-4000-8000-000000000210', null, '{}'::jsonb)) as response;
select is((select account_status::text from public.profiles where user_id = '10700000-0000-4000-8000-000000000001'), 'DELETION_PENDING', 'deletion request changes account status');
select is(command.account_request_deletion(pg_temp.envelope('account.requestDeletion', '10700000-0000-4000-8000-000000000210', null, '{}'::jsonb)), (select response from deletion), 'deletion replay succeeds after status becomes pending');
select is((select count(*) from private.outbox_events) - (select n from outbox_before_deletion), 1::bigint, 'deletion and replay emit exactly one outbox event');
select throws_ok($$select command.account_request_deletion(pg_temp.envelope('account.requestDeletion', '10700000-0000-4000-8000-000000000213', null, '{}'::jsonb))$$,
  'P0001', 'ACCOUNT_DELETION_ALREADY_PENDING', 'a different key cannot queue deletion again');

select * from finish();
rollback;
