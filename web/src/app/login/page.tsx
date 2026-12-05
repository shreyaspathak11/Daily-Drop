import { LoginClient } from "@/components/auth/login-client";
import { MobileShell } from "@/components/pwa/mobile-shell";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import { getConfiguredOAuthProviders } from "@/lib/auth/options";
import { getActiveProfile } from "@/lib/session";

export const dynamic = "force-dynamic";

export default async function LoginPage({
  searchParams,
}: {
  searchParams: Promise<{ error?: string; next?: string; from?: string }>;
}) {
  const params = await searchParams;
  const profile = await getActiveProfile();
  const configuredProviders = getConfiguredOAuthProviders();

  return (
    <MobileShell hideHeader hideBottomNav fullBleed>
      <LoginClient
        profile={profile}
        isAdmin={Boolean(profile && isAdminEmail(profile.email))}
        configuredProviders={configuredProviders}
        errorCode={params.error ?? null}
        fromOnboarding={params.from === "onboarding"}
        callbackUrl={params.next || "/"}
      />
    </MobileShell>
  );
}
