import { FeedbackClient } from "@/components/pwa/feedback-client";
import { MobileShell } from "@/components/pwa/mobile-shell";

export const dynamic = "force-dynamic";

export default function FeedbackPage() {
  return (
    <MobileShell hideHeader hideBottomNav fullBleed>
      <FeedbackClient />
    </MobileShell>
  );
}
