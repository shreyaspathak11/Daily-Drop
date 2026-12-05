import { NextResponse, type NextRequest } from "next/server";

import { notifyAdminByEmail } from "@/lib/notifications/admin-email";
import { createServiceSupabaseClient } from "@/lib/supabase/server";

const ALLOWED_CATEGORIES = new Set(["bug", "idea", "ui", "general"]);

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

export async function POST(request: NextRequest) {
  try {
    const body = (await request.json().catch(() => ({}))) as Record<
      string,
      unknown
    >;

    const message = String(body.message ?? "").trim();
    if (message.length < 2 || message.length > 2000) {
      return NextResponse.json(
        { error: "Please enter a short message (2–2000 characters)." },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    const rawCategory = String(body.category ?? "general").toLowerCase().trim();
    const category = ALLOWED_CATEGORIES.has(rawCategory)
      ? rawCategory
      : "general";

    const rawRating = body.rating;
    const rating =
      typeof rawRating === "number" &&
      Number.isInteger(rawRating) &&
      rawRating >= 1 &&
      rawRating <= 5
        ? rawRating
        : null;

    const senderName = String(body.senderName ?? "").trim().slice(0, 120) || "Daily Drop User";
    const senderEmail = String(body.senderEmail ?? "").trim().slice(0, 160) || null;
    const platform = String(body.platform ?? "android").trim().slice(0, 40) || "android";

    // 1. Persist in Supabase `public.feedback`
    let saved = false;
    const supabase = createServiceSupabaseClient();
    if (supabase) {
      const { error } = await supabase.from("feedback").insert({
        category,
        rating,
        message,
        sender_name: senderName,
        sender_email: senderEmail,
        platform,
      });
      if (!error) {
        saved = true;
      } else {
        console.error("[Feedback/Supabase]", error.message);
      }
    }

    // 2. Email directly to shreyaspathak.ofc@gmail.com via backend (Resend / Gmail SMTP)
    const starsLabel = rating ? ` · ${"★".repeat(rating)}${"☆".repeat(5 - rating)}` : "";
    const delivery = await notifyAdminByEmail({
      kind: "feedback",
      actorName: senderName,
      actorEmail: senderEmail,
      headline: `[${category.toUpperCase()}]${starsLabel} (${platform})`,
      details: message,
      actionPath: "/admin",
    });

    if (!saved && !delivery.sent) {
      return NextResponse.json(
        { error: "Could not deliver feedback right now. Please try again." },
        { status: 500, headers: CORS_HEADERS }
      );
    }

    return NextResponse.json(
      {
        ok: true,
        saved,
        emailed: delivery.sent,
        provider: delivery.provider,
      },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (error) {
    console.error("[Feedback/POST]", error);
    return NextResponse.json(
      { error: "Failed to submit feedback." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
