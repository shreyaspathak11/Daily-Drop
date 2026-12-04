import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import { notifyAdminByEmail } from "@/lib/notifications/admin-email";

export async function POST(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const result = await notifyAdminByEmail({
    kind: "test",
    actorName: "Daily Drop System",
    headline: "Instant Admin Email Alerts Connected",
    details:
      "Whenever someone submits a new link, posts in Squad Chat, or reacts on a short, you'll receive an instant ping here with a 1-click link to verify and publish it.",
    actionPath: "/admin",
  });

  if (!result.sent) {
    return NextResponse.json(result, { status: 400 });
  }

  return NextResponse.json(result);
}

