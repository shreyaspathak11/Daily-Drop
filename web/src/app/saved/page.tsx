import { MobileShell } from "@/components/pwa/mobile-shell";
import { SavedDropsClient } from "@/components/pwa/saved-drops-client";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import { getActiveProfile } from "@/lib/session";

export const dynamic = "force-dynamic";

export default async function SavedPage() {
  const profile = await getActiveProfile();

  return (
    <MobileShell
      userDisplayName={profile?.display_name ?? null}
      userAvatarUrl={profile?.avatar_url ?? null}
      isAdmin={Boolean(profile && isAdminEmail(profile.email))}
    >
      <SavedDropsClient />
    </MobileShell>
  );
}
