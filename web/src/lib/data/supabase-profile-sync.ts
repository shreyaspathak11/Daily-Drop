import { isAdminEmail } from "@/lib/auth/admin-policy";
import { upsertOAuthProfile } from "@/lib/data/local-store";
import { isSupabaseConfigured } from "@/lib/supabase/config";
import { createServiceSupabaseClient } from "@/lib/supabase/server";
import type { Profile, UserRole } from "@/types/database";

let cachedSchemaReady: { ready: boolean; checkedAt: number } | null = null;
const profileCache = new Map<string, { profile: Profile; cachedAt: number }>();
const PROFILE_CACHE_TTL_MS = 5 * 60 * 1000;

export async function isSupabaseSchemaReady(): Promise<boolean> {
  if (!isSupabaseConfigured()) {
    return false;
  }

  const now = Date.now();
  // Re-check every 15s when not ready so running 001_init.sql activates Supabase immediately
  if (
    cachedSchemaReady &&
    (cachedSchemaReady.ready || now - cachedSchemaReady.checkedAt < 15000)
  ) {
    return cachedSchemaReady.ready;
  }

  const supabase = createServiceSupabaseClient();
  if (!supabase) {
    cachedSchemaReady = { ready: false, checkedAt: now };
    return false;
  }

  const { error } = await supabase
    .from("drops")
    .select("id")
    .limit(1);

  const ready = !error;
  cachedSchemaReady = { ready, checkedAt: now };
  return ready;
}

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

  if (await isSupabaseSchemaReady()) {
    const supabase = createServiceSupabaseClient();
    if (supabase) {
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

      if (!error && data) {
        const synced = data as Profile;
        profileCache.set(email, { profile: synced, cachedAt: Date.now() });
        return synced;
      }
    }
  }

  return upsertOAuthProfile({
    email,
    displayName,
    avatarUrl: input.avatarUrl,
    role,
  });
}

