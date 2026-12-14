-- Dynamic Automation Schedule Settings (fetch & publish timing configurable from Admin Studio)

create table if not exists public.automation_settings (
  id text primary key default 'default' check (id = 'default'),
  timezone text not null default 'Asia/Kolkata',
  fetch_enabled boolean not null default true,
  fetch_mode text not null default 'interval' check (fetch_mode in ('interval', 'fixed_times')),
  fetch_interval_hours integer not null default 4 check (fetch_interval_hours between 1 and 24),
  fetch_times text[] not null default array['08:00', '14:00', '20:00'],
  fetch_limit_per_source integer not null default 3 check (fetch_limit_per_source between 1 and 10),
  publish_enabled boolean not null default true,
  publish_mode text not null default 'interval' check (publish_mode in ('interval', 'fixed_times')),
  publish_interval_hours integer not null default 4 check (publish_interval_hours between 1 and 24),
  publish_times text[] not null default array['09:00', '18:00'],
  publish_batch_size integer not null default 5 check (publish_batch_size between 1 and 10),
  last_fetch_at timestamptz,
  last_publish_at timestamptz,
  updated_at timestamptz not null default now()
);

alter table public.automation_settings enable row level security;

drop policy if exists "Admins can manage automation settings" on public.automation_settings;
create policy "Admins can manage automation settings"
  on public.automation_settings for all
  using (public.is_admin())
  with check (public.is_admin());

insert into public.automation_settings (id)
values ('default')
on conflict (id) do nothing;
