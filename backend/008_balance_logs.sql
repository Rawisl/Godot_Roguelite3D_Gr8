-- Balance logs of signed-in players: one row per finished run (the line RunStatsRecorder writes to
-- balance_logs/runs.jsonl). The table keeps at most 100 runs over every player, split in three
-- groups by the waves cleared, so each group keeps recent runs once the table is full.
begin;

create table if not exists public.balance_logs (
	id bigint generated always as identity primary key,
	user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
	created_at timestamptz not null default now(),
	version text not null default '' check (char_length(version) <= 32),
	seed bigint not null default 0,
	result text not null default '' check (char_length(result) <= 32),
	waves_cleared int not null check (waves_cleared between 0 and 1000),
	-- 1: lost before wave 15, 2: lost from wave 15 to before wave 30, 3: wave 30 or later.
	bucket smallint generated always as (
		case when waves_cleared < 15 then 1 when waves_cleared < 30 then 2 else 3 end) stored,
	run jsonb not null check (jsonb_typeof(run) = 'object' and octet_length(run::text) <= 65536)
);

create index if not exists balance_logs_bucket_age on public.balance_logs (bucket, created_at, id);

-- A player only adds rows of their own and reads, changes or deletes none.
alter table public.balance_logs enable row level security;
drop policy if exists balance_logs_insert_own on public.balance_logs;
create policy balance_logs_insert_own on public.balance_logs for insert to authenticated
	with check ((select auth.uid()) = user_id);

revoke all on public.balance_logs from anon, authenticated;
grant insert (user_id, version, seed, result, waves_cleared, run) on public.balance_logs to authenticated;

-- Keeps the table at 100 rows. Below that every run stays. A run that takes it over 100 removes one
-- row: the oldest of its own group when that group is at or over its quota (33 / 33 / 34), else the
-- oldest of the group most over its quota. The lock keeps two runs sent at once from counting the
-- same rows.
create or replace function public.balance_logs_trim() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
	max_rows constant int := 100;
	quotas constant int[] := array[33, 33, 34];
	total int;
	own_count int;
	drop_bucket smallint;
begin
	perform pg_advisory_xact_lock(hashtext('public.balance_logs_trim'));
	select count(*) into total from public.balance_logs;
	while total > max_rows loop
		select count(*) into own_count from public.balance_logs where bucket = new.bucket;
		if own_count > quotas[new.bucket] then
			drop_bucket := new.bucket;
		else
			select b.bucket into drop_bucket
			from (select l.bucket, count(*) - quotas[l.bucket] as over
				from public.balance_logs l group by l.bucket) b
			order by b.over desc, b.bucket
			limit 1;
		end if;
		delete from public.balance_logs
		where id = (select l.id from public.balance_logs l
			where l.bucket = drop_bucket order by l.created_at, l.id limit 1);
		total := total - 1;
	end loop;
	return null;
end $$;

revoke all on function public.balance_logs_trim() from public, anon, authenticated;

drop trigger if exists balance_logs_trim on public.balance_logs;
create trigger balance_logs_trim after insert on public.balance_logs
	for each row execute function public.balance_logs_trim();

commit;
