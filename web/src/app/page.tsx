import { cookies } from "next/headers";
import { redirect } from "next/navigation";

import { FeedClient } from "@/components/pwa/feed-client";
import { MobileShell } from "@/components/pwa/mobile-shell";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import { getPublishedDrops } from "@/lib/data/repository";
import { getActiveProfile } from "@/lib/session";
import { isLocalStoreMode } from "@/lib/supabase/config";

export const dynamic = "force-dynamic";

export default async function HomeFeedPage() {
  const [cookieStore, profile] = await Promise.all([
    cookies(),
    getActiveProfile(),
  ]);

  const hasOnboarded = cookieStore.get("dd_onboarded")?.value === "1";
  const hasSeenAuth = cookieStore.get("dd_auth_seen")?.value === "1";

  // 3-step entry flow: 1. Onboarding -> 2. Auth (/login) -> 3. Shorts Feed (/)
  if (!profile) {
    if (!hasOnboarded) {
      redirect("/onboarding");
    }
    if (!hasSeenAuth) {
      redirect("/login?from=onboarding");
    }
  }

  const localMode = isLocalStoreMode();
  const drops = await getPublishedDrops(profile?.id ?? null, 15);

  return (
    <MobileShell
      fullBleed
      userDisplayName={profile?.display_name ?? null}
      userAvatarUrl={profile?.avatar_url ?? null}
      isAdmin={Boolean(profile && isAdminEmail(profile.email))}
    >
      <FeedClient initialDrops={drops} demoMode={localMode} />
    </MobileShell>
  );
}
