import { isAdminEmail } from "@/lib/auth/admin-policy";
import { createServiceSupabaseClient } from "@/lib/supabase/server";
import type { Profile, UserRole } from "@/types/database";

const profileCache = new Map<string, { profile: Profile; cachedAt: number }>();
const PROFILE_CACHE_TTL_MS = 5 * 60 * 1000;

export async function upsertProfileToStorage(input: {
  email: string;
  displayName: string;
  avatarUrl: string | null;
}): Promise<Profile> {
  const email = input.email.trim().toLowerCase();
  const displayName = input.displayName.trim() || email.split("@")[0];
  const role: UserRole = isAdminEmail(email) ? "admin" : "member";

  const cached = profileCache.get(email);
  if (
    cached &&
    Date.now() - cached.cachedAt < PROFILE_CACHE_TTL_MS &&
    cached.profile.display_name === displayName &&
    cached.profile.avatar_url === input.avatarUrl &&
    cached.profile.role === role
  ) {
    return cached.profile;
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase) {
    throw new Error("Supabase service client is not configured.");
  }

  const { data, error } = await supabase
    .from("profiles")
    .upsert(
      {
        email,
        display_name: displayName,
        avatar_url: input.avatarUrl,
        role,
      },
      { onConflict: "email" }
    )
    .select("id, email, display_name, avatar_url, role, created_at")
    .single();

  if (error || !data) {
    throw new Error(error?.message || "Failed to sync user profile.");
  }

  const synced = data as Profile;
  profileCache.set(email, { profile: synced, cachedAt: Date.now() });
  return synced;
}
