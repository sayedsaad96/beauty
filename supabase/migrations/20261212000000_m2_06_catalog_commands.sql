create function command.branch_upsert(p_request jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare
 actor uuid := command._require_authenticated_actor('branch.upsert');
 p jsonb := p_request->'payload'; brand uuid; target uuid; rid uuid; idem uuid; expected integer;
 b public.branches%rowtype; prior jsonb; result jsonb; aid uuid; typ public.brand_type;
 re constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']) or p_request - array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb
 or p_request->>'command' <> 'branch.upsert' or coalesce(p_request->>'request_id','') !~* re or coalesce(p_request->>'idempotency_key','') !~* re or coalesce(p_request->>'aggregate_id','') !~* re
 or jsonb_typeof(p_request->'expected_version') not in ('number','null') or jsonb_typeof(p) is distinct from 'object' or not (p ? 'name') or p - array['branch_id','name','area_id','address_text','is_primary','status','accepts_home_service'] <> '{}'::jsonb
 or jsonb_typeof(p->'name') <> 'string' or length(btrim(p->>'name')) not between 1 and 100
 or (p ? 'branch_id' and coalesce(p->>'branch_id','') !~* re) or (p ? 'area_id' and jsonb_typeof(p->'area_id') <> 'null' and coalesce(p->>'area_id','') !~* re)
 or (p ? 'address_text' and jsonb_typeof(p->'address_text') not in ('string','null')) or length(p->>'address_text') > 1000
 or (p ? 'is_primary' and jsonb_typeof(p->'is_primary') <> 'boolean') or (p ? 'accepts_home_service' and jsonb_typeof(p->'accepts_home_service') <> 'boolean')
 or (p ? 'status' and coalesce(p->>'status','') not in ('ACTIVE','INACTIVE')) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH'); end if;
 if jsonb_typeof(p_request->'expected_version')='number' and ((p_request->>'expected_version')::numeric < 1 or (p_request->>'expected_version')::numeric > 2147483647 or trunc((p_request->>'expected_version')::numeric) <> (p_request->>'expected_version')::numeric) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 brand := (p_request->>'aggregate_id')::uuid; target := (p->>'branch_id')::uuid; rid := (p_request->>'request_id')::uuid; idem := (p_request->>'idempotency_key')::uuid; expected := (p_request->>'expected_version')::integer;
 if target is null and expected is not null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 result := command._idempotency_begin(actor,'branch.upsert',idem,encode(sha256(convert_to(jsonb_build_object('aggregate_id',brand,'expected_version',expected,'payload',p)::text,'UTF8')),'hex'));
 perform 1 from public.profiles pr join auth.users u on u.id=pr.user_id where pr.user_id=actor and u.deleted_at is null for no key update of pr;
 if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','ACTOR_INACTIVE'); end if;
 perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 perform 1 from public.brand_memberships where brand_id=brand and user_id=actor and member_role='OWNER' and status='ACTIVE' for share;
 if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','BRAND_OWNER_REQUIRED'); end if;
 if result is not null then return result; end if;
 perform command._rate_limit('branch.upsert:'||actor::text,60,60);
 select brand_type into typ from public.brands where id=brand for update;
 if not found then perform public.raise_command_error('NOT_FOUND','BRAND_NOT_FOUND'); end if;
 if p ? 'area_id' and p->>'area_id' is not null and not exists(select 1 from public.areas where id=(p->>'area_id')::uuid) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_AREA'); end if;
 if target is null then
  if typ='MAKEUP_ARTIST' and exists(select 1 from public.branches where brand_id=brand) then perform public.raise_command_error('VALIDATION_ERROR','ARTIST_BRANCH_LIMIT'); end if;
  if typ='BEAUTY_CENTER' then perform command._check_quota(brand,'branches_max',(select count(*) from public.branches where brand_id=brand)); end if;
  insert into public.branches(brand_id,name,area_id,address_text,is_primary,status,accepts_home_service) values(brand,btrim(p->>'name'),(p->>'area_id')::uuid,p->>'address_text',coalesce((p->>'is_primary')::boolean,false),coalesce(p->>'status','ACTIVE'),coalesce((p->>'accepts_home_service')::boolean,false)) returning * into b;
 else
  select * into b from public.branches where id=target and brand_id=brand for update;
  if not found then perform public.raise_command_error('NOT_FOUND','BRANCH_NOT_FOUND'); end if;
  if expected is not null and expected<>b.version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  prior:=to_jsonb(b);
  if p ? 'accepts_home_service' and not (p->>'accepts_home_service')::boolean and exists(select 1 from public.branch_services where branch_id=target and is_active and 'CLIENT_HOME'::public.location_mode=any(location_modes)) then perform public.raise_command_error('VALIDATION_ERROR','ACTIVE_HOME_SERVICE_EXISTS'); end if;
  update public.branches set name=btrim(p->>'name'),area_id=case when p ? 'area_id' then (p->>'area_id')::uuid else area_id end,address_text=case when p ? 'address_text' then p->>'address_text' else address_text end,is_primary=coalesce((p->>'is_primary')::boolean,is_primary),status=coalesce(p->>'status',status),accepts_home_service=coalesce((p->>'accepts_home_service')::boolean,accepts_home_service),version=version+1 where id=target returning * into b;
 end if;
 aid:=command._audit(rid,actor,'USER','branch.upsert','branch',b.id,null,null,prior,to_jsonb(b));
 result:=jsonb_build_object('request_id',rid,'entity_id',b.id,'state',b.status,'version',b.version,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,'branch.upsert',idem,result); return result;
end $$;
revoke all on function command.branch_upsert(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.branch_upsert(jsonb) to edge_command;
-- Services are brand-wide; branch-specific grants cannot edit a shared service.
create function command._catalog_can(p_actor uuid,p_brand uuid,p_branch uuid,p_permission text) returns boolean
language sql security definer set search_path='' as $$
 select exists(select 1 from public.brand_memberships m where m.brand_id=p_brand and m.user_id=p_actor and m.status='ACTIVE' and
  (m.member_role='OWNER' or ((p_branch is null or exists(select 1 from public.branches b where b.id=p_branch and b.brand_id=p_brand and b.status='ACTIVE')) and exists(select 1 from public.branch_permissions bp where bp.membership_id=m.id and bp.permission::text=p_permission and (bp.branch_id is null or bp.branch_id=p_branch)))))
$$;
revoke all on function command._catalog_can(uuid,uuid,uuid,text) from public,anon,authenticated,service_role,edge_command;

create function command._catalog_service(p_request jsonb,p_scope text) returns jsonb language plpgsql set search_path='' as $$
declare
 actor uuid := command._require_authenticated_actor(p_scope); p jsonb := p_request->'payload'; brand uuid; branch uuid; target uuid;
 rid uuid; idem uuid; expected integer; ev numeric; result jsonb; prior jsonb; after_row jsonb; aid uuid; state text; ver integer;
 s public.services%rowtype; bs public.branch_services%rowtype; br public.branches%rowtype; modes public.location_mode[];
 re constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'; k text;
begin
 if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']) or p_request - array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'] <> '{}'::jsonb
 or p_request->>'command' is distinct from p_scope or coalesce(p_request->>'request_id','') !~* re or coalesce(p_request->>'idempotency_key','') !~* re or coalesce(p_request->>'aggregate_id','') !~* re
 or jsonb_typeof(p_request->'expected_version') not in ('number','null') or jsonb_typeof(p) is distinct from 'object' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 ev := (p_request->>'expected_version')::numeric;
 if ev < 1 or ev > 2147483647 or ev<>trunc(ev) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 expected:=ev::integer; brand:=(p_request->>'aggregate_id')::uuid; rid:=(p_request->>'request_id')::uuid; idem:=(p_request->>'idempotency_key')::uuid;
 if p_scope='service.upsert' then
  if not (p ?& array['name','category_id']) or p - array['service_id','category_id','name','description','is_active'] <> '{}'::jsonb
   or jsonb_typeof(p->'name') <> 'string' or length(btrim(p->>'name')) not between 1 and 100
   or coalesce(p->>'category_id','') !~* re or (p ? 'service_id' and coalesce(p->>'service_id','') !~* re)
   or (p ? 'description' and jsonb_typeof(p->'description') not in ('string','null')) or length(p->>'description')>2000
   or (p ? 'is_active' and jsonb_typeof(p->'is_active') <> 'boolean') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE'); end if;
  target:=(p->>'service_id')::uuid;
 elsif p_scope='branchService.upsert' then
  if not (p ?& array['branch_id','service_id']) or p - array['branch_service_id','branch_id','service_id','price_amount','duration_min','prep_buffer_min','cleanup_buffer_min','location_modes','requires_approval','deposit_mode','deposit_value','hold_policy','max_quantity','policy_id','is_active'] <> '{}'::jsonb
   or coalesce(p->>'branch_id','') !~* re or coalesce(p->>'service_id','') !~* re or (p ? 'branch_service_id' and coalesce(p->>'branch_service_id','') !~* re)
   or (p ? 'policy_id' and jsonb_typeof(p->'policy_id')<>'null' and coalesce(p->>'policy_id','') !~* re)
   then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH_SERVICE'); end if;
  foreach k in array array['price_amount','deposit_value','duration_min','prep_buffer_min','cleanup_buffer_min','max_quantity'] loop
   if p ? k and jsonb_typeof(p->k)<>'number' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH_SERVICE'); end if;
  end loop;
  foreach k in array array['duration_min','prep_buffer_min','cleanup_buffer_min','max_quantity'] loop
   if p ? k and ((p->>k)::numeric<>trunc((p->>k)::numeric) or (p->>k)::numeric>2147483647 or (p->>k)::numeric<0) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH_SERVICE'); end if;
  end loop;
  foreach k in array array['is_active','requires_approval'] loop
   if p ? k and jsonb_typeof(p->k)<>'boolean' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH_SERVICE'); end if;
  end loop;
  if (p ? 'deposit_mode' and coalesce(p->>'deposit_mode','') not in ('NONE','FIXED','PERCENT')) or (p ? 'hold_policy' and coalesce(p->>'hold_policy','') not in ('NONE','HOLD_ON_DEPOSIT')) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH_SERVICE'); end if;
  if p ? 'location_modes' then
   if jsonb_typeof(p->'location_modes') <> 'array' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_LOCATION_MODES'); end if;
   if jsonb_array_length(p->'location_modes')=0 or exists(select 1 from jsonb_array_elements(p->'location_modes') x where jsonb_typeof(x)<>'string' or x#>>'{}' not in ('IN_BRANCH','CLIENT_HOME')) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_LOCATION_MODES'); end if;
   if (select count(*)<>count(distinct x) from jsonb_array_elements_text(p->'location_modes') x) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_LOCATION_MODES'); end if;
   select array_agg(x::public.location_mode) into modes from jsonb_array_elements_text(p->'location_modes') x;
  end if;
  branch:=(p->>'branch_id')::uuid; target:=(p->>'branch_service_id')::uuid;
  if target is null and not (p ?& array['price_amount','duration_min','location_modes']) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH_SERVICE'); end if;
 else perform public.raise_command_error('FORBIDDEN_SCOPE','CATALOG_COMMAND_NOT_ALLOWED'); end if;
 if target is null and expected is not null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 result:=command._idempotency_begin(actor,p_scope,idem,encode(sha256(convert_to(jsonb_build_object('aggregate_id',brand,'expected_version',expected,'payload',p)::text,'UTF8')),'hex'));
 perform 1 from public.profiles pr join auth.users u on u.id=pr.user_id where pr.user_id=actor and u.deleted_at is null for no key update of pr;
 if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','ACTOR_INACTIVE'); end if;
 perform command._assert_active_actor(actor);
 perform pg_catalog.pg_advisory_xact_lock(73024002);
 -- Lock the membership and its permission rows against revocation during execution.
 perform 1 from public.brand_memberships where brand_id=brand and user_id=actor and status='ACTIVE' for share;
 perform 1 from public.branch_permissions bp join public.brand_memberships m on m.id=bp.membership_id where m.brand_id=brand and m.user_id=actor and m.status='ACTIVE' for share of bp;
 if not command._catalog_can(actor,brand,branch,'SERVICES_MANAGE') then perform public.raise_command_error('FORBIDDEN_SCOPE','SERVICES_MANAGE_REQUIRED'); end if;
 if result is not null then return result; end if;
 perform command._rate_limit(p_scope||':'||actor::text,60,60);
 if p_scope='service.upsert' then
  if not exists(select 1 from public.service_categories where id=(p->>'category_id')::uuid and is_active) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CATEGORY'); end if;
  if target is null then
   insert into public.services(brand_id,category_id,name,description,is_active) values(brand,(p->>'category_id')::uuid,btrim(p->>'name'),p->>'description',coalesce((p->>'is_active')::boolean,true)) returning * into s;
  else
   select * into s from public.services where id=target and brand_id=brand for update;
   if not found then perform public.raise_command_error('NOT_FOUND','SERVICE_NOT_FOUND'); end if;
   if expected is not null and expected<>s.version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
   prior:=to_jsonb(s);
   update public.services set category_id=(p->>'category_id')::uuid,name=btrim(p->>'name'),description=case when p ? 'description' then p->>'description' else description end,is_active=coalesce((p->>'is_active')::boolean,is_active),version=version+1 where id=target returning * into s;
  end if;
  target:=s.id; ver:=s.version; state:=case when s.is_active then 'ACTIVE' else 'INACTIVE' end; after_row:=to_jsonb(s);
 else
  select * into br from public.branches where id=branch and brand_id=brand for share;
  if not found then perform public.raise_command_error('NOT_FOUND','BRANCH_NOT_FOUND'); end if;
  if not exists(select 1 from public.services where id=(p->>'service_id')::uuid and brand_id=brand) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE'); end if;
  if p ? 'policy_id' and p->>'policy_id' is not null and not exists(select 1 from public.policies where id=(p->>'policy_id')::uuid and brand_id=brand and status='ACTIVE') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_POLICY'); end if;
  if target is not null then
   select * into bs from public.branch_services where id=target and brand_id=brand and branch_id=branch and service_id=(p->>'service_id')::uuid for update;
   if not found then perform public.raise_command_error('NOT_FOUND','BRANCH_SERVICE_NOT_FOUND'); end if;
   if expected is not null and expected<>bs.version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
   prior:=to_jsonb(bs);
  end if;
  if (target is null or (p ? 'price_amount' and (p->>'price_amount')::numeric is distinct from bs.price_amount) or (p ? 'deposit_mode' and p->>'deposit_mode' is distinct from bs.deposit_mode::text) or (p ? 'deposit_value' and (p->>'deposit_value')::numeric is distinct from bs.deposit_value)) and not command._catalog_can(actor,brand,branch,'PRICING_MANAGE') then perform public.raise_command_error('FORBIDDEN_SCOPE','PRICING_MANAGE_REQUIRED'); end if;
  bs.brand_id:=brand; bs.branch_id:=branch; bs.service_id:=(p->>'service_id')::uuid;
  bs.price_amount:=coalesce((p->>'price_amount')::numeric,bs.price_amount); bs.duration_min:=coalesce((p->>'duration_min')::integer,bs.duration_min);
  bs.prep_buffer_min:=coalesce((p->>'prep_buffer_min')::integer,bs.prep_buffer_min,0); bs.cleanup_buffer_min:=coalesce((p->>'cleanup_buffer_min')::integer,bs.cleanup_buffer_min,0);
  bs.location_modes:=coalesce(modes,bs.location_modes); bs.requires_approval:=coalesce((p->>'requires_approval')::boolean,bs.requires_approval,false);
  bs.deposit_mode:=coalesce((p->>'deposit_mode')::public.deposit_mode,bs.deposit_mode,'NONE'); bs.deposit_value:=coalesce((p->>'deposit_value')::numeric,bs.deposit_value,0);
  bs.hold_policy:=coalesce((p->>'hold_policy')::public.hold_policy,bs.hold_policy,'NONE'); bs.max_quantity:=coalesce((p->>'max_quantity')::integer,bs.max_quantity,1);
  if p ? 'policy_id' then bs.policy_id:=(p->>'policy_id')::uuid; end if;
  bs.is_active:=coalesce((p->>'is_active')::boolean,bs.is_active,false);
  if bs.price_amount<0 or bs.price_amount>9999999999.99 or bs.duration_min not between 5 and 600 or bs.max_quantity<1 or bs.deposit_value<0 or bs.deposit_value>9999999999.99 or (bs.deposit_mode='PERCENT' and bs.deposit_value>100) or (bs.deposit_mode='NONE' and bs.deposit_value<>0) or ('CLIENT_HOME'::public.location_mode=any(bs.location_modes) and not br.accepts_home_service) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH_SERVICE'); end if;
  if bs.is_active and (target is null or not exists(select 1 from public.resource_capacity_rules where branch_service_id=target)) then perform public.raise_command_error('VALIDATION_ERROR','RESOURCE_RULE_REQUIRED'); end if;
  if target is null then
   insert into public.branch_services(brand_id,branch_id,service_id,price_amount,duration_min,prep_buffer_min,cleanup_buffer_min,location_modes,requires_approval,deposit_mode,deposit_value,hold_policy,max_quantity,policy_id,is_active) values(bs.brand_id,bs.branch_id,bs.service_id,bs.price_amount,bs.duration_min,bs.prep_buffer_min,bs.cleanup_buffer_min,bs.location_modes,bs.requires_approval,bs.deposit_mode,bs.deposit_value,bs.hold_policy,bs.max_quantity,bs.policy_id,bs.is_active) returning * into bs;
  else
   update public.branch_services set price_amount=bs.price_amount,duration_min=bs.duration_min,prep_buffer_min=bs.prep_buffer_min,cleanup_buffer_min=bs.cleanup_buffer_min,location_modes=bs.location_modes,requires_approval=bs.requires_approval,deposit_mode=bs.deposit_mode,deposit_value=bs.deposit_value,hold_policy=bs.hold_policy,max_quantity=bs.max_quantity,policy_id=bs.policy_id,is_active=bs.is_active,version=version+1 where id=target returning * into bs;
  end if;
  target:=bs.id; ver:=bs.version; state:=case when bs.is_active then 'ACTIVE' else 'INACTIVE' end; after_row:=to_jsonb(bs);
 end if;
 aid:=command._audit(rid,actor,'USER',p_scope,case when p_scope='service.upsert' then 'service' else 'branch_service' end,target,null,null,prior,after_row);
 result:=jsonb_build_object('request_id',rid,'entity_id',target,'state',state,'version',ver,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,p_scope,idem,result); return result;
exception when unique_violation then perform public.raise_command_error('VALIDATION_ERROR','DUPLICATE_BRANCH_SERVICE');
end $$;
create function command.service_upsert(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_service($1,'service.upsert') $$;
create function command.branch_service_upsert(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_service($1,'branchService.upsert') $$;
revoke all on function command._catalog_service(jsonb,text),command.service_upsert(jsonb),command.branch_service_upsert(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.service_upsert(jsonb),command.branch_service_upsert(jsonb) to edge_command;
create function command._catalog_setup(p_request jsonb,p_scope text) returns jsonb language plpgsql set search_path='' as $$
declare actor uuid:=command._require_authenticated_actor(p_scope); p jsonb:=p_request->'payload'; brand uuid; rid uuid; idem uuid; ev numeric; result jsonb;
 re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 if jsonb_typeof(p_request) is distinct from 'object' or not (p_request ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']) or p_request-array['command','request_id','idempotency_key','aggregate_id','expected_version','payload']<>'{}'::jsonb or p_request->>'command' is distinct from p_scope or coalesce(p_request->>'request_id','') !~* re or coalesce(p_request->>'idempotency_key','') !~* re or coalesce(p_request->>'aggregate_id','') !~* re or jsonb_typeof(p_request->'expected_version') not in ('number','null') or jsonb_typeof(p) is distinct from 'object' then perform public.raise_command_error('VALIDATION_ERROR','INVALID_COMMAND_ENVELOPE'); end if;
 ev:=(p_request->>'expected_version')::numeric;
 if ev<1 or ev>2147483647 or ev<>trunc(ev) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
 brand:=(p_request->>'aggregate_id')::uuid; rid:=(p_request->>'request_id')::uuid; idem:=(p_request->>'idempotency_key')::uuid;
 result:=command._idempotency_begin(actor,p_scope,idem,encode(sha256(convert_to(jsonb_build_object('aggregate_id',brand,'expected_version',ev,'payload',p)::text,'UTF8')),'hex'));
 perform 1 from public.profiles pr join auth.users u on u.id=pr.user_id where pr.user_id=actor and u.deleted_at is null for no key update of pr;
 if not found then perform public.raise_command_error('FORBIDDEN_SCOPE','ACTOR_INACTIVE'); end if;
 perform command._assert_active_actor(actor); perform pg_catalog.pg_advisory_xact_lock(73024002);
 perform 1 from public.brand_memberships where brand_id=brand and user_id=actor and status='ACTIVE' for share;
 perform 1 from public.branch_permissions bp join public.brand_memberships m on m.id=bp.membership_id where m.brand_id=brand and m.user_id=actor and m.status='ACTIVE' for share of bp;
 return jsonb_build_object('actor',actor,'brand',brand,'rid',rid,'idem',idem,'expected',ev,'replay',result);
end $$;
revoke all on function command._catalog_setup(jsonb,text) from public,anon,authenticated,service_role,edge_command;

create function command._catalog_owner_config(p_request jsonb,p_scope text) returns jsonb language plpgsql set search_path='' as $$
declare c jsonb:=command._catalog_setup(p_request,p_scope); actor uuid:=(c->>'actor')::uuid; brand uuid:=(c->>'brand')::uuid; rid uuid:=(c->>'rid')::uuid; idem uuid:=(c->>'idem')::uuid; expected integer:=(c->>'expected')::integer;
 p jsonb:=p_request->'payload'; branch uuid; prior jsonb; after_row jsonb; result jsonb; aid uuid; ver integer; target uuid; item jsonb; policy public.policies%rowtype; b public.branches%rowtype;
 re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 if not exists(select 1 from public.brand_memberships where brand_id=brand and user_id=actor and status='ACTIVE' and member_role='OWNER') then perform public.raise_command_error('FORBIDDEN_SCOPE','BRAND_OWNER_REQUIRED'); end if;
 if c->'replay'<>'null'::jsonb then return c->'replay'; end if;
 perform command._rate_limit(p_scope||':'||actor::text,60,60);
 if p_scope in ('branch.setHours','branch.setCoverage') then
  if not (p ?& array['branch_id',case when p_scope='branch.setHours' then 'intervals' else 'zones' end]) or p - array['branch_id',case when p_scope='branch.setHours' then 'intervals' else 'zones' end]<>'{}'::jsonb or coalesce(p->>'branch_id','') !~* re then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH_CONFIGURATION'); end if;
  branch:=(p->>'branch_id')::uuid; select * into b from public.branches where id=branch and brand_id=brand for update;
  if not found then perform public.raise_command_error('NOT_FOUND','BRANCH_NOT_FOUND'); end if;
  if expected is not null and expected<>b.version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if p_scope='branch.setHours' then
   if jsonb_typeof(p->'intervals')<>'array' or jsonb_array_length(p->'intervals')>100 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_HOURS'); end if;
   for item in select value from jsonb_array_elements(p->'intervals') loop
    if jsonb_typeof(item)<>'object' or not (item ?& array['weekday','opens_at','closes_at']) or item-array['weekday','opens_at','closes_at']<>'{}'::jsonb or jsonb_typeof(item->'weekday')<>'number' or (item->>'weekday')::numeric<>trunc((item->>'weekday')::numeric) or (item->>'weekday')::numeric not between 0 and 6 or coalesce(item->>'opens_at','') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or coalesce(item->>'closes_at','') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or (item->>'opens_at')::time >= (item->>'closes_at')::time then perform public.raise_command_error('VALIDATION_ERROR','INVALID_HOURS'); end if;
   end loop;
   if exists(select 1 from jsonb_array_elements(p->'intervals') with ordinality a(v,i) join jsonb_array_elements(p->'intervals') with ordinality d(v,i) on a.i<d.i and a.v->>'weekday'=d.v->>'weekday' and (a.v->>'opens_at')::time<(d.v->>'closes_at')::time and (d.v->>'opens_at')::time<(a.v->>'closes_at')::time) then perform public.raise_command_error('VALIDATION_ERROR','OVERLAPPING_HOURS'); end if;
   select coalesce(jsonb_agg(to_jsonb(h) order by weekday,opens_at),'[]'::jsonb) into prior from public.branch_working_hours h where branch_id=branch;
   delete from public.branch_working_hours where branch_id=branch;
   insert into public.branch_working_hours(branch_id,weekday,opens_at,closes_at) select branch,(x->>'weekday')::integer,(x->>'opens_at')::time,(x->>'closes_at')::time from jsonb_array_elements(p->'intervals') x;
   select coalesce(jsonb_agg(to_jsonb(h) order by weekday,opens_at),'[]'::jsonb) into after_row from public.branch_working_hours h where branch_id=branch;
  else
   if not b.accepts_home_service or jsonb_typeof(p->'zones')<>'array' or jsonb_array_length(p->'zones')>500 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_COVERAGE'); end if;
   for item in select value from jsonb_array_elements(p->'zones') loop
    if jsonb_typeof(item)<>'object' or not (item ?& array['area_id','travel_fee','travel_buffer_min']) or item-array['area_id','travel_fee','travel_buffer_min']<>'{}'::jsonb or coalesce(item->>'area_id','') !~* re or jsonb_typeof(item->'travel_fee')<>'number' or (item->>'travel_fee')::numeric not between 0 and 9999999999.99 or jsonb_typeof(item->'travel_buffer_min')<>'number' or (item->>'travel_buffer_min')::numeric<>trunc((item->>'travel_buffer_min')::numeric) or (item->>'travel_buffer_min')::numeric not between 0 and 2147483647 or not exists(select 1 from public.areas where id=(item->>'area_id')::uuid) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_COVERAGE'); end if;
   end loop;
   if (select count(*)<>count(distinct x->>'area_id') from jsonb_array_elements(p->'zones') x) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_COVERAGE'); end if;
   select coalesce(jsonb_agg(to_jsonb(z) order by area_id),'[]'::jsonb) into prior from public.coverage_zones z where branch_id=branch;
   delete from public.coverage_zones where branch_id=branch;
   insert into public.coverage_zones(branch_id,area_id,travel_fee_amount,travel_buffer_min) select branch,(x->>'area_id')::uuid,(x->>'travel_fee')::numeric,(x->>'travel_buffer_min')::integer from jsonb_array_elements(p->'zones') x;
   select coalesce(jsonb_agg(to_jsonb(z) order by area_id),'[]'::jsonb) into after_row from public.coverage_zones z where branch_id=branch;
  end if;
  prior:=jsonb_build_object('items',prior); after_row:=jsonb_build_object('items',after_row);
  update public.branches set version=version+1 where id=branch returning version into ver; target:=branch;
 elsif p_scope='policy.publishVersion' then
  if p - array['cancellation_rules','reschedule_rules','refund_rules','deposit_instructions_text']<>'{}'::jsonb or not (p ?& array['cancellation_rules','reschedule_rules','refund_rules']) or jsonb_typeof(p->'cancellation_rules')<>'object' or jsonb_typeof(p->'reschedule_rules')<>'object' or jsonb_typeof(p->'refund_rules')<>'object' or (p ? 'deposit_instructions_text' and jsonb_typeof(p->'deposit_instructions_text') not in ('string','null')) or length(p->>'deposit_instructions_text')>4000 or expected is not null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_POLICY'); end if;
  perform 1 from public.brands where id=brand for update;
  select coalesce(max(version),0)+1 into ver from public.policies where brand_id=brand;
  insert into public.policies(brand_id,version,cancellation_rules,reschedule_rules,refund_rules,deposit_instructions_text) values(brand,ver,p->'cancellation_rules',p->'reschedule_rules',p->'refund_rules',p->>'deposit_instructions_text') returning * into policy;
  target:=policy.id; after_row:=to_jsonb(policy);
 else perform public.raise_command_error('FORBIDDEN_SCOPE','CATALOG_COMMAND_NOT_ALLOWED'); end if;
 aid:=command._audit(rid,actor,'USER',p_scope,case when p_scope='policy.publishVersion' then 'policy' else 'branch' end,target,null,null,prior,after_row);
 result:=jsonb_build_object('request_id',rid,'entity_id',target,'state',case when p_scope='policy.publishVersion' then 'ACTIVE' else b.status end,'version',ver,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,p_scope,idem,result); return result;
end $$;
create function command.branch_set_hours(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_owner_config($1,'branch.setHours') $$;
create function command.branch_set_coverage(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_owner_config($1,'branch.setCoverage') $$;
create function command.policy_publish_version(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_owner_config($1,'policy.publishVersion') $$;
revoke all on function command._catalog_owner_config(jsonb,text),command.branch_set_hours(jsonb),command.branch_set_coverage(jsonb),command.policy_publish_version(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.branch_set_hours(jsonb),command.branch_set_coverage(jsonb),command.policy_publish_version(jsonb) to edge_command;

create function command._catalog_resources(p_request jsonb,p_scope text) returns jsonb language plpgsql set search_path='' as $$
declare c jsonb:=command._catalog_setup(p_request,p_scope); actor uuid:=(c->>'actor')::uuid; brand uuid:=(c->>'brand')::uuid; rid uuid:=(c->>'rid')::uuid; idem uuid:=(c->>'idem')::uuid; expected integer:=(c->>'expected')::integer;
 p jsonb:=p_request->'payload'; branch uuid; target uuid; prior jsonb; after_row jsonb; result jsonb; aid uuid; ver integer:=1; item jsonb; conflicts jsonb;
 r public.resources%rowtype; bs public.branch_services%rowtype; tb public.time_blocks%rowtype; start_time timestamptz; end_time timestamptz; cap integer; k text;
 re constant text:='^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$';
begin
 if not (p ? 'branch_id') or coalesce(p->>'branch_id','') !~* re then perform public.raise_command_error('VALIDATION_ERROR','INVALID_BRANCH'); end if;
 branch:=(p->>'branch_id')::uuid;
 if not command._catalog_can(actor,brand,branch,'RESOURCES_MANAGE') then perform public.raise_command_error('FORBIDDEN_SCOPE','RESOURCES_MANAGE_REQUIRED'); end if;
 if c->'replay'<>'null'::jsonb then return c->'replay'; end if;
 perform command._rate_limit(p_scope||':'||actor::text,60,60);
 perform 1 from public.branches where id=branch and brand_id=brand for share;
 if not found then perform public.raise_command_error('NOT_FOUND','BRANCH_NOT_FOUND'); end if;
 if p_scope='resource.upsert' then
  if not (p ?& array['name','resource_type','capacity_units']) or p-array['branch_id','resource_id','name','resource_type','capacity_units','linked_user_id','is_active']<>'{}'::jsonb or (p ? 'resource_id' and coalesce(p->>'resource_id','') !~* re) or jsonb_typeof(p->'name')<>'string' or length(btrim(p->>'name')) not between 1 and 100 or coalesce(p->>'resource_type','') not in ('PERSON','ROOM','CHAIR','STUDIO','STATION','AGGREGATE') or jsonb_typeof(p->'capacity_units')<>'number' or (p->>'capacity_units')::numeric<>trunc((p->>'capacity_units')::numeric) or (p->>'capacity_units')::numeric not between 1 and 2147483647 or (p ? 'linked_user_id' and jsonb_typeof(p->'linked_user_id')<>'null' and coalesce(p->>'linked_user_id','') !~* re) or (p ? 'is_active' and jsonb_typeof(p->'is_active')<>'boolean') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESOURCE'); end if;
  target:=(p->>'resource_id')::uuid; cap:=(p->>'capacity_units')::integer;
  if target is null then
   if expected is not null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_EXPECTED_VERSION'); end if;
   insert into public.resources(brand_id,branch_id,name,resource_type,capacity_units,linked_user_id,is_active) values(brand,branch,btrim(p->>'name'),(p->>'resource_type')::public.resource_type,cap,(p->>'linked_user_id')::uuid,coalesce((p->>'is_active')::boolean,true)) returning * into r;
  else
   select * into r from public.resources where id=target and brand_id=brand and branch_id=branch for update;
   if not found then perform public.raise_command_error('NOT_FOUND','RESOURCE_NOT_FOUND'); end if;
   if expected is not null and expected<>r.version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
   if r.resource_type::text<>p->>'resource_type' then perform public.raise_command_error('VALIDATION_ERROR','RESOURCE_TYPE_IMMUTABLE'); end if;
   prior:=to_jsonb(r);
   update public.resource_reservations set reservation_status='EXPIRED' where resource_id=target and reservation_kind='TEMP_HOLD' and reservation_status='ACTIVE' and hold_expires_at<=now();
   with events as (select greatest(start_at,now()) boundary,units::bigint delta from public.resource_reservations where resource_id=target and reservation_status='ACTIVE' and end_at>now() union all select end_at,-units::bigint from public.resource_reservations where resource_id=target and reservation_status='ACTIVE' and end_at>now()), segments as (select boundary,sum(sum(delta)) over(order by boundary) demand from events group by boundary)
   select coalesce(jsonb_agg(id),'[]'::jsonb) into conflicts from (select rr.id from public.resource_reservations rr where rr.resource_id=target and rr.reservation_status='ACTIVE' and rr.end_at>now() and (rr.units>cap or exists(select 1 from segments s where s.demand>cap and rr.start_at<=s.boundary and rr.end_at>s.boundary)) order by rr.id limit 100) bounded;
   if jsonb_array_length(conflicts)>0 then result:=jsonb_build_object('error',jsonb_build_object('code','VALIDATION_ERROR','message_key','RESOURCE_CAPACITY_CONFLICT','retryable',false,'conflicts',conflicts)); perform command._idempotency_end(actor,p_scope,idem,result); return result; end if;
   update public.resources set name=btrim(p->>'name'),capacity_units=cap,linked_user_id=case when p ? 'linked_user_id' then (p->>'linked_user_id')::uuid else linked_user_id end,is_active=coalesce((p->>'is_active')::boolean,is_active),version=version+1 where id=target returning * into r;
  end if;
  target:=r.id; ver:=r.version; after_row:=to_jsonb(r);
 elsif p_scope='resource.setCapacityRules' then
  if not (p ?& array['branch_service_id','rules']) or p-array['branch_id','branch_service_id','rules']<>'{}'::jsonb or coalesce(p->>'branch_service_id','') !~* re or jsonb_typeof(p->'rules')<>'array' or jsonb_array_length(p->'rules')>100 then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CAPACITY_RULES'); end if;
  target:=(p->>'branch_service_id')::uuid; select * into bs from public.branch_services where id=target and brand_id=brand and branch_id=branch for update;
  if not found then perform public.raise_command_error('NOT_FOUND','BRANCH_SERVICE_NOT_FOUND'); end if;
  if expected is not null and expected<>bs.version then perform public.raise_command_error('VERSION_CONFLICT','VERSION_CONFLICT'); end if;
  if bs.is_active and jsonb_array_length(p->'rules')=0 then perform public.raise_command_error('VALIDATION_ERROR','RESOURCE_RULE_REQUIRED'); end if;
  for item in select value from jsonb_array_elements(p->'rules') loop
   if jsonb_typeof(item)<>'object' or not (item ?& array['resource_type','units_per_quantity']) or item-array['resource_type','resource_id','units_per_quantity','is_required']<>'{}'::jsonb or coalesce(item->>'resource_type','') not in ('PERSON','ROOM','CHAIR','STUDIO','STATION','AGGREGATE') or (item ? 'resource_id' and jsonb_typeof(item->'resource_id')<>'null' and coalesce(item->>'resource_id','') !~* re) or jsonb_typeof(item->'units_per_quantity')<>'number' or (item->>'units_per_quantity')::numeric<>trunc((item->>'units_per_quantity')::numeric) or (item->>'units_per_quantity')::numeric not between 1 and 2147483647 or (item ? 'is_required' and jsonb_typeof(item->'is_required')<>'boolean') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CAPACITY_RULES'); end if;
   if item->>'resource_id' is not null and not exists(select 1 from public.resources where id=(item->>'resource_id')::uuid and brand_id=brand and branch_id=branch and resource_type::text=item->>'resource_type') then perform public.raise_command_error('VALIDATION_ERROR','INVALID_CAPACITY_RULES'); end if;
  end loop;
  select jsonb_build_object('rules',coalesce(jsonb_agg(to_jsonb(x)),'[]'::jsonb)) into prior from public.resource_capacity_rules x where branch_service_id=target;
  delete from public.resource_capacity_rules where branch_service_id=target;
  insert into public.resource_capacity_rules(brand_id,branch_id,branch_service_id,resource_type,resource_id,units_per_quantity,is_required) select brand,branch,target,(x->>'resource_type')::public.resource_type,(x->>'resource_id')::uuid,(x->>'units_per_quantity')::integer,coalesce((x->>'is_required')::boolean,true) from jsonb_array_elements(p->'rules') x;
  select jsonb_build_object('rules',coalesce(jsonb_agg(to_jsonb(x)),'[]'::jsonb)) into after_row from public.resource_capacity_rules x where branch_service_id=target;
  update public.branch_services set version=version+1 where id=target returning version into ver;
 elsif p_scope in ('timeBlock.upsert','timeBlock.remove') then
  if p_scope='timeBlock.remove' then
   if p-array['branch_id','time_block_id']<>'{}'::jsonb or coalesce(p->>'time_block_id','') !~* re or expected is not null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_TIME_BLOCK'); end if;
   target:=(p->>'time_block_id')::uuid;
   select * into tb from public.time_blocks where id=target and brand_id=brand and branch_id=branch for update;
   if not found then perform public.raise_command_error('NOT_FOUND','TIME_BLOCK_NOT_FOUND'); end if;
   prior:=to_jsonb(tb); delete from public.time_blocks where id=target;
  else
   if not (p ?& array['start_at','end_at','reason_code']) or p-array['branch_id','time_block_id','resource_id','start_at','end_at','reason_code','note','force']<>'{}'::jsonb or (p ? 'time_block_id' and coalesce(p->>'time_block_id','') !~* re) or (p ? 'resource_id' and jsonb_typeof(p->'resource_id')<>'null' and coalesce(p->>'resource_id','') !~* re) or jsonb_typeof(p->'start_at')<>'string' or jsonb_typeof(p->'end_at')<>'string' or coalesce(p->>'reason_code','') not in ('CLOSED','BREAK','HOLIDAY','OTHER') or (p ? 'note' and jsonb_typeof(p->'note') not in ('string','null')) or length(p->>'note')>1000 or (p ? 'force' and jsonb_typeof(p->'force')<>'boolean') or expected is not null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_TIME_BLOCK'); end if;
   begin start_time:=(p->>'start_at')::timestamptz; end_time:=(p->>'end_at')::timestamptz; exception when others then perform public.raise_command_error('VALIDATION_ERROR','INVALID_TIME_BLOCK'); end;
   if start_time>=end_time then perform public.raise_command_error('VALIDATION_ERROR','INVALID_TIME_BLOCK'); end if;
   target:=(p->>'time_block_id')::uuid;
   if target is not null then select * into tb from public.time_blocks where id=target and brand_id=brand and branch_id=branch for update; if not found then perform public.raise_command_error('NOT_FOUND','TIME_BLOCK_NOT_FOUND'); end if; prior:=to_jsonb(tb); end if;
   if p->>'resource_id' is not null and not exists(select 1 from public.resources where id=(p->>'resource_id')::uuid and brand_id=brand and branch_id=branch) then perform public.raise_command_error('VALIDATION_ERROR','INVALID_RESOURCE'); end if;
   perform 1 from public.resources where brand_id=brand and branch_id=branch and (p->>'resource_id' is null or id=(p->>'resource_id')::uuid) order by id for update;
   select coalesce(jsonb_agg(id),'[]'::jsonb) into conflicts from (select id from public.resource_reservations where brand_id=brand and branch_id=branch and (p->>'resource_id' is null or resource_id=(p->>'resource_id')::uuid) and reservation_status='ACTIVE' and reservation_kind in ('CONFIRMED_BOOKING','CONFIRMED_SESSION') and start_at<end_time and end_at>start_time order by id limit 100) bounded;
   if jsonb_array_length(conflicts)>0 then result:=jsonb_build_object('error',jsonb_build_object('code','VALIDATION_ERROR','message_key','TIME_BLOCK_CONFLICT','retryable',false,'conflicts',conflicts)); perform command._idempotency_end(actor,p_scope,idem,result); return result; end if;
   if target is null then insert into public.time_blocks(brand_id,branch_id,resource_id,start_at,end_at,reason_code,note,created_by) values(brand,branch,(p->>'resource_id')::uuid,start_time,end_time,p->>'reason_code',p->>'note',actor) returning * into tb;
   else update public.time_blocks set resource_id=(p->>'resource_id')::uuid,start_at=start_time,end_at=end_time,reason_code=p->>'reason_code',note=p->>'note' where id=target returning * into tb; end if;
   target:=tb.id; after_row:=to_jsonb(tb);
  end if;
 else perform public.raise_command_error('FORBIDDEN_SCOPE','CATALOG_COMMAND_NOT_ALLOWED'); end if;
 aid:=command._audit(rid,actor,'USER',p_scope,case when p_scope='resource.upsert' then 'resource' when p_scope='resource.setCapacityRules' then 'branch_service' else 'time_block' end,target,null,null,prior,after_row);
 result:=jsonb_build_object('request_id',rid,'entity_id',target,'state',case when p_scope='timeBlock.remove' then 'REMOVED' when p_scope='resource.upsert' and not r.is_active then 'INACTIVE' when p_scope='resource.setCapacityRules' and not bs.is_active then 'INACTIVE' else 'ACTIVE' end,'version',ver,'next_action',null,'audit_event_id',aid);
 perform command._idempotency_end(actor,p_scope,idem,result); return result;
end $$;
create function command.resource_upsert(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_resources($1,'resource.upsert') $$;
create function command.resource_set_capacity_rules(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_resources($1,'resource.setCapacityRules') $$;
create function command.time_block_upsert(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_resources($1,'timeBlock.upsert') $$;
create function command.time_block_remove(jsonb) returns jsonb language sql security definer set search_path='' as $$ select command._catalog_resources($1,'timeBlock.remove') $$;
revoke all on function command._catalog_resources(jsonb,text),command.resource_upsert(jsonb),command.resource_set_capacity_rules(jsonb),command.time_block_upsert(jsonb),command.time_block_remove(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.resource_upsert(jsonb),command.resource_set_capacity_rules(jsonb),command.time_block_upsert(jsonb),command.time_block_remove(jsonb) to edge_command;

-- Policy content is immutable; retiring an unused version remains supported.
create function private._policy_version_immutable() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if (new.id,new.brand_id,new.version,new.cancellation_rules,new.reschedule_rules,new.refund_rules,new.deposit_instructions_text) is distinct from (old.id,old.brand_id,old.version,old.cancellation_rules,old.reschedule_rules,old.refund_rules,old.deposit_instructions_text) or (new.status is distinct from old.status and not (old.status='ACTIVE' and new.status='RETIRED')) then
  perform public.raise_command_error('ILLEGAL_TRANSITION','POLICY_VERSION_IMMUTABLE');
 end if;
 return new;
end $$;
create trigger policy_version_immutable before update on public.policies for each row execute function private._policy_version_immutable();
revoke all on function private._policy_version_immutable() from public,anon,authenticated,service_role,edge_command;




