import { createServiceSupabaseClient } from "@/lib/supabase/server";
import type { PushSubscriptionRecord } from "@/types/database";

export async function savePushSubscription(input: {
  userId: string | null;
  endpoint: string;
  p256dh: string;
  auth: string;
}): Promise<PushSubscriptionRecord> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) {
    throw new Error("Supabase service client unavailable.");
  }

  const { data, error } = await supabase
    .from("push_subscriptions")
    .upsert(
      {
        user_id: input.userId,
        endpoint: input.endpoint,
        p256dh: input.p256dh,
        auth: input.auth,
      },
      { onConflict: "endpoint" }
    )
    .select("*")
    .single();

  if (error || !data) {
    throw new Error(error?.message || "Failed to save push subscription.");
  }

  return data as PushSubscriptionRecord;
}

export async function listPushSubscriptions(): Promise<PushSubscriptionRecord[]> {
  const supabase = createServiceSupabaseClient();
  if (!supabase) return [];

  const { data } = await supabase.from("push_subscriptions").select("*");
  return (data as PushSubscriptionRecord[] | null) ?? [];
}
