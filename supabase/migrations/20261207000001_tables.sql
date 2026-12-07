begin;

-- TABLES

create table public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  username   text not null check (username ~ '^[A-Za-z0-9_]{3,20}$'),
  created_at timestamptz not null default now()
);

-- "Player" and "player" are the same name
create unique index profiles_username_unique
  on public.profiles (lower(username));

create table public.games (
  id                 uuid primary key,  -- generated on the device
  user_id            uuid not null references public.profiles (id) on delete cascade,
  score              bigint not null check (score >= 0),
  level              integer not null check (level >= 1),
  started_at         timestamptz not null,
  utc_offset_minutes smallint not null check (utc_offset_minutes between -840 and 840),
  duration_ms        bigint not null check (duration_ms >= 0),
  end_reason         text not null check (end_reason in ('died', 'quit', 'abandoned')),
  rules_version      smallint not null check (rules_version >= 1),
  is_suspicious      boolean not null default false,
  received_at        timestamptz not null default now()
);

create index games_user_id_idx on public.games (user_id);
create index games_leaderboard_idx
  on public.games (rules_version, score desc)
  where not is_suspicious;

create table public.sessions (
  id                 uuid primary key,  -- generated on the device
  user_id            uuid not null default auth.uid()
                     references public.profiles (id) on delete cascade,
  started_at         timestamptz not null,
  last_seen_at       timestamptz not null,
  utc_offset_minutes smallint not null check (utc_offset_minutes between -840 and 840),
  platform           text not null check (char_length(platform) between 1 and 20),
  app_version        text not null check (char_length(app_version) between 1 and 20),
  check (last_seen_at >= started_at)
);

create index sessions_user_id_idx on public.sessions (user_id);

create table public.feedback (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid()
              references public.profiles (id) on delete cascade,
  message     text not null
              check (char_length(message) <= 1000 and btrim(message) <> ''),
  platform    text not null check (char_length(platform) between 1 and 20),
  app_version text not null check (char_length(app_version) between 1 and 20),
  created_at  timestamptz not null default now()
);

create index feedback_user_id_idx on public.feedback (user_id);

-- ROW LEVEL SECURITY

alter table public.profiles enable row level security;
alter table public.games    enable row level security;
alter table public.sessions enable row level security;
alter table public.feedback enable row level security;

-- PRIVILEGES: close everything, then open only what the app needs

revoke all on public.profiles, public.games, public.sessions, public.feedback
  from anon, authenticated;

grant select on public.profiles, public.games, public.sessions to authenticated;
grant insert (id, started_at, last_seen_at, utc_offset_minutes, platform, app_version)
  on public.sessions to authenticated;
grant update (last_seen_at) on public.sessions to authenticated;
grant insert (message, platform, app_version) on public.feedback to authenticated;

-- POLICIES: players only reach their own rows

create policy "Own profile: read" on public.profiles
  for select to authenticated using ((select auth.uid()) = id);

create policy "Own games: read" on public.games
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Own sessions: read" on public.sessions
  for select to authenticated using ((select auth.uid()) = user_id);

create policy "Own sessions: insert" on public.sessions
  for insert to authenticated with check ((select auth.uid()) = user_id);

create policy "Own sessions: update" on public.sessions
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Own feedback: insert" on public.feedback
  for insert to authenticated with check ((select auth.uid()) = user_id);

commit;
