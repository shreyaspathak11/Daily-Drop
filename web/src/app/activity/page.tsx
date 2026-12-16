import { ActivityClient } from "@/components/pwa/activity-client";
import { MobileShell } from "@/components/pwa/mobile-shell";

export default function ActivityPage() {
  return (
    <MobileShell>
      <ActivityClient />
    </MobileShell>
  );
}
