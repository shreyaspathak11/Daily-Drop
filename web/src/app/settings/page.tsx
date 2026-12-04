import { MobileShell } from "@/components/pwa/mobile-shell";
import { OptionsClient } from "@/components/settings/options-client";
import { getConfiguredOAuthProviders } from "@/lib/auth/options";

export default function SettingsPage() {
  const configuredProviders = getConfiguredOAuthProviders();

  return (
    <MobileShell hideHeader hideBottomNav fullBleed>
      <OptionsClient configuredProviders={configuredProviders} />
    </MobileShell>
  );
}
