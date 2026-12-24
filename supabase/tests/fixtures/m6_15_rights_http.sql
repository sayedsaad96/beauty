do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'The portfolio rights fixture requires a disposable local database';
  end if;
end;
$$;

-- M6-12 contributes two models with signed agreements in the same session.
insert into public.agreement_versions(id,agreement_id,version_no,terms,created_by) values
  ('61500000-0000-4000-8000-000000000062','61200000-0000-4000-8000-000000000032',
    15,'{}','60300000-0000-4000-8000-000000000001'),
  ('61500000-0000-4000-8000-000000000063','61200000-0000-4000-8000-000000000032',
    16,'{}','60300000-0000-4000-8000-000000000001');
insert into public.agreement_signatures(agreement_version_id,party,actor_user_id) values
  ('61500000-0000-4000-8000-000000000062','BRAND','60300000-0000-4000-8000-000000000001'),
  ('61500000-0000-4000-8000-000000000062','MODEL','60500000-0000-4000-8000-000000000002'),
  ('61500000-0000-4000-8000-000000000063','BRAND','60300000-0000-4000-8000-000000000001');
insert into public.agreement_rights(agreement_version_id,scope,allowed,limits) values
  ('61200000-0000-4000-8000-000000000051','PORTFOLIO',true,'{}'),
  ('61200000-0000-4000-8000-000000000051','SOCIAL_MEDIA',true,'{}'),
  ('61200000-0000-4000-8000-000000000051','PAID_ADVERTISING',false,'{}'),
  ('61200000-0000-4000-8000-000000000052','PORTFOLIO',false,'{}'),
  ('61500000-0000-4000-8000-000000000062','PORTFOLIO',true,'{}'),
  ('61500000-0000-4000-8000-000000000063','PORTFOLIO',true,'{}');

update public.brands set brand_status='PUBLISHED',published_at=coalesce(published_at,now())
where id='60300000-0000-4000-8000-000000000011';
insert into public.subscription_states(brand_id,plan_id,state)
select '60300000-0000-4000-8000-000000000011',id,'FREE' from public.pricing_plans where code='FREE'
on conflict (brand_id) do nothing;

insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
select ('61500000-0000-4000-8000-'||lpad((n+10)::text,12,'0'))::uuid,'BRAND',
  '60300000-0000-4000-8000-000000000011','private-media','rights-615/'||n||'/full','rights-615/'||n||'/thumb',
  'image/webp',30,1,1,'READY' from generate_series(1,4) n;

insert into public.portfolio_items(id,brand_id,media_asset_id,title)
select ('61500000-0000-4000-8000-'||lpad((n+30)::text,12,'0'))::uuid,
  '60300000-0000-4000-8000-000000000011',
  ('61500000-0000-4000-8000-'||lpad((case when n=2 then 11 else n+10 end)::text,12,'0'))::uuid,
  'Synthetic portfolio '||n from generate_series(1,4) n;
