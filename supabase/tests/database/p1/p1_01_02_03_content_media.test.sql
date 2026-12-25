-- P1-01, P1-02, P1-03 pgTAP verification (AT-04, AT-07, AT-58 P1 parts).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = extensions, public, pg_catalog;
select no_plan();

select is(
  (select count(*)::integer from public.feature_flags
   where key in ('editorial_collections_rail', 'PORTFOLIO_VIDEO', 'cms_scheduling')
     and enabled = true),
  0,
  'AT-04 AT-07 AT-58 content/media P1 flags default OFF across all environments'
);

select is(
  (select count(*)::integer from public.v_p1_editorial_collections),
  0,
  'AT-04 editorial collections view returns empty when editorial_collections_rail flag is OFF'
);

select has_table('public', 'cms_schedule_reviews', 'AT-58 cms_schedule_reviews table exists');
select is(
  (select relrowsecurity from pg_class where oid = 'public.cms_schedule_reviews'::regclass),
  true,
  'AT-58 cms_schedule_reviews enforces RLS'
);

select has_function('command', 'p1_validate_portfolio_video', array['jsonb'], 'AT-07 video validator function exists');
select has_function('command', 'admin_cms_submit_review', array['jsonb'], 'AT-58 CMS review submit exists');
select has_function('command', 'admin_cms_approve_schedule', array['jsonb'], 'AT-58 CMS second-editor schedule approval exists');
select has_function('command', 'publish_due_scheduled_cms', array[]::text[], 'AT-58 scheduled CMS publish job exists');

select * from finish();
rollback;
