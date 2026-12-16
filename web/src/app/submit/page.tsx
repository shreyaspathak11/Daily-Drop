import { MobileShell } from "@/components/pwa/mobile-shell";
import { SubmitDropClient } from "@/components/pwa/submit-drop-client";

export default function SubmitPage() {
  return (
    <MobileShell hideHeader hideBottomNav>
      <SubmitDropClient />
    </MobileShell>
  );
}
