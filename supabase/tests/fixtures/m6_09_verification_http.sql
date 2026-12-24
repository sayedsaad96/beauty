do $$
begin
  if current_setting('beauty.seed_environment', true) is distinct from 'local' then
    raise exception 'The M6-09 fixture requires a local test database';
  end if;
end $$;

insert into public.media_assets(id,owner_type,owner_id,bucket,path_full,path_thumb,mime,bytes,width,height,status)
values ('60900000-0000-4000-8000-000000000001','MODEL',
  '60500000-0000-4000-8000-000000000001','model-media',
  'm6-09-gateway/full','m6-09-gateway/thumb','image/jpeg',100,100,100,'READY');
update public.model_profiles set profile_photo_media_id='60900000-0000-4000-8000-000000000001'
where user_id='60500000-0000-4000-8000-000000000001';
insert into private.local_verification_subjects(user_id)
values ('60500000-0000-4000-8000-000000000001');
