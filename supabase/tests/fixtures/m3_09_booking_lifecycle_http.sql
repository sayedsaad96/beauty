-- Load after the preview and request fixtures on a disposable database.
do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'Booking lifecycle fixtures require a local test database';
  end if;
end $$;

insert into auth.users (id, phone) values
  ('3a000000-0000-4000-8000-000000000001', '+201012345690'),
  ('3a000000-0000-4000-8000-000000000002', '+201012345691');

with cases(id, code, status, origin, start_offset, completed_offset) as (values
  ('3a000000-0000-4000-8000-000000000011'::uuid, 'lifecycle-complete', 'CONFIRMED',
    'MARKETPLACE_DISCOVERY', interval '1 hour', null::interval),
  ('3a000000-0000-4000-8000-000000000012', 'lifecycle-no-show', 'CONFIRMED',
    'BRAND_SHARE_LINK', interval '-35 minutes', null),
  ('3a000000-0000-4000-8000-000000000013', 'lifecycle-window', 'COMPLETED',
    'MARKETPLACE_DISCOVERY', interval '-74 hours', interval '-71 hours'),
  ('3a000000-0000-4000-8000-000000000014', 'lifecycle-due', 'COMPLETED',
    'BRAND_SHARE_LINK', interval '-76 hours', interval '-73 hours'),
  ('3a000000-0000-4000-8000-000000000015', 'lifecycle-manual', 'CONFIRMED',
    'MANUAL_EXTERNAL', interval '-80 hours', null),
  ('3a000000-0000-4000-8000-000000000016', 'lifecycle-unknown', 'CONFIRMED',
    'UNKNOWN', interval '-4 hours', null),
  ('3a000000-0000-4000-8000-000000000017', 'lifecycle-old-no-show', 'NO_SHOW',
    'MARKETPLACE_DISCOVERY', interval '-74 hours', null)
)
insert into public.service_bookings (
  id, code, brand_id, branch_id, client_user_id, booking_status, booking_origin, external_channel,
  customer_relationship, location_mode, scheduled_start_at, scheduled_end_at, currency, subtotal_snapshot,
  total_snapshot, policy_id, policy_version, requires_approval_snapshot, created_via, created_by_user_id, completed_at
)
select id, code, '33000000-0000-4000-8000-000000000001', '33000000-0000-4000-8000-000000000002',
  case when origin <> 'MANUAL_EXTERNAL' then '3a000000-0000-4000-8000-000000000001'::uuid end,
  status, origin, case when origin = 'MANUAL_EXTERNAL' then 'WALK_IN' end, 'UNKNOWN', 'IN_BRANCH',
  now() + start_offset, now() + start_offset + interval '1 hour', 'EGP', 100, 100,
  '33000000-0000-4000-8000-000000000005', 1, false,
  case when origin = 'MANUAL_EXTERNAL' then 'BUSINESS_APP' else 'CLIENT_APP' end,
  case when origin = 'MANUAL_EXTERNAL' then '35000000-0000-4000-8000-000000000002'::uuid
    else '3a000000-0000-4000-8000-000000000001'::uuid end,
  now() + completed_offset
from cases;

insert into public.booking_deposits (booking_id, amount_snapshot, deposit_status)
  select id, 0, 'NOT_REQUIRED' from public.service_bookings where code like 'lifecycle-%';
insert into public.booking_events (
  booking_id, event_type, from_status, to_status, actor_user_id, actor_kind, created_at
) values (
  '3a000000-0000-4000-8000-000000000017', 'BOOKING_MARKED_NO_SHOW', 'CONFIRMED', 'NO_SHOW',
  '35000000-0000-4000-8000-000000000002', 'BRAND', now() - interval '73 hours'
);

select command._reserve_resources(jsonb_build_array(jsonb_build_object(
  'resource_id', '33000000-0000-4000-8000-000000000007', 'units', 1,
  'start_at', scheduled_start_at, 'end_at', scheduled_end_at
)), 'CONFIRMED_BOOKING', null, 'BOOKING_ALLOCATION', id)
from public.service_bookings where code in ('lifecycle-complete', 'lifecycle-no-show');
