-- Catch the Drop: Daily Gamified News Learning (cached 1/day + per-user streak & ranks)

create table if not exists public.daily_drop_games (
  id uuid primary key default gen_random_uuid(),
  edition_date date unique not null,
  title text not null default 'Catch the Drop',
  drop_ids uuid[] not null default '{}',
  rounds jsonb not null default '[]'::jsonb,
  provider_used text not null default 'groq',
  created_at timestamptz not null default now()
);

create table if not exists public.game_scores (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  edition_date date not null,
  score integer not null check (score between 0 and 10),
  total_rounds integer not null check (total_rounds between 1 and 10),
  xp_earned integer not null default 0,
  results jsonb not null default '[]'::jsonb,
  played_at timestamptz not null default now(),
  constraint game_scores_unique_user_edition unique (user_id, edition_date)
);

create index if not exists idx_daily_drop_games_edition
  on public.daily_drop_games (edition_date desc);

create index if not exists idx_game_scores_user_edition
  on public.game_scores (user_id, edition_date desc);

alter table public.daily_drop_games enable row level security;
alter table public.game_scores enable row level security;

drop policy if exists "Public can read daily drop games" on public.daily_drop_games;
create policy "Public can read daily drop games"
  on public.daily_drop_games for select
  using (true);

drop policy if exists "Admins can manage daily drop games" on public.daily_drop_games;
create policy "Admins can manage daily drop games"
  on public.daily_drop_games for all
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Users can read own game scores" on public.game_scores;
create policy "Users can read own game scores"
  on public.game_scores for select
  using ((select auth.uid()) = user_id or public.is_admin());

drop policy if exists "Users can insert own game scores" on public.game_scores;
create policy "Users can insert own game scores"
  on public.game_scores for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update own game scores" on public.game_scores;
create policy "Users can update own game scores"
  on public.game_scores for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
