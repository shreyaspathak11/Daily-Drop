import type { NextRequest } from "next/server";

import { isAdminEmail } from "@/lib/auth/admin-policy";
import { getActiveProfile } from "@/lib/session";
import { getAdminApiKey } from "@/lib/supabase/config";

export async function isAuthorizedAdmin(request?: NextRequest): Promise<boolean> {
  const headerKey = request?.headers.get("x-admin-api-key");
  if (headerKey && headerKey === getAdminApiKey()) {
    return true;
  }

  const profile = await getActiveProfile();
  return Boolean(profile && isAdminEmail(profile.email));
}
