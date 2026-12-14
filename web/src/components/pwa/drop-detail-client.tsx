"use client";

import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useSession } from "next-auth/react";
import { ArrowLeft, ExternalLink, Headphones, Send } from "lucide-react";

import { AudioBriefingPlayer } from "@/components/pwa/audio-briefing-player";
import { SignInPromptDialog } from "@/components/pwa/sign-in-prompt-dialog";
import { VoiceDictateButton } from "@/components/pwa/voice-dictate-button";
import { usePreferences } from "@/components/settings/preferences-provider";
import { formatRelativeTime } from "@/lib/format";
import {
  applyOptimisticReactionToggle,
  isNegativeReaction,
  REACTION_METADATA,
} from "@/lib/reactions";
import { createBrowserSupabaseClient } from "@/lib/supabase/client";
import type {
  CommentWithProfile,
  DropWithMeta,
  ReactionEmoji,
} from "@/types/database";

interface DropDetailClientProps {
  initialDrop: DropWithMeta;
  initialComments: CommentWithProfile[];
  demoMode: boolean;
}

function renderMessageWithMentions(content: string, isLight: boolean) {
  const parts = content.split(/(@[A-Za-z0-9_]+)/g);
  return parts.map((part, idx) =>
    part.startsWith("@") ? (
      <span
        key={idx}
        className={`font-semibold ${isLight ? "text-blue-600" : "text-cyan-400"}`}
      >
        {part}
      </span>
    ) : (
      <span key={idx}>{part}</span>
    )
  );
}

export function DropDetailClient({
  initialDrop,
  initialComments,
  demoMode,
}: DropDetailClientProps) {
  const router = useRouter();
  const { data: session, status: sessionStatus } = useSession();
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const [drop, setDrop] = useState<DropWithMeta>(initialDrop);
  const [comments, setComments] = useState<CommentWithProfile[]>(initialComments);
  const [draftMessage, setDraftMessage] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [audioOpen, setAudioOpen] = useState(false);
  const [autoPlaySignal, setAutoPlaySignal] = useState(0);
  const [signInPromptOpen, setSignInPromptOpen] = useState(false);
  const [imgFailed, setImgFailed] = useState(false);
  const chatEndRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    if (demoMode) return;
    const supabase = createBrowserSupabaseClient();
    if (!supabase) return;

    const channel = supabase
      .channel(`drop-chat-${drop.id}`)
      .on(
        "postgres_changes",
        {
          event: "INSERT",
          schema: "public",
          table: "comments",
          filter: `drop_id=eq.${drop.id}`,
        },
        async () => {
          const response = await fetch(`/api/drops/${drop.id}`, {
            cache: "no-store",
          });
          if (response.ok) {
            const data = (await response.json()) as {
              drop: DropWithMeta;
              comments: CommentWithProfile[];
            };
            setDrop(data.drop);
            setComments(data.comments);
          }
        }
      )
      .subscribe();

    return () => {
      void supabase.removeChannel(channel);
    };
  }, [demoMode, drop.id]);

  const handleToggleReaction = async (emoji: ReactionEmoji) => {
    if (sessionStatus !== "loading" && !session?.user) {
      router.push(`/login?next=/drop/${drop.id}`);
      return;
    }

    setErrorMessage(null);
    setDrop((prev) => ({
      ...prev,
      reactions: applyOptimisticReactionToggle(prev.reactions, emoji),
    }));
    const response = await fetch("/api/reactions", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ dropId: drop.id, emoji }),
    });

    if (response.status === 401) {
      router.push(`/login?next=/drop/${drop.id}`);
      return;
    }

    if (response.ok) {
      const data = (await response.json()) as {
        reactions: DropWithMeta["reactions"];
      };
      setDrop((prev) => ({ ...prev, reactions: data.reactions }));
    }
  };

  const handleSendMessage = async (event: React.FormEvent) => {
    event.preventDefault();
    const content = draftMessage.trim();
    if (!content || submitting) return;

    setSubmitting(true);
    setErrorMessage(null);

    try {
      const response = await fetch("/api/comments", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ dropId: drop.id, content }),
      });

      if (response.status === 401) {
        setErrorMessage("Please sign in to send messages in Squad Chat.");
        return;
      }

      if (!response.ok) {
        setErrorMessage("Could not send message. Please try again.");
        return;
      }

      const data = (await response.json()) as { comment: CommentWithProfile };
      setComments((prev) => {
        if (prev.some((c) => c.id === data.comment.id)) return prev;
        return [...prev, data.comment];
      });
      setDraftMessage("");
      setTimeout(() => {
        chatEndRef.current?.scrollIntoView({ behavior: "smooth" });
      }, 60);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="flex min-h-[calc(100dvh-2rem)] flex-col">
      {/* Sticky Detail Header — always visible even after scrolling/commenting */}
      <div
        className={`sticky top-0 z-30 -mx-4 mb-4 flex items-center justify-between border-b px-4 py-3 backdrop-blur-md ${
          isLight
            ? "border-slate-200 bg-white/95 text-slate-900"
            : "border-white/[0.08] bg-[#0B1120]/95 text-slate-100"
        }`}
      >
        <Link
          href="/"
          className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1.5 text-xs font-semibold transition ${
            isLight
              ? "border-slate-300 bg-slate-100 text-slate-800 hover:border-blue-400 hover:bg-blue-50 hover:text-blue-700"
              : "border-white/15 bg-white/[0.06] text-slate-100 hover:border-cyan-400/50 hover:text-white"
          }`}
          aria-label="Back to Feed"
        >
          <ArrowLeft className="h-4 w-4" />
          Back
        </Link>
        <h1
          className={`text-sm font-bold tracking-wide ${
            isLight ? "text-slate-900" : "text-slate-100"
          }`}
        >
          Squad Chat
        </h1>
        <Link
          href="/"
          className={`text-xs font-semibold ${
            isLight
              ? "text-blue-600 hover:text-blue-700"
              : "text-cyan-300 hover:text-cyan-200"
          }`}
        >
          Feed
        </Link>
      </div>

      {/* Top Summary Card */}
      <section
        className={`overflow-hidden rounded-2xl ${
          isLight
            ? "border border-slate-200 bg-white shadow-[0_8px_24px_rgba(15,23,42,0.08)]"
            : "card-glow-border"
        }`}
      >
        {drop.og_image_url && !imgFailed && (
          <div
            className={`relative h-44 w-full overflow-hidden ${
              isLight ? "bg-slate-100" : "bg-[#0B1120]"
            }`}
          >
            <img
              src={drop.og_image_url}
              alt={drop.title}
              onError={() => setImgFailed(true)}
              className="h-full w-full object-cover"
            />
            <div
              className={`pointer-events-none absolute inset-0 bg-gradient-to-t via-transparent to-transparent ${
                isLight ? "from-white" : "from-[#111A30]"
              }`}
            />
          </div>
        )}

        <div className="p-4">
        <div className="mb-2 flex flex-wrap gap-1.5">
          {drop.tags.map((tag) => (
            <span
              key={tag}
              className={`rounded-md border px-2 py-0.5 font-mono text-[11px] font-medium ${
                isLight
                  ? "border-blue-200 bg-blue-50 text-blue-700"
                  : "border-cyan-400/20 bg-[#1B2845] text-cyan-300"
              }`}
            >
              #{tag}
            </span>
          ))}
        </div>

        <h2
          className={`text-xl font-bold leading-snug ${
            isLight ? "text-slate-900" : "text-white"
          }`}
        >
          {drop.title}
        </h2>

        <p
          className={`mt-3 text-[14.5px] leading-[1.65] ${
            isLight ? "text-slate-600" : "text-slate-300"
          }`}
        >
          {drop.summary_bullets
            .slice(0, 3)
            .map((bullet) =>
              bullet
                .trim()
                .replace(
                  /^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i,
                  ""
                )
                .trim()
            )
            .filter(Boolean)
            .map((s) => (/[.!?]$/.test(s) ? s : `${s}.`))
            .join(" ")}
        </p>

        {drop.squad_note && (
          <p
            className={`mt-3 rounded-xl border px-3 py-2 text-xs italic ${
              isLight
                ? "border-violet-200 bg-violet-50 text-violet-900"
                : "border-violet-400/20 bg-violet-500/10 text-violet-100"
            }`}
          >
            &ldquo;{drop.squad_note}&rdquo;
          </p>
        )}

        {/* Reactions strip */}
        <div className="mt-3.5 flex flex-wrap gap-1.5">
          {drop.reactions.map((reaction) => {
            const meta = REACTION_METADATA[reaction.emoji];
            const negative = isNegativeReaction(reaction.emoji);
            return (
              <button
                key={reaction.emoji}
                type="button"
                title={meta?.tooltip ?? reaction.emoji}
                aria-label={meta?.tooltip ?? reaction.emoji}
                aria-pressed={reaction.reactedByMe}
                onClick={() => handleToggleReaction(reaction.emoji)}
                className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-xs font-semibold transition active:scale-95 ${
                  reaction.reactedByMe
                    ? negative
                      ? isLight
                        ? "border-rose-300 bg-rose-50 text-rose-700"
                        : "border-rose-400/50 bg-rose-500/20 text-rose-200"
                      : isLight
                      ? "border-blue-300 bg-blue-50 text-blue-700"
                      : "border-cyan-400/50 bg-cyan-500/20 text-white"
                    : isLight
                    ? "border-slate-200 bg-slate-50 text-slate-700 hover:border-slate-300"
                    : "border-white/10 bg-white/[0.04] text-slate-300 hover:border-white/25"
                }`}
              >
                <span>{reaction.emoji}</span>
                <span>{meta?.label ?? reaction.emoji}</span>
                {meta?.showPublicCount && reaction.count > 0 && (
                  <span className="font-mono text-[11px] opacity-80">
                    {reaction.count}
                  </span>
                )}
              </button>
            );
          })}
        </div>

        {/* Open Original Source + Listen & Transcript CTAs */}
        <div className="mt-4 flex items-center gap-2">
          <a
            href={drop.url}
            target="_blank"
            rel="noopener noreferrer"
            className={
              isLight
                ? "flex flex-1 items-center justify-center gap-2 rounded-full bg-blue-600 px-4 py-2.5 text-sm font-semibold text-white shadow-sm transition hover:bg-blue-700"
                : "flex flex-1 items-center justify-center gap-2 rounded-full bg-gradient-to-r from-violet-500 via-cyan-400 to-emerald-400 p-[1.5px] shadow-[0_0_20px_rgba(56,189,248,0.28)] transition hover:brightness-110"
            }
          >
            {isLight ? (
              <>
                <ExternalLink className="h-4 w-4" />
                Open Full Story
              </>
            ) : (
              <span className="flex w-full items-center justify-center gap-2 rounded-full bg-[#111A30] px-4 py-2.5 text-sm font-semibold text-cyan-200">
                <ExternalLink className="h-4 w-4 text-cyan-400" />
                Open Full Story
              </span>
            )}
          </a>

          <button
            type="button"
            onClick={() => {
              if (sessionStatus !== "loading" && !session?.user) {
                setSignInPromptOpen(true);
                return;
              }
              setAudioOpen(true);
              setAutoPlaySignal((n) => n + 1);
            }}
            className={`inline-flex items-center gap-1.5 rounded-full border px-3.5 py-2.5 text-xs font-bold transition ${
              isLight
                ? "border-blue-200 bg-blue-50 text-blue-700 hover:bg-blue-100"
                : "border-cyan-400/35 bg-cyan-500/15 text-cyan-200 hover:bg-cyan-500/25"
            }`}
          >
            <Headphones className="h-4 w-4" />
            Listen
          </button>
        </div>
        </div>
      </section>

      {/* Realtime Squad Chat */}
      <section
        className={`mt-4 flex flex-1 flex-col rounded-2xl p-4 ${
          isLight
            ? "border border-slate-200 bg-white shadow-[0_6px_20px_rgba(15,23,42,0.06)]"
            : "card-surface"
        }`}
      >
        <div
          className={`mb-3 flex items-center justify-between border-b pb-2.5 ${
            isLight ? "border-slate-200" : "border-white/[0.06]"
          }`}
        >
          <h3
            className={`flex items-center gap-1.5 text-base font-bold ${
              isLight ? "text-slate-900" : "text-white"
            }`}
          >
            <span>Squad Chat</span>
            <span aria-hidden>💬</span>
          </h3>
          <span className="inline-flex items-center gap-1.5 font-mono text-[10px] uppercase tracking-wider text-emerald-500">
            <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-emerald-500" />
            Live
          </span>
        </div>

        <div className="flex-1 space-y-3.5 overflow-y-auto pr-1">
          {comments.length === 0 ? (
            <p
              className={`py-6 text-center text-xs ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              No messages yet — kick off the discussion! Tip: tag someone with{" "}
              <span
                className={`font-mono ${
                  isLight ? "text-blue-600" : "text-cyan-300"
                }`}
              >
                @Name
              </span>
              .
            </p>
          ) : (
            comments.map((comment) => (
              <div key={comment.id} className="flex items-start gap-2.5">
                {comment.profile.avatar_url ? (
                  <img
                    src={comment.profile.avatar_url}
                    alt={comment.profile.display_name}
                    className={`h-8 w-8 shrink-0 rounded-full border object-cover ${
                      isLight
                        ? "border-slate-200 bg-slate-100"
                        : "border-white/15 bg-[#1B2845]"
                    }`}
                  />
                ) : (
                  <div
                    className={`flex h-8 w-8 shrink-0 items-center justify-center rounded-full border text-xs font-bold ${
                      isLight
                        ? "border-blue-200 bg-blue-50 text-blue-700"
                        : "border-cyan-400/30 bg-cyan-500/15 text-cyan-200"
                    }`}
                  >
                    {comment.profile.display_name.slice(0, 1).toUpperCase()}
                  </div>
                )}

                <div className="min-w-0 flex-1">
                  <div className="flex items-baseline justify-between gap-2">
                    <span
                      className={`text-xs font-semibold ${
                        isLight ? "text-slate-900" : "text-white"
                      }`}
                    >
                      {comment.profile.display_name}
                    </span>
                    <span
                      className={`font-mono text-[10px] ${
                        isLight ? "text-slate-400" : "text-slate-500"
                      }`}
                    >
                      {formatRelativeTime(comment.created_at)}
                    </span>
                  </div>
                  <p
                    className={`mt-0.5 text-[13.5px] leading-relaxed ${
                      isLight ? "text-slate-700" : "text-slate-200"
                    }`}
                  >
                    {renderMessageWithMentions(comment.content, isLight)}
                  </p>
                </div>
              </div>
            ))
          )}
          <div ref={chatEndRef} />
        </div>

        {errorMessage && (
          <div className="mt-3 flex items-center justify-between rounded-xl border border-rose-400/30 bg-rose-500/10 px-3 py-2 text-xs text-rose-400">
            <span>{errorMessage}</span>
            <Link
              href={`/login?next=/drop/${drop.id}`}
              className="ml-2 font-semibold text-blue-500 underline"
            >
              Sign in
            </Link>
          </div>
        )}

        <form
          onSubmit={handleSendMessage}
          className={`mt-3.5 flex items-center gap-2 rounded-full border px-3.5 py-2 ${
            isLight
              ? "border-slate-300 bg-slate-50 focus-within:border-blue-500"
              : "border-white/10 bg-[#0B1120] focus-within:border-cyan-400/50"
          }`}
        >
          <input
            type="text"
            value={draftMessage}
            onChange={(e) => setDraftMessage(e.target.value)}
            placeholder="Say something or tap mic to transcribe..."
            className={`flex-1 bg-transparent text-sm focus:outline-none ${
              isLight
                ? "text-slate-900 placeholder:text-slate-400"
                : "text-slate-100 placeholder:text-slate-500"
            }`}
          />
          <VoiceDictateButton
            className="h-8 w-8 shrink-0"
            onTranscript={(spoken) =>
              setDraftMessage((prev) => (prev ? `${prev} ${spoken}` : spoken))
            }
          />
          <button
            type="submit"
            disabled={submitting || !draftMessage.trim()}
            aria-label="Send message"
            className="inline-flex h-8 w-8 items-center justify-center rounded-full bg-gradient-to-tr from-violet-500 to-cyan-400 text-slate-950 transition hover:brightness-110 disabled:opacity-40"
          >
            <Send className="h-4 w-4" />
          </button>
        </form>

        <div className="mt-3 flex justify-center">
          <Link
            href="/"
            className={`inline-flex items-center gap-1.5 rounded-full px-3 py-1 text-xs font-semibold transition ${
              isLight
                ? "text-slate-500 hover:bg-slate-100 hover:text-slate-900"
                : "text-slate-400 hover:bg-white/[0.06] hover:text-white"
            }`}
          >
            <ArrowLeft className="h-3.5 w-3.5" />
            Back to Shorts Feed
          </Link>
        </div>
      </section>

      <AudioBriefingPlayer
        drops={[drop]}
        open={audioOpen}
        mode="single"
        singleDropId={drop.id}
        autoPlaySignal={autoPlaySignal}
        onClose={() => setAudioOpen(false)}
      />

      <SignInPromptDialog
        open={signInPromptOpen}
        onClose={() => setSignInPromptOpen(false)}
        callbackPath={`/drop/${drop.id}`}
      />
    </div>
  );
}

