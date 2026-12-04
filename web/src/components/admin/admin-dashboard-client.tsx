"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import {
  ArrowRight,
  ArrowUpToLine,
  BarChart3,
  BookOpen,
  Bot,
  Check,
  ChevronDown,
  ChevronUp,
  Clock,
  Edit3,
  ExternalLink,
  Inbox,
  Loader2,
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
import {
  formatAdminDate,
  formatRelativeTime,
  getCountdownToNextIstDrop,
} from "@/lib/format";
import { createBrowserSupabaseClient } from "@/lib/supabase/client";
import type {
  AdminOverviewData,
  AgentName,
  AgentStatus,
  DropWithMeta,
} from "@/types/database";

type WorkspaceTab = "curate" | "fetch" | "live" | "analytics";
type QueueTab = "drafts" | "submissions";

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
    description: "OpenAI, DeepMind, Hugging Face, TechCrunch AI, The Verge, Cloudflare & MIT.",
    badgeText: "AI",
    badgeColor: "bg-cyan-500/20 text-cyan-300 border-cyan-400/30",
  },
  {
    key: "web_news",
    label: "Global Web News",
    description: "Wired AI, Ars Technica & breaking global press (or Parallel/Tavily/Brave API).",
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

const TUTORIAL_STEPS = [
  {
    step: "1",
    title: "Fetch Live News",
    body: "7 AI agents scan Anthropic, Reddit, OpenAI, HN, GitHub, arXiv & Global Press. Groq turns each article into 3 simple points and saves it as a Draft.",
    accent: "from-cyan-500/20 to-sky-500/10 border-cyan-400/30 text-cyan-300",
  },
  {
    step: "2",
    title: "Review & Approve",
    body: "Pick the best AI drafts or community links, tweak any wording if needed, then click Publish Now or Schedule for 9 AM.",
    accent: "from-violet-500/20 to-fuchsia-500/10 border-violet-400/30 text-violet-300",
  },
  {
    step: "3",
    title: "Appears #1 on Mobile",
    body: "The moment you publish a story, it jumps to Card #1 (latest first!) in everyone's Mobile Shorts app, updates Top 5 Audio, and sends push alerts.",
    accent: "from-emerald-500/20 to-teal-500/10 border-emerald-400/30 text-emerald-300",
  },
  {
    step: "4",
    title: "Users Engage & Submit",
    body: "Readers swipe, react, chat, and submit new links. You get an instant email alert whenever someone posts so you can verify & publish fast.",
    accent: "from-amber-500/20 to-rose-500/10 border-amber-400/30 text-amber-300",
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
  const [queueTab, setQueueTab] = useState<QueueTab>("drafts");
  const [sourceFilter, setSourceFilter] = useState<string>("all");
  const [showTutorial, setShowTutorial] = useState(true);
  const [showConsole, setShowConsole] = useState(false);

  const [selectedId, setSelectedId] = useState<string | null>(
    initialData.drafts[0]?.id ?? initialData.friendSubmissions[0]?.id ?? null
  );
  const [isEditing, setIsEditing] = useState(false);
  const [editTitle, setEditTitle] = useState("");
  const [editBullets, setEditBullets] = useState<string[]>(["", "", ""]);

  const [runningAgent, setRunningAgent] = useState<AgentName | null>(null);
  const [publishingAll, setPublishingAll] = useState(false);
  const [rewritingId, setRewritingId] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);
  const [toast, setToast] = useState<string | null>(null);
  const [countdown, setCountdown] = useState<string>(() =>
    getCountdownToNextIstDrop()
  );

  const showToast = (message: string) => {
    setToast(message);
    setTimeout(() => {
      setToast((prev) => (prev === message ? null : prev));
    }, 4200);
  };

  const refreshOverview = async () => {
    const response = await fetch("/api/admin/overview", { cache: "no-store" });
    if (response.ok) {
      const fresh = (await response.json()) as AdminOverviewData;
      setData(fresh);
    }
  };

  useEffect(() => {
    const timer = setInterval(() => {
      setCountdown(getCountdownToNextIstDrop());
    }, 60000);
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
      queueTab === "drafts" ? data.drafts : data.friendSubmissions;
    if (queueTab === "submissions" || sourceFilter === "all") return base;
    return base.filter((d) => d.source === sourceFilter);
  }, [data.drafts, data.friendSubmissions, queueTab, sourceFilter]);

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
      .slice(-18);
  }, [data.agentRuns]);

  const startEditing = (item: DropWithMeta) => {
    setSelectedId(item.id);
    setEditTitle(item.title);
    setEditBullets([
      cleanBullet(item.summary_bullets[0] || ""),
      cleanBullet(item.summary_bullets[1] || ""),
      cleanBullet(item.summary_bullets[2] || ""),
    ]);
    setIsEditing(true);
  };

  const handleSaveEdit = async () => {
    if (!activeItem) return;
    setBusyId(activeItem.id);
    try {
      const response = await fetch(`/api/admin/drops/${activeItem.id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          title: editTitle.trim() || activeItem.title,
          summary_bullets: editBullets.map((b) => b.trim()).filter(Boolean),
        }),
      });
      if (response.ok) {
        setIsEditing(false);
        await refreshOverview();
        showToast("Saved changes to story summary.");
      }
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
      if (response.ok) {
        setIsEditing(false);
        await refreshOverview();
        showToast(
          customToast ||
            (status === "published"
              ? `Published "${drop.title}" — now Card #1 on the Mobile App!`
              : status === "scheduled"
              ? `Queued "${drop.title}" for the 9:00 AM IST drop.`
              : `Dismissed "${drop.title}".`)
        );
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
            ? `Summarized & published "${drop.title}" — live as Card #1 on Mobile!`
            : `Summarized & queued "${drop.title}" for the 9:00 AM drop.`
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
        showToast(
          body.message ||
            "Fresh stories crawled! Switch to 'Review & Publish' to pick your favorites."
        );
      } else {
        showToast(body.error || "Agent fetch failed.");
      }
    } finally {
      setRunningAgent(null);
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
            ? `Published ${result.published_count} scheduled story(ies) straight to the top of Mobile Shorts!`
            : "No stories are currently scheduled — queue a draft first."
        );
      }
    } finally {
      setPublishingAll(false);
    }
  };

  return (
    <div className="min-h-screen bg-[#0B1120] text-slate-100">
      {/* Clean Top Bar */}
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
                    Admin Studio
                  </span>
                </div>
                <p className="font-mono text-[10px] text-slate-500">
                  {formatAdminDate()}
                </p>
              </div>
            </Link>

            <span className="hidden items-center gap-1.5 rounded-full border border-emerald-400/30 bg-emerald-500/10 px-2.5 py-0.5 font-mono text-[10px] font-semibold text-emerald-300 sm:inline-flex">
              <span className="h-1.5 w-1.5 animate-pulse rounded-full bg-emerald-400" />
              {data.demoMode ? "LOCAL DB" : "SUPABASE LIVE"}
            </span>
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => setShowTutorial((v) => !v)}
              className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1.5 text-xs font-semibold transition ${
                showTutorial
                  ? "border-cyan-400/40 bg-cyan-500/15 text-cyan-200"
                  : "border-white/10 bg-white/[0.04] text-slate-300 hover:text-white"
              }`}
            >
              <BookOpen className="h-3.5 w-3.5" />
              {showTutorial ? "Hide Guide" : "How It Works"}
            </button>

            <Link
              href="/"
              className="inline-flex items-center gap-1.5 rounded-full bg-white px-3.5 py-1.5 text-xs font-bold text-slate-950 transition hover:bg-slate-200"
            >
              <Smartphone className="h-3.5 w-3.5" />
              View Mobile App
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

      <main className="mx-auto max-w-6xl space-y-6 px-5 py-6">
        {/* COLLAPSIBLE VISUAL FLOW GUIDE & TUTORIAL */}
        {showTutorial && (
          <section className="rounded-3xl border border-cyan-400/20 bg-gradient-to-br from-[#121D36] via-[#0F182D] to-[#111A30] p-5">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <h2 className="flex items-center gap-2 text-base font-bold text-white">
                  <Sparkles className="h-4 w-4 text-cyan-400" />
                  How Daily Drop Flows From Here to Your Mobile App
                </h2>
                <p className="mt-0.5 text-xs text-slate-400">
                  Your Mobile Shorts app always displays the{" "}
                  <strong className="text-cyan-300">
                    most recently published story first (Card #1)
                  </strong>
                  . Follow these 4 simple steps anytime:
                </p>
              </div>
              <button
                type="button"
                onClick={() => setShowTutorial(false)}
                className="text-xs font-medium text-slate-400 hover:text-white"
              >
                Dismiss
              </button>
            </div>

            <div className="mt-4 grid grid-cols-1 gap-3 md:grid-cols-4">
              {TUTORIAL_STEPS.map((item, idx) => (
                <div key={item.step} className="relative flex">
                  <div
                    className={`flex-1 rounded-2xl border bg-gradient-to-br p-3.5 ${item.accent}`}
                  >
                    <div className="flex items-center gap-2">
                      <span className="flex h-6 w-6 items-center justify-center rounded-full bg-black/35 font-mono text-xs font-extrabold">
                        {item.step}
                      </span>
                      <h3 className="text-sm font-bold text-white">
                        {item.title}
                      </h3>
                    </div>
                    <p className="mt-2 text-xs leading-relaxed text-slate-200/90">
                      {item.body}
                    </p>
                  </div>
                  {idx < TUTORIAL_STEPS.length - 1 && (
                    <ArrowRight className="my-auto ml-1.5 hidden h-4 w-4 shrink-0 text-slate-500 md:block" />
                  )}
                </div>
              ))}
            </div>
          </section>
        )}

        {/* SIMPLE 4-STEP PIPELINE NAVIGATION BAR */}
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
                Step 1 · Review
              </p>
              <p className="mt-0.5 text-sm font-bold text-white">
                Review &amp; Publish
              </p>
              <p className="mt-0.5 text-[11px] text-slate-400">
                {data.drafts.length} AI drafts • {data.friendSubmissions.length}{" "}
                user tips
              </p>
            </div>
            <Newspaper className="h-5 w-5 text-cyan-400" />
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
                Step 2 · Sources
              </p>
              <p className="mt-0.5 text-sm font-bold text-white">
                Fetch News (7 Agents)
              </p>
              <p className="mt-0.5 text-[11px] text-slate-400">
                {data.totalStoriesCrawledToday} crawled today
              </p>
            </div>
            <Bot className="h-5 w-5 text-violet-400" />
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
                Step 3 · Mobile Feed
              </p>
              <p className="mt-0.5 text-sm font-bold text-white">
                Live &amp; Scheduled
              </p>
              <p className="mt-0.5 text-[11px] text-slate-400">
                {data.publishedDrops.length} live • {data.scheduledDrops.length}{" "}
                queued
              </p>
            </div>
            <Radio className="h-5 w-5 text-emerald-400" />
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
                Step 4 · Insights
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
        {/* TAB 1: REVIEW & PUBLISH (Clean 2-column Editor + Queue)          */}
        {/* ================================================================ */}
        {activeTab === "curate" && (
          <section className="grid grid-cols-1 gap-5 lg:grid-cols-12">
            {/* Left Queue List */}
            <div className="space-y-3 lg:col-span-5">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex rounded-xl border border-white/10 bg-[#131C31] p-1">
                  <button
                    type="button"
                    onClick={() => {
                      setQueueTab("drafts");
                      setSelectedId(data.drafts[0]?.id ?? null);
                      setIsEditing(false);
                    }}
                    className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                      queueTab === "drafts"
                        ? "bg-cyan-500 text-slate-950"
                        : "text-slate-300 hover:text-white"
                    }`}
                  >
                    AI Drafts ({data.drafts.length})
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setQueueTab("submissions");
                      setSelectedId(data.friendSubmissions[0]?.id ?? null);
                      setIsEditing(false);
                    }}
                    className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                      queueTab === "submissions"
                        ? "bg-violet-500 text-white"
                        : "text-slate-300 hover:text-white"
                    }`}
                  >
                    <Inbox className="h-3.5 w-3.5" />
                    Community ({data.friendSubmissions.length})
                  </button>
                </div>

                {queueTab === "drafts" && (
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
                )}
              </div>

              <div className="card-surface max-h-[560px] space-y-2 overflow-y-auto rounded-2xl p-3">
                {queueItems.length === 0 ? (
                  <div className="py-10 text-center">
                    <p className="text-sm font-medium text-slate-300">
                      {queueTab === "drafts"
                        ? "No pending AI drafts."
                        : "No pending community submissions."}
                    </p>
                    <p className="mt-1 text-xs text-slate-400">
                      {queueTab === "drafts"
                        ? "Click below to fetch fresh stories from all 7 channels."
                        : "Links submitted via the Mobile App + button appear here."}
                    </p>
                    {queueTab === "drafts" && (
                      <button
                        type="button"
                        onClick={() => setActiveTab("fetch")}
                        className="mt-4 rounded-full bg-cyan-400 px-4 py-2 text-xs font-bold text-slate-950"
                      >
                        Go to Fetch News →
                      </button>
                    )}
                  </div>
                ) : (
                  queueItems.map((item) => {
                    const selected = activeItem?.id === item.id;
                    return (
                      <button
                        key={item.id}
                        type="button"
                        onClick={() => {
                          setSelectedId(item.id);
                          setIsEditing(false);
                        }}
                        className={`block w-full rounded-xl border p-3.5 text-left transition ${
                          selected
                            ? "border-cyan-400/50 bg-cyan-500/12"
                            : "border-white/[0.06] bg-[#0D1528] hover:border-white/15"
                        }`}
                      >
                        <div className="flex items-center justify-between gap-2">
                          <span className="rounded bg-white/[0.07] px-2 py-0.5 font-mono text-[10px] font-semibold uppercase text-cyan-300">
                            {item.source === "rss" ? "AI NEWS" : item.source}
                          </span>
                          <div className="flex items-center gap-1.5">
                            {item.notify_instantly && (
                              <span className="rounded-full bg-rose-500/20 px-2 py-0.5 font-mono text-[10px] font-bold text-rose-300">
                                URGENT
                              </span>
                            )}
                            <span className="font-mono text-[11px] text-slate-400">
                              AI {item.ai_priority_score}%
                            </span>
                          </div>
                        </div>
                        <p className="mt-2 line-clamp-2 text-sm font-semibold leading-snug text-white">
                          {item.title}
                        </p>
                        <p className="mt-1 truncate font-mono text-[11px] text-slate-400">
                          {getDomain(item.url)} ·{" "}
                          {formatRelativeTime(item.created_at)}
                        </p>
                      </button>
                    );
                  })
                )}
              </div>
            </div>

            {/* Right Preview & One-Click Publish Panel */}
            <div className="lg:col-span-7">
              {activeItem ? (
                <div className="card-glow-border rounded-3xl p-6">
                  <div className="flex flex-wrap items-center justify-between gap-2 border-b border-white/[0.07] pb-4">
                    <div>
                      <p className="font-mono text-[10px] font-bold uppercase tracking-widest text-cyan-300">
                        MOBILE SHORT PREVIEW
                      </p>
                      <p className="mt-0.5 text-xs text-slate-400">
                        Publishing puts this story at{" "}
                        <strong className="text-white">Card #1</strong> on
                        everyone&apos;s phone immediately.
                      </p>
                    </div>
                    <a
                      href={activeItem.url}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="inline-flex items-center gap-1.5 rounded-full border border-white/12 bg-white/[0.05] px-3 py-1.5 text-xs font-medium text-cyan-200 hover:border-cyan-400/40"
                    >
                      Open Original
                      <ExternalLink className="h-3.5 w-3.5" />
                    </a>
                  </div>

                  {activeItem.og_image_url && (
                    <div className="mt-4 overflow-hidden rounded-2xl border border-white/10 bg-[#0A1020]">
                      <img
                        src={activeItem.og_image_url}
                        alt={activeItem.title}
                        className="h-44 w-full object-contain"
                      />
                    </div>
                  )}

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

                      {/* Clear Primary Actions */}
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
                                ? "Publishing..."
                                : "Approve & Publish Now (#1)"}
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
                              Queue for 9 AM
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
                              Publish to Mobile Now (#1)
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
                              Queue for 9 AM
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
                            ? "AI Rewriting..."
                            : "AI Rewrite"}
                        </button>

                        <button
                          type="button"
                          onClick={() => startEditing(activeItem)}
                          className="inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/[0.05] px-4 py-2.5 text-xs font-semibold text-slate-200 hover:text-white"
                        >
                          <Edit3 className="h-3.5 w-3.5" />
                          Edit Text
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
                          Dismiss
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
                    Run a live news fetch to pull fresh stories from Anthropic,
                    Reddit, OpenAI, HackerNews, GitHub, arXiv, and Global Press.
                  </p>
                </div>
              )}
            </div>
          </section>
        )}

        {/* ================================================================ */}
        {/* TAB 2: FETCH NEWS (7 Live Agents + Collapsible Console)          */}
        {/* ================================================================ */}
        {activeTab === "fetch" && (
          <section className="space-y-5">
            <div className="card-glow-border flex flex-wrap items-center justify-between gap-4 rounded-3xl p-6">
              <div>
                <h2 className="text-lg font-bold text-white">
                  Fetch Latest News From All 7 Channels
                </h2>
                <p className="mt-1 max-w-xl text-xs leading-relaxed text-slate-300">
                  Clicking this crawls all 7 sources concurrently, removes
                  duplicates already in Supabase, writes plain-English summaries
                  with Groq, and puts new items in your{" "}
                  <strong>Review &amp; Publish</strong> tab.
                </p>
              </div>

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
                  : "FETCH ALL 7 CHANNELS NOW"}
              </button>
            </div>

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

            {/* Collapsible Developer Console Logs */}
            <div className="overflow-hidden rounded-2xl border border-white/[0.08] bg-[#080D19]">
              <button
                type="button"
                onClick={() => setShowConsole((v) => !v)}
                className="flex w-full items-center justify-between bg-[#0F172A] px-4 py-3 text-left"
              >
                <span className="flex items-center gap-2 font-mono text-xs font-semibold text-slate-300">
                  <Terminal className="h-4 w-4 text-cyan-400" />
                  Live Crawler Logs ({consoleLogs.length} entries ·{" "}
                  {data.dailyTokensUsed.toLocaleString()} tokens used today)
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
                      Click Fetch All 7 Channels to see live execution logs.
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
        {/* TAB 3: LIVE ON MOBILE & SCHEDULED DROP                           */}
        {/* ================================================================ */}
        {activeTab === "live" && (
          <section className="grid grid-cols-1 gap-5 lg:grid-cols-12">
            {/* Currently Live on Mobile (Exact Card Order #1 -> #N) */}
            <div className="card-surface rounded-3xl p-5 lg:col-span-7">
              <div className="flex items-center justify-between border-b border-white/[0.07] pb-3.5">
                <div>
                  <h2 className="text-base font-bold text-white">
                    Live on Mobile Shorts Right Now ({data.publishedDrops.length})
                  </h2>
                  <p className="mt-0.5 text-xs text-slate-400">
                    Exact order users swipe through —{" "}
                    <strong className="text-cyan-300">
                      Card #1 is always the newest published story
                    </strong>
                    .
                  </p>
                </div>
                <Link
                  href="/"
                  className="rounded-full border border-cyan-400/35 bg-cyan-500/10 px-3 py-1 text-xs font-semibold text-cyan-200"
                >
                  Preview Feed ↗
                </Link>
              </div>

              <div className="mt-4 space-y-2.5">
                {data.publishedDrops.map((drop, idx) => (
                  <div
                    key={drop.id}
                    className="flex items-center justify-between gap-3 rounded-2xl border border-white/[0.07] bg-[#0D1528] p-3.5"
                  >
                    <div className="flex min-w-0 items-start gap-3">
                      <span
                        className={`flex h-7 w-7 shrink-0 items-center justify-center rounded-full font-mono text-xs font-extrabold ${
                          idx === 0
                            ? "bg-emerald-400 text-slate-950"
                            : "bg-white/10 text-cyan-300"
                        }`}
                      >
                        #{idx + 1}
                      </span>
                      <div className="min-w-0">
                        <p className="truncate text-sm font-semibold text-white">
                          {drop.title}
                        </p>
                        <p className="mt-0.5 font-mono text-[11px] text-slate-400">
                          {drop.source} · {drop.view_count} views ·{" "}
                          {drop.comment_count} comments ·{" "}
                          {formatRelativeTime(
                            drop.published_at ?? drop.created_at
                          )}
                        </p>
                      </div>
                    </div>

                    <div className="flex shrink-0 items-center gap-1.5">
                      <button
                        type="button"
                        disabled={busyId === drop.id || rewritingId === drop.id}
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
                      {idx > 0 && (
                        <button
                          type="button"
                          disabled={busyId === drop.id}
                          onClick={() =>
                            void handleSetDropStatus(
                              drop,
                              "published",
                              `Moved "${drop.title}" to Card #1 (Latest)!`
                            )
                          }
                          title="Bump to Card #1 (Top of Mobile Feed)"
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
                            `Moved "${drop.title}" back to Drafts.`
                          )
                        }
                        title="Unpublish back to drafts"
                        className="rounded-full border border-white/10 p-1.5 text-slate-400 hover:border-rose-400/40 hover:text-rose-300"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            </div>

            {/* Scheduled for 9 AM IST Drop */}
            <div className="space-y-4 lg:col-span-5">
              <div className="card-glow-border rounded-3xl p-5 text-center">
                <p className="font-mono text-[10px] font-bold uppercase tracking-widest text-cyan-300">
                  NEXT AUTOMATIC DROP (9:00 AM IST)
                </p>
                <p className="mt-1 font-mono text-3xl font-extrabold text-white">
                  {countdown}
                </p>
                <p className="mt-1 text-xs text-slate-400">
                  {data.scheduledDrops.length} story(ies) queued for release
                </p>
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
                  PUBLISH ALL SCHEDULED NOW
                </button>
              </div>

              <div className="card-surface rounded-3xl p-5">
                <h3 className="text-sm font-bold text-white">
                  Scheduled Queue ({data.scheduledDrops.length})
                </h3>
                <div className="mt-3 space-y-2.5">
                  {data.scheduledDrops.length === 0 ? (
                    <p className="py-6 text-center text-xs text-slate-400">
                      No stories scheduled yet. Use &ldquo;Queue for 9 AM&rdquo;
                      in Review &amp; Publish.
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
                        <div className="mt-2 flex items-center justify-between">
                          <span className="font-mono text-[10px] uppercase text-cyan-300">
                            {drop.source} · AI {drop.ai_priority_score}%
                          </span>
                          <button
                            type="button"
                            onClick={() =>
                              void handleSetDropStatus(drop, "published")
                            }
                            className="text-xs font-semibold text-emerald-300 hover:underline"
                          >
                            Publish Now →
                          </button>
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
                    No reactions or comments yet. Activity appears here in real
                    time as readers engage.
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
                          event.emoji || "🔥"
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
    </div>
  );
}
