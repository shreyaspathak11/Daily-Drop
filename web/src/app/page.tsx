import { FeedClient } from "@/components/pwa/feed-client";
import { MobileShell } from "@/components/pwa/mobile-shell";

export default function HomeFeedPage() {
  return (
    <MobileShell hideHeader fullBleed>
      <FeedClient demoMode={false} />
    </MobileShell>
  );
}
