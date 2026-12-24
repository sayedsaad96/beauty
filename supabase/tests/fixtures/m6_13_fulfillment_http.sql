do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'The fulfillment fixture requires a disposable local database';
  end if;
end;
$$;

-- Reuse a synthetic agreement from the phone-share fixture with its own signed fee.
insert into public.agreement_versions(id,agreement_id,version_no,terms,created_by)
values ('61300000-0000-4000-8000-000000000051','61200000-0000-4000-8000-000000000032',
  2,'{"compensation":{"type":"PAID","payer":"BRAND","payee":"MODEL","amount":400,"currency":"EGP"}}',
  '60300000-0000-4000-8000-000000000001');
insert into public.agreement_signatures(agreement_version_id,party,actor_user_id)
values ('61300000-0000-4000-8000-000000000051','BRAND','60300000-0000-4000-8000-000000000001'),
  ('61300000-0000-4000-8000-000000000051','MODEL','60500000-0000-4000-8000-000000000002');
update public.collaboration_agreements
set active_version_id='61300000-0000-4000-8000-000000000051',
  confirmed_version_id='61300000-0000-4000-8000-000000000051'
where id='61200000-0000-4000-8000-000000000032';
insert into public.agreement_fulfillments(agreement_id) values ('61200000-0000-4000-8000-000000000032');
insert into public.agreement_payment_summaries(agreement_id,payment_status)
values ('61200000-0000-4000-8000-000000000032','AWAITING_PAYMENT');
