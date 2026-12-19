"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import {
  Archive,
  ArrowDown,
  ArrowUp,
  ArrowUpToLine,
  BarChart3,
  Bot,
  CalendarDays,
  Check,
  ChevronDown,
  ChevronUp,
  Clock,
  Edit3,
  ExternalLink,
  Filter,
  Flame,
  Inbox,
  Loader2,
  Lock,
  MessageSquare,
  Newspaper,
  Radio,
  Save,
  Smartphone,
  Sparkles,
  Terminal,
  Trash2,
  Users,
  X,
  Zap,
} from "lucide-react";

import { ActivityChart } from "@/components/admin/activity-chart";
import { groupDropsByDay } from "@/components/admin/admin-date-grouping";
import {
  EditorialFilterReviewModal,
  type EditorialDecisionPreview,
} from "@/components/admin/editorial-filter-review-modal";
import { ScheduleSettingsCard } from "@/components/admin/schedule-settings-card";
import {
  formatAdminDate,
  formatRelativeTime,
  getNextScheduledPublishInfo,
} from "@/lib/format";
import { getPriorityPreset, PRIORITY_PRESETS } from "@/lib/priority";
import { createBrowserSupabaseClient } from "@/lib/supabase/client";
import type {
  AdminOverviewData,
  AgentName,
  AgentStatus,
  DropWithMeta,
} from "@/types/database";

type WorkspaceTab = "curate" | "fetch" | "live" | "analytics";
type QueueTab = "unposted" | "drafts" | "submissions";

interface AdminDashboardClientProps {
  initialData: AdminOverviewData;
}

const AGENT_DIRECTORY: Array<{
  key: Exclude<AgentName, "all">;
  label: string;
  description: string;
  badgeText: string;
  badgeColor: string;
}> = [
  {
    key: "anthropic",
    label: "Anthropic Watch",
    description: "Official Anthropic newsroom & engineering blog posts.",
    badgeText: "A\\",
    badgeColor: "bg-amber-500/20 text-amber-300 border-amber-400/30",
  },
  {
    key: "reddit",
    label: "Reddit AI Radar",
    description: "r/LocalLLaMA, r/MachineLearning, r/ClaudeAI, r/OpenAI & r/programming.",
    badgeText: "r/",
    badgeColor: "bg-orange-600/25 text-orange-300 border-orange-500/35",
  },
  {
    key: "tech_feeds",
    label: "AI Labs & Press",
    description: "OpenAI, DeepMind, Hugging Face, TechCrunch, The Verge, India AI & MIT.",
    badgeText: "AI",
    badgeColor: "bg-cyan-500/20 text-cyan-300 border-cyan-400/30",
  },
  {
    key: "web_news",
    label: "Global Web News",
    description: "Wired AI, Ars Technica & breaking global + Indian AI press.",
    badgeText: "GL",
    badgeColor: "bg-indigo-500/25 text-indigo-300 border-indigo-400/35",
  },
  {
    key: "hackernews",
    label: "HackerNews Crawler",
    description: "Top & best engineering stories from Hacker News front page.",
    badgeText: "Y",
    badgeColor: "bg-orange-500/20 text-orange-400 border-orange-400/30",
  },
  {
    key: "gitradar",
    label: "GitRadar (GitHub)",
    description: "Fast-rising open-source AI, agent, and developer repositories.",
    badgeText: "GH",
    badgeColor: "bg-slate-500/25 text-slate-200 border-white/20",
  },
  {
    key: "arxiv",
    label: "ArXiv Papers",
    description: "Latest cs.AI, cs.LG, and cs.SE research papers with plain-English takeaways.",
    badgeText: "X",
    badgeColor: "bg-rose-500/20 text-rose-400 border-rose-400/30",
  },
];

function cleanBullet(text: string): string {
  return text
    .trim()
    .replace(/^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i, "")
    .trim();
}

function getDomain(url: string): string {
  try {
    return new URL(url).hostname.replace(/^www\./, "");
  } catch {
    return "source";
  }
}

export function AdminDashboardClient({
  initialData,
}: AdminDashboardClientProps) {
  const [data, setData] = useState<AdminOverviewData>(initialData);
  const [activeTab, setActiveTab] = useState<WorkspaceTab>("curate");
  const [queueTab, setQueueTab] = useState<QueueTab>(
    initialData.unpostedDrops.length > 0 ? "unposted" : "drafts"
  );
  const [sourceFilter, setSourceFilter] = useState<string>("all");
  const [postedFilter, setPostedFilter] = useState<"all" | "server" | "user">(
    "all"
  );
  const [showConsole, setShowConsole] = useState(false);

  const [reviewModalOpen, setReviewModalOpen] = useState(false);
  const [reviewDecisions, setReviewDecisions] = useState<
    EditorialDecisionPreview[]
  >([]);
  const [reviewTotalEvaluated, setReviewTotalEvaluated] = useState(0);
  const [applyingFilterIds, setApplyingFilterIds] = useState(false);

  const [selectedId, setSelectedId] = useState<string | null>(
    initialData.unpostedDrops[0]?.id ??
      initialData.drafts[0]?.id ??
      initialData.friendSubmissions[0]?.id ??
      null
  );
  const [isEditing, setIsEditing] = useState(false);
  const [editTitle, setEditTitle] = useState("");
  const [editBullets, setEditBullets] = useState<string[]>(["", "", ""]);
  const [editImageUrl, setEditImageUrl] = useState("");
  const [editPriority, setEditPriority] = useState<number>(80);

  const [runningAgent, setRunningAgent] = useState<AgentName | null>(null);
  const [filteringDrafts, setFilteringDrafts] = useState(false);
  const [cleaningDrafts, setCleaningDrafts] = useState(false);
  const [publishingAll, setPublishingAll] = useState(false);
  const [rewritingId, setRewritingId] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);
  const [nowTick, setNowTick] = useState<number>(() => Date.now());
  const [quickPostTime, setQuickPostTime] = useState<string>("18:00");
  const [savingQuickSchedule, setSavingQuickSchedule] = useState<boolean>(false);

  const nextPublishInfo = getNextScheduledPublishInfo(
    data.automationSettings,
    new Date(nowTick)
  );

  const showToast = (message: string) => {
    setToast(message);
    setTimeout(() => {
      setToast((prev) => (prev === message ? null : prev));
    }, 4500);
  };

  const refreshOverview = async () => {
    const response = await fetch("/api/admin/overview", { cache: "no-store" });
    if (response.ok) {
      const fresh = (await response.json()) as AdminOverviewData;
      setData(fresh);
    }
  };

  const saveQuickPublishSettings = async (
    patch: Partial<AdminOverviewData["automationSettings"]>,
    successMessage: string
  ) => {
    setSavingQuickSchedule(true);
    try {
      const nextPayload = { ...data.automationSettings, ...patch };
      const response = await fetch("/api/admin/schedule", {
        method: "PUT",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(nextPayload),
      });
      const result = (await response.json().catch(() => ({}))) as {
        settings?: AdminOverviewData["automationSettings"];
        error?: string;
      };
      if (!response.ok || !result.settings) {
        showToast(result.error || "Could not update posting schedule.");
        return;
      }
      setData((prev) => ({ ...prev, automationSettings: result.settings! }));
      showToast(successMessage);
    } catch {
      showToast("Network error while saving posting schedule.");
    } finally {
      setSavingQuickSchedule(false);
    }
  };

  useEffect(() => {
    const timer = setInterval(() => {
      setNowTick(Date.now());
    }, 30000);
    return () => clearInterval(timer);
  }, []);

  useEffect(() => {
    if (data.demoMode) return;
    const supabase = createBrowserSupabaseClient();
    if (!supabase) return;

    const channel = supabase
      .channel("admin-studio-live")
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "drops" },
        () => void refreshOverview()
      )
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "agent_runs" },
        () => void refreshOverview()
      )
      .subscribe();

    return () => {
      void supabase.removeChannel(channel);
    };
  }, [data.demoMode]);

  const queueItems = useMemo(() => {
    const base =
      queueTab === "unposted"
        ? data.unpostedDrops
        : queueTab === "drafts"
        ? data.drafts
        : data.friendSubmissions;
    if (queueTab === "submissions" || sourceFilter === "all") return base;
    return base.filter((d) => d.source === sourceFilter);
  }, [
    data.unpostedDrops,
    data.drafts,
    data.friendSubmissions,
    queueTab,
    sourceFilter,
  ]);

  const groupedQueue = useMemo(
    () => groupDropsByDay(queueItems, "created_at"),
    [queueItems]
  );

  const filteredPostedDrops = useMemo(() => {
    if (postedFilter === "server") {
      return data.publishedDrops.filter((d) => d.source !== "friend");
    }
    if (postedFilter === "user") {
      return data.publishedDrops.filter((d) => d.source === "friend");
    }
    return data.publishedDrops;
  }, [data.publishedDrops, postedFilter]);

  const groupedPosted = useMemo(
    () => groupDropsByDay(filteredPostedDrops, "published_at"),
    [filteredPostedDrops]
  );

  const activeItem: DropWithMeta | null = useMemo(() => {
    return (
      queueItems.find((d) => d.id === selectedId) ?? queueItems[0] ?? null
    );
  }, [queueItems, selectedId]);

  const agentStatusMap = useMemo(() => {
    const statusByAgent: Record<string, AgentStatus> = {};
    AGENT_DIRECTORY.forEach((a) => {
      statusByAgent[a.key] = "idle";
    });
    for (const run of data.agentRuns) {
      if (run.agent_name === "all") {
        Object.keys(statusByAgent).forEach((k) => {
          statusByAgent[k] = run.status;
        });
      } else if (statusByAgent[run.agent_name] === "idle") {
        statusByAgent[run.agent_name] = run.status;
      }
    }
    return statusByAgent;
  }, [data.agentRuns]);

  const consoleLogs = useMemo(() => {
    return data.agentRuns
      .flatMap((run) =>
        (run.logs || []).map((entry, idx) => ({
          id: `${run.id}-${idx}`,
          ...entry,
        }))
      )
      .slice(-20);
  }, [data.agentRuns]);

  const startEditing = (item: DropWithMeta) => {
    setSelectedId(item.id);
    setEditTitle(item.title);
    setEditBullets([
      cleanBullet(item.summary_bullets[0] || ""),
      cleanBullet(item.summary_bullets[1] || ""),
      cleanBullet(item.summary_bullets[2] || ""),
    ]);
    setEditImageUrl(item.og_image_url ?? "");
    setEditPriority(item.ai_priority_score ?? 75);
    setIsEditing(true);
  };

  const handleSaveEdit = async () => {
    if (!activeItem) return;
    setBusyId(activeItem.id);
    try {
      const cleanedImage = editImageUrl.trim();
      const clampedPriority = Math.max(0, Math.min(100, Math.round(editPriority)));
      const response = await fetch(`/api/admin/drops/${activeItem.id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          title: editTitle.trim() || activeItem.title,
          summary_bullets: editBullets.map((b) => b.trim()).filter(Boolean),
          og_image_url: cleanedImage.length > 0 ? cleanedImage : null,
          ai_priority_score: clampedPriority,
        }),
      });
      if (response.ok) {
        setIsEditing(false);
        await refreshOverview();
        showToast("Saved changes to story summary & priority.");
      }
    } finally {
      setBusyId(null);
    }
  };

  const handleSetPriority = async (
    drop: DropWithMeta,
    score: number,
    customToast?: string
  ) => {
    const clamped = Math.max(0, Math.min(100, Math.round(score)));
    setBusyId(drop.id);
    try {
      const response = await fetch(`/api/admin/drops/${drop.id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ ai_priority_score: clamped }),
      });
      if (response.ok) {
        await refreshOverview();
        const preset = getPriorityPreset(clamped);
        showToast(
          customToast ||
            `Set "${drop.title}" priority to ${preset.shortLabel} (${clamped}).`
        );
      }
    } finally {
      setBusyId(null);
    }
  };

  const handleReorderInDay = async (
    dayItems: DropWithMeta[],
    indexInDay: number,
    direction: "up" | "down"
  ) => {
    const swapIdx = direction === "up" ? indexInDay - 1 : indexInDay + 1;
    if (swapIdx < 0 || swapIdx >= dayItems.length) return;
    const current = dayItems[indexInDay];
    const neighbor = dayItems[swapIdx];

    let nextCurrentScore = neighbor.ai_priority_score;
    let nextNeighborScore = current.ai_priority_score;
    if (nextCurrentScore === nextNeighborScore) {
      if (direction === "up") {
        nextCurrentScore = Math.min(100, neighbor.ai_priority_score + 1);
        nextNeighborScore = Math.max(0, nextCurrentScore - 1);
      } else {
        nextCurrentScore = Math.max(0, neighbor.ai_priority_score - 1);
        nextNeighborScore = Math.min(100, nextCurrentScore + 1);
      }
    }

    setBusyId(current.id);
    try {
      await Promise.all([
        fetch(`/api/admin/drops/${current.id}`, {
          method: "PATCH",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ ai_priority_score: nextCurrentScore }),
        }),
        fetch(`/api/admin/drops/${neighbor.id}`, {
          method: "PATCH",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ ai_priority_score: nextNeighborScore }),
        }),
      ]);
      await refreshOverview();
      showToast(
        `Moved "${current.title}" ${direction} in today's priority order.`
      );
    } finally {
      setBusyId(null);
    }
  };

  const handleAiRewrite = async (drop: DropWithMeta) => {
    setRewritingId(drop.id);
    try {
      const response = await fetch(`/api/admin/drops/${drop.id}/rewrite`, {
        method: "POST",
      });
      const body = (await response.json().catch(() => ({}))) as {
        drop?: DropWithMeta;
        providerUsed?: string;
        error?: string;
      };
      if (response.ok && body.drop) {
        if (isEditing && activeItem?.id === drop.id) {
          setEditTitle(body.drop.title);
          setEditBullets([
            cleanBullet(body.drop.summary_bullets[0] || ""),
            cleanBullet(body.drop.summary_bullets[1] || ""),
            cleanBullet(body.drop.summary_bullets[2] || ""),
          ]);
        }
        await refreshOverview();
        showToast(
          `AI rewrote headline & summary${
            body.providerUsed ? ` (${body.providerUsed})` : ""
          }!`
        );
      } else {
        showToast(body.error || "AI rewrite failed — check Agent Service.");
      }
    } finally {
      setRewritingId(null);
    }
  };

  const handleSetDropStatus = async (
    drop: DropWithMeta,
    status: "published" | "scheduled" | "rejected" | "draft",
    customToast?: string
  ) => {
    setBusyId(drop.id);
    try {
      const response = await fetch(`/api/admin/drops/${drop.id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ status }),
      });
      const body = (await response.json().catch(() => ({}))) as {
        error?: string;
      };
      if (response.ok) {
        setIsEditing(false);
        await refreshOverview();
        showToast(
          customToast ||
            (status === "published"
              ? `Posted "${drop.title}" — live as Card #1!`
              : status === "scheduled"
              ? nextPublishInfo.enabled
                ? `Queued "${drop.title}" for next auto-post (${nextPublishInfo.slotLabel}).`
                : `Added "${drop.title}" to Scheduled Queue (auto-post is currently paused).`
              : `Moved "${drop.title}" to Draft.`)
        );
      } else if (body.error) {
        showToast(body.error);
      }
    } finally {
      setBusyId(null);
    }
  };

  const handleApproveSubmission = async (
    drop: DropWithMeta,
    publishInstantly: boolean
  ) => {
    setBusyId(drop.id);
    try {
      const response = await fetch(
        `/api/admin/submissions/${drop.id}/approve`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ publishInstantly }),
        }
      );
      if (response.ok) {
        await refreshOverview();
        showToast(
          publishInstantly
            ? `Summarized & posted "${drop.title}" — live as Card #1!`
            : nextPublishInfo.enabled
            ? `Summarized & queued "${drop.title}" for auto-post (${nextPublishInfo.slotLabel}).`
            : `Summarized & queued "${drop.title}" (auto-post is currently paused).`
        );
      }
    } finally {
      setBusyId(null);
    }
  };

  const handleRunAgentFetch = async (targetAgent: AgentName = "all") => {
    setRunningAgent(targetAgent);
    try {
      const response = await fetch("/api/admin/agents/run", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ agent: targetAgent }),
      });
      const body = (await response.json().catch(() => ({}))) as {
        message?: string;
        error?: string;
      };
      if (response.ok) {
        await refreshOverview();
        setQueueTab("unposted");
        setActiveTab("curate");
        showToast(
          body.message ||
            "Fresh stories crawled & verified! Older unposted items moved to Draft."
        );
      } else {
        showToast(body.error || "Agent fetch failed.");
      }
    } finally {
      setRunningAgent(null);
    }
  };

  const handleRunEditorialFilter = async () => {
    setFilteringDrafts(true);
    try {
      // Dry-run first so the admin sees every flagged post and reason before applying!
      const response = await fetch("/api/admin/agents/filter-drafts", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ limit: 50, dry_run: true }),
      });
      const body = (await response.json().catch(() => ({}))) as {
        summary?: {
          total_evaluated: number;
          rejected_count: number;
          decisions: Array<{
            id: string;
            keep: boolean;
            rejection_type: "none" | "duplicate" | "unnecessary" | "mixed_info";
            reason: string;
          }>;
        };
        error?: string;
      };
      if (response.ok && body.summary) {
        const lookup = new Map<string, DropWithMeta>();
        for (const d of [
          ...data.unpostedDrops,
          ...data.drafts,
          ...data.friendSubmissions,
        ]) {
          lookup.set(d.id, d);
        }
        const enriched: EditorialDecisionPreview[] = (
          body.summary.decisions || []
        ).map((decision) => ({
          ...decision,
          drop: lookup.get(decision.id),
        }));
        setReviewDecisions(enriched);
        setReviewTotalEvaluated(body.summary.total_evaluated);
        setReviewModalOpen(true);
      } else {
        showToast(body.error || "AI Editorial Filter failed.");
      }
    } finally {
      setFilteringDrafts(false);
    }
  };

  const handleConfirmEditorialFilter = async (
    selectedIds: string[],
    suggestions: Record<string, string>
  ) => {
    setApplyingFilterIds(true);
    try {
      const response = await fetch("/api/admin/drops/cleanup", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          mode: "selected_ids",
          dropIds: selectedIds,
        }),
      });
      const body = (await response.json().catch(() => ({}))) as {
        removedCount?: number;
        error?: string;
      };
      if (response.ok) {
        const notedCount = Object.values(suggestions).filter((s) =>
          s.trim()
        ).length;
        setReviewModalOpen(false);
        await refreshOverview();
        showToast(
          `Filtered out ${body.removedCount ?? selectedIds.length} stories (archived in DB, never deleted)${
            notedCount > 0 ? ` · noted ${notedCount} admin suggestion(s)` : ""
          }.`
        );
      } else {
        showToast(body.error || "Could not apply editorial filter.");
      }
    } finally {
      setApplyingFilterIds(false);
    }
  };

  const handleCleanupOldDrafts = async (
    mode: "older_than_48h" | "older_than_latest_fetch"
  ) => {
    setCleaningDrafts(true);
    try {
      const cutoffIso =
        mode === "older_than_latest_fetch" && data.latestFetchAt
          ? new Date(Date.parse(data.latestFetchAt) - 90 * 60 * 1000).toISOString()
          : null;
      const response = await fetch("/api/admin/drops/cleanup", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ mode, cutoffIso }),
      });
      const body = (await response.json().catch(() => ({}))) as {
        message?: string;
        error?: string;
      };
      if (response.ok) {
        await refreshOverview();
        showToast(body.message || "Old drafts cleaned.");
      } else {
        showToast(body.error || "Could not clean old drafts.");
      }
    } finally {
      setCleaningDrafts(false);
    }
  };

  const handleManualPublishAll = async () => {
    setPublishingAll(true);
    try {
      const response = await fetch("/api/admin/drops/publish", {
        method: "POST",
      });
      if (response.ok) {
        const result = (await response.json()) as { published_count: number };
        await refreshOverview();
        showToast(
          result.published_count > 0
            ? `Posted ${result.published_count} scheduled story(ies) to the live feed!`
            : "No stories are currently scheduled."
        );
      }
    } finally {
      setPublishingAll(false);
    }
  };

  return (
    <div className="min-h-screen bg-[#0B1120] text-slate-100">
      {/* Top Bar */}
      <header className="sticky top-0 z-30 border-b border-white/[0.08] bg-[#0B1120]/95 backdrop-blur-md">
        <div className="mx-auto flex max-w-6xl items-center justify-between px-5 py-3.5">
          <div className="flex items-center gap-3">
            <Link href="/" className="flex items-center gap-2">
              <img
                src="/logo.png"
                alt="Daily Drop"
                className="h-8 w-8 rounded-xl border border-white/10 shadow-sm"
              />
              <div>
                <div className="flex items-center gap-2">
                  <span className="brand-gradient-text text-base font-extrabold tracking-tight">
                    DAILY DROP
                  </span>
                  <span className="text-xs font-semibold text-slate-400">
                    Admin Newsroom
                  </span>
                </div>
                <p className="font-mono text-[10px] text-slate-500">
                  {formatAdminDate()}
                  {data.latestFetchAt
                    ? ` · Last fetch ${formatRelativeTime(data.latestFetchAt)}`
                    : ""}
                </p>
              </div>
            </Link>
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              disabled={Boolean(runningAgent)}
              onClick={() => void handleRunAgentFetch("all")}
              className="cta-gradient inline-flex items-center gap-1.5 rounded-full px-3.5 py-1.5 text-xs font-extrabold text-slate-950 transition hover:brightness-110 disabled:opacity-60"
            >
              {runningAgent ? (
                <Loader2 className="h-3.5 w-3.5 animate-spin" />
              ) : (
                <Zap className="h-3.5 w-3.5 fill-current" />
              )}
              {runningAgent ? "Fetching..." : "Fetch Fresh News"}
            </button>

            <Link
              href="/"
              className="inline-flex items-center gap-1.5 rounded-full bg-white px-3.5 py-1.5 text-xs font-bold text-slate-950 transition hover:bg-slate-200"
            >
              <Smartphone className="h-3.5 w-3.5" />
              View App
            </Link>
          </div>
        </div>
      </header>

      {/* Toast Notification */}
      {toast && (
        <div className="fixed bottom-5 right-6 z-50 max-w-md rounded-2xl border border-cyan-400/40 bg-[#131C31] px-4 py-3 text-xs font-medium text-cyan-100 shadow-glow">
          {toast}
        </div>
      )}

      <main className="mx-auto max-w-6xl space-y-5 px-5 py-6">
        {/* 4-STEP NEWSROOM NAVIGATION */}
        <nav className="grid grid-cols-2 gap-2.5 lg:grid-cols-4">
          <button
            type="button"
            onClick={() => setActiveTab("curate")}
            className={`flex items-center justify-between rounded-2xl border px-4 py-3.5 text-left transition ${
              activeTab === "curate"
                ? "border-cyan-400/50 bg-cyan-500/15 shadow-[0_0_24px_rgba(56,189,248,0.14)]"
                : "border-white/[0.08] bg-[#131C31]/80 hover:border-white/20"
            }`}
          >
            <div>
              <p className="font-mono text-[10px] font-bold uppercase tracking-wider text-cyan-300">
                Queue
              </p>
              <p className="mt-0.5 text-sm font-bold text-white">
                Unposted &amp; Drafts
              </p>
              <p className="mt-0.5 text-[11px] text-slate-400">
                {data.unpostedDrops.length} new • {data.drafts.length} drafts
              </p>
            </div>
            <Newspaper className="h-5 w-5 text-cyan-400" />
          </button>

          <button
            type="button"
            onClick={() => setActiveTab("live")}
            className={`flex items-center justify-between rounded-2xl border px-4 py-3.5 text-left transition ${
              activeTab === "live"
                ? "border-emerald-400/50 bg-emerald-500/15 shadow-[0_0_24px_rgba(52,211,153,0.14)]"
                : "border-white/[0.08] bg-[#131C31]/80 hover:border-white/20"
            }`}
          >
            <div>
              <p className="font-mono text-[10px] font-bold uppercase tracking-wider text-emerald-300">
                Live Feed
              </p>
              <p className="mt-0.5 text-sm font-bold text-white">
                Posted Stories
              </p>
              <p className="mt-0.5 text-[11px] text-slate-400">
                {data.publishedDrops.length} posted • {data.scheduledDrops.length}{" "}
                queued
              </p>
            </div>
            <Radio className="h-5 w-5 text-emerald-400" />
          </button>

          <button
            type="button"
            onClick={() => setActiveTab("fetch")}
            className={`flex items-center justify-between rounded-2xl border px-4 py-3.5 text-left transition ${
              activeTab === "fetch"
                ? "border-violet-400/50 bg-violet-500/15 shadow-[0_0_24px_rgba(139,92,246,0.14)]"
                : "border-white/[0.08] bg-[#131C31]/80 hover:border-white/20"
            }`}
          >
            <div>
              <p className="font-mono text-[10px] font-bold uppercase tracking-wider text-violet-300">
                AI Agents
              </p>
              <p className="mt-0.5 text-sm font-bold text-white">
                Crawlers &amp; Filter
              </p>
              <p className="mt-0.5 text-[11px] text-slate-400">
                {data.totalStoriesCrawledToday} crawled today
              </p>
            </div>
            <Bot className="h-5 w-5 text-violet-400" />
          </button>

          <button
            type="button"
            onClick={() => setActiveTab("analytics")}
            className={`flex items-center justify-between rounded-2xl border px-4 py-3.5 text-left transition ${
              activeTab === "analytics"
                ? "border-amber-400/50 bg-amber-500/15 shadow-[0_0_24px_rgba(251,191,36,0.14)]"
                : "border-white/[0.08] bg-[#131C31]/80 hover:border-white/20"
            }`}
          >
            <div>
              <p className="font-mono text-[10px] font-bold uppercase tracking-wider text-amber-300">
                Insights
              </p>
              <p className="mt-0.5 text-sm font-bold text-white">
                Activity &amp; Stats
              </p>
              <p className="mt-0.5 text-[11px] text-slate-400">
                {data.activeMembersToday} active readers
              </p>
            </div>
            <BarChart3 className="h-5 w-5 text-amber-400" />
          </button>
        </nav>

        {/* ================================================================ */}
        {/* TAB 1: UNPOSTED (NEWEST FETCH) / DRAFT (OLDER) / COMMUNITY       */}
        {/* ================================================================ */}
        {activeTab === "curate" && (
          <section className="grid grid-cols-1 gap-5 lg:grid-cols-12">
            {/* Left Day-Grouped Queue */}
            <div className="space-y-3 lg:col-span-5">
              {/* Bucket Switcher */}
              <div className="flex flex-wrap items-center gap-2">
                <div className="flex rounded-xl border border-white/10 bg-[#131C31] p-1">
                  <button
                    type="button"
                    onClick={() => {
                      setQueueTab("unposted");
                      setSelectedId(data.unpostedDrops[0]?.id ?? null);
                      setIsEditing(false);
                    }}
                    className={`inline-flex items-center gap-1 rounded-lg px-2.5 py-1.5 text-xs font-semibold transition ${
                      queueTab === "unposted"
                        ? "bg-emerald-400 text-slate-950"
                        : "text-slate-300 hover:text-white"
                    }`}
                  >
                    <Flame className="h-3.5 w-3.5" />
                    Unposted ({data.unpostedDrops.length})
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setQueueTab("drafts");
                      setSelectedId(data.drafts[0]?.id ?? null);
                      setIsEditing(false);
                    }}
                    className={`inline-flex items-center gap-1 rounded-lg px-2.5 py-1.5 text-xs font-semibold transition ${
                      queueTab === "drafts"
                        ? "bg-amber-400 text-slate-950"
                        : "text-slate-300 hover:text-white"
                    }`}
                  >
                    <Archive className="h-3.5 w-3.5" />
                    Draft ({data.drafts.length})
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setQueueTab("submissions");
                      setSelectedId(data.friendSubmissions[0]?.id ?? null);
                      setIsEditing(false);
                    }}
                    className={`inline-flex items-center gap-1 rounded-lg px-2.5 py-1.5 text-xs font-semibold transition ${
                      queueTab === "submissions"
                        ? "bg-violet-500 text-white"
                        : "text-slate-300 hover:text-white"
                    }`}
                  >
                    <Inbox className="h-3.5 w-3.5" />
                    User Posts ({data.friendSubmissions.length})
                  </button>
                </div>
              </div>

              {/* Filter & Cleanup Toolbar */}
              <div className="flex flex-wrap items-center justify-between gap-2">
                {queueTab !== "submissions" ? (
                  <select
                    aria-label="Filter by channel"
                    value={sourceFilter}
                    onChange={(e) => setSourceFilter(e.target.value)}
                    className="rounded-xl border border-white/10 bg-[#131C31] px-2.5 py-1.5 text-xs text-slate-200 focus:border-cyan-400/50 focus:outline-none"
                  >
                    <option value="all">All Channels</option>
                    <option value="anthropic">Anthropic</option>
                    <option value="reddit">Reddit</option>
                    <option value="rss">AI Labs &amp; Global Press</option>
                    <option value="hackernews">HackerNews</option>
                    <option value="github">GitHub</option>
                    <option value="arxiv">ArXiv</option>
                  </select>
                ) : (
                  <span className="text-xs text-slate-400">
                    Community-submitted stories
                  </span>
                )}

                <div className="flex items-center gap-1.5">
                  <button
                    type="button"
                    disabled={filteringDrafts}
                    onClick={() => void handleRunEditorialFilter()}
                    title="Run AI agent to remove duplicate, noisy, and unreadable stories"
                    className="inline-flex items-center gap-1 rounded-xl border border-violet-400/35 bg-violet-500/15 px-2.5 py-1.5 text-[11px] font-semibold text-violet-200 transition hover:bg-violet-500/25 disabled:opacity-50"
                  >
                    {filteringDrafts ? (
                      <Loader2 className="h-3 w-3 animate-spin" />
                    ) : (
                      <Filter className="h-3 w-3" />
                    )}
                    AI Dedup &amp; Verify
                  </button>

                  {queueTab === "drafts" && data.drafts.length > 0 && (
                    <button
                      type="button"
                      disabled={cleaningDrafts}
                      onClick={() =>
                        void handleCleanupOldDrafts("older_than_latest_fetch")
                      }
                      title="Remove all old unposted drafts older than the latest fetch (never touches Posted)"
                      className="inline-flex items-center gap-1 rounded-xl border border-rose-400/35 bg-rose-500/15 px-2.5 py-1.5 text-[11px] font-semibold text-rose-200 transition hover:bg-rose-500/25 disabled:opacity-50"
                    >
                      {cleaningDrafts ? (
                        <Loader2 className="h-3 w-3 animate-spin" />
                      ) : (
                        <Trash2 className="h-3 w-3" />
                      )}
                      Clear Old Drafts
                    </button>
                  )}
                </div>
              </div>

              {/* Bucket Context Note */}
              <p className="text-[11px] text-slate-400">
                {queueTab === "unposted"
                  ? "Fresh stories from the latest fetch — newest & most interesting ranked first."
                  : queueTab === "drafts"
                  ? "Older unposted stories from earlier fetches. Safe to post or clear anytime."
                  : "Links submitted by Daily Drop community members."}
              </p>

              {/* Day-Grouped Scrollable Queue */}
              <div className="card-surface max-h-[590px] space-y-4 overflow-y-auto rounded-2xl p-3">
                {groupedQueue.length === 0 ? (
                  <div className="py-10 text-center">
                    <p className="text-sm font-medium text-slate-300">
                      {queueTab === "unposted"
                        ? "No new unposted stories from the latest fetch."
                        : queueTab === "drafts"
                        ? "Draft archive is clean — no older unposted stories."
                        : "No pending community submissions."}
                    </p>
                    {queueTab === "unposted" && (
                      <button
                        type="button"
                        disabled={Boolean(runningAgent)}
                        onClick={() => void handleRunAgentFetch("all")}
                        className="mt-4 rounded-full bg-cyan-400 px-4 py-2 text-xs font-bold text-slate-950"
                      >
                        Fetch Fresh News Now
                      </button>
                    )}
                  </div>
                ) : (
                  groupedQueue.map((group) => (
                    <div key={group.dateKey} className="space-y-2">
                      <div className="sticky top-0 z-10 flex items-center justify-between rounded-lg bg-[#111B31]/95 px-2.5 py-1 backdrop-blur-sm">
                        <span className="inline-flex items-center gap-1.5 font-mono text-[10.5px] font-bold uppercase tracking-wider text-cyan-300">
                          <CalendarDays className="h-3 w-3" />
                          {group.label}
                        </span>
                        <span className="font-mono text-[10px] text-slate-400">
                          {group.items.length}{" "}
                          {group.items.length === 1 ? "story" : "stories"}
                        </span>
                      </div>

                      {group.items.map((item, idx) => {
                        const selected = activeItem?.id === item.id;
                        const isTopPick =
                          queueTab === "unposted" &&
                          idx === 0 &&
                          item.ai_priority_score >= 80;
                        return (
                          <div
                            key={item.id}
                            onClick={() => {
                              setSelectedId(item.id);
                              setIsEditing(false);
                            }}
                            role="button"
                            tabIndex={0}
                            onKeyDown={(e) => {
                              if (e.key === "Enter" || e.key === " ") {
                                setSelectedId(item.id);
                                setIsEditing(false);
                              }
                            }}
                            className={`cursor-pointer rounded-xl border p-3.5 text-left transition ${
                              selected
                                ? "border-cyan-400/50 bg-cyan-500/12"
                                : "border-white/[0.06] bg-[#0D1528] hover:border-white/15"
                            }`}
                          >
                            <div className="flex items-center justify-between gap-2">
                              <div className="flex items-center gap-1.5">
                                <span className="rounded bg-white/[0.07] px-2 py-0.5 font-mono text-[10px] font-semibold uppercase text-cyan-300">
                                  {item.source === "rss" ? "AI NEWS" : item.source}
                                </span>
                                {isTopPick && (
                                  <span className="rounded-full bg-emerald-400/20 px-2 py-0.5 font-mono text-[9.5px] font-bold text-emerald-300">
                                    TOP PICK
                                  </span>
                                )}
                                {item.notify_instantly && (
                                  <span className="rounded-full bg-rose-500/20 px-2 py-0.5 font-mono text-[9.5px] font-bold text-rose-300">
                                    URGENT
                                  </span>
                                )}
                              </div>

                              <div className="flex items-center gap-1.5">
                                <span className="font-mono text-[11px] font-semibold text-slate-300">
                                  AI {item.ai_priority_score}%
                                </span>
                                <button
                                  type="button"
                                  disabled={busyId === item.id}
                                  title="One-click Post Now"
                                  onClick={(e) => {
                                    e.stopPropagation();
                                    if (queueTab === "submissions") {
                                      void handleApproveSubmission(item, true);
                                    } else {
                                      void handleSetDropStatus(item, "published");
                                    }
                                  }}
                                  className="inline-flex items-center gap-1 rounded-full bg-emerald-400/90 px-2 py-0.5 text-[10px] font-extrabold text-slate-950 transition hover:bg-emerald-300 disabled:opacity-50"
                                >
                                  <Zap className="h-2.5 w-2.5 fill-current" />
                                  Post
                                </button>
                              </div>
                            </div>

                            <p className="mt-2 line-clamp-2 text-sm font-semibold leading-snug text-white">
                              {item.title}
                            </p>
                            <p className="mt-1 truncate font-mono text-[11px] text-slate-400">
                              {getDomain(item.url)} ·{" "}
                              {formatRelativeTime(item.created_at)}
                            </p>
                          </div>
                        );
                      })}
                    </div>
                  ))
                )}
              </div>
            </div>

            {/* Right Preview & Fast Publish Panel */}
            <div className="lg:col-span-7">
              {activeItem ? (
                <div className="card-glow-border rounded-3xl p-6">
                  <div className="flex flex-wrap items-center justify-between gap-2 border-b border-white/[0.07] pb-4">
                    <div>
                      <p className="font-mono text-[10px] font-bold uppercase tracking-widest text-cyan-300">
                        {queueTab === "unposted"
                          ? "UNPOSTED · READY TO PUBLISH"
                          : queueTab === "drafts"
                          ? "OLDER DRAFT · ARCHIVED FROM EARLIER FETCH"
                          : "COMMUNITY TIP PREVIEW"}
                      </p>
                      <p className="mt-0.5 text-xs text-slate-400">
                        Posting puts this story at{" "}
                        <strong className="text-white">Card #1</strong>{" "}
                        permanently on the main feed.
                      </p>
                    </div>
                    <a
                      href={activeItem.url}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="inline-flex items-center gap-1.5 rounded-full border border-white/12 bg-white/[0.05] px-3 py-1.5 text-xs font-medium text-cyan-200 hover:border-cyan-400/40"
                    >
                      Open Source
                      <ExternalLink className="h-3.5 w-3.5" />
                    </a>
                  </div>

                  <div className="mt-4 overflow-hidden rounded-2xl border border-white/10 bg-[#0A1020]">
                    <img
                      src={
                        activeItem.og_image_url ||
                        `/api/drops/${activeItem.id}/cover`
                      }
                      alt={activeItem.title}
                      className="h-44 w-full object-cover"
                    />
                  </div>

                  {activeItem.squad_note && (
                    <div className="mt-4 rounded-xl border border-violet-400/30 bg-violet-500/10 px-4 py-2.5 text-xs text-violet-100">
                      <span className="font-semibold">
                        Submitted by{" "}
                        {activeItem.submitter?.display_name || "Community Member"}
                        :
                      </span>{" "}
                      &ldquo;{activeItem.squad_note}&rdquo;
                    </div>
                  )}

                  {isEditing ? (
                    <div className="mt-4 space-y-3">
                      <div>
                        <label className="mb-1 block text-xs font-semibold text-slate-300">
                          Headline
                        </label>
                        <input
                          type="text"
                          value={editTitle}
                          onChange={(e) => setEditTitle(e.target.value)}
                          className="w-full rounded-xl border border-cyan-400/40 bg-[#0B1120] px-3.5 py-2.5 text-sm font-semibold text-white focus:outline-none"
                        />
                      </div>

                      {editBullets.map((bullet, idx) => (
                        <div key={idx}>
                          <label className="mb-1 block text-xs text-slate-400">
                            Point {idx + 1} (plain English)
                          </label>
                          <textarea
                            rows={2}
                            value={bullet}
                            onChange={(e) => {
                              const next = [...editBullets];
                              next[idx] = e.target.value;
                              setEditBullets(next);
                            }}
                            className="w-full resize-none rounded-xl border border-white/10 bg-[#0B1120] px-3.5 py-2 text-sm text-slate-100 focus:border-cyan-400/50 focus:outline-none"
                          />
                        </div>
                      ))}

                      <div>
                        <label className="mb-1 block text-xs text-slate-400">
                          Cover Image URL (leave blank for auto-generated editorial cover)
                        </label>
                        <input
                          type="url"
                          value={editImageUrl}
                          onChange={(e) => setEditImageUrl(e.target.value)}
                          placeholder="https://... (optional)"
                          className="w-full rounded-xl border border-white/10 bg-[#0B1120] px-3.5 py-2 text-xs text-slate-100 placeholder:text-slate-500 focus:border-cyan-400/50 focus:outline-none"
                        />
                      </div>

                      <div>
                        <label className="mb-1 block text-xs text-slate-400">
                          Daily News Priority (0–100 · higher appears first)
                        </label>
                        <div className="flex flex-wrap items-center gap-2">
                          <input
                            type="number"
                            min={0}
                            max={100}
                            value={editPriority}
                            onChange={(e) =>
                              setEditPriority(Number(e.target.value) || 0)
                            }
                            className="w-24 rounded-xl border border-white/10 bg-[#0B1120] px-3 py-2 font-mono text-xs font-bold text-white focus:border-cyan-400/50 focus:outline-none"
                          />
                          {PRIORITY_PRESETS.map((preset) => (
                            <button
                              key={preset.tier}
                              type="button"
                              onClick={() => setEditPriority(preset.score)}
                              className={`rounded-full border px-2.5 py-1 text-[11px] font-semibold transition ${
                                getPriorityPreset(editPriority).tier ===
                                preset.tier
                                  ? preset.badgeClass
                                  : "border-white/10 bg-white/[0.04] text-slate-400 hover:text-white"
                              }`}
                            >
                              {preset.label}
                            </button>
                          ))}
                        </div>
                      </div>

                      <div className="flex items-center gap-2.5 pt-2">
                        <button
                          type="button"
                          disabled={busyId === activeItem.id}
                          onClick={() => void handleSaveEdit()}
                          className="inline-flex items-center gap-1.5 rounded-full bg-cyan-400 px-5 py-2 text-xs font-extrabold text-slate-950"
                        >
                          <Save className="h-3.5 w-3.5" />
                          Save Summary
                        </button>
                        <button
                          type="button"
                          onClick={() => setIsEditing(false)}
                          className="rounded-full border border-white/15 px-4 py-2 text-xs font-medium text-slate-300"
                        >
                          Cancel
                        </button>
                      </div>
                    </div>
                  ) : (
                    <>
                      <h3 className="mt-4 text-xl font-bold leading-snug text-white">
                        {activeItem.title}
                      </h3>

                      <ul className="mt-3 space-y-2.5 text-sm leading-relaxed text-slate-200">
                        {activeItem.summary_bullets.map((bullet, idx) => (
                          <li key={idx} className="flex items-start gap-2.5">
                            <span className="mt-2 h-1.5 w-1.5 shrink-0 rounded-full bg-cyan-400" />
                            <span>{cleanBullet(bullet)}</span>
                          </li>
                        ))}
                      </ul>

                      <div className="mt-4 flex flex-wrap gap-1.5">
                        {activeItem.tags.map((tag) => (
                          <span
                            key={tag}
                            className="rounded-md border border-cyan-400/20 bg-[#182849] px-2 py-0.5 font-mono text-[11px] font-semibold text-cyan-300"
                          >
                            #{tag}
                          </span>
                        ))}
                      </div>

                      {/* Quick Daily Priority Selector */}
                      <div className="mt-4 flex flex-wrap items-center gap-2 rounded-2xl border border-white/[0.07] bg-[#0B1120]/70 px-3.5 py-2.5">
                        <span className="font-mono text-[10px] font-bold uppercase tracking-wider text-slate-400">
                          Daily Priority ({activeItem.ai_priority_score}):
                        </span>
                        {PRIORITY_PRESETS.map((preset) => {
                          const isActive =
                            getPriorityPreset(activeItem.ai_priority_score)
                              .tier === preset.tier;
                          return (
                            <button
                              key={preset.tier}
                              type="button"
                              disabled={busyId === activeItem.id}
                              onClick={() =>
                                void handleSetPriority(activeItem, preset.score)
                              }
                              className={`rounded-full border px-2.5 py-1 text-[11px] font-semibold transition disabled:opacity-50 ${
                                isActive
                                  ? preset.badgeClass
                                  : "border-white/10 bg-white/[0.04] text-slate-400 hover:text-white"
                              }`}
                            >
                              {preset.shortLabel}
                            </button>
                          );
                        })}
                      </div>

                      <div className="mt-6 flex flex-wrap items-center gap-2.5 border-t border-white/[0.08] pt-5">
                        {queueTab === "submissions" ? (
                          <>
                            <button
                              type="button"
                              disabled={busyId === activeItem.id}
                              onClick={() =>
                                void handleApproveSubmission(activeItem, true)
                              }
                              className="inline-flex items-center gap-1.5 rounded-full bg-emerald-400 px-5 py-2.5 text-xs font-extrabold text-slate-950 transition hover:brightness-110 disabled:opacity-50"
                            >
                              <Zap className="h-3.5 w-3.5 fill-current" />
                              {busyId === activeItem.id
                                ? "Posting..."
                                : "Approve & Post Now (#1)"}
                            </button>
                            <button
                              type="button"
                              disabled={busyId === activeItem.id}
                              onClick={() =>
                                void handleApproveSubmission(activeItem, false)
                              }
                              className="inline-flex items-center gap-1.5 rounded-full border border-cyan-400/40 bg-cyan-500/15 px-4 py-2.5 text-xs font-bold text-cyan-200 hover:bg-cyan-500/25 disabled:opacity-50"
                            >
                              <Clock className="h-3.5 w-3.5" />
                              {nextPublishInfo.enabled
                                ? `Queue (${nextPublishInfo.slotLabel})`
                                : "Add to Queue"}
                            </button>
                          </>
                        ) : (
                          <>
                            <button
                              type="button"
                              disabled={busyId === activeItem.id}
                              onClick={() =>
                                void handleSetDropStatus(
                                  activeItem,
                                  "published"
                                )
                              }
                              className="inline-flex items-center gap-1.5 rounded-full bg-emerald-400 px-5 py-2.5 text-xs font-extrabold text-slate-950 transition hover:brightness-110 disabled:opacity-50"
                            >
                              <Zap className="h-3.5 w-3.5 fill-current" />
                              Post to Main Feed (#1)
                            </button>
                            <button
                              type="button"
                              disabled={busyId === activeItem.id}
                              onClick={() =>
                                void handleSetDropStatus(
                                  activeItem,
                                  "scheduled"
                                )
                              }
                              className="inline-flex items-center gap-1.5 rounded-full border border-cyan-400/40 bg-cyan-500/15 px-4 py-2.5 text-xs font-bold text-cyan-200 hover:bg-cyan-500/25 disabled:opacity-50"
                            >
                              <Clock className="h-3.5 w-3.5" />
                              {nextPublishInfo.enabled
                                ? `Queue (${nextPublishInfo.slotLabel})`
                                : "Add to Queue"}
                            </button>
                          </>
                        )}

                        <button
                          type="button"
                          disabled={
                            busyId === activeItem.id ||
                            rewritingId === activeItem.id
                          }
                          onClick={() => void handleAiRewrite(activeItem)}
                          className="inline-flex items-center gap-1.5 rounded-full border border-violet-400/45 bg-violet-500/15 px-4 py-2.5 text-xs font-bold text-violet-200 transition hover:bg-violet-500/25 disabled:opacity-50"
                        >
                          {rewritingId === activeItem.id ? (
                            <Loader2 className="h-3.5 w-3.5 animate-spin" />
                          ) : (
                            <Sparkles className="h-3.5 w-3.5" />
                          )}
                          {rewritingId === activeItem.id
                            ? "Rewriting..."
                            : "AI Rewrite"}
                        </button>

                        <button
                          type="button"
                          onClick={() => startEditing(activeItem)}
                          className="inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/[0.05] px-4 py-2.5 text-xs font-semibold text-slate-200 hover:text-white"
                        >
                          <Edit3 className="h-3.5 w-3.5" />
                          Edit
                        </button>

                        <button
                          type="button"
                          disabled={busyId === activeItem.id}
                          onClick={() =>
                            void handleSetDropStatus(activeItem, "rejected")
                          }
                          className="ml-auto inline-flex items-center gap-1 rounded-full border border-rose-400/40 bg-rose-500/10 px-3.5 py-2.5 text-xs font-semibold text-rose-300 hover:bg-rose-500/20 disabled:opacity-50"
                        >
                          <X className="h-3.5 w-3.5" />
                          Remove
                        </button>
                      </div>
                    </>
                  )}
                </div>
              ) : (
                <div className="card-surface flex h-full min-h-[340px] flex-col items-center justify-center rounded-3xl p-8 text-center">
                  <Check className="h-10 w-10 text-emerald-400" />
                  <h3 className="mt-3 text-base font-bold text-white">
                    Queue is all caught up!
                  </h3>
                  <p className="mt-1 max-w-sm text-xs text-slate-400">
                    Click &ldquo;Fetch Fresh News&rdquo; to pull deduplicated,
                    readability-checked stories into Unposted.
                  </p>
                </div>
              )}
            </div>
          </section>
        )}

        {/* ================================================================ */}
        {/* TAB 2: POSTED STORIES (PERMANENT — NO DELETE FROM MAIN SCREEN)   */}
        {/* ================================================================ */}
        {activeTab === "live" && (
          <section className="grid grid-cols-1 gap-5 lg:grid-cols-12">
            <div className="card-surface rounded-3xl p-5 lg:col-span-7">
              <div className="flex flex-wrap items-center justify-between gap-2 border-b border-white/[0.07] pb-3.5">
                <div>
                  <h2 className="text-base font-bold text-white">
                    Posted Stories ({filteredPostedDrops.length})
                  </h2>
                  <p className="mt-0.5 flex items-center gap-1.5 text-xs text-slate-400">
                    <Lock className="h-3 w-3 text-emerald-400" />
                    Never deleted from DB — admin can move a post back to Draft anytime.
                  </p>
                </div>
                <div className="flex flex-wrap items-center gap-1.5">
                  <div className="flex rounded-full border border-white/10 bg-[#0D1528] p-0.5 text-[11px]">
                    {(
                      [
                        { key: "all", label: "All" },
                        { key: "server", label: "Server Fetched" },
                        { key: "user", label: "User Posts" },
                      ] as const
                    ).map((opt) => (
                      <button
                        key={opt.key}
                        type="button"
                        onClick={() => setPostedFilter(opt.key)}
                        className={`rounded-full px-2.5 py-1 font-semibold transition ${
                          postedFilter === opt.key
                            ? "bg-emerald-400 text-slate-950"
                            : "text-slate-300 hover:text-white"
                        }`}
                      >
                        {opt.label}
                      </button>
                    ))}
                  </div>
                  <Link
                    href="/"
                    className="rounded-full border border-cyan-400/35 bg-cyan-500/10 px-3 py-1 text-xs font-semibold text-cyan-200"
                  >
                    Preview ↗
                  </Link>
                </div>
              </div>

              <div className="mt-4 max-h-[600px] space-y-4 overflow-y-auto pr-1">
                {groupedPosted.map((group) => (
                  <div key={group.dateKey} className="space-y-2">
                    <div className="flex items-center justify-between px-1">
                      <span className="inline-flex items-center gap-1.5 font-mono text-[10.5px] font-bold uppercase tracking-wider text-emerald-300">
                        <CalendarDays className="h-3 w-3" />
                        {group.label}
                      </span>
                      <span className="font-mono text-[10px] text-slate-400">
                        {group.items.length} posted
                      </span>
                    </div>

                    {group.items.map((drop, indexInDay) => {
                      const rankIdx = data.publishedDrops.findIndex(
                        (d) => d.id === drop.id
                      );
                      const priorityPreset = getPriorityPreset(
                        drop.ai_priority_score
                      );
                      return (
                        <div
                          key={drop.id}
                          className="flex items-center justify-between gap-3 rounded-2xl border border-white/[0.07] bg-[#0D1528] p-3.5"
                        >
                          <div className="flex min-w-0 items-start gap-3">
                            <span
                              className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-full font-mono text-xs font-extrabold ${
                                rankIdx === 0
                                  ? "bg-emerald-400 text-slate-950"
                                  : "bg-white/10 text-cyan-300"
                              }`}
                            >
                              #{rankIdx + 1}
                            </span>
                            <div className="min-w-0">
                              <div className="flex items-center gap-1.5">
                                {drop.source === "friend" && (
                                  <span className="shrink-0 rounded bg-violet-500/20 px-1.5 py-0.5 font-mono text-[9.5px] font-bold uppercase text-violet-300">
                                    USER POST
                                  </span>
                                )}
                                <p className="truncate text-sm font-semibold text-white">
                                  {drop.title}
                                </p>
                              </div>
                              <p className="mt-0.5 font-mono text-[11px] text-slate-400">
                                {drop.source === "friend"
                                  ? drop.submitter?.display_name || "User"
                                  : drop.source}{" "}
                                · {drop.view_count} views ·{" "}
                                {drop.comment_count} comments ·{" "}
                                {formatRelativeTime(
                                  drop.published_at ?? drop.created_at
                                )}
                              </p>
                            </div>
                          </div>

                          <div className="flex shrink-0 items-center gap-1.5">
                            <select
                              aria-label="Set story priority"
                              disabled={busyId === drop.id}
                              value={priorityPreset.score}
                              onChange={(e) =>
                                void handleSetPriority(
                                  drop,
                                  Number(e.target.value)
                                )
                              }
                              className={`rounded-full border px-2 py-1 font-mono text-[10.5px] font-bold focus:outline-none ${priorityPreset.badgeClass}`}
                            >
                              {PRIORITY_PRESETS.map((preset) => (
                                <option
                                  key={preset.tier}
                                  value={preset.score}
                                  className="bg-[#0F172A] text-white"
                                >
                                  {preset.shortLabel} ({preset.score})
                                </option>
                              ))}
                            </select>

                            <div className="flex items-center overflow-hidden rounded-full border border-white/10 bg-white/[0.04]">
                              <button
                                type="button"
                                disabled={
                                  busyId === drop.id || indexInDay === 0
                                }
                                onClick={() =>
                                  void handleReorderInDay(
                                    group.items,
                                    indexInDay,
                                    "up"
                                  )
                                }
                                title="Move higher in this day's feed"
                                className="px-1.5 py-1 text-slate-300 hover:bg-white/10 hover:text-white disabled:opacity-30"
                              >
                                <ArrowUp className="h-3 w-3" />
                              </button>
                              <button
                                type="button"
                                disabled={
                                  busyId === drop.id ||
                                  indexInDay === group.items.length - 1
                                }
                                onClick={() =>
                                  void handleReorderInDay(
                                    group.items,
                                    indexInDay,
                                    "down"
                                  )
                                }
                                title="Move lower in this day's feed"
                                className="px-1.5 py-1 text-slate-300 hover:bg-white/10 hover:text-white disabled:opacity-30"
                              >
                                <ArrowDown className="h-3 w-3" />
                              </button>
                            </div>

                            <button
                              type="button"
                              disabled={
                                busyId === drop.id || rewritingId === drop.id
                              }
                              onClick={() => void handleAiRewrite(drop)}
                              title="AI Rewrite headline & summary"
                              className="inline-flex items-center gap-1 rounded-full border border-violet-400/35 bg-violet-500/10 px-2.5 py-1 text-[11px] font-semibold text-violet-200 hover:bg-violet-500/20 disabled:opacity-50"
                            >
                              {rewritingId === drop.id ? (
                                <Loader2 className="h-3 w-3 animate-spin" />
                              ) : (
                                <Sparkles className="h-3 w-3" />
                              )}
                              AI
                            </button>
                            {rankIdx > 0 && (
                              <button
                                type="button"
                                disabled={busyId === drop.id}
                                onClick={() =>
                                  void handleSetPriority(
                                    drop,
                                    100,
                                    `Pinned "${drop.title}" as #1 Lead Story for the day!`
                                  )
                                }
                                title="Pin to #1 (Priority 100)"
                                className="inline-flex items-center gap-1 rounded-full border border-cyan-400/35 bg-cyan-500/10 px-2.5 py-1 text-[11px] font-semibold text-cyan-200 hover:bg-cyan-500/20"
                              >
                                <ArrowUpToLine className="h-3 w-3" />
                                Top
                              </button>
                            )}
                            <button
                              type="button"
                              disabled={busyId === drop.id}
                              onClick={() =>
                                void handleSetDropStatus(
                                  drop,
                                  "draft",
                                  `Moved "${drop.title}" back to Draft (preserved in DB).`
                                )
                              }
                              title="Move back to Draft (never deletes from DB)"
                              className="inline-flex items-center gap-1 rounded-full border border-amber-400/35 bg-amber-500/10 px-2.5 py-1 text-[11px] font-semibold text-amber-200 hover:bg-amber-500/20 disabled:opacity-50"
                            >
                              <Archive className="h-3 w-3" />
                              To Draft
                            </button>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                ))}
              </div>
            </div>

            {/* Scheduled Queue & Live Posting Schedule Control */}
            <div className="space-y-4 lg:col-span-5">
              <div className="card-glow-border rounded-3xl p-5">
                <div className="flex items-center justify-between gap-2">
                  <p className="font-mono text-[10px] font-bold uppercase tracking-widest text-cyan-300">
                    {nextPublishInfo.enabled
                      ? `NEXT AUTO-POST · ${nextPublishInfo.slotLabel}`
                      : "AUTO-POST PAUSED"}
                  </p>
                  <button
                    type="button"
                    disabled={savingQuickSchedule}
                    onClick={() =>
                      void saveQuickPublishSettings(
                        { publish_enabled: !data.automationSettings.publish_enabled },
                        data.automationSettings.publish_enabled
                          ? "Auto-posting paused — stories will only post when you click Post."
                          : "Auto-posting enabled for your configured schedule!"
                      )
                    }
                    className={`rounded-full border px-3 py-1 font-mono text-[10px] font-bold uppercase transition disabled:opacity-50 ${
                      data.automationSettings.publish_enabled
                        ? "border-emerald-400/45 bg-emerald-500/15 text-emerald-300 hover:bg-emerald-500/25"
                        : "border-rose-400/40 bg-rose-500/15 text-rose-200 hover:bg-rose-500/25"
                    }`}
                  >
                    {data.automationSettings.publish_enabled ? "Auto: ON" : "Auto: OFF"}
                  </button>
                </div>

                <div className="mt-3 text-center">
                  <p className="font-mono text-3xl font-extrabold text-white">
                    {nextPublishInfo.countdown}
                  </p>
                  <p className="mt-1 text-xs text-slate-400">
                    {nextPublishInfo.summaryLabel}
                  </p>
                  <p className="mt-1 text-[11px] text-cyan-200/80">
                    {data.scheduledDrops.length} story(ies) queued for release
                  </p>
                </div>

                {/* Quick Daily Posting Time Control (choose exact posting times or pause anytime) */}
                <div className="mt-4 rounded-2xl border border-white/[0.08] bg-[#0B1222]/85 p-3 text-left">
                  <div className="flex items-center justify-between gap-2">
                    <span className="text-[11px] font-bold text-slate-200">
                      Posting Times ({data.automationSettings.timezone})
                    </span>
                    <button
                      type="button"
                      onClick={() => setActiveTab("fetch")}
                      className="text-[11px] font-semibold text-cyan-300 hover:underline"
                    >
                      All Settings →
                    </button>
                  </div>

                  {data.automationSettings.publish_mode === "fixed_times" ? (
                    <div className="mt-2.5 space-y-2.5">
                      <div className="flex flex-wrap gap-1.5">
                        {data.automationSettings.publish_times.map((slot) => (
                          <span
                            key={slot}
                            className="inline-flex items-center gap-1 rounded-full border border-emerald-400/35 bg-emerald-500/15 px-2.5 py-1 font-mono text-[11px] font-semibold text-emerald-100"
                          >
                            <Clock className="h-3 w-3 opacity-80" />
                            {slot}
                            {data.automationSettings.publish_times.length > 1 && (
                              <button
                                type="button"
                                disabled={savingQuickSchedule}
                                aria-label={`Remove posting time ${slot}`}
                                onClick={() => {
                                  const nextTimes =
                                    data.automationSettings.publish_times.filter(
                                      (t) => t !== slot
                                    );
                                  void saveQuickPublishSettings(
                                    { publish_times: nextTimes },
                                    `Removed ${slot} posting slot.`
                                  );
                                }}
                                className="ml-0.5 rounded-full p-0.5 hover:bg-white/15"
                              >
                                <X className="h-3 w-3" />
                              </button>
                            )}
                          </span>
                        ))}
                      </div>

                      <div className="flex items-center gap-2">
                        <input
                          type="time"
                          aria-label="Add posting time"
                          value={quickPostTime}
                          onChange={(e) => setQuickPostTime(e.target.value)}
                          className="rounded-xl border border-white/10 bg-[#111B33] px-2.5 py-1.5 font-mono text-xs text-white outline-none focus:border-emerald-400/50"
                        />
                        <button
                          type="button"
                          disabled={savingQuickSchedule}
                          onClick={() => {
                            const raw = quickPostTime.trim();
                            if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(raw)) return;
                            const existing = data.automationSettings.publish_times;
                            if (existing.includes(raw)) {
                              showToast(`${raw} is already in your posting times.`);
                              return;
                            }
                            const nextTimes = [...existing, raw].sort();
                            void saveQuickPublishSettings(
                              {
                                publish_enabled: true,
                                publish_mode: "fixed_times",
                                publish_times: nextTimes,
                              },
                              `Added ${raw} — Daily Drop will auto-post at ${nextTimes.join(", ")}.`
                            );
                          }}
                          className="rounded-xl border border-emerald-400/35 bg-emerald-500/15 px-3 py-1.5 text-xs font-bold text-emerald-100 hover:bg-emerald-500/25 disabled:opacity-50"
                        >
                          + Add Time
                        </button>
                      </div>
                    </div>
                  ) : (
                    <div className="mt-2 flex items-center justify-between gap-2">
                      <span className="text-[11px] text-slate-400">
                        Currently set to every{" "}
                        <strong className="text-slate-200">
                          {data.automationSettings.publish_interval_hours}h
                        </strong>
                      </span>
                      <button
                        type="button"
                        disabled={savingQuickSchedule}
                        onClick={() =>
                          void saveQuickPublishSettings(
                            {
                              publish_mode: "fixed_times",
                              publish_times:
                                data.automationSettings.publish_times.length > 0
                                  ? data.automationSettings.publish_times
                                  : ["18:00"],
                            },
                            "Switched to custom daily posting times — pick any exact times you want!"
                          )
                        }
                        className="rounded-full border border-cyan-400/35 bg-cyan-500/15 px-3 py-1 text-[11px] font-bold text-cyan-200 hover:bg-cyan-500/25"
                      >
                        Set Exact Times
                      </button>
                    </div>
                  )}
                </div>

                <button
                  type="button"
                  disabled={publishingAll || data.scheduledDrops.length === 0}
                  onClick={() => void handleManualPublishAll()}
                  className="cta-gradient mt-4 flex w-full items-center justify-center gap-2 rounded-full py-3 text-xs font-extrabold tracking-wide text-slate-950 shadow-glow transition hover:brightness-110 disabled:opacity-45"
                >
                  {publishingAll ? (
                    <Loader2 className="h-4 w-4 animate-spin" />
                  ) : (
                    <Zap className="h-4 w-4 fill-current" />
                  )}
                  POST ALL SCHEDULED NOW
                </button>
              </div>

              <div className="card-surface rounded-3xl p-5">
                <h3 className="text-sm font-bold text-white">
                  Scheduled Queue ({data.scheduledDrops.length})
                </h3>
                <div className="mt-3 space-y-2.5">
                  {data.scheduledDrops.length === 0 ? (
                    <p className="py-6 text-center text-xs text-slate-400">
                      No stories scheduled yet. Use &ldquo;Queue&rdquo; on any
                      story in Unposted or Drafts.
                    </p>
                  ) : (
                    data.scheduledDrops.map((drop) => (
                      <div
                        key={drop.id}
                        className="rounded-xl border border-white/[0.07] bg-[#0D1528] p-3"
                      >
                        <p className="text-sm font-semibold text-white">
                          {drop.title}
                        </p>
                        <div className="mt-2 flex items-center justify-between gap-2">
                          <span className="font-mono text-[10px] uppercase text-cyan-300">
                            {drop.source} · AI {drop.ai_priority_score}%
                          </span>
                          <div className="flex items-center gap-3">
                            <button
                              type="button"
                              onClick={() =>
                                void handleSetDropStatus(
                                  drop,
                                  "draft",
                                  `Removed "${drop.title}" from Scheduled Queue.`
                                )
                              }
                              className="text-xs font-semibold text-slate-400 hover:text-slate-200"
                            >
                              Unqueue
                            </button>
                            <button
                              type="button"
                              onClick={() =>
                                void handleSetDropStatus(drop, "published")
                              }
                              className="text-xs font-semibold text-emerald-300 hover:underline"
                            >
                              Post Now →
                            </button>
                          </div>
                        </div>
                      </div>
                    ))
                  )}
                </div>
              </div>
            </div>
          </section>
        )}

        {/* ================================================================ */}
        {/* TAB 3: AI CRAWLERS & EDITORIAL FILTER AGENT                      */}
        {/* ================================================================ */}
        {activeTab === "fetch" && (
          <section className="space-y-5">
            <div className="card-glow-border flex flex-wrap items-center justify-between gap-4 rounded-3xl p-6">
              <div>
                <h2 className="text-lg font-bold text-white">
                  AI Newsroom Pipeline (7 Crawlers + Editorial Gatekeeper)
                </h2>
                <p className="mt-1 max-w-xl text-xs leading-relaxed text-slate-300">
                  Crawls all 7 sources, automatically removes duplicates, mixed-info
                  roundups, and unreadable summaries, and places fresh stories into{" "}
                  <strong>Unposted</strong> while archiving older unposted items
                  into <strong>Draft</strong>.
                </p>
              </div>

              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  disabled={filteringDrafts}
                  onClick={() => void handleRunEditorialFilter()}
                  className="inline-flex items-center gap-1.5 rounded-full border border-violet-400/40 bg-violet-500/20 px-4 py-3 text-xs font-bold text-violet-100 transition hover:bg-violet-500/30 disabled:opacity-60"
                >
                  {filteringDrafts ? (
                    <Loader2 className="h-4 w-4 animate-spin" />
                  ) : (
                    <Filter className="h-4 w-4" />
                  )}
                  {filteringDrafts ? "CHECKING..." : "RUN AI DEDUP & READABILITY"}
                </button>

                <button
                  type="button"
                  disabled={Boolean(runningAgent)}
                  onClick={() => void handleRunAgentFetch("all")}
                  className="cta-gradient inline-flex items-center gap-2 rounded-full px-6 py-3 text-xs font-extrabold tracking-wide text-slate-950 shadow-glow transition hover:brightness-110 disabled:opacity-60"
                >
                  {runningAgent ? (
                    <Loader2 className="h-4 w-4 animate-spin" />
                  ) : (
                    <Zap className="h-4 w-4 fill-current" />
                  )}
                  {runningAgent
                    ? `CRAWLING ${runningAgent.toUpperCase()}...`
                    : "FETCH ALL 7 CHANNELS"}
                </button>
              </div>
            </div>

            <ScheduleSettingsCard
              initialSettings={data.automationSettings}
              onSaved={(settings) =>
                setData((prev) => ({ ...prev, automationSettings: settings }))
              }
              onNotify={showToast}
            />

            <div className="grid grid-cols-1 gap-3 md:grid-cols-2 lg:grid-cols-3">
              {AGENT_DIRECTORY.map((agent) => {
                const status = agentStatusMap[agent.key] || "idle";
                const isRunningThis =
                  runningAgent === agent.key || runningAgent === "all";
                return (
                  <div
                    key={agent.key}
                    className="card-surface flex flex-col justify-between rounded-2xl p-4"
                  >
                    <div>
                      <div className="flex items-center justify-between">
                        <div className="flex items-center gap-2.5">
                          <span
                            className={`flex h-8 w-8 items-center justify-center rounded-xl border font-mono text-xs font-bold ${agent.badgeColor}`}
                          >
                            {agent.badgeText}
                          </span>
                          <h3 className="text-sm font-bold text-white">
                            {agent.label}
                          </h3>
                        </div>
                        <span
                          className={`rounded-full px-2 py-0.5 font-mono text-[10px] font-bold uppercase ${
                            isRunningThis
                              ? "bg-cyan-500/20 text-cyan-300"
                              : status === "success"
                              ? "bg-emerald-500/15 text-emerald-300"
                              : status === "failed"
                              ? "bg-rose-500/15 text-rose-300"
                              : "bg-white/10 text-slate-400"
                          }`}
                        >
                          {isRunningThis ? "running" : status}
                        </span>
                      </div>
                      <p className="mt-2.5 text-xs leading-relaxed text-slate-400">
                        {agent.description}
                      </p>
                    </div>

                    <button
                      type="button"
                      disabled={Boolean(runningAgent)}
                      onClick={() => void handleRunAgentFetch(agent.key)}
                      className="mt-4 w-full rounded-xl border border-white/10 bg-white/[0.04] py-2 text-xs font-semibold text-slate-200 transition hover:border-cyan-400/40 hover:text-cyan-200 disabled:opacity-50"
                    >
                      Run {agent.label} Only
                    </button>
                  </div>
                );
              })}
            </div>

            {/* Collapsible Console Logs */}
            <div className="overflow-hidden rounded-2xl border border-white/[0.08] bg-[#080D19]">
              <button
                type="button"
                onClick={() => setShowConsole((v) => !v)}
                className="flex w-full items-center justify-between bg-[#0F172A] px-4 py-3 text-left"
              >
                <span className="flex items-center gap-2 font-mono text-xs font-semibold text-slate-300">
                  <Terminal className="h-4 w-4 text-cyan-400" />
                  Live Crawler &amp; Filter Logs ({consoleLogs.length} entries ·{" "}
                  {data.dailyTokensUsed.toLocaleString()} tokens used)
                </span>
                {showConsole ? (
                  <ChevronUp className="h-4 w-4 text-slate-400" />
                ) : (
                  <ChevronDown className="h-4 w-4 text-slate-400" />
                )}
              </button>

              {showConsole && (
                <div className="max-h-56 space-y-1.5 overflow-y-auto p-4 font-mono text-xs leading-relaxed">
                  {consoleLogs.length === 0 ? (
                    <p className="text-slate-500">
                      Run a fetch to see live crawler and editorial filter logs.
                    </p>
                  ) : (
                    consoleLogs.map((entry) => (
                      <p
                        key={entry.id}
                        className={
                          entry.level === "error"
                            ? "text-rose-400"
                            : entry.level === "success"
                            ? "text-emerald-300"
                            : entry.level === "warning"
                            ? "text-amber-300"
                            : "text-slate-300"
                        }
                      >
                        <span className="text-cyan-400">
                          [{entry.timestamp}]
                        </span>{" "}
                        {entry.message}
                      </p>
                    ))
                  )}
                </div>
              )}
            </div>
          </section>
        )}

        {/* ================================================================ */}
        {/* TAB 4: ACTIVITY & ANALYTICS                                      */}
        {/* ================================================================ */}
        {activeTab === "analytics" && (
          <section className="grid grid-cols-1 gap-5 lg:grid-cols-12">
            <div className="card-surface rounded-3xl p-5 lg:col-span-7">
              <div className="mb-3 flex items-center justify-between">
                <div>
                  <h2 className="text-base font-bold text-white">
                    Weekly Reader Activity
                  </h2>
                  <p className="text-xs text-slate-400">
                    Views &amp; Squad Chat comments over the past 7 days
                  </p>
                </div>
                <span className="inline-flex items-center gap-1.5 rounded-full border border-emerald-400/25 bg-emerald-500/10 px-3 py-1 font-mono text-xs text-emerald-300">
                  <Users className="h-3.5 w-3.5" />
                  {data.activeMembersToday}/{Math.max(1, data.totalMembers)}{" "}
                  active
                </span>
              </div>

              <ActivityChart data={data.weeklyActivity} />
            </div>

            <div className="card-surface rounded-3xl p-5 lg:col-span-5">
              <h2 className="text-base font-bold text-white">
                Recent Community Activity
              </h2>
              <p className="mt-0.5 text-xs text-slate-400">
                Live reactions, comments, and submitted links
              </p>

              <div className="mt-4 space-y-2.5">
                {data.recentActivity.length === 0 ? (
                  <p className="py-8 text-center text-xs text-slate-400">
                    No reactions or comments yet.
                  </p>
                ) : (
                  data.recentActivity.map((event) => (
                    <Link
                      key={event.id}
                      href={`/drop/${event.drop_id}`}
                      className="flex items-start gap-2.5 rounded-xl border border-white/[0.06] bg-[#0D1528] p-3 transition hover:border-cyan-400/35"
                    >
                      <span className="mt-0.5 text-sm">
                        {event.type === "reaction" ? (
                          event.emoji || "👍"
                        ) : (
                          <MessageSquare className="h-4 w-4 text-cyan-400" />
                        )}
                      </span>
                      <div className="min-w-0 flex-1">
                        <p className="text-xs leading-relaxed text-slate-200">
                          <strong className="text-white">
                            {event.actor_name}
                          </strong>{" "}
                          {event.detail}
                        </p>
                        <span className="font-mono text-[10px] text-slate-500">
                          {formatRelativeTime(event.created_at)}
                        </span>
                      </div>
                    </Link>
                  ))
                )}
              </div>
            </div>
          </section>
        )}
      </main>

      <EditorialFilterReviewModal
        key={reviewDecisions.map((d) => d.id).join(",")}
        open={reviewModalOpen}
        decisions={reviewDecisions}
        totalEvaluated={reviewTotalEvaluated}
        applying={applyingFilterIds}
        rewritingId={rewritingId}
        onClose={() => setReviewModalOpen(false)}
        onRewriteInstead={handleAiRewrite}
        onConfirmRemove={handleConfirmEditorialFilter}
      />
    </div>
  );
}
