-- Recommendation-ready reaction strategy:
-- Replaces overlapping hype emojis (🔥, 🚀, 🤯, 👀) with 4 distinct ML signals:
--   👍 useful      (+1.0, positive) — General interest / show more like this
--   💡 insightful  (+1.5, positive) — High depth / technical insight
--   ⚡ breaking    (+1.2, positive) — Important / timely industry news
--   👎 not_for_me  (-1.5, negative) — Explicit negative preference (private count)

alter table public.reactions
  drop constraint if exists reactions_emoji_check;

-- Remove legacy 👀 rows that would collide with 🔥 on the same (drop_id, user_id)
delete from public.reactions r_old
where r_old.emoji = '👀'
  and exists (
    select 1
    from public.reactions r_fire
    where r_fire.drop_id = r_old.drop_id
      and r_fire.user_id = r_old.user_id
      and r_fire.emoji = '🔥'
  );

-- Migrate legacy emojis to semantic equivalents
update public.reactions
set emoji = case emoji
  when '🔥' then '👍'
  when '👀' then '👍'
  when '🤯' then '💡'
  when '🚀' then '⚡'
  else emoji
end
where emoji in ('🔥', '🚀', '🤯', '👀');

alter table public.reactions
  add constraint reactions_emoji_check
  check (emoji in ('👍', '💡', '⚡', '👎'));

-- Stored generated columns for zero-drift ML recommendation features
alter table public.reactions
  add column if not exists signal_type text generated always as (
    case emoji
      when '👍' then 'useful'
      when '💡' then 'insightful'
      when '⚡' then 'breaking'
      when '👎' then 'not_for_me'
    end
  ) stored,
  add column if not exists signal_weight numeric(3, 1) generated always as (
    case emoji
      when '👍' then 1.0
      when '💡' then 1.5
      when '⚡' then 1.2
      when '👎' then -1.5
    end
  ) stored,
  add column if not exists polarity text generated always as (
    case
      when emoji = '👎' then 'negative'
      else 'positive'
    end
  ) stored;

-- Enforce mutually exclusive positive vs negative polarity per (user_id, drop_id)
create or replace function public.enforce_reaction_polarity()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.emoji = '👎' then
    delete from public.reactions
    where drop_id = new.drop_id
      and user_id = new.user_id
      and emoji in ('👍', '💡', '⚡');
  else
    delete from public.reactions
    where drop_id = new.drop_id
      and user_id = new.user_id
      and emoji = '👎';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_reactions_enforce_polarity on public.reactions;
create trigger trg_reactions_enforce_polarity
  before insert on public.reactions
  for each row execute procedure public.enforce_reaction_polarity();

-- Fast user preference history lookup for future recommendation models
create index if not exists idx_reactions_user_created
  on public.reactions (user_id, created_at desc);

-- Keep negative (👎) signals private to the author and admins (YouTube-style)
drop policy if exists "Public can read reactions" on public.reactions;
create policy "Public can read reactions"
  on public.reactions for select
  using (emoji <> '👎' or (select auth.uid()) = user_id or public.is_admin());
