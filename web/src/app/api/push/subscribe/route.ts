import { NextResponse } from "next/server";

import { savePushSubscription } from "@/lib/services/push-subscription-service";
import { getActiveProfile } from "@/lib/session";

export async function POST(request: Request) {
  try {
    const body = (await request.json()) as {
      endpoint?: string;
      keys?: { p256dh?: string; auth?: string };
    };

    if (!body.endpoint || !body.keys?.p256dh || !body.keys?.auth) {
      return NextResponse.json(
        { error: "Invalid push subscription payload." },
        { status: 400 }
      );
    }

    const profile = await getActiveProfile();
    const record = await savePushSubscription({
      userId: profile?.id ?? null,
      endpoint: body.endpoint,
      p256dh: body.keys.p256dh,
      auth: body.keys.auth,
    });

    return NextResponse.json({ subscription: record }, { status: 201 });
  } catch {
    return NextResponse.json(
      { error: "Failed to save push subscription." },
      { status: 500 }
    );
  }
}
