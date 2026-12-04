"use client";

import Link from "next/link";
import { MessageSquare, Sparkles, User } from "lucide-react";

import type { DropWithMeta, ReactionEmoji } from "@/types/database";

interface DropCardProps {
  drop: DropWithMeta;
  onToggleReaction: (dropId: string, emoji: ReactionEmoji) => void;
  isFeatured?: boolean;
}

function getDomainLabel(url: string): string {
  try {
    return new URL(url).hostname.replace(/^www\./, "");
  } catch {
    return "";
  }
}

export function DropCard({
  drop,
  onToggleReaction,
  isFeatured = false,
}: DropCardProps) {
  const visibleReactions = drop.reactions.filter(
    (r) => r.count > 0 || r.emoji === "🔥" || r.emoji === "🚀" || r.emoji === "🤯"
  );
  const domain = getDomainLabel(drop.url);

  return (
    <article
      className={`rounded-2xl p-4 transition ${
        isFeatured ? "card-glow-border" : "card-surface hover:border-white/15"
      }`}
    >
      {/* Source / Submitter pill */}
      <div className="mb-2.5 flex items-center justify-between gap-2">
        <span className="truncate font-mono text-[10px] uppercase tracking-wider text-slate-400">
          {drop.source === "friend" ? "COMMUNITY PICK" : drop.source}
          {domain ? ` · ${domain}` : ""}
        </span>

        {drop.submitter ? (
          <span className="inline-flex items-center gap-1.5 rounded-full bg-gradient-to-r from-violet-600/85 to-cyan-500/80 px-2.5 py-0.5 text-[11px] font-semibold text-white shadow-sm">
            <span>Shared by {drop.submitter.display_name}</span>
            <User className="h-3 w-3" />
          </span>
        ) : (
          <span className="inline-flex items-center gap-1 rounded-full border border-cyan-400/30 bg-cyan-500/15 px-2.5 py-0.5 text-[11px] font-semibold text-cyan-300">
            <Sparkles className="h-3 w-3" />
            <span>AI Curated</span>
          </span>
        )}
      </div>

      {/* Title */}
      <Link href={`/drop/${drop.id}`} className="group block">
        <h2 className="text-[19px] font-bold leading-snug tracking-tight text-white transition group-hover:text-cyan-300">
          {drop.title}
        </h2>
      </Link>

      {/* Tags */}
      {drop.tags.length > 0 && (
        <div className="mt-2.5 flex flex-wrap gap-1.5">
          {drop.tags.slice(0, 3).map((tag) => (
            <span
              key={tag}
              className="rounded-md border border-cyan-400/20 bg-[#1B2845] px-2 py-0.5 font-mono text-[11px] font-medium text-cyan-300"
            >
              #{tag}
            </span>
          ))}
        </div>
      )}

      {/* 3 crisp bullets + optional squad note quote */}
      <ul className="mt-3 space-y-1.5 text-[13.5px] leading-relaxed text-slate-300">
        {drop.summary_bullets.slice(0, 3).map((bullet, index) => (
          <li key={index} className="flex items-start gap-2">
            <span className="mt-2 h-1 w-1 shrink-0 rounded-full bg-cyan-400" />
            <span>{bullet}</span>
          </li>
        ))}
      </ul>

      {drop.squad_note && (
        <p className="mt-2.5 border-l-2 border-violet-400/60 pl-2.5 text-[13px] italic text-slate-300/90">
          &ldquo;{drop.squad_note}&rdquo;
        </p>
      )}

      {/* Footer: 1-tap reaction pills & comments button */}
      <div className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-white/[0.06] pt-3">
        <div className="flex flex-wrap items-center gap-1.5">
          {visibleReactions.map((reaction) => (
            <button
              key={reaction.emoji}
              type="button"
              onClick={() => onToggleReaction(drop.id, reaction.emoji)}
              className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-xs font-semibold transition active:scale-95 ${
                reaction.reactedByMe
                  ? "border-cyan-400/50 bg-cyan-500/20 text-white shadow-[0_0_12px_rgba(56,189,248,0.2)]"
                  : "border-white/[0.08] bg-white/[0.04] text-slate-300 hover:border-white/20 hover:bg-white/[0.08]"
              }`}
            >
              <span>{reaction.emoji}</span>
              <span className="font-mono text-[11px]">{reaction.count}</span>
            </button>
          ))}
        </div>

        <Link
          href={`/drop/${drop.id}`}
          className="inline-flex items-center gap-1.5 rounded-full border border-white/[0.1] bg-white/[0.04] px-3 py-1 text-xs font-medium text-slate-200 transition hover:border-cyan-400/40 hover:bg-cyan-500/10 hover:text-cyan-200"
        >
          <MessageSquare className="h-3.5 w-3.5 text-slate-400" />
          <span>
            {drop.comment_count}{" "}
            {drop.comment_count === 1 ? "comment" : "comments"}
          </span>
        </Link>
      </div>
    </article>
  );
}

