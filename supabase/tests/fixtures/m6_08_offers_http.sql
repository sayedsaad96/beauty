do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The M6-08 fixture requires a local test database';
  end if;
end $$;

update auth.users set phone = '+201012345671', phone_confirmed_at = now()
where id = '60500000-0000-4000-8000-000000000001';
update public.model_profiles set directory_visible = true
where user_id = '60500000-0000-4000-8000-000000000001';

insert into public.castings(id,brand_id,branch_id,created_by,title,description,work_type,venue_type,venue_name,
  venue_address_text,area_id,starts_at,ends_at,model_slots,compensation_type,compensation_summary,visibility,casting_status,published_at)
values ('60800000-0000-4000-8000-000000000110','60300000-0000-4000-8000-000000000011',
  '60300000-0000-4000-8000-000000000021','60300000-0000-4000-8000-000000000001',
  'Gateway offer fixture','Synthetic','EDITORIAL','STUDIO','Gateway studio','Gateway address',
  '60300000-0000-4000-8000-000000000005',now()+interval '4 days',now()+interval '4 days 2 hours',
  2,'PAID','Fixed','INVITE_ONLY','PUBLISHED',now());
insert into public.collaboration_sessions(id,casting_id,brand_id,branch_id,starts_at,ends_at)
select '60800000-0000-4000-8000-000000000101',id,brand_id,branch_id,starts_at,ends_at
from public.castings where id='60800000-0000-4000-8000-000000000110';
