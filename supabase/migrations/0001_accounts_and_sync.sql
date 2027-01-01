-- Turing Path — User Accounts & Cloud Sync Schema (Post-PR #2)
-- Offline-first: campaign unlock progression (`route_index`) and consecutive
-- bandana unlocks (`unlocked`, `bandana_progress`) are deterministically derived
-- from `completed_layouts` rather than stored as mutable profile columns.

create schema if not exists private;

-- 1. User Profiles (LWW preferences + replay bookmark + server-bound PGS ID)
create table if not exists public.user_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 18),
  portrait_style text not null default 'home',
  profile_updated_at bigint not null default 0 check (profile_updated_at >= 0),
  favorite_bandana text not null default 'auto',
  favorite_updated_at bigint not null default 0 check (favorite_updated_at >= 0),
  route_last integer not null default 0 check (route_last >= 0 and route_last < 840),
  route_playing boolean not null default false,
  route_updated_at bigint not null default 0 check (route_updated_at >= 0),
  shortest_paws boolean not null default false,
  pgs_player_id text unique,
  updated_at timestamptz not null default now()
);

-- Prevent authenticated clients from spoofing `pgs_player_id` directly.
-- Only `service_role` / `bind-pgs` Edge Function may set or update `pgs_player_id`.
create or replace function public.guard_pgs_player_id()
returns trigger
language plpgsql
as $$
begin
  if current_setting('request.jwt.claim.role', true) = 'authenticated' then
    if tg_op = 'INSERT' then
      new.pgs_player_id := null;
    elsif tg_op = 'UPDATE' and new.pgs_player_id is distinct from old.pgs_player_id then
      new.pgs_player_id := old.pgs_player_id;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_guard_pgs_player_id on public.user_profiles;
create trigger trg_guard_pgs_player_id
  before insert or update on public.user_profiles
  for each row execute function public.guard_pgs_player_id();

-- 2. Completed Campaign Layouts (G-Set union, slots 1..840 only; drafts stay local)
create table if not exists public.completed_layouts (
  user_id uuid not null references auth.users(id) on delete cascade,
  win_key text not null check (win_key ~ '^[1-9][0-9]{0,2}:[0-9a-f]{64}$'),
  slot_index integer not null check (slot_index between 1 and 840),
  completed_at timestamptz not null default now(),
  primary key (user_id, win_key)
);

-- 3. Daily Walk Best Move Counts (Min per UTC date; indexed for future rankings)
create table if not exists public.daily_records (
  user_id uuid not null references auth.users(id) on delete cascade,
  walk_date date not null,
  best_moves integer not null check (best_moves > 0 and best_moves <= 200),
  rules_version smallint not null default 1,
  updated_at timestamptz not null default now(),
  primary key (user_id, walk_date)
);

create index if not exists idx_daily_records_date_moves
  on public.daily_records (walk_date, best_moves asc);

-- 4. Journal First-Visit Memories (First-Recorded-Wins per place)
create table if not exists public.place_memories (
  user_id uuid not null references auth.users(id) on delete cascade,
  place_key text not null,
  walk_number integer not null check (walk_number between 1 and 840),
  bandana_style text not null,
  recorded_at bigint not null default 0 check (recorded_at >= 0),
  primary key (user_id, place_key)
);

-- 5. Trail Map Cloud Discoveries (Max visit stage 0..2 per place)
create table if not exists public.place_discoveries (
  user_id uuid not null references auth.users(id) on delete cascade,
  place_key text not null,
  visit_stage smallint not null check (visit_stage between 0 and 2),
  primary key (user_id, place_key)
);

-- 6. Per-Device Monotonic Stats G-Counter (lossless across offline multi-device play)
create table if not exists public.device_stats (
  user_id uuid not null references auth.users(id) on delete cascade,
  device_id uuid not null,
  balls integer not null default 0 check (balls >= 0),
  dig integer not null default 0 check (dig >= 0),
  pen integer not null default 0 check (pen >= 0),
  hoop integer not null default 0 check (hoop >= 0),
  updated_at timestamptz not null default now(),
  primary key (user_id, device_id)
);

-- 7. Server-only Sign in with Apple Refresh Tokens (for 5.1.1(v) revocation on delete)
create table if not exists private.apple_refresh_tokens (
  user_id uuid primary key references auth.users(id) on delete cascade,
  refresh_token text not null,
  updated_at timestamptz not null default now()
);

-- Enable Row Level Security on every table
alter table public.user_profiles enable row level security;
alter table public.completed_layouts enable row level security;
alter table public.daily_records enable row level security;
alter table public.place_memories enable row level security;
alter table public.place_discoveries enable row level security;
alter table public.device_stats enable row level security;
alter table private.apple_refresh_tokens enable row level security;

-- Strict per-user RLS policies
create policy "user_profiles_own_all" on public.user_profiles
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "completed_layouts_own_all" on public.completed_layouts
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "daily_records_own_all" on public.daily_records
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "place_memories_own_all" on public.place_memories
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "place_discoveries_own_all" on public.place_discoveries
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "device_stats_own_all" on public.device_stats
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Atomic bidirectional CRDT/LWW sync RPC (SECURITY INVOKER -> enforces RLS)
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
  select * into v_existing from public.user_profiles where user_id = uid for update;
  if not found then
    insert into public.user_profiles (
      user_id, display_name, portrait_style, profile_updated_at,
      favorite_bandana, favorite_updated_at,
      route_last, route_playing, route_updated_at, shortest_paws
    ) values (
      uid, v_in_name, v_in_portrait, v_in_prof_ts,
      v_in_fav, v_in_fav_ts,
      v_in_route_last, v_in_route_playing, v_in_route_ts, v_in_shortest
    );
  else
    update public.user_profiles
    set
      display_name = case
        when v_in_prof_ts > v_existing.profile_updated_at then
          case when v_in_name = '' and v_existing.display_name <> '' then v_existing.display_name else v_in_name end
        when v_in_prof_ts < v_existing.profile_updated_at then
          case when v_existing.display_name = '' and v_in_name <> '' then v_in_name else v_existing.display_name end
        else
          case when v_in_name <> '' and v_existing.display_name = '' then v_in_name else greatest(v_existing.display_name, v_in_name) end
      end,
      portrait_style = case
        when v_in_prof_ts > v_existing.profile_updated_at then v_in_portrait
        when v_in_prof_ts < v_existing.profile_updated_at then v_existing.portrait_style
        else greatest(v_existing.portrait_style, v_in_portrait)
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
  end if;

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
        set
          walk_number = case
            when excluded.recorded_at > 0 and public.place_memories.recorded_at > 0 and excluded.recorded_at < public.place_memories.recorded_at then excluded.walk_number
            when excluded.recorded_at = public.place_memories.recorded_at and excluded.walk_number < public.place_memories.walk_number then excluded.walk_number
            else public.place_memories.walk_number
          end,
          bandana_style = case
            when excluded.recorded_at > 0 and public.place_memories.recorded_at > 0 and excluded.recorded_at < public.place_memories.recorded_at then excluded.bandana_style
            when excluded.recorded_at = public.place_memories.recorded_at and excluded.walk_number < public.place_memories.walk_number then excluded.bandana_style
            else public.place_memories.bandana_style
          end,
          recorded_at = case
            when excluded.recorded_at > 0 and public.place_memories.recorded_at > 0 then least(public.place_memories.recorded_at, excluded.recorded_at)
            when excluded.recorded_at > 0 then excluded.recorded_at
            else public.place_memories.recorded_at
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
