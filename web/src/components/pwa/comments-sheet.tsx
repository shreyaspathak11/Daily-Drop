"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { useSession } from "next-auth/react";
import { Heart, Loader2, MessageSquare, Send, X } from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";
import { formatRelativeTime } from "@/lib/format";
import type { CommentWithProfile, DropWithMeta } from "@/types/database";

interface CommentsSheetProps {
  drop: DropWithMeta | null;
  onClose: () => void;
  onCommentAdded: (dropId: string) => void;
}

interface CommentsPageResponse {
  comments: CommentWithProfile[];
  hasMore: boolean;
  nextOffset: number;
  totalCount: number;
}

const PAGE_SIZE = 10;

function stripManualAtHandles(raw: string): string {
  return raw
    .replace(/(^|\s)@[\w.-]{1,40}\b/g, "$1")
    .replace(/\s+/g, " ")
    .trim();
}

export function CommentsSheet({
  drop,
  onClose,
  onCommentAdded,
}: CommentsSheetProps) {
  const router = useRouter();
  const { data: session, status: sessionStatus } = useSession();
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";

  const [comments, setComments] = useState<CommentWithProfile[]>([]);
  const [loading, setLoading] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);
  const [hasMore, setHasMore] = useState(false);
  const [nextOffset, setNextOffset] = useState(0);
  const [totalCount, setTotalCount] = useState(0);
  const [draft, setDraft] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [replyingTo, setReplyingTo] = useState<{
    commentId: string;
    authorName: string;
  } | null>(null);

  const inputRef = useRef<HTMLInputElement | null>(null);
  const listEndRef = useRef<HTMLDivElement | null>(null);

  const loadComments = useCallback(
    async (dropId: string, offset = 0, append = false) => {
      if (append) {
        setLoadingMore(true);
      } else {
        setLoading(true);
      }
      try {
        const response = await fetch(
          `/api/comments?dropId=${encodeURIComponent(
            dropId
          )}&limit=${PAGE_SIZE}&offset=${offset}`,
          { cache: "no-store" }
        );
        if (!response.ok) return;
        const data = (await response.json()) as CommentsPageResponse;
        setComments((prev) => {
          if (!append) return data.comments;
          const seen = new Set(prev.map((c) => c.id));
          return [...prev, ...data.comments.filter((c) => !seen.has(c.id))];
        });
        setHasMore(data.hasMore);
        setNextOffset(data.nextOffset);
        setTotalCount(data.totalCount);
      } finally {
        setLoading(false);
        setLoadingMore(false);
      }
    },
    []
  );

  useEffect(() => {
    if (!drop) {
      setComments([]);
      setDraft("");
      setReplyingTo(null);
      setHasMore(false);
      setNextOffset(0);
      setTotalCount(0);
      return;
    }
    setTotalCount(drop.comment_count);
    void loadComments(drop.id, 0, false);
  }, [drop, loadComments]);

  // Organize into top-level comments + flat 1-level replies underneath (like Instagram)
  const threadedComments = useMemo(() => {
    const roots: CommentWithProfile[] = [];
    const repliesByParent = new Map<string, CommentWithProfile[]>();

    for (const c of comments) {
      if (c.parent_id) {
        const list = repliesByParent.get(c.parent_id) ?? [];
        list.push(c);
        repliesByParent.set(c.parent_id, list);
      } else {
        roots.push(c);
      }
    }

    const rootIds = new Set(roots.map((r) => r.id));
    for (const c of comments) {
      if (c.parent_id && !rootIds.has(c.parent_id)) {
        roots.push(c);
      }
    }

    return roots.map((root) => ({
      root,
      replies: repliesByParent.get(root.id) ?? [],
    }));
  }, [comments]);

  const handleToggleLike = async (commentId: string) => {
    if (sessionStatus !== "loading" && !session?.user) {
      router.push("/login?next=/");
      return;
    }

    setComments((prev) =>
      prev.map((c) =>
        c.id === commentId
          ? {
              ...c,
              liked_by_me: !c.liked_by_me,
              like_count: Math.max(0, c.like_count + (c.liked_by_me ? -1 : 1)),
            }
          : c
      )
    );

    try {
      const response = await fetch("/api/comments/like", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ commentId }),
      });
      if (response.status === 401) {
        router.push("/login?next=/");
        return;
      }
      if (response.ok) {
        const data = (await response.json()) as {
          like_count: number;
          liked_by_me: boolean;
        };
        setComments((prev) =>
          prev.map((c) =>
            c.id === commentId
              ? {
                  ...c,
                  like_count: data.like_count,
                  liked_by_me: data.liked_by_me,
                }
              : c
          )
        );
      }
    } catch {
      // Keep optimistic state on transient error
    }
  };

  const handleStartReply = (comment: CommentWithProfile) => {
    setReplyingTo({
      commentId: comment.id,
      authorName: comment.profile.display_name,
    });
    inputRef.current?.focus();
  };

  const handleSubmit = async (event: React.FormEvent) => {
    event.preventDefault();
    if (!drop || submitting) return;

    if (sessionStatus !== "loading" && !session?.user) {
      router.push("/login?next=/");
      return;
    }

    const cleaned = stripManualAtHandles(draft);
    if (!cleaned) return;

    setSubmitting(true);
    try {
      const response = await fetch("/api/comments", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          dropId: drop.id,
          content: cleaned,
          parentId: replyingTo?.commentId ?? null,
        }),
      });

      if (response.status === 401) {
        router.push("/login?next=/");
        return;
      }

      if (response.ok) {
        const data = (await response.json()) as { comment: CommentWithProfile };
        setComments((prev) =>
          prev.some((c) => c.id === data.comment.id)
            ? prev
            : [...prev, data.comment]
        );
        setTotalCount((n) => n + 1);
        onCommentAdded(drop.id);
        setDraft("");
        setReplyingTo(null);
        setTimeout(() => {
          listEndRef.current?.scrollIntoView({ behavior: "smooth" });
        }, 60);
      }
    } finally {
      setSubmitting(false);
    }
  };

  if (!drop) return null;

  const sheetBg = isLight
    ? "bg-white text-slate-900 border-slate-200"
    : isAmoled
    ? "bg-[#05070B] text-slate-100 border-white/10"
    : "bg-[#0D1528] text-slate-100 border-white/10";

  const renderCommentRow = (
    comment: CommentWithProfile,
    index: number,
    isReply: boolean
  ) => {
    const initial = (comment.profile.display_name || "M")
      .charAt(0)
      .toUpperCase();

    return (
      <div
        key={comment.id}
        style={{ animationDelay: `${Math.min(index, 12) * 45}ms` }}
        className={`animate-dd-fade-up flex items-start gap-2.5 ${
          isReply ? "ml-9 mt-2.5" : "mt-3.5 first:mt-0"
        }`}
      >
        {comment.profile.avatar_url ? (
          <img
            src={comment.profile.avatar_url}
            alt={comment.profile.display_name}
            className={`shrink-0 rounded-full object-cover ${
              isReply ? "h-7 w-7" : "h-8 w-8"
            }`}
          />
        ) : (
          <div
            className={`flex shrink-0 items-center justify-center rounded-full font-bold ${
              isReply ? "h-7 w-7 text-[11px]" : "h-8 w-8 text-xs"
            } ${
              isLight
                ? "bg-indigo-100 text-indigo-700"
                : "bg-sky-500/20 text-sky-300"
            }`}
          >
            {initial}
          </div>
        )}

        <div className="min-w-0 flex-1">
          <div className="flex items-baseline gap-2">
            <span
              className={`truncate text-xs font-bold ${
                isLight ? "text-slate-900" : "text-white"
              }`}
            >
              {comment.profile.display_name}
            </span>
            <span
              className={`shrink-0 text-[10.5px] ${
                isLight ? "text-slate-400" : "text-slate-500"
              }`}
            >
              {formatRelativeTime(comment.created_at)}
            </span>
          </div>

          <p
            className={`mt-0.5 break-words text-[13.5px] leading-[1.45] ${
              isLight ? "text-slate-700" : "text-slate-200"
            }`}
          >
            {comment.reply_to_name && (
              <span
                className={`mr-1.5 inline-block font-semibold ${
                  isLight ? "text-indigo-600" : "text-sky-400"
                }`}
              >
                @{comment.reply_to_name}
              </span>
            )}
            {comment.content}
          </p>

          <div className="mt-1 flex items-center gap-3">
            <button
              type="button"
              onClick={() => handleStartReply(comment)}
              className={`text-[11px] font-semibold transition ${
                isLight
                  ? "text-slate-500 hover:text-indigo-600"
                  : "text-slate-400 hover:text-sky-300"
              }`}
            >
              Reply
            </button>
          </div>
        </div>

        <button
          type="button"
          onClick={() => void handleToggleLike(comment.id)}
          aria-label={comment.liked_by_me ? "Unlike comment" : "Like comment"}
          className="flex shrink-0 flex-col items-center gap-0.5 px-1 py-0.5 transition active:scale-90"
        >
          <Heart
            className={`h-4 w-4 transition ${
              comment.liked_by_me
                ? "fill-rose-500 text-rose-500"
                : isLight
                ? "text-slate-400 hover:text-slate-600"
                : "text-slate-500 hover:text-slate-300"
            }`}
          />
          {comment.like_count > 0 && (
            <span
              className={`text-[10px] font-semibold tabular-nums ${
                comment.liked_by_me
                  ? "text-rose-500"
                  : isLight
                  ? "text-slate-400"
                  : "text-slate-500"
              }`}
            >
              {comment.like_count}
            </span>
          )}
        </button>
      </div>
    );
  };

  let staggerIdx = 0;

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-black/55 backdrop-blur-[2px]"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label="Comments"
        onClick={(e) => e.stopPropagation()}
        className={`animate-dd-fade-up flex h-[74dvh] max-h-[620px] w-full max-w-[440px] flex-col rounded-t-[26px] border-t shadow-2xl ${sheetBg}`}
        style={{ paddingBottom: "env(safe-area-inset-bottom, 0px)" }}
      >
        {/* Drag handle & header */}
        <div
          className={`flex shrink-0 flex-col items-center border-b px-4 pb-3 pt-2.5 ${
            isLight ? "border-slate-100" : "border-white/[0.07]"
          }`}
        >
          <span
            className={`mb-2.5 h-1 w-10 rounded-full ${
              isLight ? "bg-slate-300" : "bg-white/20"
            }`}
          />
          <div className="flex w-full items-center justify-between">
            <div className="flex items-center gap-2">
              <h3 className="text-sm font-extrabold tracking-tight">
                Comments
              </h3>
              {totalCount > 0 && (
                <span
                  className={`rounded-full px-2 py-0.5 text-[11px] font-bold tabular-nums ${
                    isLight
                      ? "bg-slate-100 text-slate-600"
                      : "bg-white/10 text-slate-300"
                  }`}
                >
                  {totalCount}
                </span>
              )}
            </div>
            <button
              type="button"
              onClick={onClose}
              aria-label="Close comments"
              className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
                isLight
                  ? "bg-slate-100 text-slate-600 hover:bg-slate-200"
                  : "bg-white/10 text-slate-300 hover:bg-white/15"
              }`}
            >
              <X className="h-4 w-4" />
            </button>
          </div>
          <p
            className={`mt-1 w-full truncate text-[11.5px] ${
              isLight ? "text-slate-500" : "text-slate-400"
            }`}
          >
            {drop.title}
          </p>
        </div>

        {/* Comments stream (staggered one-by-one fade-in) */}
        <div className="flex-1 overflow-y-auto px-4 py-3.5 no-scrollbar">
          {loading ? (
            <div className="space-y-4">
              {[0, 1, 2].map((skeleton) => (
                <div key={skeleton} className="flex animate-pulse gap-2.5">
                  <div
                    className={`h-8 w-8 shrink-0 rounded-full ${
                      isLight ? "bg-slate-200" : "bg-white/10"
                    }`}
                  />
                  <div className="flex-1 space-y-2 pt-0.5">
                    <div
                      className={`h-3 w-28 rounded ${
                        isLight ? "bg-slate-200" : "bg-white/10"
                      }`}
                    />
                    <div
                      className={`h-3 w-4/5 rounded ${
                        isLight ? "bg-slate-100" : "bg-white/[0.06]"
                      }`}
                    />
                  </div>
                </div>
              ))}
            </div>
          ) : threadedComments.length === 0 ? (
            <div className="flex h-full flex-col items-center justify-center py-10 text-center">
              <div
                className={`flex h-11 w-11 items-center justify-center rounded-full ${
                  isLight
                    ? "bg-slate-100 text-slate-400"
                    : "bg-white/[0.06] text-slate-400"
                }`}
              >
                <MessageSquare className="h-5 w-5" />
              </div>
              <p className="mt-3 text-sm font-bold">No comments yet</p>
              <p
                className={`mt-1 text-xs ${
                  isLight ? "text-slate-500" : "text-slate-400"
                }`}
              >
                Be the first to share your take.
              </p>
            </div>
          ) : (
            <div>
              {threadedComments.map(({ root, replies }) => (
                <div key={root.id} className="mb-3.5 last:mb-0">
                  {renderCommentRow(root, staggerIdx++, false)}
                  {replies.map((reply) =>
                    renderCommentRow(reply, staggerIdx++, true)
                  )}
                </div>
              ))}

              {hasMore && (
                <div className="mt-4 flex justify-center">
                  <button
                    type="button"
                    disabled={loadingMore}
                    onClick={() => void loadComments(drop.id, nextOffset, true)}
                    className={`inline-flex items-center gap-1.5 rounded-full border px-4 py-1.5 text-xs font-semibold transition ${
                      isLight
                        ? "border-slate-200 bg-slate-50 text-slate-700 hover:bg-slate-100"
                        : "border-white/10 bg-white/[0.05] text-slate-200 hover:bg-white/10"
                    }`}
                  >
                    {loadingMore && <Loader2 className="h-3 w-3 animate-spin" />}
                    Load more comments
                  </button>
                </div>
              )}
              <div ref={listEndRef} />
            </div>
          )}
        </div>

        {/* Reply banner + Input bar */}
        <div
          className={`shrink-0 border-t px-4 py-2.5 ${
            isLight ? "border-slate-100" : "border-white/[0.07]"
          }`}
        >
          {replyingTo && (
            <div
              className={`mb-2 flex items-center justify-between rounded-xl px-3 py-1.5 text-xs ${
                isLight
                  ? "bg-indigo-50 text-indigo-700"
                  : "bg-sky-500/15 text-sky-200"
              }`}
            >
              <span className="truncate font-semibold">
                Replying to @{replyingTo.authorName}
              </span>
              <button
                type="button"
                onClick={() => setReplyingTo(null)}
                aria-label="Cancel reply"
                className="ml-2 rounded-full p-0.5 hover:bg-black/10"
              >
                <X className="h-3.5 w-3.5" />
              </button>
            </div>
          )}

          <form onSubmit={handleSubmit} className="flex items-center gap-2">
            <input
              ref={inputRef}
              type="text"
              value={draft}
              onChange={(e) => setDraft(e.target.value)}
              placeholder={
                replyingTo
                  ? `Reply to ${replyingTo.authorName}...`
                  : "Add a comment..."
              }
              maxLength={400}
              className={`flex-1 rounded-full border px-4 py-2.5 text-xs outline-none transition ${
                isLight
                  ? "border-slate-200 bg-slate-50 text-slate-900 placeholder:text-slate-400 focus:border-indigo-400 focus:bg-white"
                  : isAmoled
                  ? "border-white/12 bg-zinc-950 text-white placeholder:text-slate-500 focus:border-sky-400/60"
                  : "border-white/10 bg-[#0A1122] text-white placeholder:text-slate-500 focus:border-sky-400/60"
              }`}
            />
            <button
              type="submit"
              disabled={submitting || !draft.trim()}
              aria-label="Post comment"
              className={`flex h-9 w-9 shrink-0 items-center justify-center rounded-full transition active:scale-90 disabled:opacity-40 ${
                isLight
                  ? "bg-indigo-600 text-white hover:bg-indigo-700"
                  : "bg-sky-400 text-slate-950 hover:bg-sky-300"
              }`}
            >
              {submitting ? (
                <Loader2 className="h-4 w-4 animate-spin" />
              ) : (
                <Send className="h-4 w-4" />
              )}
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
