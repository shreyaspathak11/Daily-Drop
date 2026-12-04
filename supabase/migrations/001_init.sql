-- Daily Drop — Initial Database Schema, RLS Policies, Triggers & Realtime Setup
-- Open public reading + open OTP sign-in for community participation; Admin role gated for curation.

create extension if not exists "pgcrypto";

-- ============================================================================
-- 1. TABLES
-- ============================================================================

create table if not exists public.profiles (
  id uuid primary key default gen_random_uuid(),
  email text unique not null,
  display_name text not null,
  avatar_url text,
  role text not null default 'member' check (role in ('admin', 'member')),
  created_at timestamptz not null default now()
);

create table if not exists public.drops (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  url text unique not null,
  source text not null check (source in ('hackernews', 'arxiv', 'github', 'reddit', 'anthropic', 'rss', 'friend')),
  tags text[] not null default '{}',
  summary_bullets jsonb not null default '[]'::jsonb,
  ai_priority_score integer not null default 0 check (ai_priority_score between 0 and 100),
  status text not null default 'draft' check (status in ('draft', 'scheduled', 'published', 'rejected')),
  submitted_by uuid references public.profiles(id) on delete set null,
  squad_note text,
  og_image_url text,
  notify_instantly boolean not null default false,
  view_count integer not null default 0,
  published_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.reactions (
  id uuid primary key default gen_random_uuid(),
  drop_id uuid not null references public.drops(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  emoji text not null check (emoji in ('🔥', '🚀', '🤯', '👀')),
  created_at timestamptz not null default now(),
  constraint reactions_unique_user_drop_emoji unique (drop_id, user_id, emoji)
);

create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  drop_id uuid not null references public.drops(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  content text not null check (char_length(trim(content)) > 0),
  created_at timestamptz not null default now()
);

create table if not exists public.agent_runs (
  id uuid primary key default gen_random_uuid(),
  agent_name text not null check (agent_name in ('hackernews', 'arxiv', 'gitradar', 'reddit', 'anthropic', 'tech_feeds', 'web_news', 'all')),
  status text not null default 'idle' check (status in ('idle', 'running', 'success', 'failed')),
  stories_fetched integer not null default 0,
  tokens_used integer not null default 0,
  logs jsonb not null default '[]'::jsonb,
  started_at timestamptz not null default now(),
  finished_at timestamptz
);

create table if not exists public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade,
  endpoint text unique not null,
  p256dh text not null,
  auth text not null,
  created_at timestamptz not null default now()
);

-- ============================================================================
-- 2. INDEXES
-- ============================================================================

create index if not exists idx_drops_status_published_at on public.drops (status, published_at desc);
create index if not exists idx_drops_status_priority on public.drops (status, ai_priority_score desc);
create index if not exists idx_reactions_drop_id on public.reactions (drop_id);
create index if not exists idx_comments_drop_id_created_at on public.comments (drop_id, created_at asc);
create index if not exists idx_agent_runs_started_at on public.agent_runs (started_at desc);

-- ============================================================================
-- 3. HELPER FUNCTIONS & TRIGGERS
-- ============================================================================

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = auth.uid()
      and lower(email) = 'shreyaspathak.ofc@gmail.com'
      and role = 'admin'
  );
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  fallback_name text;
  assigned_role text;
begin
  fallback_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
    nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
    initcap(split_part(coalesce(new.email, 'member'), '@', 1))
  );

  assigned_role := case
    when lower(coalesce(new.email, '')) = 'shreyaspathak.ofc@gmail.com' then 'admin'
    else 'member'
  end;

  insert into public.profiles (id, email, display_name, avatar_url, role)
  values (
    new.id,
    lower(coalesce(new.email, '')),
    fallback_name,
    new.raw_user_meta_data ->> 'avatar_url',
    assigned_role
  )
  on conflict (id) do update set
    role = excluded.role;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

create or replace function public.increment_drop_view(target_drop_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.drops
  set view_count = view_count + 1
  where id = target_drop_id
    and status = 'published';
end;
$$;

grant execute on function public.increment_drop_view(uuid) to anon, authenticated;

-- ============================================================================
-- 4. ROW LEVEL SECURITY (RLS)
-- ============================================================================

alter table public.profiles enable row level security;
alter table public.drops enable row level security;
alter table public.reactions enable row level security;
alter table public.comments enable row level security;
alter table public.agent_runs enable row level security;
alter table public.push_subscriptions enable row level security;

-- Profiles: public read (for avatars/names in feed & chat), user self-update, admin full control
drop policy if exists "Public can read profiles" on public.profiles;
create policy "Public can read profiles"
  on public.profiles for select
  using (true);

drop policy if exists "Users can update own profile" on public.profiles;
create policy "Users can update own profile"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id and role = (select role from public.profiles where id = auth.uid()));

drop policy if exists "Admins can manage all profiles" on public.profiles;
create policy "Admins can manage all profiles"
  on public.profiles for all
  using (public.is_admin())
  with check (public.is_admin());

-- Drops: public reads published; authenticated users can submit friend drafts; admins manage everything
drop policy if exists "Public can read published drops" on public.drops;
create policy "Public can read published drops"
  on public.drops for select
  using (status = 'published' or public.is_admin() or submitted_by = auth.uid());

drop policy if exists "Authenticated users can submit friend links" on public.drops;
create policy "Authenticated users can submit friend links"
  on public.drops for insert
  to authenticated
  with check (
    source = 'friend'
    and status = 'draft'
    and submitted_by = auth.uid()
  );

drop policy if exists "Admins can manage all drops" on public.drops;
create policy "Admins can manage all drops"
  on public.drops for all
  using (public.is_admin())
  with check (public.is_admin());

-- Reactions: public read; any authenticated user can toggle own reactions on published drops
drop policy if exists "Public can read reactions" on public.reactions;
create policy "Public can read reactions"
  on public.reactions for select
  using (true);

drop policy if exists "Authenticated users can add reactions" on public.reactions;
create policy "Authenticated users can add reactions"
  on public.reactions for insert
  to authenticated
  with check (
    auth.uid() = user_id
    and exists (select 1 from public.drops where id = drop_id and status = 'published')
  );

drop policy if exists "Users can remove own reactions" on public.reactions;
create policy "Users can remove own reactions"
  on public.reactions for delete
  to authenticated
  using (auth.uid() = user_id or public.is_admin());

-- Comments: public read; authenticated users can comment on published drops and delete own comments
drop policy if exists "Public can read comments" on public.comments;
create policy "Public can read comments"
  on public.comments for select
  using (true);

drop policy if exists "Authenticated users can post comments" on public.comments;
create policy "Authenticated users can post comments"
  on public.comments for insert
  to authenticated
  with check (
    auth.uid() = user_id
    and exists (select 1 from public.drops where id = drop_id and status = 'published')
  );

drop policy if exists "Users can delete own comments" on public.comments;
create policy "Users can delete own comments"
  on public.comments for delete
  to authenticated
  using (auth.uid() = user_id or public.is_admin());

-- Agent Runs: admin read/write only (agent service uses service_role key)
drop policy if exists "Admins can read agent runs" on public.agent_runs;
create policy "Admins can read agent runs"
  on public.agent_runs for select
  using (public.is_admin());

drop policy if exists "Admins can manage agent runs" on public.agent_runs;
create policy "Admins can manage agent runs"
  on public.agent_runs for all
  using (public.is_admin())
  with check (public.is_admin());

-- Push Subscriptions: open insert/update for opting in, users/admins manage own
drop policy if exists "Anyone can register push subscription" on public.push_subscriptions;
create policy "Anyone can register push subscription"
  on public.push_subscriptions for insert
  with check (user_id is null or user_id = auth.uid());

drop policy if exists "Users can read own push subscriptions" on public.push_subscriptions;
create policy "Users can read own push subscriptions"
  on public.push_subscriptions for select
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists "Users can delete own push subscriptions" on public.push_subscriptions;
create policy "Users can delete own push subscriptions"
  on public.push_subscriptions for delete
  using (user_id = auth.uid() or public.is_admin());

-- ============================================================================
-- 5. SUPABASE REALTIME PUBLICATION
-- ============================================================================

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'comments'
  ) then
    alter publication supabase_realtime add table public.comments;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'reactions'
  ) then
    alter publication supabase_realtime add table public.reactions;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'drops'
  ) then
    alter publication supabase_realtime add table public.drops;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'agent_runs'
  ) then
    alter publication supabase_realtime add table public.agent_runs;
  end if;
end $$;

