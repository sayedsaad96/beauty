\ir m3_03_booking_http.sql
\ir m3_05_request_http.sql

insert into auth.users(id) values ('90600000-0000-4000-8000-000000000001'),('90600000-0000-4000-8000-000000000002');
insert into public.admin_staff_memberships(user_id,staff_role)
values ('90600000-0000-4000-8000-000000000001','OWNER_SUPERADMIN'),('90600000-0000-4000-8000-000000000002','TRUST_SAFETY');
insert into public.service_bookings(id,code,brand_id,branch_id,client_user_id,booking_status,booking_origin,
  customer_relationship,location_mode,scheduled_start_at,scheduled_end_at,currency,subtotal_snapshot,
  total_snapshot,policy_id,policy_version,requires_approval_snapshot,created_via,created_by_user_id,completed_at,client_completion_ack_at)
values ('90600000-0000-4000-8000-000000000012','m9-06-completed-booking','33000000-0000-4000-8000-000000000001',
  '33000000-0000-4000-8000-000000000002','35000000-0000-4000-8000-000000000001','COMPLETED','MARKETPLACE_DISCOVERY',
  'UNKNOWN','IN_BRANCH',now()-interval '2 hours',now()-interval '1 hour','EGP',100,100,
  '33000000-0000-4000-8000-000000000005',1,false,'CLIENT_APP','35000000-0000-4000-8000-000000000001',now(),now());
insert into public.booking_disputes(id,booking_id,opened_by,dispute_status,reason_code)
values ('90600000-0000-4000-8000-000000000010','90600000-0000-4000-8000-000000000012',
  '35000000-0000-4000-8000-000000000001','OPEN','DEPOSIT');
insert into public.booking_deposits(booking_id,amount_snapshot,deposit_status,verified_at,verified_by,payment_reference)
values ('90600000-0000-4000-8000-000000000012',30,'VERIFIED_MANUALLY',now(),
  '35000000-0000-4000-8000-000000000002','synthetic-private-reference');
