import { ActivityClient } from "@/components/pwa/activity-client";
import { MobileShell } from "@/components/pwa/mobile-shell";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import { getActivityFeed } from "@/lib/services/activity-service";
import { getActiveProfile } from "@/lib/session";

export const dynamic = "force-dynamic";

export default async function ActivityPage() {
  const [profile, activity] = await Promise.all([
    getActiveProfile(),
    getActivityFeed(),
  ]);

  return (
    <MobileShell
      userDisplayName={profile?.display_name ?? null}
      userAvatarUrl={profile?.avatar_url ?? null}
      isAdmin={Boolean(profile && isAdminEmail(profile.email))}
    >
      <ActivityClient
        initialEvents={activity.events}
        activeMembersToday={activity.activeMembersToday}
        totalMembers={activity.totalMembers}
      />
    </MobileShell>
  );
}
