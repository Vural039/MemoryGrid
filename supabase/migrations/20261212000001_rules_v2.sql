-- RULES VERSION 2: smaller grids in the early levels, from player feedback.
-- Grid: levels 1-3 2x2, 4-6 3x3, 7-8 4x4, then +1 at levels 9, 13, 21 and 34
-- (8x8 at most). Games of version 1 are still accepted and checked with the
-- version 1 rules; the leaderboard shows one version at a time.

begin;

-- 1) GAME RULES PER VERSION, mirrors LevelSystem and ComboSystem

-- Number of tiles in the first p_levels levels together
create function private.total_tiles(p_levels integer, p_rules_version integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case
    when p_rules_version = 1 then private.total_tiles(p_levels)
    else (
      select coalesce(sum(greatest(2, least(l + 1, grid * grid / 2))), 0)::integer
      from (
        select l,
          case
            when l <= 3 then 2
            when l <= 6 then 3
            when l <= 8 then 4
            when l < 13 then 5
            when l < 21 then 6
            when l < 34 then 7
            else 8
          end as grid
        from generate_series(1, p_levels) as l
      ) as levels
    )
  end;
$$;

-- Score of a flawless game up to the end of p_level (50 per tile from tile 9 on)
create function private.max_score(p_level integer, p_rules_version integer)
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
  from (select private.total_tiles(p_level, p_rules_version) as tiles) as t;
$$;

revoke execute on function
  private.total_tiles(integer, integer),
  private.max_score(integer, integer)
  from public, anon, authenticated;

-- 2) SUBMIT A GAME: accept versions 1 and 2, check each with its own rules

create or replace function public.submit_game(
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
  if p_rules_version is null or p_rules_version <> all (array[1, 2]) then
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
      p_score > private.max_score(p_level, p_rules_version)
      -- At least 1 s per completed level and 150 ms per tile
      or p_duration_ms < (p_level - 1) * 1000
                         + private.total_tiles(p_level - 1, p_rules_version) * 150;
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

-- ANSWER KEY for version 2: (level, max score) from the game code. Nothing is
-- installed on a mismatch. test/max_score_test.dart checks the same values.

do $$
declare
  r record;
begin
  for r in
    select * from (values
      (1, 26), (2, 64), (3, 119), (4, 298), (5, 498), (6, 698), (7, 1098),
      (8, 1498), (9, 1998), (10, 2548), (12, 3748), (13, 4448), (20, 10448),
      (21, 11548), (33, 25898), (34, 27498), (50, 53098), (100, 133098),
      (1000, 1573098)
    ) as k (lvl, expected)
  loop
    if private.max_score(r.lvl, 2) <> r.expected then
      raise exception 'Level %: expected %, got %',
        r.lvl, r.expected, private.max_score(r.lvl, 2);
    end if;
  end loop;

  -- Version 1 must keep its old limits
  if private.max_score(5, 1) <> 598 or private.max_score(1000, 1) <> 2440798 then
    raise exception 'Version 1 rules changed';
  end if;
end;
$$;

commit;
