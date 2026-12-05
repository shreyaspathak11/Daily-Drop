import { getServerSession } from "next-auth";

import { isAdminEmail } from "@/lib/auth/admin-policy";
import { authOptions } from "@/lib/auth/options";
import { upsertProfileToStorage } from "@/lib/services/profile-sync-service";
import { isSupabaseConfigured } from "@/lib/supabase/config";
import { getCurrentUserProfile } from "@/lib/supabase/server";
import type { Profile } from "@/types/database";

export async function getActiveProfile(): Promise<Profile | null> {
  const session = await getServerSession(authOptions);
  if (session?.user?.email) {
    const email = session.user.email.toLowerCase();
    return upsertProfileToStorage({
      email,
      displayName: session.user.name || email.split("@")[0],
      avatarUrl: session.user.image ?? null,
    });
  }

  if (isSupabaseConfigured()) {
    const supabaseProfile = await getCurrentUserProfile();
    if (supabaseProfile) {
      return {
        ...supabaseProfile,
        role: isAdminEmail(supabaseProfile.email) ? "admin" : "member",
      };
    }
  }

  return null;
}
