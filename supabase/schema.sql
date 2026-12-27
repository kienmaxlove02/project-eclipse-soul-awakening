-- ============================================================================
-- PROJECT ECLIPSE: SOUL AWAKENING - Supabase Schema (PostgreSQL)
-- Strict Row Level Security (RLS) + Least Privilege for Publishable Key Client
-- ============================================================================

-- 1. PROFILES: player display name linked 1:1 with auth.users
create table if not exists public.profiles (
	id uuid primary key references auth.users(id) on delete cascade,
	display_name text not null default 'Soul Keeper'
		check (char_length(trim(display_name)) between 1 and 24),
	created_at timestamptz not null default now(),
	updated_at timestamptz not null default now()
);

-- 2. PLAYER SAVES: private JSON progression snapshot per authenticated user
create table if not exists public.player_saves (
	user_id uuid primary key references auth.users(id) on delete cascade,
	save_version integer not null default 1 check (save_version >= 1),
	save_json jsonb not null default '{}'::jsonb
		check (pg_column_size(save_json) <= 65536),
	highest_stage_cleared integer not null default 0
		check (highest_stage_cleared between 0 and 7),
	team_power integer not null default 0
		check (team_power between 0 and 500000),
	client_updated_at bigint not null default 0,
	updated_at timestamptz not null default now()
);

-- 3. LEADERBOARD: public read-only ranking, owner-only write
create table if not exists public.leaderboard (
	user_id uuid primary key references auth.users(id) on delete cascade,
	display_name text not null default 'Soul Keeper'
		check (char_length(trim(display_name)) between 1 and 24),
	highest_stage_cleared integer not null default 0
		check (highest_stage_cleared between 0 and 7),
	team_power integer not null default 0
		check (team_power between 0 and 500000),
	updated_at timestamptz not null default now()
);

create index if not exists idx_leaderboard_rank
	on public.leaderboard (highest_stage_cleared desc, team_power desc, updated_at asc);

-- 4. TRIGGERS: auto-touch updated_at and create profile on new auth user
create or replace function public.set_updated_at()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
	new.updated_at = now();
	return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
	before update on public.profiles
	for each row execute function public.set_updated_at();

drop trigger if exists trg_player_saves_updated_at on public.player_saves;
create trigger trg_player_saves_updated_at
	before update on public.player_saves
	for each row execute function public.set_updated_at();

drop trigger if exists trg_leaderboard_updated_at on public.leaderboard;
create trigger trg_leaderboard_updated_at
	before update on public.leaderboard
	for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
	v_name text;
begin
	v_name := left(coalesce(nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''), 'Soul Keeper'), 24);
	insert into public.profiles (id, display_name)
	values (new.id, v_name)
	on conflict (id) do nothing;
	return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
	after insert on auth.users
	for each row execute function public.handle_new_user();

-- 5. ENABLE & FORCE ROW LEVEL SECURITY ON ALL TABLES
alter table public.profiles enable row level security;
alter table public.profiles force row level security;

alter table public.player_saves enable row level security;
alter table public.player_saves force row level security;

alter table public.leaderboard enable row level security;
alter table public.leaderboard force row level security;

-- 6. LEAST-PRIVILEGE GRANTS (revoke everything first, grant minimum needed)
revoke all on public.profiles, public.player_saves, public.leaderboard from public;
revoke all on public.profiles, public.player_saves, public.leaderboard from anon;
revoke all on public.profiles, public.player_saves, public.leaderboard from authenticated;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.set_updated_at() from public, anon, authenticated;

grant select, insert, update on public.profiles to authenticated;
grant select, insert, update on public.player_saves to authenticated;
grant select on public.leaderboard to anon, authenticated;
grant insert, update on public.leaderboard to authenticated;

-- 7. RLS POLICIES
-- profiles: owner-only read & write
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
	on public.profiles for select
	to authenticated
	using (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
	on public.profiles for insert
	to authenticated
	with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
	on public.profiles for update
	to authenticated
	using (auth.uid() = id)
	with check (auth.uid() = id);

-- player_saves: strictly private to owner
drop policy if exists "saves_select_own" on public.player_saves;
create policy "saves_select_own"
	on public.player_saves for select
	to authenticated
	using (auth.uid() = user_id);

drop policy if exists "saves_insert_own" on public.player_saves;
create policy "saves_insert_own"
	on public.player_saves for insert
	to authenticated
	with check (auth.uid() = user_id);

drop policy if exists "saves_update_own" on public.player_saves;
create policy "saves_update_own"
	on public.player_saves for update
	to authenticated
	using (auth.uid() = user_id)
	with check (auth.uid() = user_id);

-- leaderboard: public read, owner-only upsert
drop policy if exists "leaderboard_select_public" on public.leaderboard;
create policy "leaderboard_select_public"
	on public.leaderboard for select
	to anon, authenticated
	using (true);

drop policy if exists "leaderboard_insert_own" on public.leaderboard;
create policy "leaderboard_insert_own"
	on public.leaderboard for insert
	to authenticated
	with check (auth.uid() = user_id);

drop policy if exists "leaderboard_update_own" on public.leaderboard;
create policy "leaderboard_update_own"
	on public.leaderboard for update
	to authenticated
	using (auth.uid() = user_id)
	with check (auth.uid() = user_id);
