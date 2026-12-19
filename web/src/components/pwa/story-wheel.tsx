"use client";

import { useMemo, useRef, useState } from "react";
import Link from "next/link";
import { ArrowRight, ChevronLeft, ChevronRight, RotateCw } from "lucide-react";

import type { GameRound } from "@/lib/game-ranks";

export interface StoryWheelItem {
  round: GameRound;
  wasMissed: boolean;
}

interface StoryWheelProps {
  items: StoryWheelItem[];
  isLight: boolean;
  isAmoled: boolean;
  onTick?: () => void;
  onReadDrop?: (dropId: string) => void;
  onFallbackClose?: () => void;
}

/**
 * Interactive 3D perspective rotatable Story Wheel.
 * Users can swipe/drag horizontally or tap neighboring cards/arrows to rotate
 * through today's real headlines and jump straight to the full story on Home.
 */
export function StoryWheel({
  items,
  isLight,
  isAmoled,
  onTick,
  onReadDrop,
  onFallbackClose,
}: StoryWheelProps) {
  const ordered = useMemo(() => {
    // Surface missed stories first so players immediately discover what they missed
    return [...items].sort((a, b) => Number(b.wasMissed) - Number(a.wasMissed));
  }, [items]);

  const [activeIndex, setActiveIndex] = useState(0);
  const [dragOffset, setDragOffset] = useState(0);
  const dragStartXRef = useRef<number | null>(null);

  const count = ordered.length;
  if (count === 0) return null;

  const safeActive = ((activeIndex % count) + count) % count;

  const stepTo = (nextIdx: number) => {
    if (count <= 1) return;
    const normalized = ((nextIdx % count) + count) % count;
    if (normalized !== safeActive) {
      setActiveIndex(normalized);
      onTick?.();
    }
  };

  const handlePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if ((e.target as HTMLElement).closest("button, a")) return;
    dragStartXRef.current = e.clientX;
    e.currentTarget.setPointerCapture(e.pointerId);
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (dragStartXRef.current === null) return;
    setDragOffset(e.clientX - dragStartXRef.current);
  };

  const handlePointerEnd = () => {
    if (dragStartXRef.current === null) return;
    const delta = dragOffset;
    dragStartXRef.current = null;
    setDragOffset(0);
    if (delta <= -38) {
      stepTo(safeActive + 1);
    } else if (delta >= 38) {
      stepTo(safeActive - 1);
    }
  };

  const cardBg = isLight
    ? "border-sky-200/90 bg-white text-slate-900 shadow-[0_14px_30px_rgba(14,165,233,0.16)]"
    : isAmoled
    ? "border-white/15 bg-[#0C1018] text-white shadow-[0_16px_34px_rgba(0,0,0,0.75)]"
    : "border-sky-400/25 bg-[#102242] text-white shadow-[0_16px_34px_rgba(0,0,0,0.48)]";

  const subText = isLight ? "text-slate-500" : "text-slate-400";

  return (
    <div className="space-y-2.5">
      <div className="flex items-center justify-between px-1">
        <span
          className={`inline-flex items-center gap-1.5 text-[11px] font-extrabold ${
            isLight ? "text-sky-700" : "text-cyan-200"
          }`}
        >
          <RotateCw className="h-3.5 w-3.5" />
          Spin the Story Wheel
        </span>
        <span className={`font-mono text-[10.5px] font-bold ${subText}`}>
          {safeActive + 1} / {count}
        </span>
      </div>

      {/* 3D Carousel Stage */}
      <div
        onPointerDown={handlePointerDown}
        onPointerMove={handlePointerMove}
        onPointerUp={handlePointerEnd}
        onPointerCancel={handlePointerEnd}
        className="relative mx-auto h-[182px] w-full touch-pan-y select-none overflow-hidden"
        style={{ perspective: "960px" }}
      >
        {ordered.map((item, idx) => {
          // Circular shortest offset around the wheel
          let rel = idx - safeActive;
          if (rel > count / 2) rel -= count;
          if (rel < -count / 2) rel += count;

          const dragFraction = Math.max(-0.85, Math.min(0.85, dragOffset / 160));
          const pos = rel + dragFraction;
          const absPos = Math.abs(pos);
          if (absPos > 2.2) return null;

          const translateX = pos * 118;
          const translateZ = -absPos * 90;
          const rotateY = -pos * 28;
          const scale = Math.max(0.76, 1 - absPos * 0.14);
          const opacity = Math.max(0, 1 - absPos * 0.42);
          const isFront = idx === safeActive;

          return (
            <div
              key={item.round.id}
              onClick={() => {
                if (!isFront) stepTo(idx);
              }}
              style={{
                transform: `translate3d(calc(-50% + ${translateX}px), -50%, ${translateZ}px) rotateY(${rotateY}deg) scale(${scale})`,
                opacity,
                zIndex: Math.round(30 - absPos * 10),
                transition:
                  dragStartXRef.current !== null
                    ? "none"
                    : "transform 340ms cubic-bezier(0.22, 1, 0.36, 1), opacity 280ms ease",
              }}
              className={`absolute left-1/2 top-1/2 flex h-[168px] w-[78%] max-w-[282px] flex-col justify-between rounded-[22px] border p-4 text-left ${cardBg} ${
                isFront ? "cursor-grab active:cursor-grabbing" : "cursor-pointer"
              }`}
            >
              <div>
                <div className="flex items-center justify-between gap-2">
                  <span
                    className={`inline-flex items-center rounded-full px-2 py-0.5 text-[9.5px] font-extrabold uppercase tracking-wide ${
                      item.wasMissed
                        ? isLight
                          ? "bg-amber-100 text-amber-800"
                          : "bg-amber-500/20 text-amber-200"
                        : isLight
                        ? "bg-emerald-100 text-emerald-700"
                        : "bg-emerald-500/20 text-emerald-300"
                    }`}
                  >
                    {item.wasMissed ? "Missed Headline" : "Caught · Real"}
                  </span>
                  <span className={`truncate text-[9.5px] font-bold uppercase ${subText}`}>
                    {item.round.source_tag}
                  </span>
                </div>

                <p className="mt-2 line-clamp-3 text-[13px] font-extrabold leading-snug">
                  {item.round.claim}
                </p>
              </div>

              <div className="flex items-center justify-between gap-2 pt-2">
                <span className={`text-[10px] font-medium ${subText}`}>
                  Swipe card to spin
                </span>

                {item.round.drop_id ? (
                  onReadDrop ? (
                    <button
                      type="button"
                      onClick={(e) => {
                        e.stopPropagation();
                        onReadDrop(item.round.drop_id!);
                      }}
                      className="inline-flex shrink-0 items-center gap-1 rounded-full bg-gradient-to-r from-sky-400 to-cyan-400 px-3 py-1.5 text-[11px] font-extrabold text-slate-950 shadow-sm transition hover:brightness-105 active:scale-95"
                    >
                      <span>Read</span>
                      <ArrowRight className="h-3 w-3" />
                    </button>
                  ) : (
                    <Link
                      href={`/drop/${item.round.drop_id}`}
                      onClick={(e) => {
                        e.stopPropagation();
                        onFallbackClose?.();
                      }}
                      className="inline-flex shrink-0 items-center gap-1 rounded-full bg-gradient-to-r from-sky-400 to-cyan-400 px-3 py-1.5 text-[11px] font-extrabold text-slate-950 shadow-sm transition hover:brightness-105 active:scale-95"
                    >
                      <span>Read</span>
                      <ArrowRight className="h-3 w-3" />
                    </Link>
                  )
                ) : (
                  <button
                    type="button"
                    onClick={(e) => {
                      e.stopPropagation();
                      onFallbackClose?.();
                    }}
                    className="inline-flex shrink-0 items-center gap-1 rounded-full border border-sky-400/35 bg-sky-500/15 px-3 py-1.5 text-[11px] font-bold text-sky-200"
                  >
                    <span>Home</span>
                    <ArrowRight className="h-3 w-3" />
                  </button>
                )}
              </div>
            </div>
          );
        })}
      </div>

      {/* Tactile Spin Controls & Dots */}
      {count > 1 && (
        <div className="flex items-center justify-center gap-3">
          <button
            type="button"
            onClick={() => stepTo(safeActive - 1)}
            aria-label="Previous headline"
            className={`flex h-7 w-7 items-center justify-center rounded-full border transition active:scale-90 ${
              isLight
                ? "border-sky-200 bg-white text-slate-700 hover:bg-sky-50"
                : "border-white/15 bg-white/10 text-white hover:bg-white/20"
            }`}
          >
            <ChevronLeft className="h-4 w-4" />
          </button>

          <div className="flex items-center gap-1.5">
            {ordered.map((item, idx) => (
              <button
                key={item.round.id}
                type="button"
                aria-label={`View headline ${idx + 1}`}
                onClick={() => stepTo(idx)}
                className={`h-1.5 rounded-full transition-all ${
                  idx === safeActive
                    ? "w-5 bg-sky-400"
                    : item.wasMissed
                    ? "w-1.5 bg-amber-400/60"
                    : isLight
                    ? "w-1.5 bg-slate-300"
                    : "w-1.5 bg-white/25"
                }`}
              />
            ))}
          </div>

          <button
            type="button"
            onClick={() => stepTo(safeActive + 1)}
            aria-label="Next headline"
            className={`flex h-7 w-7 items-center justify-center rounded-full border transition active:scale-90 ${
              isLight
                ? "border-sky-200 bg-white text-slate-700 hover:bg-sky-50"
                : "border-white/15 bg-white/10 text-white hover:bg-white/20"
            }`}
          >
            <ChevronRight className="h-4 w-4" />
          </button>
        </div>
      )}
    </div>
  );
}

