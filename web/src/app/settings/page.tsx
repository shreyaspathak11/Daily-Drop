import { MobileShell } from "@/components/pwa/mobile-shell";
import { OptionsClient } from "@/components/settings/options-client";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import { getConfiguredOAuthProviders } from "@/lib/auth/options";
import { getActiveProfile } from "@/lib/session";

export const dynamic = "force-dynamic";

export default async function SettingsPage() {
  const profile = await getActiveProfile();
  const configuredProviders = getConfiguredOAuthProviders();

  return (
    <MobileShell hideHeader hideBottomNav fullBleed>
      <OptionsClient
        profile={profile}
        isAdmin={Boolean(profile && isAdminEmail(profile.email))}
        configuredProviders={configuredProviders}
      />
    </MobileShell>
  );
}

