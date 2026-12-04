"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import {
  ArrowRight,
  CheckCircle2,
  FileText,
  Headphones,
  Link2,
  MessageSquare,
  Send,
  Sparkles,
  Zap,
} from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";

interface SlideItem {
  id: string;
  badge: string;
  title: string;
  description: string;
  darkAccent: string;
  lightAccent: string;
}

const SLIDES: SlideItem[] = [
  {
    id: "shorts",
    badge: "ONE STORY PER SCREEN",
    title: "Swipe Through Today's AI & Tech Shorts",
    description:
      "Live breakthroughs from top sources distilled into crisp takeaways, open the full story anytime.",
    darkAccent: "from-cyan-500/30 via-[#0D162B] to-violet-600/30",
    lightAccent: "from-sky-100 via-white to-violet-100",
  },
  {
    id: "audio",
    badge: "HANDS-FREE BRIEFING",
    title: "Top 5 News Audio & Live Transcript",
    description:
      "Tap once to hear the top 5 stories of the day or stream the full feed in audio while following along with a live word-highlighted transcript.",
    darkAccent: "from-violet-500/35 via-[#0D162B] to-rose-500/25",
    lightAccent: "from-violet-100 via-white to-rose-100",
  },
  {
    id: "contribute",
    badge: "COMMUNITY POWERED",
    title: "Contribute to Today's News",
    description:
      "Spotted an exciting AI tool, paper, or tech story? Submit the link right from the app — once verified, it gets published as a Short for everyone.",
    darkAccent: "from-amber-500/25 via-[#0D162B] to-cyan-500/30",
    lightAccent: "from-amber-100 via-white to-sky-100",
  },
  {
    id: "squad",
    badge: "REAL-TIME DISCUSSION",
    title: "React & Discuss Live",
    description:
      "Sign in with Google, GitHub, or LinkedIn to react on stories, join Squad Chat, and even dictate comments with your voice.",
    darkAccent: "from-emerald-500/30 via-[#0D162B] to-cyan-500/30",
    lightAccent: "from-emerald-100 via-white to-sky-100",
  },
];

function SlideVisual({
  slideId,
  isLight,
}: {
  slideId: string;
  isLight: boolean;
}) {
  const cardClass = isLight
    ? "border-slate-200 bg-white text-slate-900 shadow-[0_14px_32px_rgba(15,23,42,0.1)]"
    : "border-white/12 bg-[#111B30] text-white shadow-[0_18px_40px_rgba(2,6,23,0.7)]";

  if (slideId === "shorts") {
    return (
      <div
        className={`mx-auto w-full max-w-[285px] rounded-2xl border p-3.5 ${cardClass}`}
      >
        <div
          className={`flex h-24 items-end justify-between rounded-xl p-3 ${
            isLight
              ? "bg-gradient-to-br from-blue-600 via-indigo-600 to-violet-600"
              : "bg-gradient-to-br from-cyan-500/30 via-[#182747] to-violet-600/35"
          }`}
        >
          <span className="rounded-full border border-white/25 bg-black/45 px-2.5 py-0.5 font-mono text-[10px] font-bold text-white">
            HACKERNEWS · LIVE
          </span>
          <span className="rounded-full bg-black/50 px-2 py-0.5 font-mono text-[10px] text-white">
            1 / 5
          </span>
        </div>
        <div className="mt-3 space-y-2 text-left">
          <p
            className={`text-sm font-bold leading-snug ${
              isLight ? "text-slate-900" : "text-white"
            }`}
          >
            Open-Weights Reasoning Models Hit Sub-20ms Inference
          </p>
          <div
            className={`space-y-1.5 text-[11px] ${
              isLight ? "text-slate-600" : "text-slate-300"
            }`}
          >
            <p className="flex items-center gap-1.5">
              <span
                className={`h-1.5 w-1.5 shrink-0 rounded-full ${
                  isLight ? "bg-blue-500" : "bg-cyan-400"
                }`}
              />
              3x lower GPU memory with quantized KV cache.
            </p>
            <p className="flex items-center gap-1.5">
              <span
                className={`h-1.5 w-1.5 shrink-0 rounded-full ${
                  isLight ? "bg-blue-500" : "bg-cyan-400"
                }`}
              />
              Drop-in OpenAI-compatible local endpoint.
            </p>
          </div>
          <div
            className={`flex items-center justify-between border-t pt-2 text-[10px] font-semibold ${
              isLight
                ? "border-slate-200 text-blue-600"
                : "border-white/[0.07] text-cyan-300"
            }`}
          >
            <span>Read full story ↗</span>
            <span
              className={`rounded-full border px-2 py-0.5 ${
                isLight
                  ? "border-blue-200 bg-blue-50 text-blue-700"
                  : "border-cyan-400/30 bg-cyan-500/15 text-cyan-200"
              }`}
            >
              Squad Chat
            </span>
          </div>
        </div>
      </div>
    );
  }

  if (slideId === "audio") {
    return (
      <div
        className={`mx-auto w-full max-w-[285px] rounded-2xl border p-4 ${cardClass}`}
      >
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <span className="flex h-8 w-8 items-center justify-center rounded-full bg-gradient-to-tr from-violet-500 to-cyan-400 text-slate-950">
              <Headphones className="h-4 w-4" />
            </span>
            <div className="text-left">
              <p
                className={`text-xs font-bold ${
                  isLight ? "text-slate-900" : "text-white"
                }`}
              >
                Top 5 News Audio
              </p>
              <p
                className={`font-mono text-[10px] ${
                  isLight ? "text-blue-600" : "text-cyan-300"
                }`}
              >
                1.25x • Live Transcript
              </p>
            </div>
          </div>
          <div className="flex items-end gap-0.5">
            <span className="h-3 w-1 animate-pulse rounded-full bg-cyan-500" />
            <span className="h-5 w-1 animate-pulse rounded-full bg-violet-500" />
            <span className="h-4 w-1 animate-pulse rounded-full bg-blue-500" />
            <span className="h-6 w-1 animate-pulse rounded-full bg-rose-500" />
          </div>
        </div>

        <div className="mt-3.5 space-y-2 text-left font-mono text-[11px]">
          <div
            className={`rounded-xl border p-2.5 ${
              isLight
                ? "border-blue-200 bg-blue-50 text-slate-800"
                : "border-cyan-400/40 bg-cyan-500/12 text-cyan-100"
            }`}
          >
            <span
              className={`mr-1.5 rounded px-1.5 py-0.5 text-[9px] font-bold ${
                isLight
                  ? "bg-blue-600 text-white"
                  : "bg-cyan-400 text-slate-950"
              }`}
            >
              #1
            </span>
            The top 5 news of the day are: 1. New open-weights model ships...
          </div>
          <div
            className={`rounded-xl border p-2 ${
              isLight
                ? "border-slate-200 bg-slate-50 text-slate-500"
                : "border-white/[0.06] bg-white/[0.03] text-slate-400"
            }`}
          >
            <span
              className={`mr-1.5 rounded px-1.5 py-0.5 text-[9px] font-bold ${
                isLight
                  ? "bg-slate-200 text-slate-700"
                  : "bg-white/10 text-cyan-300"
              }`}
            >
              #2
            </span>
            GitHub trending Rust rewrite engine crosses 13k stars...
          </div>
        </div>
      </div>
    );
  }

  if (slideId === "contribute") {
    return (
      <div
        className={`mx-auto w-full max-w-[285px] rounded-2xl border p-4 text-left ${cardClass}`}
      >
        <div
          className={`flex items-center justify-between border-b pb-2.5 ${
            isLight ? "border-slate-200" : "border-white/[0.07]"
          }`}
        >
          <span
            className={`flex items-center gap-1.5 text-xs font-bold ${
              isLight ? "text-slate-900" : "text-white"
            }`}
          >
            <Send
              className={`h-3.5 w-3.5 ${
                isLight ? "text-blue-600" : "text-cyan-400"
              }`}
            />
            Drop a Story
          </span>
          <span
            className={`rounded-full px-2 py-0.5 font-mono text-[9px] font-bold ${
              isLight
                ? "bg-amber-100 text-amber-800"
                : "bg-amber-500/15 text-amber-300"
            }`}
          >
            YOU CAN CONTRIBUTE
          </span>
        </div>

        <div className="mt-3 space-y-2.5">
          <div
            className={`flex items-center gap-2 rounded-xl border px-2.5 py-2 font-mono text-[11px] ${
              isLight
                ? "border-slate-200 bg-slate-50 text-slate-700"
                : "border-white/10 bg-white/[0.04] text-slate-200"
            }`}
          >
            <Link2
              className={`h-3.5 w-3.5 shrink-0 ${
                isLight ? "text-blue-600" : "text-cyan-400"
              }`}
            />
            <span className="truncate">github.com/open-ai-agent-kit</span>
          </div>

          <div
            className={`rounded-xl p-2.5 text-[11px] leading-snug ${
              isLight
                ? "bg-slate-100 text-slate-600"
                : "bg-white/[0.04] text-slate-300"
            }`}
          >
            &ldquo;Super fast local coding agent — just hit 12k stars
            today!&rdquo;
          </div>

          <div
            className={`flex items-center justify-between rounded-xl border px-2.5 py-2 text-[11px] font-semibold ${
              isLight
                ? "border-emerald-200 bg-emerald-50 text-emerald-700"
                : "border-emerald-400/25 bg-emerald-500/10 text-emerald-300"
            }`}
          >
            <span className="flex items-center gap-1.5">
              <CheckCircle2 className="h-3.5 w-3.5" />
              Verified &amp; published to feed
            </span>
            <span className="font-mono text-[9px] font-bold">#1</span>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div
      className={`mx-auto w-full max-w-[285px] rounded-2xl border p-4 ${cardClass}`}
    >
      <div
        className={`flex items-center justify-between border-b pb-2.5 ${
          isLight ? "border-slate-200" : "border-white/[0.07]"
        }`}
      >
        <span
          className={`flex items-center gap-1.5 text-xs font-bold ${
            isLight ? "text-slate-900" : "text-white"
          }`}
        >
          <MessageSquare
            className={`h-3.5 w-3.5 ${
              isLight ? "text-blue-600" : "text-cyan-400"
            }`}
          />
          Squad Chat
        </span>
        <span className="inline-flex items-center gap-1 font-mono text-[10px] font-semibold text-emerald-500">
          <span className="h-1.5 w-1.5 rounded-full bg-emerald-500" />
          LIVE
        </span>
      </div>

      <div className="mt-3 space-y-2.5 text-left text-xs">
        <div
          className={`rounded-xl p-2.5 ${
            isLight
              ? "bg-slate-100 text-slate-700"
              : "bg-white/[0.04] text-slate-200"
          }`}
        >
          <span
            className={`font-semibold ${
              isLight ? "text-slate-900" : "text-white"
            }`}
          >
            Alex:
          </span>{" "}
          Shipping this in our weekend build!
        </div>
        <div
          className={`rounded-xl p-2.5 ${
            isLight
              ? "bg-slate-100 text-slate-700"
              : "bg-white/[0.04] text-slate-200"
          }`}
        >
          <span
            className={`font-semibold ${
              isLight ? "text-slate-900" : "text-white"
            }`}
          >
            Priya:
          </span>{" "}
          <span
            className={`font-semibold ${
              isLight ? "text-blue-600" : "text-cyan-400"
            }`}
          >
            @Alex
          </span>{" "}
          check the latency benchmark in bullet 2.
        </div>
      </div>

      <div className="mt-3 flex items-center justify-between pt-1">
        <div className="flex gap-1.5 text-xs">
          <span
            className={`rounded-full border px-2.5 py-0.5 ${
              isLight
                ? "border-blue-200 bg-blue-50 text-slate-800"
                : "border-cyan-400/40 bg-cyan-500/15 text-white"
            }`}
          >
            🔥 14
          </span>
          <span
            className={`rounded-full border px-2.5 py-0.5 ${
              isLight
                ? "border-slate-200 bg-slate-50 text-slate-700"
                : "border-white/10 bg-white/[0.04] text-slate-200"
            }`}
          >
            🚀 9
          </span>
          <span
            className={`rounded-full border px-2.5 py-0.5 ${
              isLight
                ? "border-slate-200 bg-slate-50 text-slate-700"
                : "border-white/10 bg-white/[0.04] text-slate-200"
            }`}
          >
            🤯 6
          </span>
        </div>
        <span
          className={`inline-flex items-center gap-1 font-mono text-[10px] font-semibold ${
            isLight ? "text-blue-600" : "text-cyan-300"
          }`}
        >
          <FileText className="h-3 w-3" />
          Voice
        </span>
      </div>
    </div>
  );
}

export function OnboardingClient() {
  const router = useRouter();
  const { preferences } = usePreferences();
  const [step, setStep] = useState(0);
  const swipeStartRef = useRef<{ x: number; y: number } | null>(null);

  const isLight = preferences.theme === "light";
  const currentSlide = SLIDES[step];
  const isLastSlide = step === SLIDES.length - 1;

  const completeOnboardingAndGoToAuth = useCallback(() => {
    document.cookie = "dd_onboarded=1; path=/; max-age=31536000; samesite=lax";
    router.push("/login?from=onboarding");
  }, [router]);

  const goNextSlide = useCallback(() => {
    if (step < SLIDES.length - 1) {
      setStep((prev) => prev + 1);
      return;
    }
    completeOnboardingAndGoToAuth();
  }, [completeOnboardingAndGoToAuth, step]);

  const goPrevSlide = useCallback(() => {
    setStep((prev) => Math.max(0, prev - 1));
  }, []);

  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "ArrowRight") {
        goNextSlide();
      } else if (event.key === "ArrowLeft") {
        goPrevSlide();
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [goNextSlide, goPrevSlide]);

  const handleSwipeStart = (clientX: number, clientY: number) => {
    swipeStartRef.current = { x: clientX, y: clientY };
  };

  const handleSwipeEnd = (clientX: number, clientY: number) => {
    const start = swipeStartRef.current;
    swipeStartRef.current = null;
    if (!start) return;

    const deltaX = clientX - start.x;
    const deltaY = clientY - start.y;
    if (Math.abs(deltaX) < 45 || Math.abs(deltaX) <= Math.abs(deltaY)) {
      return;
    }

    if (deltaX < 0) {
      goNextSlide();
    } else {
      goPrevSlide();
    }
  };

  return (
    <div
      onTouchStart={(e) => {
        const touch = e.changedTouches[0];
        if (touch) handleSwipeStart(touch.clientX, touch.clientY);
      }}
      onTouchEnd={(e) => {
        const touch = e.changedTouches[0];
        if (touch) handleSwipeEnd(touch.clientX, touch.clientY);
      }}
      onPointerDown={(e) => {
        if (e.pointerType === "mouse") {
          handleSwipeStart(e.clientX, e.clientY);
        }
      }}
      onPointerUp={(e) => {
        if (e.pointerType === "mouse") {
          handleSwipeEnd(e.clientX, e.clientY);
        }
      }}
      className="flex min-h-[calc(100dvh-2rem)] touch-pan-y select-none flex-col justify-between py-2"
    >
      {/* Top Bar */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2">
          <img
            src="/logo.png"
            alt="Daily Drop"
            className="h-7 w-7 rounded-lg border border-white/10 shadow-sm"
          />
          <span className="brand-gradient-text text-lg font-extrabold tracking-tight">
            DAILY DROP
          </span>
        </div>

        <button
          type="button"
          onClick={completeOnboardingAndGoToAuth}
          className={`rounded-full border px-3.5 py-1 text-xs font-semibold transition ${
            isLight
              ? "border-slate-300 bg-white text-slate-700 shadow-sm hover:border-blue-400 hover:text-slate-900"
              : "border-white/10 bg-white/[0.04] text-slate-300 hover:border-cyan-400/40 hover:text-white"
          }`}
        >
          Skip
        </button>
      </div>

      {/* Center Hero Visual + Copy */}
      <div
        key={currentSlide.id}
        className="animate-dd-fade-up my-auto flex flex-col items-center py-6 text-center"
      >
        <div
          className={`relative flex w-full items-center justify-center rounded-3xl border bg-gradient-to-br px-4 py-7 ${
            isLight
              ? `border-slate-200 ${currentSlide.lightAccent}`
              : `border-white/[0.08] ${currentSlide.darkAccent}`
          }`}
        >
          <SlideVisual slideId={currentSlide.id} isLight={isLight} />
        </div>

        <div
          className={`mt-7 inline-flex items-center gap-1.5 rounded-full border px-3 py-1 font-mono text-[10px] font-bold tracking-widest ${
            isLight
              ? "border-blue-200 bg-blue-50 text-blue-700"
              : "border-cyan-400/25 bg-cyan-500/10 text-cyan-300"
          }`}
        >
          {step === 0 ? (
            <Zap className="h-3 w-3" />
          ) : (
            <Sparkles className="h-3 w-3" />
          )}
          {currentSlide.badge}
        </div>

        <h1
          className={`mt-3 text-[26px] font-extrabold leading-tight tracking-tight ${
            isLight ? "text-slate-900" : "text-white"
          }`}
        >
          {currentSlide.title}
        </h1>

        <p
          className={`mt-3 max-w-[340px] text-[14.5px] leading-relaxed ${
            isLight ? "text-slate-600" : "text-slate-300"
          }`}
        >
          {currentSlide.description}
        </p>
      </div>

      {/* Bottom Dots & CTA */}
      <div className="space-y-5 pb-3">
        <div className="flex items-center justify-center gap-2">
          {SLIDES.map((slide, idx) => (
            <button
              key={slide.id}
              type="button"
              aria-label={`Go to slide ${idx + 1}`}
              onClick={() => setStep(idx)}
              className={`h-2 rounded-full transition-all ${
                idx === step
                  ? isLight
                    ? "w-8 bg-gradient-to-r from-blue-600 to-violet-600"
                    : "w-8 bg-gradient-to-r from-violet-400 to-cyan-400"
                  : isLight
                    ? "w-2 bg-slate-300 hover:bg-slate-400"
                    : "w-2 bg-white/20 hover:bg-white/40"
              }`}
            />
          ))}
        </div>

        <button
          type="button"
          onClick={goNextSlide}
          className={`flex w-full items-center justify-center gap-2 rounded-full py-3.5 text-sm font-extrabold tracking-wide transition hover:brightness-110 active:scale-[0.99] ${
            isLight
              ? "bg-gradient-to-r from-blue-600 via-indigo-600 to-violet-600 text-white shadow-[0_10px_24px_rgba(37,99,235,0.28)]"
              : "cta-gradient text-slate-950 shadow-glow"
          }`}
        >
          <span>{isLastSlide ? "Continue to Sign In" : "Next"}</span>
          <ArrowRight className="h-4 w-4 stroke-[2.6]" />
        </button>
      </div>
    </div>
  );
}
