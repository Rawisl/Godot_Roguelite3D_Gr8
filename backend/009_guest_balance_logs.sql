-- Balance logs of guests: a player who is not signed in sends a finished run through
-- submit_guest_balance_log with the public key. The row has no account, only the random id of the
-- game install, and shares the 100 rows of balance_logs (008) with the signed-in players' runs.
-- The function checks the row and how often the install and all guests sent; a row it does not take
-- is dropped without an error, so the game never retries it.
begin;

alter table public.balance_logs alter column user_id drop not null;
alter table public.balance_logs add column if not exists install_id uuid;
alter table public.balance_logs add column if not exists is_guest boolean
	generated always as (user_id is null) stored;

-- A guest row always carries its install id; a signed-in row never does.
alter table public.balance_logs drop constraint if exists balance_logs_guest_install;
alter table public.balance_logs add constraint balance_logs_guest_install
	check ((user_id is null) = (install_id is not null));

-- Guest sends of the last hour per install, for the rate limits. Only the function reads it.
create table if not exists public.balance_log_guest_sends (
	install_id uuid primary key,
	window_start timestamptz not null default now(),
	sends int not null default 0
);
alter table public.balance_log_guest_sends enable row level security;
revoke all on public.balance_log_guest_sends from anon, authenticated;

create or replace function public.submit_guest_balance_log(p_install_id uuid, p_row jsonb)
returns void
language plpgsql security definer set search_path = '' as $$
declare
	per_install constant int := 5;   -- runs one install may send in an hour
	all_guests constant int := 200;  -- runs all guests together may send in an hour
	v_version text;
	v_result text;
	v_seed bigint;
	v_waves int;
	v_run jsonb;
	v_sends int;
begin
	if p_install_id is null or p_row is null or jsonb_typeof(p_row) <> 'object' then
		return;
	end if;
	-- SQL does not promise to test an "or" left to right, so a bad value can raise inside a check:
	-- any error here drops the row the same way.
	begin
		v_version := coalesce(p_row ->> 'version', '');
		v_result := coalesce(p_row ->> 'result', '');
		v_seed := coalesce((p_row ->> 'seed')::bigint, 0);
		v_waves := (p_row ->> 'waves_cleared')::int;
		v_run := p_row -> 'run';
		if char_length(v_version) > 32 or char_length(v_result) > 32
				or v_waves is null or v_waves not between 0 and 1000
				or v_run is null or jsonb_typeof(v_run) <> 'object'
				or octet_length(v_run::text) > 65536 then
			return;
		end if;
		if jsonb_typeof(v_run -> 'waves') is distinct from 'array' then
			return;
		end if;
		if jsonb_array_length(v_run -> 'waves') > 1001 then
			return;
		end if;
	exception when others then
		return;
	end;

	-- Only runs taken count, so a spamming install cannot use up the hour of every other guest.
	perform pg_advisory_xact_lock(hashtext('public.balance_log_guest_sends'));
	delete from public.balance_log_guest_sends where window_start < now() - interval '1 hour';
	select coalesce(sum(s.sends), 0) into v_sends from public.balance_log_guest_sends s;
	if v_sends >= all_guests then
		return;
	end if;
	select s.sends into v_sends from public.balance_log_guest_sends s where s.install_id = p_install_id;
	if coalesce(v_sends, 0) >= per_install then
		return;
	end if;
	insert into public.balance_log_guest_sends as s (install_id, sends) values (p_install_id, 1)
	on conflict (install_id) do update set sends = s.sends + 1;

	insert into public.balance_logs (user_id, install_id, version, seed, result, waves_cleared, run)
	values (null, p_install_id, v_version, v_seed, v_result, v_waves, v_run);
end $$;

revoke all on function public.submit_guest_balance_log(uuid, jsonb) from public, authenticated;
grant execute on function public.submit_guest_balance_log(uuid, jsonb) to anon;

commit;
