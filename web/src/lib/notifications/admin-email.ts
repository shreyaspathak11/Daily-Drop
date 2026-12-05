import nodemailer from "nodemailer";

import { ADMIN_EMAIL } from "@/lib/auth/admin-policy";

export type AdminActivityKind =
  | "submission"
  | "comment"
  | "reaction"
  | "feedback"
  | "test";

export interface AdminEmailAlertPayload {
  kind: AdminActivityKind;
  actorName: string;
  actorEmail?: string | null;
  headline: string;
  details: string;
  sourceUrl?: string | null;
  summaryBullets?: string[];
  urgent?: boolean;
  actionPath?: string;
}

export interface EmailDeliveryResult {
  sent: boolean;
  provider: "resend" | "gmail" | "none";
  recipient: string;
  reason?: string;
}

function escapeHtml(text: string): string {
  return text
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function buildAppUrl(path = "/admin"): string {
  const base = (
    process.env.NEXT_PUBLIC_APP_URL ||
    process.env.NEXTAUTH_URL ||
    "http://localhost:3000"
  ).replace(/\/$/, "");
  return `${base}${path.startsWith("/") ? path : `/${path}`}`;
}

function buildEmailSubject(payload: AdminEmailAlertPayload): string {
  const urgentPrefix = payload.urgent ? "[URGENT] " : "";
  switch (payload.kind) {
    case "submission":
      return `${urgentPrefix}Daily Drop: ${payload.actorName} submitted a new short for review`;
    case "comment":
      return `Daily Drop Chat: ${payload.actorName} commented on "${payload.headline.slice(0, 55)}"`;
    case "reaction":
      return `Daily Drop Activity: ${payload.actorName} reacted on "${payload.headline.slice(0, 55)}"`;
    case "feedback":
      return `Daily Drop Feedback: ${payload.headline.slice(0, 70)}`;
    case "test":
      return "Daily Drop: Admin Email Alerts Are Live!";
  }
}

function buildEmailHtml(payload: AdminEmailAlertPayload): string {
  const adminUrl = buildAppUrl(payload.actionPath || "/admin");
  const badgeLabel =
    payload.kind === "submission"
      ? payload.urgent
        ? "URGENT SUBMISSION"
        : "NEW SUBMISSION"
      : payload.kind === "comment"
      ? "NEW SQUAD COMMENT"
      : payload.kind === "reaction"
      ? "NEW REACTION"
      : payload.kind === "feedback"
      ? "USER FEEDBACK"
      : "TEST ALERT";

  const bulletsHtml =
    payload.summaryBullets && payload.summaryBullets.length > 0
      ? `<ul style="margin:14px 0 0;padding-left:18px;color:#cbd5e1;font-size:14px;line-height:1.6;">
          ${payload.summaryBullets
            .slice(0, 3)
            .map((b) => `<li style="margin-bottom:6px;">${escapeHtml(b)}</li>`)
            .join("")}
        </ul>`
      : "";

  const sourceLinkHtml = payload.sourceUrl
    ? `<p style="margin:14px 0 0;font-size:13px;color:#94a3b8;">
         Original Source: <a href="${escapeHtml(payload.sourceUrl)}" style="color:#38bdf8;text-decoration:underline;">${escapeHtml(payload.sourceUrl)}</a>
       </p>`
    : "";

  return `
  <div style="background:#070c17;padding:28px 16px;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;color:#f8fafc;">
    <div style="max-width:560px;margin:0 auto;background:#111b30;border:1px solid rgba(255,255,255,0.1);border-radius:18px;padding:24px;">
      <div style="display:inline-block;padding:4px 10px;border-radius:999px;background:rgba(56,189,248,0.16);border:1px solid rgba(56,189,248,0.35);color:#7dd3fc;font-size:11px;font-weight:700;letter-spacing:0.06em;">
        DAILY DROP · ${badgeLabel}
      </div>

      <h1 style="margin:14px 0 6px;font-size:20px;line-height:1.35;color:#ffffff;">
        ${escapeHtml(payload.headline)}
      </h1>

      <p style="margin:0;font-size:13px;color:#94a3b8;">
        Activity by <strong style="color:#e2e8f0;">${escapeHtml(payload.actorName)}</strong>${
          payload.actorEmail ? ` (${escapeHtml(payload.actorEmail)})` : ""
        }
      </p>

      <div style="margin-top:16px;padding:14px 16px;background:#0b1224;border-left:3px solid #38bdf8;border-radius:10px;color:#e2e8f0;font-size:14px;line-height:1.55;">
        ${escapeHtml(payload.details)}
      </div>

      ${bulletsHtml}
      ${sourceLinkHtml}

      <div style="margin-top:24px;">
        <a href="${escapeHtml(adminUrl)}" style="display:inline-block;padding:12px 22px;border-radius:999px;background:linear-gradient(90deg,#8b5cf6,#38bdf8);color:#020617;font-weight:800;font-size:13px;text-decoration:none;">
          Verify &amp; Publish in Admin Control Center →
        </a>
      </div>

      <p style="margin:22px 0 0;font-size:11px;color:#64748b;">
        Daily Drop Instant Admin Alert · Sent exclusively to ${escapeHtml(ADMIN_EMAIL)}
      </p>
    </div>
  </div>`;
}

export async function notifyAdminByEmail(
  payload: AdminEmailAlertPayload
): Promise<EmailDeliveryResult> {
  const recipient = ADMIN_EMAIL;
  const subject = buildEmailSubject(payload);
  const html = buildEmailHtml(payload);
  const text = `${subject}\n\nBy: ${payload.actorName}${
    payload.actorEmail ? ` (${payload.actorEmail})` : ""
  }\n${payload.headline}\n\n${payload.details}\n${
    payload.sourceUrl ? `\nSource: ${payload.sourceUrl}` : ""
  }\n\nOpen Admin: ${buildAppUrl(payload.actionPath || "/admin")}`;

  // 1. Resend API (recommended — free 3,000 emails/month)
  const resendApiKey = (process.env.RESEND_API_KEY || "").trim();
  if (resendApiKey && !resendApiKey.includes("your-resend")) {
    try {
      const fromEmail =
        (process.env.RESEND_FROM_EMAIL || "").trim() ||
        "Daily Drop Alerts <onboarding@resend.dev>";

      const response = await fetch("https://api.resend.com/emails", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${resendApiKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          from: fromEmail,
          to: [recipient],
          subject,
          html,
          text,
        }),
      });

      if (response.ok) {
        return { sent: true, provider: "resend", recipient };
      }

      const errText = await response.text().catch(() => "");
      console.error("[AdminEmail/Resend]", response.status, errText);
    } catch (error) {
      console.error("[AdminEmail/Resend]", error);
    }
  }

  // 2. Gmail SMTP via App Password (direct Gmail delivery to your admin inbox)
  const gmailUser = (process.env.GMAIL_USER || recipient).trim();
  const gmailAppPassword = (process.env.GMAIL_APP_PASSWORD || "")
    .replace(/\s+/g, "")
    .trim();

  if (gmailAppPassword && !gmailAppPassword.includes("your-gmail")) {
    try {
      const transporter = nodemailer.createTransport({
        service: "gmail",
        auth: {
          user: gmailUser,
          pass: gmailAppPassword,
        },
      });

      await transporter.sendMail({
        from: `"Daily Drop Alerts" <${gmailUser}>`,
        to: recipient,
        subject,
        text,
        html,
      });

      return { sent: true, provider: "gmail", recipient };
    } catch (error) {
      console.error("[AdminEmail/Gmail]", error);
      return {
        sent: false,
        provider: "gmail",
        recipient,
        reason:
          error instanceof Error ? error.message : "Gmail SMTP send failed.",
      };
    }
  }

  return {
    sent: false,
    provider: "none",
    recipient,
    reason:
      "Add GMAIL_APP_PASSWORD or RESEND_API_KEY in web/.env to enable instant admin email alerts.",
  };
}

