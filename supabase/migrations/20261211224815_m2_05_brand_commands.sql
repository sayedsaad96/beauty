-- M2-11 replaces this transaction-local hook with the search-document refresh.
create function command._refresh_brand_search_document(uuid) returns void language plpgsql set search_path='' as $$ begin return; end $$;
revoke all on function command._refresh_brand_search_document(uuid) from public,anon,authenticated,service_role,edge_command;

create function command._execute_brand_command(p_request jsonb, p_scope text)
returns jsonb language plpgsql set search_path = '' as $$
declare
 actor uuid := command._require_authenticated_actor(p_scope);
 fields constant text[] := array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'];
 uuid_re constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
 rid uuid; idem uuid; target uuid; ev numeric; expected integer; payload jsonb; fingerprint text; result jsonb;
 b public.brands%rowtype; old_b public.brands%rowtype; plan uuid; aid uuid; missing text[] := '{}'; k text; constraint_name text;
begin
 if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& fields) or p_request - fields <> '{}'::jsonb
   or p_request->>'command' is distinct from p_scope or coalesce(p_request->>'request_id','') !~* uuid_re
   or coalesce(p_request->>'idempotency_key','') !~* uuid_re
   or (jsonb_typeof(p_request->'aggregate_id') <> 'null' and coalesce(p_request->>'aggregate_id','') !~* uuid_re)
   or jsonb_typeof(p_request->'expected_version') not in ('number','null') or jsonb_typeof(p_request->'payload') is distinct from 'object' then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 rid := (p_request->>'request_id')::uuid; idem := (p_request->>'idempotency_key')::uuid;
 target := (p_request->>'aggregate_id')::uuid; ev := (p_request->>'expected_version')::numeric;
 if ev < 1 or ev > 2147483647 or ev <> trunc(ev) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 expected := ev::integer; payload := p_request->'payload';
 if p_scope = 'brand.create' then
  if target is not null or expected is not null or not (payload ?& array['brand_type','name','slug'])
    or payload - array['brand_type','name','slug'] <> '{}'::jsonb
    or coalesce(payload->>'brand_type','') not in ('MAKEUP_ARTIST','BEAUTY_CENTER') then
   perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND'); end if;
 elsif p_scope in ('brand.update','brand.publish','brand.pause') then
  if target is null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND'); end if;
  if p_scope = 'brand.update' then
   if payload = '{}'::jsonb or payload - array['name','slug','description','logo_media_id','cover_media_id','whatsapp_e164','primary_area_id'] <> '{}'::jsonb then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND'); end if;
  elsif payload <> '{}'::jsonb then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND'); end if;
 else perform public.raise_command_error('FORBIDDEN_SCOPE','BRAND_COMMAND_NOT_ALLOWED'); end if;
 foreach k in array array['name','slug','description','whatsapp_e164'] loop
  if payload ? k and jsonb_typeof(payload->k) not in ('string','null') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND'); end if;
 end loop;
 if payload ? 'name' and (jsonb_typeof(payload->'name') <> 'string' or char_length(btrim(payload->>'name')) not between 2 and 100) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND_NAME'); end if;
 if payload ? 'slug' and (jsonb_typeof(payload->'slug') <> 'string' or payload->>'slug' !~ '^[a-z0-9-]{3,40}$') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND_SLUG'); end if;
 if length(payload->>'description') > 2000 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND_DESCRIPTION'); end if;
 if payload ? 'whatsapp_e164' and jsonb_typeof(payload->'whatsapp_e164') <> 'null' and coalesce(payload->>'whatsapp_e164','') !~ '^\+201[0125][0-9]{8}$' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_WHATSAPP'); end if;
 foreach k in array array['logo_media_id','cover_media_id','primary_area_id'] loop
  if payload ? k and jsonb_typeof(payload->k) <> 'null' and (jsonb_typeof(payload->k) <> 'string' or coalesce(payload->>k,'') !~* uuid_re) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND'); end if;
 end loop;
 fingerprint := encode(sha256(convert_to(jsonb_build_object('aggregate_id',target,'expected_version',expected,'payload',payload)::text,'UTF8')),'hex');
 result := command._idempotency_begin(actor,p_scope,idem,fingerprint);
 -- Profile lock serializes creation by the same owner and account deactivation.
 perform 1 from public.profiles p join auth.users u on u.id=p.user_id where p.user_id=actor and u.deleted_at is null for no key update of p;
 if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','ACTOR_INACTIVE'); end if;
 perform command._assert_active_actor(actor);
 -- All checklist sources already take this projection lock before their mutations.
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 if p_scope <> 'brand.create' then
  perform 1 from public.brand_memberships where brand_id=target and user_id=actor and member_role='OWNER' and status='ACTIVE' for share;
  if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','BRAND_OWNER_REQUIRED'); end if;
 end if;
 if result is not null then return result; end if;
 perform command._rate_limit(p_scope || ':' || actor::text,60,60);
 if p_scope = 'brand.create' then
  if exists(select 1 from public.brand_memberships where user_id=actor and member_role='OWNER' and status='ACTIVE') then perform public.raise_command_error('ILLEGAL_TRANSITION','BRAND_ALREADY_OWNED'); end if;
  select id into plan from public.pricing_plans where code='FREE' and status='ACTIVE' for share;
  if plan is null then perform public.raise_command_error('VALIDATION_ERROR','FREE_PLAN_UNAVAILABLE'); end if;
  if exists(select 1 from public.brands where slug=payload->>'slug') then perform public.raise_command_error('VALIDATION_ERROR','BRAND_SLUG_TAKEN'); end if;
  insert into public.brands(brand_type,name,slug) values ((payload->>'brand_type')::public.brand_type,btrim(payload->>'name'),payload->>'slug') returning * into b;
  insert into public.brand_memberships(brand_id,user_id,member_role,status,accepted_at) values(b.id,actor,'OWNER','ACTIVE',now());
  insert into public.subscription_states(brand_id,plan_id,state) values(b.id,plan,'FREE');
  insert into public.user_roles(user_id,role,source) values(actor,'BRAND_MEMBER','brand.create') on conflict do nothing;
  if b.brand_type='MAKEUP_ARTIST' then insert into public.branches(brand_id,name,is_primary) values(b.id,b.name,true); end if;
 else
  select * into b from public.brands where id=target for update;
  if not found then perform public.raise_command_error('NOT_FOUND','BRAND_NOT_FOUND'); end if;
  if expected is not null and expected <> b.version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  old_b := b;
  if p_scope = 'brand.update' then
   if payload ? 'slug' and payload->>'slug' is distinct from b.slug and b.brand_status <> 'DRAFT' then perform public.raise_command_error('ILLEGAL_TRANSITION','BRAND_SLUG_LOCKED'); end if;
   if payload ? 'slug' and exists(select 1 from public.brands where slug=payload->>'slug' and id<>b.id) then perform public.raise_command_error('VALIDATION_ERROR','BRAND_SLUG_TAKEN'); end if;
   foreach k in array array['logo_media_id','cover_media_id'] loop
    if payload ? k and jsonb_typeof(payload->k) <> 'null' then
     perform 1 from public.media_assets where id=(payload->>k)::uuid and owner_type='BRAND' and owner_id=b.id and status='READY' for share;
     if not found then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRAND_MEDIA'); end if;
    end if;
   end loop;
   if payload ? 'primary_area_id' and jsonb_typeof(payload->'primary_area_id') <> 'null' and not exists(select 1 from public.areas where id=(payload->>'primary_area_id')::uuid) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_AREA'); end if;
   update public.brands set name=case when payload ? 'name' then btrim(payload->>'name') else name end,
    slug=case when payload ? 'slug' then payload->>'slug' else slug end,
    description=case when payload ? 'description' then payload->>'description' else description end,
    logo_media_id=case when payload ? 'logo_media_id' then (payload->>'logo_media_id')::uuid else logo_media_id end,
    cover_media_id=case when payload ? 'cover_media_id' then (payload->>'cover_media_id')::uuid else cover_media_id end,
    whatsapp_e164=case when payload ? 'whatsapp_e164' then payload->>'whatsapp_e164' else whatsapp_e164 end,
    primary_area_id=case when payload ? 'primary_area_id' then (payload->>'primary_area_id')::uuid else primary_area_id end,
    version=version+1 where id=b.id and (name,slug,description,logo_media_id,cover_media_id,whatsapp_e164,primary_area_id) is distinct from
      (case when payload ? 'name' then btrim(payload->>'name') else name end,case when payload ? 'slug' then payload->>'slug' else slug end,case when payload ? 'description' then payload->>'description' else description end,case when payload ? 'logo_media_id' then (payload->>'logo_media_id')::uuid else logo_media_id end,case when payload ? 'cover_media_id' then (payload->>'cover_media_id')::uuid else cover_media_id end,case when payload ? 'whatsapp_e164' then payload->>'whatsapp_e164' else whatsapp_e164 end,case when payload ? 'primary_area_id' then (payload->>'primary_area_id')::uuid else primary_area_id end)
    returning * into b;
   if not found then b := old_b; end if;
  elsif p_scope='brand.publish' then
   if b.brand_status not in ('DRAFT','PAUSED') then perform public.raise_command_error('ILLEGAL_TRANSITION','BRAND_NOT_PUBLISHABLE'); end if;
   if b.name is null or btrim(b.name)='' then missing:=array_append(missing,'NAME'); end if;
   if b.slug is null or btrim(b.slug)='' then missing:=array_append(missing,'SLUG'); end if;
   if not exists(select 1 from public.media_assets where id=b.logo_media_id and owner_type='BRAND' and owner_id=b.id and status='READY') then missing:=array_append(missing,'LOGO'); end if;
   if not exists(select 1 from public.branches where brand_id=b.id and status='ACTIVE') then missing:=array_append(missing,'BRANCH'); end if;
   if not exists (
     select 1 from public.branch_services bs
     join public.branches br on br.id = bs.branch_id and br.brand_id = bs.brand_id
     join public.services s on s.id = bs.service_id and s.brand_id = bs.brand_id
     join public.service_categories c on c.id = s.category_id
     where bs.brand_id = b.id and bs.is_active and br.status = 'ACTIVE' and s.is_active and c.is_active
   ) then missing := array_append(missing, 'ACTIVE_BRANCH_SERVICE'); end if;
   if not exists(select 1 from public.policies where brand_id=b.id and status='ACTIVE') then missing:=array_append(missing,'POLICY'); end if;
   if b.whatsapp_e164 is null then missing:=array_append(missing,'WHATSAPP'); end if;
   if cardinality(missing)>0 then
    result:=jsonb_build_object('error',jsonb_build_object('code','VALIDATION_ERROR','message_key','BRAND_PUBLISH_INCOMPLETE','retryable',false,'missing',to_jsonb(missing)));
    perform command._idempotency_end(actor,p_scope,idem,result); return result;
   end if;
   update public.brands set brand_status='PUBLISHED',published_at=coalesce(published_at,now()),version=version+1 where id=b.id returning * into b;
  else
   if b.brand_status<>'PUBLISHED' then perform public.raise_command_error('ILLEGAL_TRANSITION','BRAND_NOT_PUBLISHED'); end if;
   update public.brands set brand_status='PAUSED',version=version+1 where id=b.id returning * into b;
  end if;
 end if;
 aid:=command._audit(rid,actor,'USER',p_scope,'brand',b.id,null,null,case when p_scope='brand.create' then null else jsonb_build_object('state',old_b.brand_status,'version',old_b.version) end,jsonb_build_object('state',b.brand_status,'version',b.version));
 if p_scope in ('brand.publish','brand.pause') then perform command._outbox(case when p_scope='brand.publish' then 'brand.published' else 'brand.paused' end,'brand',b.id,jsonb_build_object('audit_event_id',aid)); end if;
 perform command._refresh_brand_search_document(b.id);
 result:=jsonb_build_object('request_id',rid,'entity_id',b.id,'state',b.brand_status,'version',b.version,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,p_scope,idem,result); return result;
exception when unique_violation then
 get stacked diagnostics constraint_name = CONSTRAINT_NAME;
 if constraint_name = 'brands_slug_key' then perform public.raise_command_error('VALIDATION_ERROR','BRAND_SLUG_TAKEN'); end if;
 raise;
end $$;
create function command.brand_create(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._execute_brand_command($1,'brand.create') $$;
create function command.brand_update(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._execute_brand_command($1,'brand.update') $$;
create function command.brand_publish(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._execute_brand_command($1,'brand.publish') $$;
create function command.brand_pause(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._execute_brand_command($1,'brand.pause') $$;
revoke all on function command._execute_brand_command(jsonb,text), command.brand_create(jsonb), command.brand_update(jsonb), command.brand_publish(jsonb), command.brand_pause(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.brand_create(jsonb), command.brand_update(jsonb), command.brand_publish(jsonb), command.brand_pause(jsonb) to edge_command;
