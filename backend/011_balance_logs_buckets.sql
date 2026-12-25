-- Groups of balance_logs for maps of 18 waves. 008 cut the runs at 15 and 30 waves, for maps of 30: no run
-- of an 18 wave map reaches 30, so the last group would keep 34 old runs for good. The cuts are now half
-- the map and the whole map. The limit of 100 runs, the quotas and the trim of 008 stay the same.
-- The column turns from a generated one into one a trigger fills, so it keeps its place in the CSV export
-- and new cuts only need a new function.
begin;

alter table public.balance_logs alter column bucket drop expression if exists;

-- 1: lost before wave 9, 2: lost from wave 9 to before wave 18, 3: wave 18 or later (the map is won).
create or replace function public.balance_logs_bucket() returns trigger
language plpgsql set search_path = '' as $$
begin
	new.bucket := case when new.waves_cleared < 9 then 1 when new.waves_cleared < 18 then 2 else 3 end;
	return new;
end $$;

revoke all on function public.balance_logs_bucket() from public, anon, authenticated;

drop trigger if exists balance_logs_bucket on public.balance_logs;
create trigger balance_logs_bucket before insert or update on public.balance_logs
	for each row execute function public.balance_logs_bucket();

-- Runs already stored move to their new group; none is removed here.
update public.balance_logs set waves_cleared = waves_cleared;
alter table public.balance_logs alter column bucket set not null;

commit;
