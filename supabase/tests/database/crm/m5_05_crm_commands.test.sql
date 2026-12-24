begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql

create function pg_temp.crm_request(scope text, p jsonb, target uuid default null,
  version integer default null, idem uuid default gen_random_uuid()) returns jsonb language sql
as $$ select jsonb_build_object('command',scope,'payload',p || '{"brand_id":"33000000-0000-4000-8000-000000000001"}',
  'request_id',gen_random_uuid(),'idempotency_key',idem,'expected_version',version,'aggregate_id',target) $$;

create function pg_temp.crm_context(actor uuid, scope text) returns text language sql
as $$ select set_config('beauty.command_context',jsonb_build_object('principal_kind','authenticated',
  'actor_id',actor,'aal','aal1','scope',scope,'transaction_id',pg_current_xact_id()::text)::text,true) $$;

select pg_temp.crm_context('35000000-0000-4000-8000-000000000003','crm.upsertCustomer');
select throws_ok($$select command.crm_customer_command(pg_temp.crm_request('crm.upsertCustomer',
  '{"display_name":"Test"}'))$$,'P0001','CRM_OWNER_REQUIRED','manager cannot change brand-wide customer identity');

select pg_temp.crm_context('35000000-0000-4000-8000-000000000002','crm.upsertCustomer');
create temp table crm_request_fixture as
select pg_temp.crm_request('crm.upsertCustomer','{"display_name":"Local customer","phone_e164":"+201012345678"}') req;
create temp table crm_customer_fixture as
select command.crm_customer_command(req) result from crm_request_fixture;
select is((select result->>'state' from crm_customer_fixture),'SAVED','owner can create a customer');
select is((select command.crm_customer_command(req) from crm_request_fixture),(select result from crm_customer_fixture),
  'retry returns the original customer and audit IDs');
create function pg_temp.crm_customer_id() returns uuid language sql
as $$ select (result->>'entity_id')::uuid from crm_customer_fixture $$;
select ok((select linked_user_id is null and created_via='BUSINESS_APP'
  and phone_source='ENTERED_BY_BRAND' from public.brand_customers where id=pg_temp.crm_customer_id()),
  'same phone as an existing user never links a manual record');
select is((select count(*) from public.brand_customers where id=pg_temp.crm_customer_id()),1::bigint,
  'idempotency leaves one manual record');
select throws_ok($$select command.crm_customer_command(pg_temp.crm_request('crm.upsertCustomer',
  '{"display_name":"Invalid","linked_user_id":"35000000-0000-4000-8000-000000000001"}'))$$,
  'P0001','INVALID_CRM_REQUEST','caller cannot submit a link to an account');
select throws_ok($$select command.crm_customer_command(pg_temp.crm_request('crm.upsertCustomer',
  '{"display_name":"Stale"}',pg_temp.crm_customer_id(),2))$$,
  'P0001','CRM_CUSTOMER_VERSION_CHANGED','update checks the customer version');

select pg_temp.crm_context('35000000-0000-4000-8000-000000000002','crm.addNote');
select is(command.crm_customer_command(pg_temp.crm_request('crm.addNote',
  '{"branch_id":"33000000-0000-4000-8000-000000000002","body":"Synthetic note"}',pg_temp.crm_customer_id(),1))->>'state',
  'NOTE_ADDED','owner can add a note to their branch');

select pg_temp.crm_context('35000000-0000-4000-8000-000000000002','crm.recordConsent');
select is(command.crm_customer_command(pg_temp.crm_request('crm.recordConsent',
  '{"consent_type":"CONTACT_FOR_BOOKING","granted":true}',pg_temp.crm_customer_id(),1))->>'state',
  'CONSENT_RECORDED','owner records purpose-limited consent');

update public.service_bookings set brand_customer_id=pg_temp.crm_customer_id()
where id='3a000000-0000-4000-8000-000000000011';
insert into public.booking_private_details(booking_id,contact_phone_e164)
values ('3a000000-0000-4000-8000-000000000011','+201012345678');

set local role authenticated;
set local request.jwt.claim.sub='35000000-0000-4000-8000-000000000001';
select is((select count(*) from public.v_brand_customers),0::bigint,'unrelated account cannot find the record');
set local request.jwt.claim.sub='35000000-0000-4000-8000-000000000002';
select is((select phone_e164 from public.v_brand_customers),'+201012345678','owner sees the authorized contact');
reset role;

select pg_temp.crm_context('35000000-0000-4000-8000-000000000002','crm.eraseCustomer');
create temp table crm_erase_fixture as
select pg_temp.crm_request('crm.eraseCustomer','{}',pg_temp.crm_customer_id(),1) req;
select is((select command.crm_customer_command(req)->>'state' from crm_erase_fixture),'ERASED','owner can erase the CRM record');
select is((select command.crm_customer_command(req)->>'state' from crm_erase_fixture),'ERASED','same erase request can be retried');
select ok((select erased_at is not null and phone_e164 is null and linked_user_id is null
  and display_name='عميلة محذوفة' from public.brand_customers where id=pg_temp.crm_customer_id()),'erasure anonymizes the customer');
select is((select count(*) from public.brand_customer_notes where brand_customer_id=pg_temp.crm_customer_id()),
  0::bigint,'erasure removes free-text notes');
select ok((select contact_phone_e164 is null from public.booking_private_details
  where booking_id='3a000000-0000-4000-8000-000000000011'),'erasure clears the booking contact copy');
select is((select count(*) from public.service_bookings where brand_customer_id=pg_temp.crm_customer_id()),1::bigint,
  'historical booking remains linked to the anonymized record');
select throws_ok($$update public.service_bookings set brand_customer_id=pg_temp.crm_customer_id()
  where id='3a000000-0000-4000-8000-000000000012'$$,'P0001','CUSTOMER_NOT_AUTHORIZED','new links to erased CRM records are rejected');

select ok(not exists(select 1 from public.audit_events where target_id=pg_temp.crm_customer_id()
  and (after::text like '%2010123%' or after::text like '%Synthetic note%')),'audit retains action metadata without customer content');
select * from finish();
rollback;

