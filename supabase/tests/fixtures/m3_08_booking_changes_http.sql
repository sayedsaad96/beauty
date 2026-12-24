-- Load after the preview, request and confirmation fixtures on a disposable database.
do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'Booking changes require a local test database';
  end if;
end $$;

insert into auth.users (id, phone)
values ('39000000-0000-4000-8000-000000000010', '+201012345689');

insert into public.policies (id, brand_id, cancellation_rules, reschedule_rules, refund_rules)
values ('39000000-0000-4000-8000-000000000005', '33000000-0000-4000-8000-000000000001',
  '{"client_allowed":true,"cutoff_minutes":120}', '{"cutoff_minutes":120}',
  '{"on_cancellation":{"CANCELLED_BY_CLIENT":true}}');
insert into public.services (id, brand_id, category_id, name)
values ('39000000-0000-4000-8000-000000000006', '33000000-0000-4000-8000-000000000001',
  '33000000-0000-4000-8000-000000000003', 'Makeup with cancellation rules');
insert into public.branch_services (id, brand_id, branch_id, service_id, price_amount, duration_min,
  location_modes, deposit_mode, deposit_value, hold_policy, policy_id)
values ('39000000-0000-4000-8000-000000000007', '33000000-0000-4000-8000-000000000001',
  '33000000-0000-4000-8000-000000000002', '39000000-0000-4000-8000-000000000006', 150, 60,
  array['IN_BRANCH']::public.location_mode[], 'FIXED', 50, 'HOLD_ON_DEPOSIT',
  '39000000-0000-4000-8000-000000000005');
insert into public.resource_capacity_rules (brand_id, branch_id, branch_service_id, resource_type, units_per_quantity)
values ('33000000-0000-4000-8000-000000000001', '33000000-0000-4000-8000-000000000002',
  '39000000-0000-4000-8000-000000000007', 'PERSON', 1);
