-- P1-04, P1-05, P1-06, P1-07 pgTAP verification (AT-19, AT-45, AT-46, AT-47, AT-48).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select is(
  (select count(*)::integer from public.feature_flags
   where key in ('MARKETPLACE_COMMISSION', 'PAID_SUBSCRIPTIONS', 'featured_placement', 'promoted_casting')
     and enabled = true),
  0,
  'AT-19 AT-45 AT-47 AT-48 monetization P1 flags default OFF across all environments'
);

select has_table('public', 'fee_ledger', 'AT-19 fee_ledger table exists');
select has_table('public', 'fee_ledger_disputes', 'AT-19 fee_ledger_disputes table exists');
select has_table('public', 'paid_subscription_receipts', 'AT-45 paid_subscription_receipts table exists');
select has_table('public', 'featured_placements', 'AT-47 featured_placements table exists');
select has_table('public', 'promoted_castings', 'AT-48 promoted_castings table exists');

select is(
  (select count(*)::integer from pg_class
   where oid in (
     'public.fee_ledger'::regclass,
     'public.fee_ledger_disputes'::regclass,
     'public.paid_subscription_receipts'::regclass,
     'public.featured_placements'::regclass,
     'public.promoted_castings'::regclass
   ) and not relrowsecurity),
  0,
  'AT-19 AT-45 AT-47 AT-48 all monetization P1 tables enforce RLS'
);

select is(
  (select count(*)::integer from public.v_p1_featured_placements),
  0,
  'AT-47 featured placements view returns empty when featured_placement flag is OFF'
);

select has_function('command', 'p1_record_commission_entry', array['jsonb'], 'AT-19 commission eligibility command exists');
select has_function('command', 'p1_open_commission_dispute', array['jsonb'], 'AT-19 commission dispute command exists');
select has_function('private', 'resolve_brand_entitlement_precedence', array['uuid'], 'AT-46 entitlement precedence helper exists');
select has_function('command', 'p1_verify_subscription_receipt', array['jsonb'], 'AT-45 receipt verifier exists');
select has_function('command', 'admin_approve_featured_placement', array['jsonb'], 'AT-47 featured placement approval exists');
select has_function('command', 'p1_promote_casting', array['jsonb'], 'AT-48 promoted casting command exists');

select * from finish();
rollback;
