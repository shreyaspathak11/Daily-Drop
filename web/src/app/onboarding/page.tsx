import { OnboardingClient } from "@/components/onboarding/onboarding-client";
import { MobileShell } from "@/components/pwa/mobile-shell";

export const dynamic = "force-dynamic";

export default function OnboardingPage() {
  return (
    <MobileShell hideHeader hideBottomNav fullBleed>
      <OnboardingClient />
    </MobileShell>
  );
}

