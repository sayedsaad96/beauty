-- P1-08, P1-09, P1-10, P1-11 pgTAP verification (AT-55, AT-56, AT-61 P1 parts).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select is(
  (select count(*)::integer from public.feature_flags
   where key in ('loyalty_offers', 'follow_and_digest', 'marketing_campaigns', 'verified_referral_program')
     and enabled = true),
  0,
  'AT-55 AT-56 AT-61 growth P1 flags default OFF across all environments'
);

select has_table('public', 'loyalty_offers', 'AT-56 loyalty_offers table exists');
select has_table('public', 'loyalty_offer_redemptions', 'AT-56 loyalty_offer_redemptions table exists');
select has_table('public', 'brand_follows', 'AT-55 brand_follows table exists (brands only, no model leak)');
select has_table('public', 'marketing_campaigns', 'AT-61 marketing_campaigns table exists');
select has_table('public', 'marketing_campaign_deliveries', 'AT-55 marketing_campaign_deliveries table exists');
select has_table('public', 'referral_codes', 'AT-56 referral_codes table exists');
select has_table('public', 'referral_claims', 'AT-61 referral_claims table exists');

select is(
  (select count(*)::integer from pg_class
   where oid in (
     'public.loyalty_offers'::regclass,
     'public.loyalty_offer_redemptions'::regclass,
     'public.brand_follows'::regclass,
     'public.marketing_campaigns'::regclass,
     'public.marketing_campaign_deliveries'::regclass,
     'public.referral_codes'::regclass,
     'public.referral_claims'::regclass
   ) and not relrowsecurity),
  0,
  'AT-55 AT-56 AT-61 all growth P1 tables enforce RLS'
);

select has_function('command', 'p1_redeem_loyalty_offer', array['jsonb'], 'AT-56 loyalty redemption command exists');
select has_function('command', 'p1_toggle_brand_follow', array['jsonb'], 'AT-55 follow brand command exists');
select has_function('command', 'p1_select_digest_recipients', array['timestamp with time zone'], 'AT-55 digest recipient selector exists');
select has_function('command', 'admin_dry_run_campaign', array['jsonb'], 'AT-55 campaign consent dry-run exists');
select has_function('command', 'admin_approve_marketing_campaign', array['jsonb'], 'AT-61 campaign approval exists');
select has_function('command', 'p1_claim_referral', array['jsonb'], 'AT-56 AT-61 referral fraud-checked claim exists');

select * from finish();
rollback;
