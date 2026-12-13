"use client";

import { useState } from "react";
import {
  CheckSquare,
  ExternalLink,
  Filter,
  Loader2,
  Sparkles,
  Square,
  X,
} from "lucide-react";

import type { DropWithMeta } from "@/types/database";

export interface EditorialDecisionPreview {
  id: string;
  keep: boolean;
  rejection_type: "none" | "duplicate" | "unnecessary" | "mixed_info";
  reason: string;
  drop?: DropWithMeta;
}

interface EditorialFilterReviewModalProps {
  open: boolean;
  decisions: EditorialDecisionPreview[];
  totalEvaluated: number;
  applying: boolean;
  rewritingId: string | null;
  onClose: () => void;
  onRewriteInstead: (drop: DropWithMeta) => Promise<void>;
  onConfirmRemove: (
    selectedIds: string[],
    suggestions: Record<string, string>
  ) => Promise<void>;
}

const REJECTION_BADGE: Record<
  Exclude<EditorialDecisionPreview["rejection_type"], "none">,
  { label: string; className: string }
> = {
  duplicate: {
    label: "DUPLICATE",
    className: "border-amber-400/35 bg-amber-500/15 text-amber-300",
  },
  mixed_info: {
    label: "MIXED / TOP-10 / UNREADABLE",
    className: "border-rose-400/35 bg-rose-500/15 text-rose-300",
  },
  unnecessary: {
    label: "LOW SIGNAL / NOISE",
    className: "border-slate-400/35 bg-slate-500/15 text-slate-300",
  },
};

export function EditorialFilterReviewModal({
  open,
  decisions,
  totalEvaluated,
  applying,
  rewritingId,
  onClose,
  onRewriteInstead,
  onConfirmRemove,
}: EditorialFilterReviewModalProps) {
  const flagged = decisions.filter((d) => !d.keep);
  const [selectedIds, setSelectedIds] = useState<Set<string>>(
    () => new Set(flagged.map((d) => d.id))
  );
  const [suggestions, setSuggestions] = useState<Record<string, string>>({});

  if (!open) return null;

  const toggleId = (id: string) => {
    setSelectedIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) {
        next.delete(id);
      } else {
        next.add(id);
      }
      return next;
    });
  };

  const selectAll = () => setSelectedIds(new Set(flagged.map((d) => d.id)));
  const clearAll = () => setSelectedIds(new Set());

  return (
    <div
      role="dialog"
      aria-modal="true"
      aria-label="Review AI Editorial Filter Suggestions"
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4 backdrop-blur-sm"
    >
      <div className="flex max-h-[88vh] w-full max-w-3xl flex-col overflow-hidden rounded-3xl border border-violet-400/35 bg-[#0F172A] text-slate-100 shadow-2xl">
        {/* Header */}
        <div className="flex items-start justify-between gap-3 border-b border-white/[0.08] px-6 py-4">
          <div>
            <p className="flex items-center gap-1.5 font-mono text-[10.5px] font-bold uppercase tracking-wider text-violet-300">
              <Filter className="h-3.5 w-3.5" />
              Human-in-the-Loop Editorial Review
            </p>
            <h2 className="mt-1 text-base font-bold text-white">
              AI flagged {flagged.length} of {totalEvaluated} pending stories
            </h2>
            <p className="mt-0.5 text-xs text-slate-400">
              Uncheck any story you want to keep, add a note/suggestion, or click
              AI Rewrite. Checked items are archived as rejected (never deleted
              from DB).
            </p>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close review modal"
            className="rounded-full border border-white/10 p-1.5 text-slate-400 hover:bg-white/10 hover:text-white"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {/* Selection Toolbar */}
        {flagged.length > 0 && (
          <div className="flex items-center justify-between border-b border-white/[0.06] bg-[#131C31]/70 px-6 py-2.5 text-xs">
            <span className="text-slate-300">
              <strong className="text-white">{selectedIds.size}</strong> selected
              to filter out ·{" "}
              <strong className="text-emerald-300">
                {flagged.length - selectedIds.size}
              </strong>{" "}
              kept by you
            </span>
            <div className="flex items-center gap-3">
              <button
                type="button"
                onClick={selectAll}
                className="font-semibold text-cyan-300 hover:underline"
              >
                Select All
              </button>
              <button
                type="button"
                onClick={clearAll}
                className="font-semibold text-slate-400 hover:text-white"
              >
                Keep All
              </button>
            </div>
          </div>
        )}

        {/* Flagged Story Cards */}
        <div className="flex-1 space-y-3 overflow-y-auto px-6 py-4">
          {flagged.length === 0 ? (
            <div className="py-12 text-center">
              <p className="text-sm font-semibold text-emerald-300">
                All {totalEvaluated} pending stories passed deduplication and
                readability checks!
              </p>
              <p className="mt-1 text-xs text-slate-400">
                No duplicates, top-10 listicles, or unreadable stories were found.
              </p>
            </div>
          ) : (
            flagged.map((item) => {
              const checked = selectedIds.has(item.id);
              const badge =
                item.rejection_type !== "none"
                  ? REJECTION_BADGE[item.rejection_type]
                  : REJECTION_BADGE.unnecessary;

              return (
                <div
                  key={item.id}
                  className={`rounded-2xl border p-4 transition ${
                    checked
                      ? "border-rose-400/35 bg-rose-500/[0.06]"
                      : "border-emerald-400/35 bg-emerald-500/[0.06]"
                  }`}
                >
                  <div className="flex items-start gap-3">
                    <button
                      type="button"
                      onClick={() => toggleId(item.id)}
                      aria-label={checked ? "Keep story" : "Filter out story"}
                      className="mt-0.5 shrink-0 text-slate-200 hover:text-white"
                    >
                      {checked ? (
                        <CheckSquare className="h-5 w-5 text-rose-400" />
                      ) : (
                        <Square className="h-5 w-5 text-emerald-400" />
                      )}
                    </button>

                    <div className="min-w-0 flex-1">
                      <div className="flex flex-wrap items-center gap-2">
                        <span
                          className={`rounded-full border px-2 py-0.5 font-mono text-[10px] font-bold ${badge.className}`}
                        >
                          {badge.label}
                        </span>
                        {item.drop && (
                          <span className="rounded bg-white/[0.07] px-2 py-0.5 font-mono text-[10px] uppercase text-cyan-300">
                            {item.drop.source === "friend"
                              ? "USER POST"
                              : item.drop.source === "rss"
                              ? "AI NEWS"
                              : item.drop.source}
                          </span>
                        )}
                        <span className="font-mono text-[10px] text-slate-400">
                          {checked ? "Will filter out" : "Kept by admin"}
                        </span>
                      </div>

                      <p className="mt-1.5 text-sm font-semibold text-white">
                        {item.drop?.title ?? `Story ${item.id}`}
                      </p>

                      <p className="mt-1 text-xs leading-relaxed text-amber-200/90">
                        <strong>AI Reason:</strong>{" "}
                        {item.reason || "Flagged by editorial quality filter."}
                      </p>

                      <div className="mt-3 flex flex-wrap items-center gap-2">
                        <input
                          type="text"
                          value={suggestions[item.id] ?? ""}
                          onChange={(e) =>
                            setSuggestions((prev) => ({
                              ...prev,
                              [item.id]: e.target.value,
                            }))
                          }
                          placeholder="Optional note or suggestion (e.g., keep & tighten headline)..."
                          className="min-w-[200px] flex-1 rounded-xl border border-white/10 bg-[#0B1120] px-3 py-1.5 text-xs text-slate-100 placeholder:text-slate-500 focus:border-cyan-400/50 focus:outline-none"
                        />

                        {item.drop && (
                          <>
                            <button
                              type="button"
                              disabled={rewritingId === item.drop.id}
                              onClick={() => {
                                setSelectedIds((prev) => {
                                  const next = new Set(prev);
                                  next.delete(item.id);
                                  return next;
                                });
                                void onRewriteInstead(item.drop!);
                              }}
                              className="inline-flex items-center gap-1 rounded-xl border border-violet-400/40 bg-violet-500/15 px-3 py-1.5 text-[11px] font-semibold text-violet-200 hover:bg-violet-500/25 disabled:opacity-50"
                            >
                              {rewritingId === item.drop.id ? (
                                <Loader2 className="h-3 w-3 animate-spin" />
                              ) : (
                                <Sparkles className="h-3 w-3" />
                              )}
                              Keep &amp; AI Rewrite
                            </button>

                            <a
                              href={item.drop.url}
                              target="_blank"
                              rel="noopener noreferrer"
                              className="inline-flex items-center gap-1 rounded-xl border border-white/10 bg-white/[0.04] px-2.5 py-1.5 text-[11px] text-slate-300 hover:text-white"
                            >
                              Source
                              <ExternalLink className="h-3 w-3" />
                            </a>
                          </>
                        )}
                      </div>
                    </div>
                  </div>
                </div>
              );
            })
          )}
        </div>

        {/* Footer */}
        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-white/[0.08] bg-[#0B1120]/90 px-6 py-4">
          <button
            type="button"
            onClick={onClose}
            className="rounded-full border border-white/15 px-4 py-2 text-xs font-semibold text-slate-300 hover:text-white"
          >
            Cancel
          </button>

          {flagged.length > 0 && (
            <button
              type="button"
              disabled={applying || selectedIds.size === 0}
              onClick={() =>
                void onConfirmRemove(Array.from(selectedIds), suggestions)
              }
              className="inline-flex items-center gap-2 rounded-full bg-rose-500 px-5 py-2 text-xs font-extrabold text-white transition hover:bg-rose-400 disabled:opacity-45"
            >
              {applying && <Loader2 className="h-3.5 w-3.5 animate-spin" />}
              Filter Out {selectedIds.size}{" "}
              {selectedIds.size === 1 ? "Story" : "Stories"}
            </button>
          )}
        </div>
      </div>
    </div>
  );
}
