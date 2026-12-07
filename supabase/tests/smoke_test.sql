-- Run in the SQL editor after the migrations. Always ends with an error so that
-- the test data is rolled back; "ALL CHECKS PASSED" means success.
do $$
declare
  v_user    uuid := gen_random_uuid();
  v_game    uuid := gen_random_uuid();
  v_limited boolean := false;
begin
  insert into auth.users (id, email, raw_user_meta_data)
  values (v_user, 'test_player_1@example.com', '{"username": "Test_Player_1"}');

  perform set_config('request.jwt.claims',
    json_build_object('sub', v_user, 'role', 'authenticated')::text, true);
  set local role authenticated;

  if (select username from public.profiles) is distinct from 'Test_Player_1' then
    raise exception 'FAILED: profile was not created';
  end if;

  -- A valid game, sent twice, and an impossible score
  perform public.submit_game(v_game, 598, 5, now(), 180, 120000, 'died', 1);
  perform public.submit_game(v_game, 598, 5, now(), 180, 120000, 'died', 1);
  perform public.submit_game(gen_random_uuid(), 10000, 5, now(), 180, 120000, 'died', 1);

  if (select count(*) from public.games) <> 2 then
    raise exception 'FAILED: wrong number of games';
  end if;
  if (select count(*) from public.games where is_suspicious and score = 10000) <> 1
     or (select count(*) from public.games where is_suspicious) <> 1 then
    raise exception 'FAILED: wrong game marked as suspicious';
  end if;
  if not exists (select 1 from public.get_leaderboard() where is_me and score = 598)
     or not exists (select 1 from public.get_leaderboard(true) where is_me and score = 598) then
    raise exception 'FAILED: wrong leaderboard';
  end if;

  for i in 1..5 loop
    insert into public.feedback (message, platform, app_version)
    values ('test', 'android', '1.0.0');
  end loop;
  begin
    insert into public.feedback (message, platform, app_version)
    values ('test', 'android', '1.0.0');
  exception when others then
    if sqlerrm <> 'feedback_limit_reached' then raise; end if;
    v_limited := true;
  end;
  if not v_limited then
    raise exception 'FAILED: feedback is not limited';
  end if;

  raise exception 'ALL CHECKS PASSED (test data rolled back)';
end;
$$;
