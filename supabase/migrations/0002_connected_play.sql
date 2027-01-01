-- Keep the private schema outside PostgREST's exposed schemas. Only server
-- credentials may invoke these two narrow RPCs, both run as the caller.
revoke all on private.apple_refresh_tokens from public, anon, authenticated;
grant usage on schema private to service_role;
grant select, insert, update on private.apple_refresh_tokens to service_role;

create or replace function public.store_apple_refresh_token(account_id uuid, apple_token text)
returns void language sql security invoker set search_path = '' as $$
  insert into private.apple_refresh_tokens (user_id, refresh_token)
  values (account_id, nullif(apple_token, ''))
  on conflict (user_id) do update set
    refresh_token = excluded.refresh_token, updated_at = now();
$$;
create or replace function public.read_apple_refresh_token(account_id uuid)
returns text language sql security invoker set search_path = '' as $$
  select refresh_token from private.apple_refresh_tokens where user_id = account_id;
$$;
revoke execute on function public.store_apple_refresh_token(uuid, text),
  public.read_apple_refresh_token(uuid) from public, anon, authenticated;
grant execute on function public.store_apple_refresh_token(uuid, text),
  public.read_apple_refresh_token(uuid) to service_role;

-- Grant API access explicitly in projects with restrictive default privileges.
-- The player RPC remains SECURITY INVOKER and all six tables enforce RLS.
revoke execute on function public.sync_player_state(jsonb) from public, anon;
grant execute on function public.sync_player_state(jsonb) to authenticated;
grant select, insert, update on public.completed_layouts, public.daily_records,
  public.place_memories, public.place_discoveries, public.device_stats, public.user_profiles to authenticated;
grant select, insert, update on public.user_profiles to service_role;

-- PostgreSQL role checks work with both old and new PostgREST claim formats.
-- Authenticated clients must not be able to bind a Play Games ID directly.
create or replace function public.guard_pgs_player_id()
returns trigger language plpgsql security invoker set search_path = '' as $$
begin
  if current_user <> 'service_role' then
    if tg_op = 'INSERT' then
      new.pgs_player_id := null;
    else
      new.pgs_player_id := old.pgs_player_id;
    end if;
  end if;
  return new;
end;
$$;

-- Upgrade installations that have already applied 0001, preserving data and grants.
create or replace function public.sync_player_state(payload jsonb)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  uid uuid := auth.uid();
  v_player jsonb := coalesce(payload->'player', '{}'::jsonb);
  v_fav jsonb := coalesce(payload->'favorite', '{}'::jsonb);
  v_route jsonb := coalesce(payload->'route', '{}'::jsonb);
  v_ach jsonb := coalesce(payload->'achievements', '{}'::jsonb);
  v_existing public.user_profiles%rowtype;
  v_in_name text := left(btrim(coalesce(v_player->>'name', '')), 18);
  v_in_portrait text := coalesce(nullif(v_player->>'portrait', ''), 'home');
  v_in_prof_ts bigint := greatest(0, coalesce((v_player->>'updated_at')::bigint, 0));
  v_in_fav text := coalesce(nullif(v_fav->>'value', ''), 'auto');
  v_in_fav_ts bigint := greatest(0, coalesce((v_fav->>'updated_at')::bigint, 0));
  v_in_route_last int := least(839, greatest(0, coalesce((v_route->>'last')::int, 0)));
  v_in_route_playing boolean := coalesce((v_route->>'playing')::boolean, false);
  v_in_route_ts bigint := greatest(0, coalesce((v_route->>'updated_at')::bigint, 0));
  v_in_shortest boolean := coalesce((v_ach->>'shortest_paws')::boolean, false);
  v_key text;
  v_slot int;
  v_day_key text;
  v_moves int;
  v_place text;
  v_stage int;
  v_mem jsonb;
  v_dev_key text;
  v_stat jsonb;
begin
  if uid is null then
    raise exception 'Authentication required';
  end if;

  -- Upsert & merge user_profiles (LWW per field group, OR for shortest_paws)
  -- Concurrent first uploads must serialize on the same profile row.
  insert into public.user_profiles (user_id) values (uid)
  on conflict (user_id) do nothing;
  select * into v_existing from public.user_profiles where user_id = uid for update;
  update public.user_profiles
    set
      display_name = case
        when v_in_prof_ts > v_existing.profile_updated_at then
          case when v_in_name = '' and v_existing.display_name <> '' then v_existing.display_name else v_in_name end
        when v_in_prof_ts < v_existing.profile_updated_at then
          case when v_existing.display_name = '' and v_in_name <> '' then v_in_name else v_existing.display_name end
        else
          case when v_in_name <> '' and v_existing.display_name = '' then v_in_name else greatest(v_existing.display_name collate "C", v_in_name collate "C") end
      end,
      portrait_style = case
        when v_in_prof_ts > v_existing.profile_updated_at then v_in_portrait
        when v_in_prof_ts < v_existing.profile_updated_at then v_existing.portrait_style
        when (v_in_name <> '' or v_in_portrait <> 'home') <>
             (v_existing.display_name <> '' or v_existing.portrait_style <> 'home') then
          case when v_in_name <> '' or v_in_portrait <> 'home' then v_in_portrait else v_existing.portrait_style end
        when v_existing.display_name <> v_in_name then
          case when v_in_name collate "C" > v_existing.display_name collate "C" then v_in_portrait else v_existing.portrait_style end
        else greatest(v_existing.portrait_style collate "C", v_in_portrait collate "C")
      end,
      profile_updated_at = greatest(v_existing.profile_updated_at, v_in_prof_ts),
      favorite_bandana = case
        when v_in_fav_ts > v_existing.favorite_updated_at then v_in_fav
        when v_in_fav_ts < v_existing.favorite_updated_at then v_existing.favorite_bandana
        when v_existing.favorite_bandana = 'auto' then v_in_fav
        when v_in_fav = 'auto' then v_existing.favorite_bandana
        else greatest(v_existing.favorite_bandana, v_in_fav)
      end,
      favorite_updated_at = greatest(v_existing.favorite_updated_at, v_in_fav_ts),
      route_last = case
        when v_in_route_ts > v_existing.route_updated_at then v_in_route_last
        when v_in_route_ts < v_existing.route_updated_at then v_existing.route_last
        when v_existing.route_playing <> v_in_route_playing then
          case when v_in_route_playing then v_in_route_last else v_existing.route_last end
        else greatest(v_existing.route_last, v_in_route_last)
      end,
      route_playing = case
        when v_in_route_ts > v_existing.route_updated_at then v_in_route_playing
        when v_in_route_ts < v_existing.route_updated_at then v_existing.route_playing
        else (v_existing.route_playing or v_in_route_playing)
      end,
      route_updated_at = greatest(v_existing.route_updated_at, v_in_route_ts),
      shortest_paws = (v_existing.shortest_paws or v_in_shortest),
      updated_at = now()
    where user_id = uid;

  -- Merge completed_layouts (Set Union, campaign slots 1..840 only)
  for v_key in
    select jsonb_array_elements_text(coalesce(payload->'completed', '[]'::jsonb))
  loop
    if v_key ~ '^[1-9][0-9]{0,2}:[0-9a-f]{64}$' then
      v_slot := split_part(v_key, ':', 1)::int;
      if v_slot between 1 and 840 then
        insert into public.completed_layouts (user_id, win_key, slot_index)
        values (uid, v_key, v_slot)
        on conflict (user_id, win_key) do nothing;
      end if;
    end if;
  end loop;

  -- Merge daily_records (Min best_moves per UTC date)
  for v_day_key, v_moves in
    select key, (value::text)::int from jsonb_each(coalesce(payload->'daily', '{}'::jsonb))
  loop
    if v_day_key ~ '^\d{4}-\d{2}-\d{2}$' and v_moves > 0 and v_moves <= 200 then
      insert into public.daily_records (user_id, walk_date, best_moves)
      values (uid, v_day_key::date, v_moves)
      on conflict (user_id, walk_date) do update
        set best_moves = least(public.daily_records.best_moves, excluded.best_moves),
            updated_at = now();
    end if;
  end loop;

  -- Merge place_discoveries (Max visit_stage 0..2)
  for v_place, v_stage in
    select key, least(2, greatest(0, (value::text)::int))
    from jsonb_each(coalesce(payload->'discoveries', '{}'::jsonb))
  loop
    insert into public.place_discoveries (user_id, place_key, visit_stage)
    values (uid, v_place, v_stage::smallint)
    on conflict (user_id, place_key) do update
      set visit_stage = greatest(public.place_discoveries.visit_stage, excluded.visit_stage);
  end loop;

  -- Merge place_memories (First-Recorded-Wins)
  for v_place, v_mem in
    select key, value from jsonb_each(coalesce(payload->'memories', '{}'::jsonb))
  loop
    if jsonb_typeof(v_mem) = 'object'
       and coalesce((v_mem->>'walk')::int, 0) between 1 and 840 then
      insert into public.place_memories (user_id, place_key, walk_number, bandana_style, recorded_at)
      values (
        uid,
        v_place,
        (v_mem->>'walk')::int,
        coalesce(nullif(v_mem->>'style', ''), 'home'),
        greatest(0, coalesce((v_mem->>'recorded_at')::bigint, 0))
      )
      on conflict (user_id, place_key) do update
        set walk_number = excluded.walk_number,
            bandana_style = excluded.bandana_style,
            recorded_at = excluded.recorded_at
        where case
          when excluded.recorded_at > 0 and public.place_memories.recorded_at > 0
            and excluded.recorded_at <> public.place_memories.recorded_at
            then excluded.recorded_at < public.place_memories.recorded_at
          when excluded.walk_number <> public.place_memories.walk_number
            then excluded.walk_number < public.place_memories.walk_number
          when excluded.recorded_at <> public.place_memories.recorded_at
            then excluded.recorded_at > 0
          else excluded.bandana_style collate "C" < public.place_memories.bandana_style collate "C"
        end;
    end if;
  end loop;

  -- Merge device_stats (Per-Device G-Counter)
  for v_dev_key, v_stat in
    select key, value from jsonb_each(coalesce(payload->'device_stats', '{}'::jsonb))
  loop
    if v_dev_key ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       and jsonb_typeof(v_stat) = 'object' then
      insert into public.device_stats (user_id, device_id, balls, dig, pen, hoop)
      values (
        uid,
        v_dev_key::uuid,
        greatest(0, coalesce((v_stat->>'balls')::int, 0)),
        greatest(0, coalesce((v_stat->>'dig')::int, 0)),
        greatest(0, coalesce((v_stat->>'pen')::int, 0)),
        greatest(0, coalesce((v_stat->>'hoop')::int, 0))
      )
      on conflict (user_id, device_id) do update
        set
          balls = greatest(public.device_stats.balls, excluded.balls),
          dig = greatest(public.device_stats.dig, excluded.dig),
          pen = greatest(public.device_stats.pen, excluded.pen),
          hoop = greatest(public.device_stats.hoop, excluded.hoop),
          updated_at = now();
    end if;
  end loop;

  -- Return authoritative merged snapshot matching `core/sync_merge.gd`
  select * into v_existing from public.user_profiles where user_id = uid;
  return jsonb_build_object(
    'completed', coalesce((
      select jsonb_agg(win_key order by win_key)
      from public.completed_layouts where user_id = uid
    ), '[]'::jsonb),
    'daily', coalesce((
      select jsonb_object_agg(to_char(walk_date, 'YYYY-MM-DD'), best_moves)
      from public.daily_records where user_id = uid
    ), '{}'::jsonb),
    'discoveries', coalesce((
      select jsonb_object_agg(place_key, visit_stage)
      from public.place_discoveries where user_id = uid
    ), '{}'::jsonb),
    'memories', coalesce((
      select jsonb_object_agg(place_key, jsonb_build_object(
        'walk', walk_number,
        'style', bandana_style,
        'recorded_at', recorded_at
      ))
      from public.place_memories where user_id = uid
    ), '{}'::jsonb),
    'device_stats', coalesce((
      select jsonb_object_agg(device_id::text, jsonb_build_object(
        'balls', balls,
        'dig', dig,
        'pen', pen,
        'hoop', hoop
      ))
      from public.device_stats where user_id = uid
    ), '{}'::jsonb),
    'achievements', jsonb_build_object('shortest_paws', v_existing.shortest_paws),
    'favorite', jsonb_build_object(
      'value', v_existing.favorite_bandana,
      'updated_at', v_existing.favorite_updated_at
    ),
    'player', jsonb_build_object(
      'name', v_existing.display_name,
      'portrait', v_existing.portrait_style,
      'updated_at', v_existing.profile_updated_at
    ),
    'route', jsonb_build_object(
      'last', v_existing.route_last,
      'playing', v_existing.route_playing,
      'updated_at', v_existing.route_updated_at
    )
  );
end;
$$;
