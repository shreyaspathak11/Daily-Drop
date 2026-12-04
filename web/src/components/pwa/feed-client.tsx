"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useSession } from "next-auth/react";
import { Headphones, RefreshCw, Volume2 } from "lucide-react";

import { AudioBriefingPlayer } from "@/components/pwa/audio-briefing-player";
import { ShortsNewsCard } from "@/components/pwa/shorts-news-card";
import { usePreferences } from "@/components/settings/preferences-provider";
import type { AudioBriefingMode } from "@/lib/audio-briefing";
import { createBrowserSupabaseClient } from "@/lib/supabase/client";
import type { DropSource, DropWithMeta, ReactionEmoji } from "@/types/database";

interface FeedClientProps {
  initialDrops: DropWithMeta[];
  demoMode: boolean;
}

type CategoryTab = "all" | DropSource;

const CATEGORY_TABS: Array<{ id: CategoryTab; label: string }> = [
  { id: "all", label: "My Feed" },
  { id: "anthropic", label: "Anthropic" },
  { id: "reddit", label: "Reddit" },
  { id: "rss", label: "AI News" },
  { id: "hackernews", label: "HackerNews" },
  { id: "github", label: "GitHub" },
  { id: "arxiv", label: "arXiv" },
  { id: "friend", label: "Community" },
];

export function FeedClient({ initialDrops, demoMode }: FeedClientProps) {
  const router = useRouter();
  const { data: session, status: sessionStatus } = useSession();
  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";
  const [drops, setDrops] = useState<DropWithMeta[]>(initialDrops);
  const [refreshing, setRefreshing] = useState(false);
  const [activeCategory, setActiveCategory] = useState<CategoryTab>("all");
  const [authNotice, setAuthNotice] = useState<string | null>(null);

  // Audio Briefing + Live Transcript state
  const [audioOpen, setAudioOpen] = useState(false);
  const [audioMode, setAudioMode] = useState<AudioBriefingMode>("top5");
  const [singleDropId, setSingleDropId] = useState<string | undefined>(undefined);
  const [autoPlaySignal, setAutoPlaySignal] = useState(0);

  const deckRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    if (demoMode) return;
    const supabase = createBrowserSupabaseClient();
    if (!supabase) return;

    const refresh = async () => {
      const response = await fetch("/api/drops", { cache: "no-store" });
      if (response.ok) {
        const data = (await response.json()) as { drops: DropWithMeta[] };
        setDrops(data.drops);
      }
    };

    const channel = supabase
      .channel("daily-drop-feed")
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "drops" },
        () => void refresh()
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "reactions" },
        () => void refresh()
      )
      .subscribe();

    return () => {
      void supabase.removeChannel(channel);
    };
  }, [demoMode]);

  const filteredDrops = useMemo(() => {
    if (activeCategory === "all") return drops;
    return drops.filter((d) => d.source === activeCategory);
  }, [activeCategory, drops]);

  const handleToggleReaction = async (dropId: string, emoji: ReactionEmoji) => {
    if (sessionStatus !== "loading" && !session?.user) {
      router.push("/login?next=/");
      return;
    }

    setAuthNotice(null);

    setDrops((prev) =>
      prev.map((drop) => {
        if (drop.id !== dropId) return drop;
        return {
          ...drop,
          reactions: drop.reactions.map((r) => {
            if (r.emoji !== emoji) return r;
            const nextReacted = !r.reactedByMe;
            return {
              ...r,
              reactedByMe: nextReacted,
              count: Math.max(0, r.count + (nextReacted ? 1 : -1)),
            };
          }),
        };
      })
    );

    const response = await fetch("/api/reactions", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ dropId, emoji }),
    });

    if (response.status === 401) {
      setDrops(initialDrops);
      router.push("/login?next=/");
      return;
    }

    if (response.ok) {
      const data = (await response.json()) as {
        reactions: DropWithMeta["reactions"];
      };
      setDrops((prev) =>
        prev.map((drop) =>
          drop.id === dropId ? { ...drop, reactions: data.reactions } : drop
        )
      );
    }
  };

  const handleRefreshLatest = async () => {
    setRefreshing(true);
    try {
      const response = await fetch("/api/drops", { cache: "no-store" });
      if (response.ok) {
        const data = (await response.json()) as { drops: DropWithMeta[] };
        setDrops(data.drops);
        deckRef.current?.scrollTo({ top: 0, behavior: "smooth" });
      }
    } finally {
      setRefreshing(false);
    }
  };

  const openAudioBriefing = (
    mode: AudioBriefingMode,
    targetDropId?: string,
    autoPlay = true
  ) => {
    setAudioMode(mode);
    setSingleDropId(targetDropId);
    setAudioOpen(true);
    if (autoPlay) {
      setAutoPlaySignal((n) => n + 1);
    }
  };

  const scrollToDrop = (dropId: string) => {
    const target = deckRef.current?.querySelector(`[data-drop-id="${dropId}"]`);
    target?.scrollIntoView({ behavior: "smooth", block: "start" });
  };

  return (
    <div className="flex h-[calc(100dvh-122px)] flex-col overflow-hidden">
      {/* Clean Sticky Audio & Category Filter Strip */}
      <div
        className={`relative shrink-0 border-b transition-colors ${
          isLight
            ? "border-slate-200 bg-white"
            : isAmoled
            ? "border-white/[0.08] bg-black"
            : "border-white/[0.06] bg-[#090F1E]"
        }`}
      >
        <div className="flex items-center gap-1.5 overflow-x-auto px-3 py-2 pr-8 no-scrollbar">
          <button
            type="button"
            onClick={() => openAudioBriefing("top5", undefined, true)}
            className="cta-gradient inline-flex shrink-0 items-center gap-1.5 rounded-full px-3 py-1.5 text-[11px] font-extrabold text-slate-950 shadow-glow transition hover:brightness-110 active:scale-95"
          >
            <Headphones className="h-3.5 w-3.5" />
            Top 5 Audio
          </button>

          <button
            type="button"
            onClick={() => openAudioBriefing("full", undefined, true)}
            className={`inline-flex shrink-0 items-center gap-1 rounded-full border px-2.5 py-1.5 text-[11px] font-semibold transition ${
              isLight
                ? "border-blue-200 bg-blue-50 text-blue-700 hover:bg-blue-100"
                : "border-cyan-400/35 bg-cyan-500/15 text-cyan-200 hover:bg-cyan-500/25"
            }`}
          >
            <Volume2 className="h-3.5 w-3.5" />
            Full Feed
          </button>

          <button
            type="button"
            disabled={refreshing}
            onClick={() => void handleRefreshLatest()}
            title="Check for newest stories"
            aria-label="Refresh latest news"
            className={`inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full border transition ${
              isLight
                ? "border-slate-200 bg-slate-50 text-slate-600 hover:border-blue-300 hover:text-blue-600"
                : "border-white/12 bg-white/[0.05] text-slate-300 hover:border-cyan-400/40 hover:text-cyan-200"
            }`}
          >
            <RefreshCw
              className={`h-3.5 w-3.5 ${refreshing ? "animate-spin" : ""}`}
            />
          </button>

          <div
            className={`mx-0.5 h-4 w-[1px] shrink-0 ${
              isLight ? "bg-slate-200" : "bg-white/10"
            }`}
          />

          {CATEGORY_TABS.map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => {
                setActiveCategory(tab.id);
                deckRef.current?.scrollTo({ top: 0, behavior: "smooth" });
              }}
              className={`shrink-0 rounded-full px-3 py-1.5 text-[11px] font-semibold transition ${
                activeCategory === tab.id
                  ? "bg-sky-500 text-white shadow-sm"
                  : isLight
                  ? "text-slate-600 hover:bg-slate-100 hover:text-slate-900"
                  : "text-slate-300 hover:bg-white/[0.06] hover:text-white"
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
        {/* Right fade mask so scrolling tabs look polished */}
        <div
          aria-hidden
          className={`pointer-events-none absolute inset-y-0 right-0 w-8 bg-gradient-to-l to-transparent ${
            isLight
              ? "from-white"
              : isAmoled
              ? "from-black"
              : "from-[#090F1E]"
          }`}
        />
      </div>

      {authNotice && (
        <div className="flex shrink-0 items-center justify-between border-b border-cyan-400/25 bg-cyan-500/10 px-3.5 py-2 text-xs text-cyan-100">
          <span>{authNotice}</span>
          <Link
            href="/login"
            className="ml-2 shrink-0 rounded-full bg-cyan-400 px-3 py-0.5 font-semibold text-slate-950"
          >
            Sign In
          </Link>
        </div>
      )}

      {/* Vertical Full-Screen Snap-Scroll Shorts Deck */}
      {filteredDrops.length === 0 ? (
        <div className="flex flex-1 flex-col items-center justify-center px-6 text-center">
          <p className="text-sm font-semibold text-slate-200">
            No published stories in this category yet.
          </p>
          <p className="mt-1 text-xs text-slate-400">
            Switch to My Feed or publish new drafts from the Admin Control
            Center.
          </p>
          {activeCategory !== "all" && (
            <button
              type="button"
              onClick={() => setActiveCategory("all")}
              className="mt-4 rounded-full bg-cyan-400 px-4 py-1.5 text-xs font-bold text-slate-950"
            >
              Back to My Feed
            </button>
          )}
        </div>
      ) : (
        <div
          ref={deckRef}
          className="flex-1 snap-y snap-mandatory overflow-y-scroll scroll-smooth"
        >
          {filteredDrops.map((drop, index) => (
            <ShortsNewsCard
              key={drop.id}
              drop={drop}
              index={index}
              total={filteredDrops.length}
              onToggleReaction={handleToggleReaction}
              onListenStory={(id) => openAudioBriefing("single", id, true)}
              onOpenTranscript={(id) => openAudioBriefing("single", id, false)}
            />
          ))}
        </div>
      )}

      {/* Top 5 / Full Feed / Single Story Audio Briefing + Live Synchronized Transcript */}
      <AudioBriefingPlayer
        drops={drops}
        open={audioOpen}
        mode={audioMode}
        singleDropId={singleDropId}
        autoPlaySignal={autoPlaySignal}
        onModeChange={(nextMode) => setAudioMode(nextMode)}
        onClose={() => setAudioOpen(false)}
        onJumpToDrop={(dropId) => {
          setActiveCategory("all");
          scrollToDrop(dropId);
        }}
      />
    </div>
  );
}
