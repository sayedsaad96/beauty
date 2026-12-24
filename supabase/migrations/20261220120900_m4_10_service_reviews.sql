create table public.service_reviews (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null unique,
  brand_id uuid not null,
  branch_id uuid not null,
  client_user_id uuid references auth.users(id) on delete set null,
  rating integer not null check (rating between 1 and 5),
  body text check (char_length(body)<=1000 and btrim(body)<>''),
  status text not null default 'PUBLISHED' check (status in ('PUBLISHED','HIDDEN_BY_MODERATION')),
  created_at timestamptz not null default now(),
  unique(brand_id,id),
  foreign key (brand_id,branch_id,booking_id) references public.service_bookings(brand_id,branch_id,id)
);
create index service_reviews_brand_published_idx on public.service_reviews(brand_id,created_at desc,id)
where status='PUBLISHED';

create table public.service_review_responses (
  review_id uuid primary key,
  brand_id uuid not null,
  body text not null check (char_length(body)<=1000 and btrim(body)<>''),
  responded_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  foreign key (brand_id,review_id) references public.service_reviews(brand_id,id)
);
alter table public.service_reviews enable row level security;
alter table public.service_review_responses enable row level security;
revoke all on public.service_reviews,public.service_review_responses from public,anon,authenticated,service_role,edge_command;
grant select on public.service_reviews to authenticated;
create policy service_review_author_read on public.service_reviews for select to authenticated
  using (client_user_id=(select auth.uid()) and (select authz.auth_is_active()));

-- Public callers receive the review and reply, with neither booking IDs nor
-- author/employee user IDs. Names are reduced to the first name and a last initial.
create view public.v_public_service_reviews with (security_barrier=true) as
select r.id,r.brand_id,r.branch_id,r.rating,r.body,r.created_at,
  case when split_part(names.value,' ',1) ~ '^[[:alpha:]ء-ي]{1,32}$' then
    split_part(names.value,' ',1) || case when cardinality(tokens.words)>1
      and tokens.words[cardinality(tokens.words)] ~ '^[[:alpha:]ء-ي]{1,32}$'
      then ' ' || left(tokens.words[cardinality(tokens.words)],1) || '.' else '' end
    else 'عميلة موثّقة' end as author_name,
  a.body as reply_body,a.created_at as replied_at
from public.service_reviews r
join public.public_brand_projection projection on projection.id=r.brand_id
join public.service_bookings b on b.id=r.booking_id and b.review_eligible_at is not null
left join public.profiles p on p.user_id=r.client_user_id and p.account_status='ACTIVE'
left join public.service_review_responses a on a.review_id=r.id
cross join lateral (select regexp_replace(btrim(p.display_name),'[[:space:]]+',' ','g') as value) names
cross join lateral (select string_to_array(names.value,' ') as words) tokens
where r.status='PUBLISHED';

create function authz._public_brand_ratings()
returns table (brand_id uuid,verified_rating_average numeric,verified_rating_count bigint)
language sql stable security definer set search_path='' as $$
  select r.brand_id,round(avg(r.rating),2),count(*)
  from public.v_public_service_reviews r
  group by r.brand_id
  having count(*)>=command._brand_trust_config('review_min_sample_for_average',3,1);
$$;
revoke all on function authz._public_brand_ratings() from public,anon,authenticated,service_role,edge_command;
grant execute on function authz._public_brand_ratings() to anon,authenticated;
create view public.v_public_brand_ratings with (security_invoker=true) as
select * from authz._public_brand_ratings();

revoke all on public.v_public_service_reviews,public.v_public_brand_ratings from public,anon,authenticated,service_role,edge_command;
grant select on public.v_public_service_reviews,public.v_public_brand_ratings to anon,authenticated;

create unique index report_one_per_service_review_idx on public.content_reports(reporter_user_id,target_id)
where target_type='SERVICE_REVIEW';

create function command.service_review_command(req jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  scope text := req->>'command';
  actor uuid;
  p jsonb := req->'payload';
  allowed text[];
  target uuid;
  req_id uuid;
  idem uuid;
  review public.service_reviews%rowtype;
  booking public.service_bookings%rowtype;
  body text;
  stars integer;
  state text;
  output_id uuid;
  audit_id uuid;
  result jsonb;
begin
  allowed := case scope
    when 'review.submitService' then array['rating','body']
    when 'review.reply' then array['body']
    when 'review.report' then array['reason_code','note']
    else null end;
  if allowed is null then perform public.raise_command_error('FORBIDDEN_SCOPE','SERVICE_REVIEW_COMMAND_NOT_ALLOWED'); end if;
  actor := command._require_authenticated_actor(scope);
  if not (req ?& array['command','request_id','idempotency_key','aggregate_id','expected_version','payload'])
    or jsonb_typeof(p) is distinct from 'object' or p-allowed<>'{}'::jsonb
    or jsonb_typeof(req->'aggregate_id') is distinct from 'string' or req->'expected_version'<>'null'::jsonb
    or jsonb_typeof(req->'request_id') is distinct from 'string'
    or jsonb_typeof(req->'idempotency_key') is distinct from 'string' then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE_REVIEW');
  end if;
  target := (req->>'aggregate_id')::uuid;
  req_id := (req->>'request_id')::uuid;
  idem := (req->>'idempotency_key')::uuid;
  body := nullif(btrim(p->>'body'),'');
  if (p ? 'body' and jsonb_typeof(p->'body')<>'string') or char_length(body)>1000 then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE_REVIEW_BODY');
  end if;

  if scope='review.submitService' then
    if jsonb_typeof(p->'rating') is distinct from 'number' or coalesce(p->>'rating','') !~ '^[1-5]$' then
      perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE_REVIEW_RATING');
    end if;
    stars := (p->>'rating')::integer;
  elsif scope='review.reply' then
    if body is null then perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE_REVIEW_BODY'); end if;
  elsif coalesce(p->>'reason_code','') not in ('FAKE_REVIEW','HARASSMENT','SPAM','OTHER')
    or (p ? 'note' and (jsonb_typeof(p->'note')<>'string' or char_length(p->>'note')>500)) then
    perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE_REVIEW_REPORT');
  end if;

  result := command._idempotency_begin(actor,scope,idem,
    encode(sha256(convert_to(jsonb_build_array(target,p)::text,'UTF8')),'hex'));
  perform 1 from public.profiles where user_id=actor for no key update;
  perform command._assert_active_actor(actor);

  if scope='review.submitService' then
    select * into booking from public.service_bookings b
    where b.id=target and b.client_user_id=actor for update;
    if not found then perform public.raise_command_error('NOT_FOUND','SERVICE_REVIEW_BOOKING_NOT_FOUND'); end if;
  else
    select * into review from public.service_reviews r where r.id=target for update;
    if not found then perform public.raise_command_error('NOT_FOUND','SERVICE_REVIEW_NOT_FOUND'); end if;
    if scope='review.reply' and not command._catalog_can(actor,review.brand_id,review.branch_id,'REVIEWS_REPLY') then
      perform public.raise_command_error('FORBIDDEN_SCOPE','SERVICE_REVIEW_REPLY_FORBIDDEN');
    end if;
  end if;
  if result is not null then return result; end if;
  perform command._rate_limit(scope || ':' || actor::text,60,20);

  if scope='review.submitService' then
    if booking.booking_status<>'COMPLETED' or booking.review_eligible_at is null
      or booking.review_eligible_at>clock_timestamp()
      or booking.booking_origin not in ('MARKETPLACE_DISCOVERY','BRAND_SHARE_LINK')
      or exists (select 1 from public.booking_disputes d where d.booking_id=booking.id
        and d.dispute_status in ('OPEN','UNDER_REVIEW')) then
      perform public.raise_command_error('FORBIDDEN_SCOPE','SERVICE_REVIEW_NOT_ELIGIBLE');
    end if;
    insert into public.service_reviews(booking_id,brand_id,branch_id,client_user_id,rating,body)
    values (booking.id,booking.brand_id,booking.branch_id,actor,stars,body)
    on conflict (booking_id) do nothing returning id into output_id;
    if not found then perform public.raise_command_error('VALIDATION_ERROR','SERVICE_REVIEW_ALREADY_SUBMITTED'); end if;
    state := 'PUBLISHED';
  else
    if not exists (select 1 from public.v_public_service_reviews r where r.id=review.id) then
      perform public.raise_command_error('NOT_FOUND','SERVICE_REVIEW_NOT_FOUND');
    end if;
    if scope='review.reply' then
      insert into public.service_review_responses(review_id,brand_id,body,responded_by)
      values (review.id,review.brand_id,body,actor)
      on conflict (review_id) do nothing returning review_id into output_id;
      if not found then perform public.raise_command_error('VALIDATION_ERROR','SERVICE_REVIEW_ALREADY_REPLIED'); end if;
      state := 'REPLIED';
    else
      insert into public.content_reports(reporter_user_id,target_type,target_id,reason_code,note)
      values (actor,'SERVICE_REVIEW',review.id,p->>'reason_code',nullif(btrim(p->>'note'),''))
      on conflict (reporter_user_id,target_id) where target_type='SERVICE_REVIEW' do nothing returning id into output_id;
      if not found then
        select r.id into output_id from public.content_reports r where r.reporter_user_id=actor
          and r.target_id=review.id and r.target_type='SERVICE_REVIEW';
      end if;
      state := 'REPORTED';
    end if;
  end if;

  audit_id := command._audit(req_id,actor,'USER',scope,'service_review',
    case when scope='review.submitService' then output_id else review.id end,
    null,null,null,jsonb_build_object('state',state));
  result := jsonb_build_object('request_id',req_id,'entity_id',output_id,'state',state,'version',1,
    'next_action',null,'audit_event_id',audit_id);
  perform command._idempotency_end(actor,scope,idem,result);
  return result;
exception when data_exception then
  perform public.raise_command_error('VALIDATION_ERROR','INVALID_SERVICE_REVIEW');
  return null;
end;
$$;
revoke all on function command.service_review_command(jsonb) from public,anon,authenticated,service_role,edge_command;
grant execute on function command.service_review_command(jsonb) to edge_command;

-- Keep the catalog ranking and pagination contract while joining verified brand ratings.
create or replace function public.search_catalog(q text default null, kind text default null, area_id uuid default null,
 category_id uuid default null, location_mode public.location_mode default null,
 price_min numeric default null, price_max numeric default null, "limit" integer default 20, cursor jsonb default null)
returns table (result_kind text, ref_id uuid, brand_id uuid, name text, cover_public_path text,
 primary_area_id uuid, min_price numeric, max_price numeric, requires_deposit boolean,
 requires_approval boolean, verified_rating_average numeric, verified_rating_count bigint,
 published_at timestamptz, next_cursor jsonb, look_public_path text)
language sql stable security invoker set search_path='' as $$
 with params as (select nullif(public.ar_normalize(left(coalesce(q,''),128)),'') as term),
 candidates as (
 select d.*, b.name as brand_name,b.cover_public_path,b.primary_area_id,
 case when p.term is null then 0 when d.text_norm like replace(replace(replace(p.term,'\','\\'),'%','\%'),'_','\_') || '%' escape '\' then 1 else 0 end as prefix,
 case when p.term is null then 0::real else extensions.similarity(d.text_norm,p.term) end as similarity,
 coalesce(d.published_at,'-infinity'::timestamptz) as sort_date
 from public.search_documents d join public.v_public_brands b on b.id=d.brand_id cross join params p
 where d.published and ($2 is null or d.kind=upper($2))
 and (p.term is null or d.text_norm like replace(replace(replace(p.term,'\','\\'),'%','\%'),'_','\_') || '%' escape '\' or d.text_norm operator(extensions.%) p.term)
 and ($3 is null and $4 is null and $5 is null and $6 is null and $7 is null
 or (d.kind='LOOK' and $4 is not null and $3 is null and $5 is null and $6 is null and $7 is null and exists (
   select 1 from public.v_public_portfolio l where l.id=d.ref_id and l.category_id=$4
 )) or exists (
   select 1 from public.v_public_services s join public.v_public_branches br on br.id=s.branch_id
   where s.brand_id=d.brand_id and (d.kind='BRAND' or d.kind='SERVICE' and s.service_id=d.ref_id or d.kind='LOOK' and exists (
     select 1 from public.v_public_portfolio l cross join lateral jsonb_array_elements(l.linked_services) link
     where l.id=d.ref_id and (link->>'id')::uuid=s.service_id and link->'branch_ids' @> jsonb_build_array(s.branch_id)))
   and ($4 is null or s.category_id=$4)
   and ($6 is null or s.price_amount>=$6) and ($7 is null or s.price_amount<=$7)
   and ($5 is null or $5=any(s.location_modes))
   and ($3 is null or (($5 is null or $5='IN_BRANCH') and 'IN_BRANCH'=any(s.location_modes) and br.area_id=$3)
     or (($5 is null or $5='CLIENT_HOME') and 'CLIENT_HOME'=any(s.location_modes) and exists(select 1 from public.v_public_coverage c where c.branch_id=s.branch_id and c.area_id=$3)))
 ))
 ), ranked as (
 select c.*,look.title as look_title,look.public_path,offering.*
 from candidates c left join public.v_public_portfolio look on c.kind='LOOK' and look.id=c.ref_id
 cross join lateral (
  select min(s.price_amount) as low_price,max(s.price_amount) as high_price,
    bool_or(s.deposit_mode<>'NONE') as deposit,bool_or(s.requires_approval) as approval,
    min(s.name) as service_name
  from public.v_public_services s
  where s.brand_id=c.brand_id and (c.kind='BRAND' or c.kind='SERVICE' and s.service_id=c.ref_id or c.kind='LOOK' and exists (
    select 1 from jsonb_array_elements(look.linked_services) link
    where (link->>'id')::uuid=s.service_id and link->'branch_ids' @> jsonb_build_array(s.branch_id)
  ))
 ) offering
 )
 select r.kind,r.ref_id,r.brand_id,case r.kind when 'BRAND' then r.brand_name when 'SERVICE' then r.service_name else r.look_title end,
 r.cover_public_path,r.primary_area_id,r.low_price,r.high_price,r.deposit,r.approval,rating.verified_rating_average,rating.verified_rating_count,r.published_at,
 jsonb_build_array(r.prefix,r.similarity,r.sort_date,r.kind,r.ref_id),r.public_path
 from ranked r left join public.v_public_brand_ratings rating on r.kind='BRAND' and rating.brand_id=r.brand_id
 where cursor is null or (r.prefix,r.similarity,r.sort_date,r.kind,r.ref_id) < ((cursor->>0)::integer,(cursor->>1)::real,(cursor->>2)::timestamptz,cursor->>3,(cursor->>4)::uuid)
 order by r.prefix desc,r.similarity desc,r.sort_date desc,r.kind desc,r.ref_id desc
 limit greatest(0,least(coalesce("limit",20),30));
$$;
