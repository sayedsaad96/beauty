do $$
begin
  if current_setting('beauty.seed_environment',true) is distinct from 'local' then
    raise exception 'Operations fixtures require a disposable local database';
  end if;
end;
$$;

insert into private.outbox_events(id,event_type,aggregate_type,aggregate_id,payload,status,attempts)
values ('91200000-0000-4000-8000-000000000012','test.operation','test',
  '91200000-0000-4000-8000-000000000013','{"fixture":true}','DEAD',8);
