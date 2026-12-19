-- 009_comment_replies_and_likes.sql
-- Adds threaded reply linkage (automatic reply tagging via parent_id + reply_to_name)
-- and comment likes table with strict RLS and indexed foreign keys.

alter table public.comments
  add column if not exists parent_id uuid references public.comments(id) on delete cascade,
  add column if not exists reply_to_user_id uuid references public.profiles(id) on delete set null,
  add column if not exists reply_to_name text;

create index if not exists idx_comments_parent_id on public.comments (parent_id)
  where parent_id is not null;

create table if not exists public.comment_likes (
  id uuid primary key default gen_random_uuid(),
  comment_id uuid not null references public.comments(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (comment_id, user_id)
);

create index if not exists idx_comment_likes_comment_id on public.comment_likes (comment_id);
create index if not exists idx_comment_likes_user_id on public.comment_likes (user_id);

alter table public.comment_likes enable row level security;

drop policy if exists "Public can read comment likes" on public.comment_likes;
create policy "Public can read comment likes"
  on public.comment_likes for select
  using (true);

drop policy if exists "Authenticated users can like comments" on public.comment_likes;
create policy "Authenticated users can like comments"
  on public.comment_likes for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can unlike own comment likes" on public.comment_likes;
create policy "Users can unlike own comment likes"
  on public.comment_likes for delete
  to authenticated
  using ((select auth.uid()) = user_id);
