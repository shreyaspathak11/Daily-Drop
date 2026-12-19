-- Storm Rush (+10 XP) & Daily Quests (+5 XP) bonus XP support on game_scores
-- Enforces a strict 0..15/day cap and updates the privacy-safe Top 10 leaderboard RPC.

alter table public.game_scores
  add column if not exists bonus_xp integer not null default 0
    check (bonus_xp between 0 and 15),
  add column if not exists completed_quests jsonb not null default '[]'::jsonb;

create or replace function public.get_game_leaderboard(p_today date default ((now() at time zone 'Asia/Kolkata')::date))
returns table (
  user_id uuid,
  display_name text,
  avatar_url text,
  total_xp integer,
  streak integer,
  games_played integer
)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  return query
  with per_user_days as (
    select
      gs.user_id,
      gs.edition_date,
      (
        case
          when gs.total_rounds > 0 and gs.score >= gs.total_rounds then 6
          else 5
        end
        + least(15, greatest(0, coalesce(gs.bonus_xp, 0)))
      ) as day_xp
    from public.game_scores gs
    order by gs.user_id, gs.edition_date asc
  ),
  computed as (
    select
      u.user_id,
      (
        with ordered as (
          select edition_date, day_xp
          from per_user_days
          where per_user_days.user_id = u.user_id
          order by edition_date asc
        ),
        calc as (
          select
            o.edition_date,
            o.day_xp,
            lag(o.edition_date) over (order by o.edition_date asc) as prev_date
          from ordered o
        )
        select greatest(
          0,
          coalesce(sum(c.day_xp), 0)
          - coalesce(sum(greatest(0, (c.edition_date - c.prev_date) - 1) * 2), 0)
          - greatest(0, (p_today - max(c.edition_date)) - 1) * 2
        )::integer
        from calc c
      ) as net_xp,
      (
        with played_dates as (
          select distinct edition_date
          from per_user_days
          where per_user_days.user_id = u.user_id
        ),
        anchor as (
          select case
            when exists (select 1 from played_dates where edition_date = p_today) then p_today
            when exists (select 1 from played_dates where edition_date = p_today - 1) then p_today - 1
            else null::date
          end as start_date
        ),
        numbered as (
          select
            pd.edition_date,
            a.start_date,
            row_number() over (order by pd.edition_date desc) - 1 as idx
          from played_dates pd
          cross join anchor a
          where a.start_date is not null
            and pd.edition_date <= a.start_date
        )
        select count(*)::integer
        from numbered
        where edition_date = start_date - idx::integer
      ) as cur_streak,
      count(*)::integer as played_count
    from per_user_days u
    group by u.user_id
  )
  select
    c.user_id,
    coalesce(nullif(trim(p.display_name), ''), 'Player') as display_name,
    p.avatar_url,
    c.net_xp as total_xp,
    c.cur_streak as streak,
    c.played_count as games_played
  from computed c
  join public.profiles p on p.id = c.user_id
  order by c.net_xp desc, c.cur_streak desc, c.played_count desc
  limit 10;
end;
$$;

grant execute on function public.get_game_leaderboard(date) to anon, authenticated;
