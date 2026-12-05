"use client";

import { useState } from "react";
import Link from "next/link";
import { useSession } from "next-auth/react";
import { ArrowLeft, CheckCircle2, Loader2, Send, Star } from "lucide-react";

import { VoiceDictateButton } from "@/components/pwa/voice-dictate-button";
import { usePreferences } from "@/components/settings/preferences-provider";

const TOPICS = [
  { id: "general", label: "General" },
  { id: "bug", label: "Bug" },
  { id: "idea", label: "Idea" },
  { id: "ui", label: "UI / UX" },
] as const;

export function FeedbackClient() {
  const { data: session } = useSession();
  const { preferences } = usePreferences();

  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const [topic, setTopic] = useState<string>("general");
  const [rating, setRating] = useState<number>(5);
  const [message, setMessage] = useState("");
  const [email, setEmail] = useState(session?.user?.email ?? "");
  const [submitting, setSubmitting] = useState(false);
  const [submitted, setSubmitted] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const surfaceBg = isLight
    ? "bg-white text-slate-900"
    : isAmoled
    ? "bg-black text-slate-100"
    : "bg-[#0B1120] text-slate-100";

  const dividerColor = isLight ? "border-slate-200/80" : "border-white/[0.08]";

  const handleSubmit = async (event: React.FormEvent) => {
    event.preventDefault();
    const trimmed = message.trim();
    if (trimmed.length < 3) {
      setError("Please share a quick note before sending.");
      return;
    }

    setSubmitting(true);
    setError(null);
    try {
      const response = await fetch("/api/feedback", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          category: topic,
          rating,
          message: trimmed,
          senderEmail: email.trim() || session?.user?.email || undefined,
          senderName: session?.user?.name || undefined,
          platform: "web-pwa",
        }),
      });

      if (!response.ok) {
        const body = (await response.json().catch(() => ({}))) as {
          error?: string;
        };
        setError(body.error || "Could not send feedback. Please try again.");
        return;
      }

      setSubmitted(true);
      setMessage("");
    } catch {
      setError("Network error. Please try again.");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className={`flex min-h-dvh flex-col ${surfaceBg}`}>
      <header
        className={`sticky top-0 z-20 flex h-14 items-center gap-3 border-b px-4 backdrop-blur-md ${dividerColor} ${
          isLight
            ? "bg-white/95"
            : isAmoled
            ? "bg-black/95"
            : "bg-[#0B1120]/95"
        }`}
      >
        <Link
          href="/settings"
          aria-label="Back to Settings"
          className={`inline-flex h-9 w-9 items-center justify-center rounded-full transition ${
            isLight
              ? "text-slate-700 hover:bg-slate-100"
              : "text-slate-200 hover:bg-white/[0.08]"
          }`}
        >
          <ArrowLeft className="h-5 w-5" />
        </Link>
        <h1 className="text-[17px] font-bold tracking-tight">Feedback</h1>
      </header>

      <div className="flex flex-1 flex-col px-5 py-6">
        {submitted ? (
          <div className="my-auto flex flex-col items-center text-center">
            <div
              className={`flex h-14 w-14 items-center justify-center rounded-full ${
                isLight
                  ? "bg-emerald-50 text-emerald-600"
                  : "bg-emerald-500/15 text-emerald-400"
              }`}
            >
              <CheckCircle2 className="h-7 w-7" />
            </div>
            <h2 className="mt-4 text-xl font-bold tracking-tight">
              Feedback sent
            </h2>
            <p
              className={`mt-1.5 max-w-[280px] text-sm ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              Thanks for helping make Daily Drop better.
            </p>
            <Link
              href="/settings"
              className="mt-6 inline-flex items-center justify-center rounded-full bg-gradient-to-r from-[#6366F1] to-[#3B82F6] px-6 py-3 text-sm font-bold text-white shadow-sm"
            >
              Back to Settings
            </Link>
          </div>
        ) : (
          <form onSubmit={handleSubmit} className="flex flex-1 flex-col space-y-6">
            <div>
              <p
                className={`mb-2.5 text-xs font-semibold uppercase tracking-wider ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                Topic
              </p>
              <div className="flex flex-wrap gap-2">
                {TOPICS.map((item) => {
                  const active = topic === item.id;
                  return (
                    <button
                      key={item.id}
                      type="button"
                      onClick={() => setTopic(item.id)}
                      className={`rounded-full border px-3.5 py-1.5 text-xs font-semibold transition ${
                        active
                          ? "border-indigo-500 bg-indigo-600 text-white"
                          : isLight
                          ? "border-slate-200 bg-slate-50 text-slate-700 hover:border-slate-300"
                          : "border-white/12 bg-white/[0.04] text-slate-300 hover:border-white/25"
                      }`}
                    >
                      {item.label}
                    </button>
                  );
                })}
              </div>
            </div>

            <div>
              <p
                className={`mb-2.5 text-xs font-semibold uppercase tracking-wider ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                Experience
              </p>
              <div className="flex items-center gap-2">
                {[1, 2, 3, 4, 5].map((star) => (
                  <button
                    key={star}
                    type="button"
                    aria-label={`Rate ${star} stars`}
                    onClick={() => setRating(star)}
                    className="p-1 transition active:scale-90"
                  >
                    <Star
                      className={`h-7 w-7 ${
                        star <= rating
                          ? "fill-amber-400 text-amber-400"
                          : isLight
                          ? "text-slate-300"
                          : "text-slate-700"
                      }`}
                    />
                  </button>
                ))}
              </div>
            </div>

            <div>
              <div className="mb-2 flex items-center justify-between">
                <label
                  htmlFor="feedback-message"
                  className={`block text-xs font-semibold uppercase tracking-wider ${
                    isLight ? "text-slate-500" : "text-slate-400"
                  }`}
                >
                  Message
                </label>
                <VoiceDictateButton
                  variant="pill"
                  onTranscript={(spoken) =>
                    setMessage((prev) => (prev ? `${prev} ${spoken}` : spoken))
                  }
                />
              </div>
              <textarea
                id="feedback-message"
                rows={5}
                required
                value={message}
                onChange={(e) => setMessage(e.target.value)}
                placeholder="Tell us what you liked or what we should improve..."
                className={`w-full resize-none rounded-2xl border px-4 py-3 text-sm leading-relaxed focus:outline-none ${
                  isLight
                    ? "border-slate-200 bg-slate-50 text-slate-900 placeholder:text-slate-400 focus:border-indigo-500 focus:bg-white"
                    : "border-white/10 bg-white/[0.04] text-white placeholder:text-slate-500 focus:border-cyan-400/60"
                }`}
              />
            </div>

            <div>
              <label
                htmlFor="feedback-email"
                className={`mb-2 block text-xs font-semibold uppercase tracking-wider ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                Email (optional)
              </label>
              <input
                id="feedback-email"
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="you@example.com"
                className={`w-full rounded-2xl border px-4 py-3 text-sm focus:outline-none ${
                  isLight
                    ? "border-slate-200 bg-slate-50 text-slate-900 placeholder:text-slate-400 focus:border-indigo-500 focus:bg-white"
                    : "border-white/10 bg-white/[0.04] text-white placeholder:text-slate-500 focus:border-cyan-400/60"
                }`}
              />
            </div>

            {error && (
              <p className="rounded-xl border border-rose-400/30 bg-rose-500/10 px-3.5 py-2 text-xs text-rose-500">
                {error}
              </p>
            )}

            <div className="mt-auto pt-2">
              <button
                type="submit"
                disabled={submitting}
                className="flex w-full items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#6366F1] via-[#4F46E5] to-[#3B82F6] py-3.5 text-sm font-bold text-white shadow-[0_10px_28px_rgba(79,70,229,0.28)] transition hover:brightness-105 active:scale-[0.98] disabled:opacity-50"
              >
                {submitting ? (
                  <>
                    <Loader2 className="h-4 w-4 animate-spin" />
                    Sending...
                  </>
                ) : (
                  <>
                    <Send className="h-4 w-4" />
                    Send Feedback
                  </>
                )}
              </button>
            </div>
          </form>
        )}
      </div>
    </div>
  );
}
