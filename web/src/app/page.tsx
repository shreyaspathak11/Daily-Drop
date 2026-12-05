import { cookies, headers } from "next/headers";
import { redirect } from "next/navigation";

import { FeedClient } from "@/components/pwa/feed-client";
import { MobileShell } from "@/components/pwa/mobile-shell";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import {
  GUEST_FREE_STORY_LIMIT,
  LINK_PREVIEW_BOT_RE,
} from "@/lib/constants";
import { getPublishedDropsPage } from "@/lib/services/drops-service";
import { getActiveProfile } from "@/lib/session";

export const dynamic = "force-dynamic";

export default async function HomeFeedPage({
  searchParams,
}: {
  searchParams: Promise<{ source?: string }>;
}) {
  const [cookieStore, headerStore, params, profile] = await Promise.all([
    cookies(),
    headers(),
    searchParams,
    getActiveProfile(),
  ]);

  const userAgent = headerStore.get("user-agent") || "";
  const isLinkPreviewBot = LINK_PREVIEW_BOT_RE.test(userAgent);
  const isPwaStartCheck = params?.source === "pwa";
  const hasOnboarded = cookieStore.get("dd_onboarded")?.value === "1";
  const hasSeenAuth = cookieStore.get("dd_auth_seen")?.value === "1";

  // 3-step entry flow for human visitors: 1. Onboarding -> 2. Auth (/login) -> 3. Shorts Feed (/)
  // Let link-preview scrapers & PWA start_url checks receive 200 OK directly on /
  if (!profile && !isLinkPreviewBot && !isPwaStartCheck) {
    if (!hasOnboarded) {
      redirect("/onboarding");
    }
    if (!hasSeenAuth) {
      redirect("/login?from=onboarding");
    }
  }

  const isAuthenticated = Boolean(profile);
  const initialPage = await getPublishedDropsPage(profile?.id ?? null, {
    limit: isAuthenticated ? 20 : GUEST_FREE_STORY_LIMIT,
    offset: 0,
  });

  return (
    <MobileShell
      hideHeader
      fullBleed
      userDisplayName={profile?.display_name ?? null}
      userAvatarUrl={profile?.avatar_url ?? null}
      isAdmin={Boolean(profile && isAdminEmail(profile.email))}
    >
      <FeedClient
        initialDrops={initialPage.drops}
        initialHasMore={isAuthenticated ? initialPage.hasMore : false}
        isAuthenticated={isAuthenticated}
        demoMode={false}
      />
    </MobileShell>
  );
}
