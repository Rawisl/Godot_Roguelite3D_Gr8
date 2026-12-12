begin;

-- run_elapsed is real time from 3.1.0: the shortest wave (15 s of game time) takes 5 s at x3.
alter table public.leaderboard drop constraint if exists leaderboard_min_time;
alter table public.leaderboard add constraint leaderboard_min_time
	check (run_elapsed + 1 >= 5 * waves_cleared);

commit;
