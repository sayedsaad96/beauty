begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

-- AT-16 and AT-38 (eligibility).
select ok(has_function_privilege('edge_command', 'command.booking_complete(jsonb)', 'EXECUTE'),
  'Edge command role can complete the booking');
select ok(has_function_privilege('edge_command', 'command.booking_client_ack_completion(jsonb)', 'EXECUTE'),
  'Edge command role can acknowledge completion');
select ok(has_function_privilege('edge_command', 'command.booking_mark_no_show(jsonb)', 'EXECUTE'),
  'Edge command role can record a no-show');
select ok(has_function_privilege('edge_command', 'command.booking_report_dispute(jsonb)', 'EXECUTE'),
  'Edge command role can open a dispute');
select ok(not has_function_privilege('authenticated', 'command.booking_complete(jsonb)', 'EXECUTE'),
  'authenticated clients cannot bypass the command boundary');
select ok(not has_function_privilege('anon', 'command.booking_report_dispute(jsonb)', 'EXECUTE'),
  'anonymous role cannot report booking disputes directly');
select ok(not has_function_privilege('service_role', 'command.booking_mark_no_show(jsonb)', 'EXECUTE'),
  'generic service role has no no-show bypass');
select ok(not has_function_privilege('edge_command', 'command._recompute_review_eligibility(uuid)', 'EXECUTE'),
  'review recomputation is internal to trusted SQL');
select is((select value #>> '{}' from public.app_config where key = 'no_show_grace_minutes'),
  '30', 'migration supplies the default no-show grace');

set local beauty.seed_environment = 'local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql

create function pg_temp.lifecycle(
  p_actor text, p_scope text, p_booking text, p_version integer, p_payload jsonb default '{}'
) returns jsonb language plpgsql as $$
declare
  req jsonb;
  actor uuid := case p_actor
    when 'owner' then '35000000-0000-4000-8000-000000000002'::uuid
    when 'manager' then '35000000-0000-4000-8000-000000000003'::uuid
    when 'outsider' then '3a000000-0000-4000-8000-000000000002'::uuid
    else '3a000000-0000-4000-8000-000000000001'::uuid end;
begin
  perform set_config('beauty.command_context', jsonb_build_object(
    'scope', p_scope, 'principal_kind', 'authenticated', 'actor_id', actor,
    'transaction_id', pg_current_xact_id()::text, 'aal', 'aal1')::text, true);
  req := jsonb_build_object('command', p_scope, 'request_id', gen_random_uuid(),
    'idempotency_key', gen_random_uuid(), 'aggregate_id',
    (select id from public.service_bookings where code = 'lifecycle-' || p_booking),
    'expected_version', p_version, 'payload', p_payload);
  case p_scope
    when 'booking.complete' then return command.booking_complete(req);
    when 'booking.clientAckCompletion' then return command.booking_client_ack_completion(req);
    when 'booking.markNoShow' then return command.booking_mark_no_show(req);
    when 'booking.reportDispute' then return command.booking_report_dispute(req);
    else raise exception 'Unexpected lifecycle test command';
  end case;
end $$;

select throws_ok($$select pg_temp.lifecycle('manager', 'booking.complete', 'complete', 1)$$,
  'P0001', 'BOOKINGS_MANAGE_REQUIRED', 'manual create permission cannot complete a booking');
select throws_ok($$select pg_temp.lifecycle('owner', 'booking.complete', 'complete', 1)$$,
  'P0001', 'BOOKING_NOT_STARTED', 'completion is refused before scheduled start');
select throws_ok($$select pg_temp.lifecycle('client', 'booking.clientAckCompletion', 'complete', 1)$$,
  'P0001', 'BOOKING_NOT_COMPLETED', 'client cannot acknowledge early');
update public.service_bookings set scheduled_start_at = clock_timestamp() - interval '1 minute'
where code = 'lifecycle-complete';
select is(pg_temp.lifecycle('owner', 'booking.complete', 'complete', 1)->>'state', 'COMPLETED',
  'an authorized employee can complete a started booking');
select ok((select completed_at is not null and review_eligible_at is null
  from public.service_bookings where code = 'lifecycle-complete'), 'business completion alone waits for the client or window');
select is((select reservation_status::text from public.resource_reservations
  where source_id = (select id from public.service_bookings where code = 'lifecycle-complete')),
  'ACTIVE', 'the completion preserves reservations for history');
select throws_ok($$select pg_temp.lifecycle('owner', 'booking.clientAckCompletion', 'complete', 2)$$,
  'P0001', 'BOOKING_CLIENT_REQUIRED', 'employee cannot acknowledge on behalf of the client');
select throws_ok($$select pg_temp.lifecycle('client', 'booking.clientAckCompletion', 'complete', 1)$$,
  'P0001', 'VERSION_CONFLICT', 'acknowledgement requires the current booking version');
select is(pg_temp.lifecycle('client', 'booking.clientAckCompletion', 'complete', 2)->>'state', 'COMPLETED',
  'owning client acknowledges completion');
select ok((select client_completion_ack_at is not null and review_eligible_at is not null
  from public.service_bookings where code = 'lifecycle-complete'), 'acknowledged, attributed booking becomes eligible');
select throws_ok($$select pg_temp.lifecycle('outsider', 'booking.reportDispute', 'complete', 3, '{"reason_code":"QUALITY"}')$$,
  'P0001', 'BOOKINGS_MANAGE_REQUIRED', 'unrelated users cannot open a booking dispute');
select is(pg_temp.lifecycle('client', 'booking.reportDispute', 'complete', 3, '{"reason_code":"QUALITY"}')->>'state',
  'COMPLETED', 'a dispute leaves the booking state unchanged');
select ok((select review_eligible_at is null from public.service_bookings where code = 'lifecycle-complete'),
  'a new dispute revokes review eligibility after acknowledgement');
select is((select count(*)::int from public.booking_disputes
  where booking_id = (select id from public.service_bookings where code = 'lifecycle-complete') and dispute_status = 'OPEN'),
  1, 'dispute is recorded as open');

select is(command._recompute_review_eligibility('3a000000-0000-4000-8000-000000000013'), null::timestamptz,
  'booking remains ineligible at 71 hours with no acknowledgement');
select ok(command._recompute_review_eligibility('3a000000-0000-4000-8000-000000000014') is not null,
  'an uncontested 73-hour-old attributed completion is eligible');
select is(pg_temp.lifecycle('owner', 'booking.reportDispute', 'window', 1, '{"reason_code":"OTHER"}')->>'state',
  'COMPLETED', 'the brand can report a concern');
select is(pg_temp.lifecycle('client', 'booking.clientAckCompletion', 'window', 2)->>'state',
  'COMPLETED', 'client acknowledgement can be recorded in the presence of a dispute');
select ok((select client_completion_ack_at is not null and review_eligible_at is null
  from public.service_bookings where code = 'lifecycle-window'), 'the open dispute takes precedence over acknowledgement');
update public.booking_disputes set dispute_status = 'UNDER_REVIEW'
where booking_id = '3a000000-0000-4000-8000-000000000013';
select is(command._recompute_review_eligibility('3a000000-0000-4000-8000-000000000013'), null::timestamptz,
  'under-review disputes also freeze eligibility');

select is(pg_temp.lifecycle('owner', 'booking.complete', 'manual', 1)->>'state',
  'COMPLETED', 'manual booking can be completed for business history');
update public.service_bookings set completed_at = clock_timestamp() - interval '74 hours' where code = 'lifecycle-manual';
select is(command._recompute_review_eligibility('3a000000-0000-4000-8000-000000000015'), null::timestamptz,
  'manual booking remains ineligible even after the dispute window');

update public.app_config set value = '45'::jsonb where key = 'no_show_grace_minutes';
select throws_ok($$select pg_temp.lifecycle('owner', 'booking.markNoShow', 'no-show', 1)$$,
  'P0001', 'NO_SHOW_GRACE_NOT_ELAPSED', 'configured grace overrides the 30-minute default');
update public.service_bookings set scheduled_start_at = clock_timestamp() - interval '46 minutes'
where code = 'lifecycle-no-show';
select is(pg_temp.lifecycle('owner', 'booking.markNoShow', 'no-show', 1)->>'state',
  'NO_SHOW', 'no-show allowed after the configured grace');
select is(pg_temp.lifecycle('client', 'booking.reportDispute', 'no-show', 2, '{"reason_code":"NO_SHOW_CONTESTED"}')->>'state',
  'NO_SHOW', 'owning client can challenge a recently recorded no-show');
select throws_ok($$select pg_temp.lifecycle('client', 'booking.reportDispute', 'old-no-show', 1, '{"reason_code":"NO_SHOW_CONTESTED"}')$$,
  'P0001', 'NO_SHOW_DISPUTE_WINDOW_CLOSED', 'client challenge respects the age of the mark');
select throws_ok($$select pg_temp.lifecycle('client', 'booking.reportDispute', 'old-no-show', 1, '{"reason_code":"OTHER"}')$$,
  'P0001', 'NO_SHOW_DISPUTE_WINDOW_CLOSED', 'a different reason does not bypass the client deadline');

select * from finish();
rollback;
