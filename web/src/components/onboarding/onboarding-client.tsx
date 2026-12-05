"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { ArrowRight, Headphones, Plus } from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";

interface SlideItem {
  id: "shorts" | "audio" | "contribute" | "community";
  title: string;
  subtitle: string;
}

const SLIDES: SlideItem[] = [
  {
    id: "shorts",
    title: "AI & Tech in 60 Seconds",
    subtitle: "Crisp stories distilled for busy builders.",
  },
  {
    id: "audio",
    title: "Top News Audio",
    subtitle: "Hands-free briefings with live subtitles.",
  },
  {
    id: "contribute",
    title: "Drop a Story",
    subtitle: "Share great tech links with everyone.",
  },
  {
    id: "community",
    title: "React & Discuss Live",
    subtitle: "Join real-time Squad Chat on every story.",
  },
];

function AnimatedSlideStage({
  slideId,
  isLight,
}: {
  slideId: SlideItem["id"];
  isLight: boolean;
}) {
  if (slideId === "shorts") {
    return (
      <div className="relative flex h-56 w-56 items-center justify-center">
        <div
          className={`absolute h-44 w-44 rounded-full blur-2xl ${
            isLight ? "bg-indigo-200/70" : "bg-indigo-500/20"
          }`}
        />
        <div className="relative flex h-32 w-32 items-center justify-center">
          <svg
            viewBox="0 0 36 48"
            aria-hidden
            className="animate-dd-drop relative z-10 h-16 w-12 drop-shadow-[0_10px_24px_rgba(79,70,229,0.45)]"
          >
            <defs>
              <linearGradient id="obDropGrad" x1="0%" y1="0%" x2="100%" y2="100%">
                <stop offset="0%" stopColor="#6366F1" />
                <stop offset="55%" stopColor="#3B82F6" />
                <stop offset="100%" stopColor="#38BDF8" />
              </linearGradient>
            </defs>
            <path
              d="M18 3 C18 3 5 20.5 5 30.5 C5 38 10.8 44 18 44 C25.2 44 31 38 31 30.5 C31 20.5 18 3 18 3 Z"
              fill="url(#obDropGrad)"
            />
            <ellipse
              cx="13.5"
              cy="28"
              rx="2.6"
              ry="5"
              transform="rotate(-18 13.5 28)"
              fill="rgba(255,255,255,0.45)"
            />
          </svg>
          <span
            aria-hidden
            className={`animate-dd-ripple absolute bottom-2 h-6 w-16 rounded-full border-2 ${
              isLight ? "border-indigo-500/60" : "border-cyan-400/70"
            }`}
          />
          <span
            aria-hidden
            className={`animate-dd-ripple-delayed absolute bottom-2 h-6 w-16 rounded-full border ${
              isLight ? "border-sky-500/45" : "border-violet-400/55"
            }`}
          />
        </div>
      </div>
    );
  }

  if (slideId === "audio") {
    const bars = [
      { h: "h-7", delay: "0ms", color: "bg-indigo-500" },
      { h: "h-12", delay: "120ms", color: "bg-blue-500" },
      { h: "h-16", delay: "240ms", color: "bg-sky-400" },
      { h: "h-11", delay: "360ms", color: "bg-violet-500" },
      { h: "h-14", delay: "480ms", color: "bg-indigo-500" },
      { h: "h-9", delay: "600ms", color: "bg-cyan-400" },
      { h: "h-6", delay: "720ms", color: "bg-blue-500" },
    ];
    return (
      <div className="relative flex h-56 w-full max-w-[280px] flex-col items-center justify-center">
        <div
          className={`absolute h-40 w-40 rounded-full blur-2xl ${
            isLight ? "bg-sky-200/70" : "bg-cyan-500/20"
          }`}
        />
        <div className="relative z-10 flex h-20 items-center justify-center gap-2">
          {bars.map((bar, idx) => (
            <span
              key={idx}
              style={{ animationDelay: bar.delay }}
              className={`animate-dd-wave w-2 origin-center rounded-full ${bar.h} ${bar.color}`}
            />
          ))}
        </div>
        <div
          className={`relative z-10 mt-5 inline-flex items-center gap-2 rounded-full border px-4 py-1.5 text-xs font-semibold shadow-sm ${
            isLight
              ? "border-slate-200 bg-white text-slate-800"
              : "border-white/12 bg-white/[0.06] text-slate-100"
          }`}
        >
          <Headphones className="h-3.5 w-3.5 text-indigo-500" />
          <span>Top News · Live</span>
        </div>
      </div>
    );
  }

  if (slideId === "contribute") {
    return (
      <div className="relative flex h-56 w-56 items-center justify-center">
        <span
          aria-hidden
          className={`animate-dd-radar absolute h-28 w-28 rounded-full border-2 ${
            isLight ? "border-indigo-400/50" : "border-cyan-400/50"
          }`}
        />
        <span
          aria-hidden
          style={{ animationDelay: "700ms" }}
          className={`animate-dd-radar absolute h-28 w-28 rounded-full border ${
            isLight ? "border-sky-400/40" : "border-violet-400/40"
          }`}
        />
        <div className="relative z-10 flex h-20 w-20 items-center justify-center rounded-full bg-gradient-to-tr from-[#6366F1] via-[#3B82F6] to-[#38BDF8] text-white shadow-[0_14px_34px_rgba(79,70,229,0.4)]">
          <Plus className="h-9 w-9 stroke-[2.6]" />
        </div>
      </div>
    );
  }

  return (
    <div className="relative flex h-56 w-full max-w-[270px] flex-col items-center justify-center gap-3">
      <div
        className={`animate-dd-float self-start rounded-2xl rounded-bl-sm border px-4 py-2.5 text-left text-xs font-medium shadow-sm ${
          isLight
            ? "border-slate-200 bg-white text-slate-800"
            : "border-white/12 bg-white/[0.07] text-slate-100"
        }`}
      >
        Shipping this in our weekend build!
      </div>
      <div
        style={{ animationDelay: "450ms" }}
        className="animate-dd-float self-end rounded-2xl rounded-br-sm bg-gradient-to-r from-[#6366F1] to-[#3B82F6] px-4 py-2.5 text-left text-xs font-medium text-white shadow-sm"
      >
        That benchmark is wild
      </div>
      <div className="mt-1 flex items-center gap-2.5">
        {[
          { emoji: "🔥", delay: "0ms" },
          { emoji: "🚀", delay: "280ms" },
          { emoji: "🤯", delay: "560ms" },
        ].map((item) => (
          <span
            key={item.emoji}
            style={{ animationDelay: item.delay }}
            className={`animate-dd-pop flex h-10 w-10 items-center justify-center rounded-full border text-base shadow-sm ${
              isLight
                ? "border-slate-200 bg-white"
                : "border-white/12 bg-white/[0.06]"
            }`}
          >
            {item.emoji}
          </span>
        ))}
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
  const isAmoled = preferences.theme === "amoled";
  const currentSlide = SLIDES[step];
  const isLastSlide = step === SLIDES.length - 1;

  const surfaceClass = isLight
    ? "bg-[#F8FAFC] text-slate-900"
    : isAmoled
    ? "bg-black text-white"
    : "bg-[#090F1E] text-white";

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
      if (event.key === "ArrowRight") goNextSlide();
      else if (event.key === "ArrowLeft") goPrevSlide();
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
    if (Math.abs(deltaX) < 45 || Math.abs(deltaX) <= Math.abs(deltaY)) return;

    if (deltaX < 0) goNextSlide();
    else goPrevSlide();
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
        if (e.pointerType === "mouse") handleSwipeStart(e.clientX, e.clientY);
      }}
      onPointerUp={(e) => {
        if (e.pointerType === "mouse") handleSwipeEnd(e.clientX, e.clientY);
      }}
      className={`flex min-h-dvh touch-pan-y select-none flex-col justify-between px-6 pb-8 pt-5 ${surfaceClass}`}
    >
      {/* Clean Top Bar with Circular Logo */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2.5">
          <img
            src="/logo.png"
            alt="Daily Drop"
            className="h-7 w-7 rounded-full border border-white/15 object-cover shadow-sm"
          />
          <span className="text-[16px] font-bold tracking-tight">Daily Drop</span>
        </div>

        <button
          type="button"
          onClick={completeOnboardingAndGoToAuth}
          className={`rounded-full px-3 py-1 text-xs font-semibold transition ${
            isLight
              ? "text-slate-500 hover:bg-slate-200/70 hover:text-slate-900"
              : "text-slate-400 hover:bg-white/10 hover:text-white"
          }`}
        >
          Skip
        </button>
      </div>

      {/* Animated Center Stage & Concise Copy */}
      <div
        key={currentSlide.id}
        className="animate-dd-fade-up my-auto flex flex-col items-center py-6 text-center"
      >
        <AnimatedSlideStage slideId={currentSlide.id} isLight={isLight} />

        <h1 className="mt-6 text-[26px] font-extrabold leading-tight tracking-tight">
          {currentSlide.title}
        </h1>
        <p
          className={`mt-2 max-w-[300px] text-sm leading-relaxed ${
            isLight ? "text-slate-500" : "text-slate-400"
          }`}
        >
          {currentSlide.subtitle}
        </p>
      </div>

      {/* Bottom Indicators & Primary CTA */}
      <div className="space-y-5">
        <div className="flex items-center justify-center gap-2">
          {SLIDES.map((slide, idx) => (
            <button
              key={slide.id}
              type="button"
              aria-label={`Slide ${idx + 1}`}
              onClick={() => setStep(idx)}
              className={`h-2 rounded-full transition-all ${
                idx === step
                  ? "w-7 bg-gradient-to-r from-[#6366F1] to-[#3B82F6]"
                  : isLight
                  ? "w-2 bg-slate-300"
                  : "w-2 bg-white/20"
              }`}
            />
          ))}
        </div>

        <button
          type="button"
          onClick={goNextSlide}
          className="flex w-full items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#6366F1] via-[#4F46E5] to-[#3B82F6] py-3.5 text-sm font-bold text-white shadow-[0_10px_28px_rgba(79,70,229,0.28)] transition hover:brightness-105 active:scale-[0.98]"
        >
          <span>{isLastSlide ? "Get Started" : "Next"}</span>
          <ArrowRight className="h-4 w-4 stroke-[2.5]" />
        </button>
      </div>
    </div>
  );
}
