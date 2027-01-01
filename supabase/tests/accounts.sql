-- Run only in a disposable local PostgreSQL test database after migrations.
begin;
insert into auth.users (id) values ('10000000-0000-0000-0000-000000000001'), ('20000000-0000-0000-0000-000000000002');
set local role authenticated;
set local request.jwt.claim.sub='10000000-0000-0000-0000-000000000001';
do $$
declare
  result jsonb;
begin
  assert not has_function_privilege(current_user,'public.read_apple_refresh_token(uuid)','execute');
  assert not has_function_privilege(current_user,'public.store_apple_refresh_token(uuid,text)','execute');
  assert not has_function_privilege('anon','public.sync_player_state(jsonb)','execute');
  perform public.sync_player_state('{"route":{"last":8,"playing":false},"player":{"name":"Bea","portrait":"home"},"daily":{"2026-01-01":8},"memories":{"park":{"walk":10,"style":"home","recorded_at":4}}}');
  result := public.sync_player_state('{"route":{"last":4,"playing":true},"player":{"name":"Ada","portrait":"snow"},"daily":{"2026-01-01":5},"memories":{"park":{"walk":5,"style":"snow","recorded_at":0}}}');
  assert result->'route' = '{"last":4,"playing":true,"updated_at":0}'::jsonb;
  assert result->'player' = '{"name":"Bea","portrait":"home","updated_at":0}'::jsonb;
  assert result#>>'{daily,2026-01-01}' = '5';
  assert result#>>'{memories,park,walk}' = '5';
  update public.user_profiles set pgs_player_id='fake';
  assert (select count(*) from public.user_profiles where pgs_player_id is not null)=0;
end;
$$;
set local request.jwt.claim.sub='20000000-0000-0000-0000-000000000002';
do $$
begin
  assert (select count(*) from public.user_profiles)=0;
  assert public.sync_player_state('{}')->'daily' = '{}'::jsonb;
end;
$$;
set local role service_role;
do $$
begin
  perform public.store_apple_refresh_token('10000000-0000-0000-0000-000000000001','test-value');
  assert public.read_apple_refresh_token('10000000-0000-0000-0000-000000000001')='test-value';
  assert public.read_apple_refresh_token('20000000-0000-0000-0000-000000000002') is null;
end;
$$;
reset role;
delete from auth.users where id='10000000-0000-0000-0000-000000000001';
do $$
begin
  assert public.read_apple_refresh_token('10000000-0000-0000-0000-000000000001') is null;
  assert (select count(*) from public.daily_records where user_id='10000000-0000-0000-0000-000000000001')=0;
end;
$$;
rollback;
