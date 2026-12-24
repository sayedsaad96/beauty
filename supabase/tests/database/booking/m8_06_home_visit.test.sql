begin;
create extension if not exists pgtap with schema extensions;
set local search_path=extensions,public,pg_catalog;
select no_plan();
grant execute on all functions in schema extensions to authenticated;
set local beauty.seed_environment='local';
\ir ../../fixtures/m3_03_booking_http.sql
\ir ../../fixtures/m3_05_request_http.sql
\ir ../../fixtures/m3_09_booking_lifecycle_http.sql

update public.service_bookings set location_mode='CLIENT_HOME',booking_status='AWAITING_DEPOSIT'
where id='3a000000-0000-4000-8000-000000000011';
insert into public.booking_private_details(booking_id,address_text,address_notes,contact_phone_e164)
values ('3a000000-0000-4000-8000-000000000011','Synthetic address','Synthetic directions','+201111112345');
select ok(not has_table_privilege('anon','public.v_home_visit_card','SELECT'),'anonymous users cannot read home visits');
set local role authenticated;
set local request.jwt.claim.sub='35000000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_home_visit_card),1::bigint,'owner sees the visit summary before confirmation');
select ok((select address_text is null and address_notes is null from public.v_home_visit_card),
  'pending deposit keeps exact address and directions private');
reset role;
update public.service_bookings set booking_status='CONFIRMED' where id='3a000000-0000-4000-8000-000000000011';
set local role authenticated;
select is((select address_text from public.v_home_visit_card),'Synthetic address','confirmed home address is available to the brand');
set local request.jwt.claim.sub='3a000000-0000-4000-8000-000000000002';
select is((select count(*) from public.v_home_visit_card),0::bigint,'unrelated users cannot read the visit card');
reset role;
select * from finish();
rollback;
