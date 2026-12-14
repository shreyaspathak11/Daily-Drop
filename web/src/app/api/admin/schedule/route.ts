import { NextResponse, type NextRequest } from "next/server";

import { isAuthorizedAdmin } from "@/lib/auth-guard";
import {
  getAutomationSettings,
  saveAutomationSettings,
} from "@/lib/services/schedule-service";
import type { AutomationSettings } from "@/types/database";

export async function GET(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  const settings = await getAutomationSettings();
  return NextResponse.json({ settings });
}

export async function PUT(request: NextRequest) {
  if (!(await isAuthorizedAdmin(request))) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }

  try {
    const body = (await request.json()) as Partial<AutomationSettings>;
    const settings = await saveAutomationSettings(body);
    return NextResponse.json({ settings });
  } catch (error) {
    const message =
      error instanceof Error ? error.message : "Failed to save schedule settings.";
    return NextResponse.json({ error: message }, { status: 500 });
  }
}
