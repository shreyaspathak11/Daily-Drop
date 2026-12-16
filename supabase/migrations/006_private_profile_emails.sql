-- Privacy Hardening: Prevent public/other-user reads of profile email addresses.
-- Expose only non-sensitive display info (id, display_name, avatar_url) via public.public_profiles.

create or replace view public.public_profiles as
select
  id,
  display_name,
  avatar_url,
  created_at
from public.profiles;

grant select on public.public_profiles to anon, authenticated;

drop policy if exists "Public can read profiles" on public.profiles;
create policy "Users can read own profile"
  on public.profiles for select
  using (
    (select auth.uid()) = id
    or lower(email) = lower(coalesce((select auth.jwt()) ->> 'email', ''))
    or public.is_admin()
  );
