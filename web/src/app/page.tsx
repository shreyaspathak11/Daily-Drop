import { cookies, headers } from "next/headers";
import { redirect } from "next/navigation";

import { FeedClient } from "@/components/pwa/feed-client";
import { MobileShell } from "@/components/pwa/mobile-shell";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import { getPublishedDropsPage } from "@/lib/data/repository";
import { getActiveProfile } from "@/lib/session";
import { isLocalStoreMode } from "@/lib/supabase/config";

export const dynamic = "force-dynamic";

const LINK_PREVIEW_BOT_RE =
  /whatsapp|facebookexternalhit|facebot|twitterbot|linkedinbot|slackbot|discordbot|telegrambot|applebot|googlebot|bingbot|preview|crawler/i;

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

  const localMode = isLocalStoreMode();
  const isAuthenticated = Boolean(profile);
  const initialPage = await getPublishedDropsPage(profile?.id ?? null, {
    limit: isAuthenticated ? 20 : 2,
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
        demoMode={localMode}
      />
    </MobileShell>
  );
}
