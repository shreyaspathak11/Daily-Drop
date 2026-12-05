import { redirect } from "next/navigation";

import { AdminDashboardClient } from "@/components/admin/admin-dashboard-client";
import { isAdminEmail } from "@/lib/auth/admin-policy";
import { getAdminOverview } from "@/lib/services/admin-service";
import { getActiveProfile } from "@/lib/session";

export const dynamic = "force-dynamic";

export default async function AdminPage() {
  const profile = await getActiveProfile();
  if (!profile || !isAdminEmail(profile.email)) {
    redirect("/login?error=admin_only&next=/admin");
  }

  const overview = await getAdminOverview();
  return <AdminDashboardClient initialData={overview} />;
}
