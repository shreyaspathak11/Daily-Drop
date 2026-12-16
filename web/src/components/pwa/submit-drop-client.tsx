"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import {
  CheckCircle2,
  Globe,
  Link2,
  Loader2,
  Rocket,
  X,
} from "lucide-react";

import { SectionGuideTip } from "@/components/pwa/section-guide-tip";
import { VoiceDictateButton } from "@/components/pwa/voice-dictate-button";
import { usePreferences } from "@/components/settings/preferences-provider";
import type { OgPreview } from "@/types/database";

export function SubmitDropClient() {
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";

  const [url, setUrl] = useState("");
  const [squadNote, setSquadNote] = useState("");
  const [notifyInstantly, setNotifyInstantly] = useState(false);
  const [preview, setPreview] = useState<OgPreview | null>(null);
  const [loadingPreview, setLoadingPreview] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [submittedTitle, setSubmittedTitle] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const trimmed = url.trim();
    if (!trimmed || !/^https?:\/\/.+\..+/i.test(trimmed)) {
      setPreview(null);
      return;
    }

    const timer = setTimeout(async () => {
      setLoadingPreview(true);
      try {
        const response = await fetch("/api/og-preview", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ url: trimmed }),
        });
        if (response.ok) {
          const data = (await response.json()) as { preview: OgPreview };
          setPreview(data.preview);
        }
      } catch {
        // Ignore transient network errors
      } finally {
        setLoadingPreview(false);
      }
    }, 450);

    return () => clearTimeout(timer);
  }, [url]);

  const handleSubmit = async (event: React.FormEvent) => {
    event.preventDefault();
    setError(null);
    const trimmed = url.trim();
    if (!/^https?:\/\//i.test(trimmed)) {
      setError("Enter a valid URL starting with https://");
      return;
    }

    setSubmitting(true);
    try {
      const response = await fetch("/api/submissions", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          url: trimmed,
          title: preview?.title,
          squadNote,
          notifyInstantly,
          ogImageUrl: preview?.image ?? null,
        }),
      });

      if (response.status === 401) {
        setError("Please sign in first to submit links to Daily Drop.");
        return;
      }

      if (!response.ok) {
        const body = (await response.json().catch(() => ({}))) as {
          error?: string;
        };
        setError(body.error || "Could not submit link. Try again.");
        return;
      }

      const data = (await response.json()) as { drop: { title: string } };
      setSubmittedTitle(data.drop.title);
      setUrl("");
      setSquadNote("");
      setPreview(null);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="flex min-h-[calc(100dvh-2rem)] flex-col">
      {/* Header */}
      <div
        className={`mb-6 flex items-center justify-between border-b pb-3.5 ${
          isLight ? "border-slate-200" : "border-white/[0.06]"
        }`}
      >
        <div className="w-8" />
        <h1
          className={`flex items-center gap-2 text-[17px] font-bold tracking-tight ${
            isLight ? "text-slate-900" : "text-white"
          }`}
        >
          <span>Drop a Link</span>
          <Link2
            className={`h-4 w-4 ${isLight ? "text-indigo-600" : "text-cyan-400"}`}
          />
        </h1>
        <Link
          href="/"
          aria-label="Close"
          className={`inline-flex h-8 w-8 items-center justify-center rounded-full border transition ${
            isLight
              ? "border-slate-300 bg-white text-slate-600 hover:border-blue-400 hover:text-slate-900"
              : "border-white/10 bg-white/[0.04] text-slate-300 hover:text-white"
          }`}
        >
          <X className="h-4 w-4" />
        </Link>
      </div>

      <SectionGuideTip
        sectionKey="submit"
        title="How Sharing a Link Works"
        tips={[
          "Paste any AI, engineering, or tech article URL — we automatically fetch the title & summary.",
          "Add an optional Squad Note (or dictate by voice) so readers know why it matters.",
          "Submissions are reviewed quickly before appearing on the main feed.",
        ]}
      />

      {submittedTitle ? (
        <div
          className={`my-auto rounded-2xl p-6 text-center ${
            isLight
              ? "border border-slate-200 bg-white shadow-[0_8px_24px_rgba(15,23,42,0.08)]"
              : "card-glow-border"
          }`}
        >
          <CheckCircle2 className="mx-auto h-11 w-11 text-emerald-500" />
          <h2
            className={`mt-3 text-lg font-bold ${
              isLight ? "text-slate-900" : "text-white"
            }`}
          >
            Added to the Queue!
          </h2>
          <p
            className={`mt-1.5 text-sm ${
              isLight ? "text-slate-600" : "text-slate-300"
            }`}
          >
            <span
              className={`font-semibold ${
                isLight ? "text-blue-700" : "text-cyan-200"
              }`}
            >
              {submittedTitle}
            </span>{" "}
            has been auto-summarized and queued for Admin review.
          </p>
          <div className="mt-6 flex flex-col gap-2.5">
            <Link
              href="/"
              className="cta-submit-gradient rounded-full px-5 py-3 text-sm font-bold text-white shadow-glow-purple"
            >
              Back to Today&apos;s Feed
            </Link>
            <button
              type="button"
              onClick={() => setSubmittedTitle(null)}
              className={`rounded-full border px-5 py-2.5 text-xs font-semibold transition ${
                isLight
                  ? "border-slate-300 bg-slate-50 text-slate-700 hover:bg-slate-100"
                  : "border-white/10 bg-white/[0.04] text-slate-300 hover:text-white"
              }`}
            >
              Submit Another Link
            </button>
          </div>
        </div>
      ) : (
        <form onSubmit={handleSubmit} className="flex flex-1 flex-col space-y-5">
          <div>
            <label
              htmlFor="drop-url"
              className={`mb-2 block text-sm font-medium ${
                isLight ? "text-slate-800" : "text-slate-200"
              }`}
            >
              Paste Link
            </label>
            <input
              id="drop-url"
              type="url"
              required
              value={url}
              onChange={(e) => setUrl(e.target.value)}
              placeholder="https://github.com/blog/copilot-workspace..."
              className={`w-full rounded-xl border px-4 py-3 text-sm focus:outline-none ${
                isLight
                  ? "border-slate-300 bg-white text-slate-900 placeholder:text-slate-400 focus:border-blue-500"
                  : "border-white/10 bg-[#131C31] text-white placeholder:text-slate-500 focus:border-cyan-400/60"
              }`}
            />
          </div>

          {/* OpenGraph Auto-Preview Card */}
          {(loadingPreview || preview) && (
            <div
              className={`flex items-center gap-3.5 rounded-xl p-3 ${
                isLight
                  ? "border border-slate-200 bg-white shadow-sm"
                  : "card-surface"
              }`}
            >
              {loadingPreview ? (
                <div
                  className={`flex w-full items-center gap-2.5 py-3 text-xs ${
                    isLight ? "text-slate-500" : "text-slate-400"
                  }`}
                >
                  <Loader2
                    className={`h-4 w-4 animate-spin ${
                      isLight ? "text-blue-600" : "text-cyan-400"
                    }`}
                  />
                  Fetching link preview...
                </div>
              ) : preview ? (
                <>
                  {preview.image ? (
                    <img
                      src={preview.image}
                      alt={preview.title}
                      className={`h-16 w-16 shrink-0 rounded-lg border object-cover ${
                        isLight ? "border-slate-200" : "border-white/10"
                      }`}
                    />
                  ) : (
                    <div
                      className={`flex h-16 w-16 shrink-0 items-center justify-center rounded-lg border ${
                        isLight
                          ? "border-blue-200 bg-blue-50 text-blue-600"
                          : "border-violet-400/25 bg-gradient-to-br from-violet-600/30 to-cyan-500/25 text-cyan-300"
                      }`}
                    >
                      <Globe className="h-7 w-7" />
                    </div>
                  )}
                  <div className="min-w-0 flex-1">
                    <p
                      className={`line-clamp-2 text-sm font-semibold ${
                        isLight ? "text-slate-900" : "text-white"
                      }`}
                    >
                      {preview.title}
                    </p>
                    <p
                      className={`mt-0.5 truncate font-mono text-[11px] ${
                        isLight ? "text-blue-600" : "text-cyan-300/80"
                      }`}
                    >
                      {preview.siteName}
                    </p>
                  </div>
                </>
              ) : null}
            </div>
          )}

          {/* Squad Note */}
          <div>
            <div className="mb-2 flex items-center justify-between">
              <label
                htmlFor="squad-note"
                className={`block text-sm font-medium ${
                  isLight ? "text-slate-800" : "text-slate-200"
                }`}
              >
                Why is this story worth sharing?
              </label>
              <VoiceDictateButton
                variant="pill"
                onTranscript={(spoken) =>
                  setSquadNote((prev) => (prev ? `${prev} ${spoken}` : spoken))
                }
              />
            </div>
            <textarea
              id="squad-note"
              rows={4}
              value={squadNote}
              onChange={(e) => setSquadNote(e.target.value)}
              placeholder="Add a quick note on why tech readers should see this..."
              className={`w-full resize-none rounded-xl border px-4 py-3 text-sm leading-relaxed focus:outline-none ${
                isLight
                  ? "border-slate-300 bg-white text-slate-900 placeholder:text-slate-400 focus:border-blue-500"
                  : "border-white/10 bg-[#131C31] text-slate-100 placeholder:text-slate-500 focus:border-cyan-400/60"
              }`}
            />
          </div>

          {/* Instant Notify Toggle */}
          <div
            className={`flex items-center justify-between rounded-xl border px-4 py-3 ${
              isLight
                ? "border-slate-200 bg-white shadow-sm"
                : "border-white/[0.07] bg-[#131C31]/70"
            }`}
          >
            <div
              className={`flex items-center gap-2 text-sm font-medium ${
                isLight ? "text-slate-800" : "text-slate-100"
              }`}
            >
              <Rocket className="h-4 w-4 text-rose-500" />
              <span>Notify the group instantly</span>
            </div>
            <button
              type="button"
              role="switch"
              aria-checked={notifyInstantly}
              onClick={() => setNotifyInstantly((prev) => !prev)}
              className={`relative h-7 w-12 rounded-full transition-colors ${
                notifyInstantly
                  ? "bg-gradient-to-r from-cyan-400 to-emerald-400"
                  : isLight
                  ? "bg-slate-300"
                  : "bg-slate-700"
              }`}
            >
              <span
                className={`absolute top-1 h-5 w-5 rounded-full bg-white shadow transition-transform ${
                  notifyInstantly ? "left-6" : "left-1"
                }`}
              />
            </button>
          </div>

          {error && (
            <div
              className={`flex items-center justify-between rounded-xl border px-3.5 py-2.5 text-xs ${
                isLight
                  ? "border-rose-200 bg-rose-50 text-rose-700"
                  : "border-rose-400/30 bg-rose-500/10 text-rose-200"
              }`}
            >
              <span>{error}</span>
              <Link
                href="/login?next=/submit"
                className={`font-semibold underline ${
                  isLight ? "text-blue-600" : "text-cyan-300"
                }`}
              >
                Sign in
              </Link>
            </div>
          )}

          <div className="mt-auto pt-4">
            <button
              type="submit"
              disabled={submitting}
              className="flex w-full items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#6366F1] via-[#4F46E5] to-[#3B82F6] px-6 py-3.5 text-sm font-bold text-white shadow-[0_10px_28px_rgba(79,70,229,0.28)] transition hover:brightness-105 active:scale-[0.98] disabled:opacity-50"
            >
              {submitting ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" />
                  Submitting...
                </>
              ) : (
                "Drop Story"
              )}
            </button>
          </div>
        </form>
      )}
    </div>
  );
}
