import webpush from "web-push";

import type { PushSubscriptionRecord } from "@/types/database";

let vapidConfigured = false;

function ensureVapidConfigured(): boolean {
  if (vapidConfigured) {
    return true;
  }

  const publicKey = process.env.NEXT_PUBLIC_VAPID_PUBLIC_KEY || "";
  const privateKey = process.env.VAPID_PRIVATE_KEY || "";
  const subject = process.env.VAPID_SUBJECT || "mailto:admin@dailydrop.dev";

  if (
    !publicKey ||
    !privateKey ||
    publicKey.includes("your-vapid") ||
    privateKey.includes("your-vapid")
  ) {
    return false;
  }

  webpush.setVapidDetails(subject, publicKey, privateKey);
  vapidConfigured = true;
  return true;
}

export async function sendWebPushBroadcast(
  subscriptions: PushSubscriptionRecord[],
  payload: { title: string; body: string; url: string }
): Promise<{ sent: number; failed: number; skippedReason?: string }> {
  if (!ensureVapidConfigured()) {
    return {
      sent: 0,
      failed: 0,
      skippedReason: "VAPID keys are not configured yet.",
    };
  }

  let sent = 0;
  let failed = 0;
  const serialized = JSON.stringify(payload);

  await Promise.all(
    subscriptions.map(async (sub) => {
      try {
        await webpush.sendNotification(
          {
            endpoint: sub.endpoint,
            keys: { p256dh: sub.p256dh, auth: sub.auth },
          },
          serialized
        );
        sent += 1;
      } catch {
        failed += 1;
      }
    })
  );

  return { sent, failed };
}

