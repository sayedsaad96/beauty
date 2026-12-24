do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'Bundle fixtures require a disposable local database';
  end if;
end;
$$;

-- The promotions HTTP fixture supplies the Owner, receiver and plan mappings.
insert into public.benefit_bundles(id,code,version,limits)
values ('91000000-0000-4000-8000-000000000120','PRO',3,
  '{"portfolio_published_max":18,"branches_max":3,"managers_max":2,"castings_published_per_month":4,"insights_level":"EXTENDED_90D"}');
insert into private.benefit_bundle_od11_approvals(bundle_id,limits,approval_ref,decision_date,decided_by)
select id,limits,'https://example.invalid/decisions/OD-11-test',current_date-1,'Synthetic Owner'
from public.benefit_bundles where id='91000000-0000-4000-8000-000000000120';
