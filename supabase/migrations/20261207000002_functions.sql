begin;

-- Helpers the app cannot reach
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- 1) CREATE THE PROFILE ON SIGN-UP

create function private.create_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_login_name text := split_part(new.email, '@', 1);
  v_username   text := coalesce(new.raw_user_meta_data ->> 'username', v_login_name);
begin
  -- The displayed name and the login name must match
  if lower(v_username) is distinct from lower(v_login_name) then
    raise exception 'username_mismatch';
  end if;

  insert into public.profiles (id, username) values (new.id, v_username);
  return new;
end;
$$;

create trigger create_profile_after_signup
  after insert on auth.users
  for each row execute function private.create_profile();

-- 2) GAME RULES (rules_version 1), mirrors LevelSystem and ComboSystem

-- Number of tiles in the first p_levels levels together
create function private.total_tiles(p_levels integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select coalesce(sum(greatest(2, least(l + 1, grid * grid / 2))), 0)::integer
  from (
    select l,
      case
        when l <= 3 then 2
        when l <= 7 then l - 1
        when l < 13 then 7
        when l < 21 then 8
        when l < 34 then 9
        else 10
      end as grid
    from generate_series(1, p_levels) as l
  ) as levels;
$$;

-- Score of a flawless game up to the end of p_level (50 per tile from tile 9 on)
create function private.max_score(p_level integer)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select (
    (select coalesce(sum(round(least(10 * power(1.2::numeric, i), 50))), 0)
     from generate_series(1, least(t.tiles, 9)) as i)
    + 50 * greatest(t.tiles - 9, 0)
  )::bigint
  from (select private.total_tiles(p_level) as tiles) as t;
$$;

-- 3) SUBMIT A GAME

create function public.submit_game(
  p_id                 uuid,
  p_score              bigint,
  p_level              integer,
  p_started_at         timestamptz,
  p_utc_offset_minutes integer,
  p_duration_ms        bigint,
  p_end_reason         text,
  p_rules_version      integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id    uuid := auth.uid();
  v_suspicious boolean;
begin
  if v_user_id is null then
    raise exception 'not_authenticated';
  end if;
  if p_rules_version is distinct from 1 then
    raise exception 'unknown_rules_version';
  end if;
  if (select count(*) from public.games
      where user_id = v_user_id
        and received_at > now() - interval '1 day') >= 1000 then
    raise exception 'game_limit_reached';
  end if;

  if p_level > 1000 then
    v_suspicious := true;
  else
    v_suspicious :=
      p_score > private.max_score(p_level)
      -- At least 1 s per completed level and 150 ms per tile
      or p_duration_ms < (p_level - 1) * 1000
                         + private.total_tiles(p_level - 1) * 150;
  end if;

  insert into public.games (
    id, user_id, score, level, started_at, utc_offset_minutes,
    duration_ms, end_reason, rules_version, is_suspicious
  ) values (
    p_id, v_user_id, p_score, p_level, p_started_at, p_utc_offset_minutes,
    p_duration_ms, p_end_reason, p_rules_version, v_suspicious
  )
  on conflict (id) do nothing;  -- the same game sent again
end;
$$;

-- 4) LEADERBOARD: top 100 plus the player's own rank

create function public.get_leaderboard(
  p_weekly        boolean default false,
  p_rules_version integer default 1
)
returns table (place bigint, username text, score bigint, level integer, is_me boolean)
language sql
stable
security definer
set search_path = ''
as $$
  with best as (
    select distinct on (g.user_id) g.user_id, g.score, g.level
    from public.games as g
    where g.rules_version = p_rules_version
      and not g.is_suspicious
      and g.score > 0
      and (
        not p_weekly
        or (g.started_at >= date_trunc('week', now(), 'Europe/Istanbul')
            and g.started_at <= now() + interval '1 day')
      )
    order by g.user_id, g.score desc, g.started_at
  ),
  ranked as (
    select rank() over (order by b.score desc) as place, b.user_id, b.score, b.level
    from best as b
  )
  select r.place, p.username, r.score, r.level, r.user_id = auth.uid()
  from ranked as r
  join public.profiles as p on p.id = r.user_id
  where r.place <= 100 or r.user_id = auth.uid()
  order by r.place, p.username;
$$;

-- 5) FEEDBACK: at most 5 in 24 hours

create function private.limit_feedback()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select count(*) from public.feedback
      where user_id = new.user_id
        and created_at > now() - interval '1 day') >= 5 then
    raise exception 'feedback_limit_reached';
  end if;
  return new;
end;
$$;

create trigger limit_feedback_before_insert
  before insert on public.feedback
  for each row execute function private.limit_feedback();

-- PRIVILEGES: signed-in players only

revoke execute on all functions in schema private from public, anon, authenticated;

revoke execute on function
  public.submit_game(uuid, bigint, integer, timestamptz, integer, bigint, text, integer),
  public.get_leaderboard(boolean, integer)
  from public, anon, authenticated;

grant execute on function
  public.submit_game(uuid, bigint, integer, timestamptz, integer, bigint, text, integer),
  public.get_leaderboard(boolean, integer)
  to authenticated;

-- ANSWER KEY: (level, max score) from the game code. Nothing is installed on a
-- mismatch. test/max_score_test.dart checks the same values against the game.

do $$
declare
  r record;
begin
  for r in
    select * from (values
      (1, 26), (2, 64), (3, 119), (4, 298), (5, 598), (6, 948), (7, 1348),
      (8, 1798), (10, 2848), (12, 4098), (13, 4798), (20, 11098), (21, 12198),
      (33, 29298), (34, 31048), (50, 65798), (100, 190798), (1000, 2440798)
    ) as k (lvl, expected)
  loop
    if private.max_score(r.lvl) <> r.expected then
      raise exception 'Level %: expected %, got %',
        r.lvl, r.expected, private.max_score(r.lvl);
    end if;
  end loop;
end;
$$;

commit;
