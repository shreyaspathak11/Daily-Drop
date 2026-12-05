import { NextResponse, type NextRequest } from "next/server";

import { notifyAdminByEmail } from "@/lib/notifications/admin-email";
import { getActiveProfile } from "@/lib/session";
import { createServiceSupabaseClient } from "@/lib/supabase/server";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

async function deleteSupabaseAccountData(params: {
  userId?: string | null;
  email?: string | null;
}) {
  const serviceSupabase = createServiceSupabaseClient();
  if (!serviceSupabase) {
    return { deletedProfile: false, deletedAuthUser: false };
  }

  let deletedProfile = false;
  let deletedAuthUser = false;

  const cleanEmail = params.email?.trim().toLowerCase() || null;
  let resolvedUserId = params.userId?.trim() || null;

  if (!resolvedUserId && cleanEmail) {
    const { data: profileRow } = await serviceSupabase
      .from("profiles")
      .select("id")
      .eq("email", cleanEmail)
      .maybeSingle();
    if (profileRow?.id) {
      resolvedUserId = String(profileRow.id);
    }
  }

  // Delete profile row first — FK cascades remove comments, reactions, push_subscriptions
  // and set drops.submitted_by = null automatically.
  if (resolvedUserId) {
    const { error: profileError } = await serviceSupabase
      .from("profiles")
      .delete()
      .eq("id", resolvedUserId);
    if (!profileError) {
      deletedProfile = true;
    } else {
      console.error("[AccountDelete/ProfileById]", profileError.message);
    }

    const { error: authDeleteError } =
      await serviceSupabase.auth.admin.deleteUser(resolvedUserId);
    if (!authDeleteError) {
      deletedAuthUser = true;
    } else if (!authDeleteError.message.toLowerCase().includes("not found")) {
      console.error("[AccountDelete/AuthUser]", authDeleteError.message);
    }
  }

  if (cleanEmail) {
    const { error: emailProfileError } = await serviceSupabase
      .from("profiles")
      .delete()
      .eq("email", cleanEmail);
    if (!emailProfileError) {
      deletedProfile = true;
    }
  }

  return { deletedProfile, deletedAuthUser };
}

async function handleDelete(request: NextRequest) {
  try {
    const body = (await request.json().catch(() => ({}))) as Record<
      string,
      unknown
    >;

    const authHeader = request.headers.get("authorization") || "";
    const bearerToken = authHeader.toLowerCase().startsWith("bearer ")
      ? authHeader.slice(7).trim()
      : "";

    // 1. Mobile app authenticated deletion via Supabase access token
    if (bearerToken) {
      const serviceSupabase = createServiceSupabaseClient();
      if (!serviceSupabase) {
        return NextResponse.json(
          { error: "Account deletion service is temporarily unavailable." },
          { status: 503, headers: CORS_HEADERS }
        );
      }

      const {
        data: { user },
        error: tokenError,
      } = await serviceSupabase.auth.getUser(bearerToken);

      if (tokenError || !user) {
        return NextResponse.json(
          { error: "Your session has expired. Please sign in again to delete your account." },
          { status: 401, headers: CORS_HEADERS }
        );
      }

      await deleteSupabaseAccountData({
        userId: user.id,
        email: user.email ?? null,
      });

      return NextResponse.json(
        { ok: true, mode: "immediate", deleted: true },
        { status: 200, headers: CORS_HEADERS }
      );
    }

    // 2. Public web deletion request (for users who uninstalled the app and aren't signed in)
    if (body.mode === "request") {
      const email = String(body.email ?? "").trim().toLowerCase();
      const reason = String(body.reason ?? "").trim().slice(0, 600);
      if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        return NextResponse.json(
          { error: "Please enter a valid email address associated with your account." },
          { status: 400, headers: CORS_HEADERS }
        );
      }

      const serviceSupabase = createServiceSupabaseClient();
      if (serviceSupabase) {
        await serviceSupabase.from("feedback").insert({
          category: "general",
          rating: null,
          message: `[ACCOUNT DELETION REQUEST] Email: ${email}${
            reason ? ` | Reason: ${reason}` : ""
          }`,
          sender_name: "Account Deletion Request",
          sender_email: email,
          platform: "web-legal",
        });
      }

      await notifyAdminByEmail({
        kind: "feedback",
        actorName: "Account Deletion Request",
        actorEmail: email,
        headline: `Account Deletion Request for ${email}`,
        details:
          reason ||
          "User requested permanent deletion of their Daily Drop account and associated data via /delete-account.",
        actionPath: "/admin",
      });

      return NextResponse.json(
        {
          ok: true,
          mode: "request",
          message:
            "Your deletion request has been logged. Your account and associated data will be permanently removed within 7 days.",
        },
        { status: 200, headers: CORS_HEADERS }
      );
    }

    // 3. Authenticated Web PWA immediate deletion
    const profile = await getActiveProfile();
    if (!profile) {
      return NextResponse.json(
        { error: "Please sign in first to delete your account immediately." },
        { status: 401, headers: CORS_HEADERS }
      );
    }

    await deleteSupabaseAccountData({
      userId: profile.id,
      email: profile.email,
    });

    return NextResponse.json(
      { ok: true, mode: "immediate", deleted: true },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (error) {
    console.error("[AccountDelete]", error);
    return NextResponse.json(
      { error: "Unable to process account deletion right now. Please try again." },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function POST(request: NextRequest) {
  return handleDelete(request);
}

export async function DELETE(request: NextRequest) {
  return handleDelete(request);
}
