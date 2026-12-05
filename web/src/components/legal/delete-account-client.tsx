"use client";

import { useState } from "react";
import Link from "next/link";
import { signOut, useSession } from "next-auth/react";
import {
  AlertTriangle,
  ArrowLeft,
  CheckCircle2,
  Loader2,
  Mail,
  Trash2,
} from "lucide-react";

export function DeleteAccountClient() {
  const { data: session, status } = useSession();
  const signedInEmail = session?.user?.email ?? null;

  const [confirmText, setConfirmText] = useState("");
  const [requestEmail, setRequestEmail] = useState("");
  const [reason, setReason] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [doneMessage, setDoneMessage] = useState<string | null>(null);

  const handleImmediateDelete = async () => {
    if (confirmText.trim().toUpperCase() !== "DELETE") {
      setError('Type "DELETE" below to confirm permanent account removal.');
      return;
    }

    setSubmitting(true);
    setError(null);
    try {
      const response = await fetch("/api/account/delete", {
        method: "DELETE",
        headers: { "Content-Type": "application/json" },
      });
      const payload = (await response.json().catch(() => ({}))) as {
        error?: string;
      };
      if (!response.ok) {
        setError(payload.error || "Failed to delete account.");
        return;
      }

      setDoneMessage(
        "Your Daily Drop account and associated data have been permanently deleted."
      );
      await signOut({ redirect: false });
    } catch {
      setError("Network error while deleting your account. Please try again.");
    } finally {
      setSubmitting(false);
    }
  };

  const handleEmailRequest = async (event: React.FormEvent) => {
    event.preventDefault();
    setSubmitting(true);
    setError(null);
    try {
      const response = await fetch("/api/account/delete", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          mode: "request",
          email: requestEmail.trim(),
          reason: reason.trim(),
        }),
      });
      const payload = (await response.json().catch(() => ({}))) as {
        error?: string;
        message?: string;
      };
      if (!response.ok) {
        setError(payload.error || "Could not submit deletion request.");
        return;
      }
      setDoneMessage(
        payload.message ||
          "Your deletion request has been received. We will permanently delete your account within 7 days."
      );
      setRequestEmail("");
      setReason("");
    } catch {
      setError("Network error. Please try again.");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <main className="min-h-dvh bg-[#0B1120] px-4 py-8 text-slate-100 sm:px-6">
      <div className="mx-auto max-w-xl space-y-6">
        <div className="flex items-center justify-between">
          <Link
            href="/"
            className="inline-flex items-center gap-2 rounded-full border border-white/10 bg-white/5 px-3.5 py-2 text-xs font-semibold text-slate-200 transition hover:bg-white/10"
          >
            <ArrowLeft className="h-3.5 w-3.5" />
            Back to Daily Drop
          </Link>
          <Link
            href="/privacy"
            className="text-xs font-semibold text-sky-400 underline underline-offset-2 hover:text-sky-300"
          >
            Privacy Policy
          </Link>
        </div>

        <header className="space-y-2">
          <div className="inline-flex items-center gap-1.5 rounded-full border border-rose-500/30 bg-rose-500/10 px-3 py-1 text-[11px] font-semibold text-rose-300">
            <Trash2 className="h-3.5 w-3.5" />
            Account &amp; Data Deletion
          </div>
          <h1 className="text-2xl font-extrabold tracking-tight text-white">
            Delete Your Daily Drop Account
          </h1>
          <p className="text-sm leading-relaxed text-slate-400">
            You can permanently remove your Daily Drop account and associated personal data
            either directly inside the Android/Web app (<em>Options → Delete Account</em>) or using
            this page.
          </p>
        </header>

        <section className="space-y-2 rounded-2xl border border-white/10 bg-[#111A2E] p-5 text-sm">
          <h2 className="font-bold text-white">What happens when you delete your account:</h2>
          <ul className="list-disc space-y-1.5 pl-5 text-slate-300">
            <li>
              <strong className="text-white">Deleted immediately:</strong> Your profile (name,
              email, avatar), authentication record, Squad Chat comments, story reactions, and push
              notification subscriptions.
            </li>
            <li>
              <strong className="text-white">Anonymized:</strong> Any public news links you
              previously shared with the community are detached from your identity.
            </li>
            <li>
              <strong className="text-white">Local device data:</strong> Saved bookmarks and
              reading preferences live on your device and are cleared when you uninstall the app or
              clear browser storage.
            </li>
          </ul>
        </section>

        {doneMessage ? (
          <div className="flex items-start gap-3 rounded-2xl border border-emerald-400/30 bg-emerald-500/10 p-5 text-sm text-emerald-200">
            <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-emerald-400" />
            <div className="space-y-2">
              <p className="font-semibold text-white">Request Completed</p>
              <p>{doneMessage}</p>
              <Link
                href="/"
                className="inline-block pt-1 text-xs font-bold text-emerald-300 underline underline-offset-2"
              >
                Return to Daily Drop →
              </Link>
            </div>
          </div>
        ) : status === "authenticated" && signedInEmail ? (
          <section className="space-y-4 rounded-2xl border border-rose-500/30 bg-rose-950/20 p-5">
            <div className="flex items-start gap-3">
              <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-rose-400" />
              <div className="space-y-1">
                <h2 className="text-sm font-bold text-white">
                  Signed in as {signedInEmail}
                </h2>
                <p className="text-xs leading-relaxed text-slate-300">
                  This action is permanent and cannot be undone. Type{" "}
                  <strong className="text-white">DELETE</strong> below to permanently delete your
                  account right now.
                </p>
              </div>
            </div>

            <input
              type="text"
              value={confirmText}
              onChange={(event) => setConfirmText(event.target.value)}
              placeholder='Type "DELETE" to confirm'
              className="w-full rounded-xl border border-white/15 bg-[#0B1120] px-3.5 py-2.5 text-sm text-white placeholder:text-slate-500 focus:border-rose-400 focus:outline-none"
            />

            {error && <p className="text-xs font-medium text-rose-400">{error}</p>}

            <button
              type="button"
              disabled={submitting}
              onClick={() => void handleImmediateDelete()}
              className="inline-flex w-full items-center justify-center gap-2 rounded-xl bg-rose-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-rose-500 disabled:opacity-60"
            >
              {submitting ? (
                <Loader2 className="h-4 w-4 animate-spin" />
              ) : (
                <Trash2 className="h-4 w-4" />
              )}
              Permanently Delete My Account
            </button>
          </section>
        ) : (
          <section className="space-y-4 rounded-2xl border border-white/10 bg-[#111A2E] p-5">
            <div className="space-y-1">
              <h2 className="text-sm font-bold text-white">
                Request Account Deletion by Email
              </h2>
              <p className="text-xs leading-relaxed text-slate-400">
                Already uninstalled the app? Enter the email address linked to your Daily Drop
                account, or{" "}
                <Link
                  href="/login"
                  className="font-semibold text-sky-400 underline underline-offset-2"
                >
                  sign in here
                </Link>{" "}
                for instant self-service deletion.
              </p>
            </div>

            <form onSubmit={(event) => void handleEmailRequest(event)} className="space-y-3">
              <div>
                <label className="mb-1 block text-xs font-semibold text-slate-300">
                  Account Email Address
                </label>
                <div className="relative">
                  <Mail className="pointer-events-none absolute left-3.5 top-3 h-4 w-4 text-slate-500" />
                  <input
                    type="email"
                    required
                    value={requestEmail}
                    onChange={(event) => setRequestEmail(event.target.value)}
                    placeholder="you@example.com"
                    className="w-full rounded-xl border border-white/15 bg-[#0B1120] py-2.5 pl-10 pr-3.5 text-sm text-white placeholder:text-slate-500 focus:border-sky-400 focus:outline-none"
                  />
                </div>
              </div>

              <div>
                <label className="mb-1 block text-xs font-semibold text-slate-300">
                  Optional Note
                </label>
                <textarea
                  rows={2}
                  value={reason}
                  onChange={(event) => setReason(event.target.value)}
                  placeholder="Optional reason or additional details"
                  className="w-full rounded-xl border border-white/15 bg-[#0B1120] px-3.5 py-2.5 text-sm text-white placeholder:text-slate-500 focus:border-sky-400 focus:outline-none"
                />
              </div>

              {error && <p className="text-xs font-medium text-rose-400">{error}</p>}

              <button
                type="submit"
                disabled={submitting}
                className="inline-flex w-full items-center justify-center gap-2 rounded-xl bg-rose-600 px-4 py-3 text-sm font-bold text-white transition hover:bg-rose-500 disabled:opacity-60"
              >
                {submitting ? (
                  <Loader2 className="h-4 w-4 animate-spin" />
                ) : (
                  <Trash2 className="h-4 w-4" />
                )}
                Submit Account Deletion Request
              </button>
            </form>
          </section>
        )}
      </div>
    </main>
  );
}
