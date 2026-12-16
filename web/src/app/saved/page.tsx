import { MobileShell } from "@/components/pwa/mobile-shell";
import { SavedDropsClient } from "@/components/pwa/saved-drops-client";

export default function SavedPage() {
  return (
    <MobileShell>
      <SavedDropsClient />
    </MobileShell>
  );
}
