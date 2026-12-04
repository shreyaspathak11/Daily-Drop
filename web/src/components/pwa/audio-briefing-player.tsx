"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import Link from "next/link";
import {
  Check,
  ChevronDown,
  ChevronUp,
  Copy,
  FileText,
  Headphones,
  Pause,
  Play,
  SkipBack,
  SkipForward,
  Volume2,
  X,
} from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";
import {
  buildAudioBriefingScript,
  formatDuration,
  type AudioBriefingMode,
} from "@/lib/audio-briefing";
import type { DropWithMeta } from "@/types/database";

interface AudioBriefingPlayerProps {
  drops: DropWithMeta[];
  open: boolean;
  mode: AudioBriefingMode;
  singleDropId?: string;
  autoPlaySignal: number;
  onModeChange: (mode: AudioBriefingMode) => void;
  onClose: () => void;
  onJumpToDrop?: (dropId: string) => void;
}

const SPEEDS = [1, 1.25, 1.5, 1.75];

function renderHighlightedSegment(
  text: string,
  charIndex: number,
  isActive: boolean,
  isLight: boolean
) {
  if (!isActive || charIndex <= 0) {
    return <span>{text}</span>;
  }

  const clamped = Math.min(text.length, charIndex);
  // Find word end around charIndex for crisp live caption highlight
  const nextSpace = text.indexOf(" ", clamped);
  const wordEnd = nextSpace === -1 ? text.length : nextSpace;
  const spokenPart = text.slice(0, clamped);
  const currentWord = text.slice(clamped, wordEnd);
  const remainingPart = text.slice(wordEnd);

  return (
    <>
      <span className={isLight ? "text-blue-700" : "text-cyan-200"}>
        {spokenPart}
      </span>
      <span
        className={`rounded px-0.5 font-semibold ${
          isLight ? "bg-blue-100 text-blue-900" : "bg-cyan-400/30 text-white"
        }`}
      >
        {currentWord}
      </span>
      <span className={isLight ? "text-slate-600" : "text-slate-300"}>
        {remainingPart}
      </span>
    </>
  );
}

export function AudioBriefingPlayer({
  drops,
  open,
  mode,
  singleDropId,
  autoPlaySignal,
  onModeChange,
  onClose,
  onJumpToDrop,
}: AudioBriefingPlayerProps) {
  const script = useMemo(
    () => buildAudioBriefingScript(drops, mode, singleDropId),
    [drops, mode, singleDropId]
  );

  const { preferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const [isPlaying, setIsPlaying] = useState(false);
  const [activeIndex, setActiveIndex] = useState(0);
  const [charIndex, setCharIndex] = useState(0);
  const [rateIndex, setRateIndex] = useState(() => {
    const idx = SPEEDS.indexOf(preferences.audioSpeed);
    return idx >= 0 ? idx : 0;
  });

  useEffect(() => {
    const idx = SPEEDS.indexOf(preferences.audioSpeed);
    if (idx >= 0) {
      setRateIndex(idx);
    }
  }, [preferences.audioSpeed]);
  const [minimized, setMinimized] = useState(false);
  const [copied, setCopied] = useState(false);
  const [speechSupported, setSpeechSupported] = useState(true);
  const [voices, setVoices] = useState<SpeechSynthesisVoice[]>([]);
  const [selectedVoiceUri, setSelectedVoiceUri] = useState<string>("");

  const playbackRate = SPEEDS[rateIndex];
  const segmentRefs = useRef<Array<HTMLButtonElement | null>>([]);
  const intentionalStopRef = useRef(false);

  useEffect(() => {
    if (typeof window === "undefined" || !("speechSynthesis" in window)) {
      setSpeechSupported(false);
      return;
    }

    const loadVoices = () => {
      const available = window.speechSynthesis
        .getVoices()
        .filter((v) => v.lang.toLowerCase().startsWith("en"));
      setVoices(available);
      if (!selectedVoiceUri && available.length > 0) {
        const preferred =
          available.find((v) => /natural|google|samantha|aria|jenny|zira/i.test(v.name)) ||
          available[0];
        setSelectedVoiceUri(preferred.voiceURI);
      }
    };

    loadVoices();
    window.speechSynthesis.addEventListener?.("voiceschanged", loadVoices);
    return () => {
      window.speechSynthesis.removeEventListener?.("voiceschanged", loadVoices);
    };
  }, [selectedVoiceUri]);

  const stopSpeech = useCallback(() => {
    intentionalStopRef.current = true;
    if (typeof window !== "undefined" && "speechSynthesis" in window) {
      window.speechSynthesis.cancel();
    }
    setIsPlaying(false);
    setCharIndex(0);
  }, []);

  const speakFromIndex = useCallback(
    (index: number, overrideRate?: number) => {
      if (
        typeof window === "undefined" ||
        !("speechSynthesis" in window) ||
        script.segments.length === 0
      ) {
        return;
      }

      if (index < 0 || index >= script.segments.length) {
        stopSpeech();
        setActiveIndex(0);
        return;
      }

      intentionalStopRef.current = true;
      window.speechSynthesis.cancel();

      const segment = script.segments[index];
      setActiveIndex(index);
      setCharIndex(0);
      setIsPlaying(true);

      if (segment.dropId && onJumpToDrop) {
        onJumpToDrop(segment.dropId);
      }

      const utterance = new SpeechSynthesisUtterance(segment.spokenText);
      utterance.rate = overrideRate ?? playbackRate;
      utterance.pitch = 1.0;

      const chosenVoice = voices.find((v) => v.voiceURI === selectedVoiceUri);
      if (chosenVoice) {
        utterance.voice = chosenVoice;
      }

      utterance.onboundary = (event) => {
        if (typeof event.charIndex === "number") {
          setCharIndex(event.charIndex);
        }
      };

      utterance.onend = () => {
        if (intentionalStopRef.current) return;
        const nextIndex = index + 1;
        if (nextIndex < script.segments.length) {
          speakFromIndex(nextIndex, overrideRate ?? playbackRate);
        } else {
          setIsPlaying(false);
          setCharIndex(0);
        }
      };

      utterance.onerror = () => {
        if (!intentionalStopRef.current) {
          setIsPlaying(false);
        }
      };

      intentionalStopRef.current = false;
      window.speechSynthesis.speak(utterance);
    },
    [onJumpToDrop, playbackRate, script.segments, selectedVoiceUri, stopSpeech, voices]
  );

  // Stop speech when unmounting
  useEffect(() => {
    return () => {
      if (typeof window !== "undefined" && "speechSynthesis" in window) {
        window.speechSynthesis.cancel();
      }
    };
  }, []);

  // Auto-play whenever user clicks a Listen / Top 5 Audio trigger
  const lastSignalRef = useRef(0);
  useEffect(() => {
    if (autoPlaySignal > 0 && autoPlaySignal !== lastSignalRef.current) {
      lastSignalRef.current = autoPlaySignal;
      setMinimized(false);
      setActiveIndex(0);
      if (script.segments.length > 0) {
        const timer = setTimeout(() => {
          speakFromIndex(0);
        }, 120);
        return () => clearTimeout(timer);
      }
    }
  }, [autoPlaySignal, script.segments.length, speakFromIndex]);

  // Reset playback when switching modes while open
  const prevModeRef = useRef(mode);
  useEffect(() => {
    if (prevModeRef.current !== mode) {
      prevModeRef.current = mode;
      stopSpeech();
      setActiveIndex(0);
    }
  }, [mode, stopSpeech]);

  // Keep active transcript segment visible
  useEffect(() => {
    if (!minimized && open) {
      segmentRefs.current[activeIndex]?.scrollIntoView({
        behavior: "smooth",
        block: "nearest",
      });
    }
  }, [activeIndex, minimized, open]);

  const handleTogglePlay = () => {
    if (isPlaying) {
      stopSpeech();
    } else {
      speakFromIndex(activeIndex);
    }
  };

  const handleCycleSpeed = () => {
    const nextIdx = (rateIndex + 1) % SPEEDS.length;
    setRateIndex(nextIdx);
    if (isPlaying) {
      speakFromIndex(activeIndex, SPEEDS[nextIdx]);
    }
  };

  const handleCopyTranscript = async () => {
    const fullText = script.segments
      .map((s) => `[${s.badge}] ${s.spokenText}`)
      .join("\n\n");
    try {
      await navigator.clipboard.writeText(fullText);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      // Clipboard unavailable
    }
  };

  if (!open && !isPlaying) {
    return null;
  }

  const activeSegment = script.segments[activeIndex] ?? script.segments[0];

  // Compact floating mini-player so user can keep swiping Shorts while listening
  if (minimized) {
    return (
      <div
        className={`fixed bottom-[74px] left-1/2 z-40 w-[calc(100%-24px)] max-w-[416px] -translate-x-1/2 rounded-2xl border p-3 backdrop-blur-xl ${
          isLight
            ? "border-blue-200 bg-white/95 shadow-[0_12px_32px_rgba(15,23,42,0.14)]"
            : "border-cyan-400/35 bg-[#0F1A32]/95 shadow-[0_12px_36px_rgba(3,7,18,0.85)]"
        }`}
      >
        <div className="flex items-center gap-3">
          <button
            type="button"
            onClick={handleTogglePlay}
            aria-label={isPlaying ? "Pause audio" : "Play audio"}
            className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-gradient-to-tr from-violet-500 to-cyan-400 text-slate-950 shadow-glow"
          >
            {isPlaying ? (
              <Pause className="h-4 w-4 fill-current" />
            ) : (
              <Play className="h-4 w-4 translate-x-0.5 fill-current" />
            )}
          </button>

          <button
            type="button"
            onClick={() => setMinimized(false)}
            className="min-w-0 flex-1 text-left"
          >
            <div className="flex items-center gap-1.5">
              <span
                className={`rounded px-1.5 py-0.5 font-mono text-[10px] font-bold ${
                  isLight
                    ? "bg-blue-50 text-blue-700"
                    : "bg-cyan-500/20 text-cyan-300"
                }`}
              >
                {activeSegment?.badge || "AUDIO"}
              </span>
              <span
                className={`truncate text-xs font-semibold ${
                  isLight ? "text-slate-900" : "text-white"
                }`}
              >
                {activeSegment?.title || script.headline}
              </span>
            </div>
            <p
              className={`mt-0.5 truncate text-[11px] ${
                isLight ? "text-slate-600" : "text-slate-300"
              }`}
            >
              {activeSegment?.spokenText}
            </p>
          </button>

          <button
            type="button"
            onClick={() => setMinimized(false)}
            aria-label="Expand transcript"
            className={`rounded-full border p-1.5 ${
              isLight
                ? "border-slate-200 text-slate-600 hover:text-slate-900"
                : "border-white/10 text-slate-300 hover:text-white"
            }`}
          >
            <ChevronUp className="h-4 w-4" />
          </button>
          <button
            type="button"
            onClick={() => {
              stopSpeech();
              onClose();
            }}
            aria-label="Close player"
            className={`rounded-full border p-1.5 ${
              isLight
                ? "border-slate-200 text-slate-500 hover:text-slate-900"
                : "border-white/10 text-slate-400 hover:text-white"
            }`}
          >
            <X className="h-4 w-4" />
          </button>
        </div>
      </div>
    );
  }

  return (
    <div
      className={`fixed inset-0 z-50 flex items-end justify-center backdrop-blur-sm ${
        isLight ? "bg-slate-900/40" : "bg-black/70"
      }`}
    >
      <div
        className={`flex max-h-[88dvh] w-full max-w-[440px] flex-col rounded-t-3xl border-t ${
          isLight
            ? "border-slate-200 bg-white shadow-[0_-16px_44px_rgba(15,23,42,0.18)]"
            : "border-cyan-400/30 bg-[#0D1528] shadow-[0_-16px_48px_rgba(3,7,18,0.9)]"
        }`}
      >
        {/* Top Handle & Header */}
        <div
          className={`flex items-center justify-between border-b px-4 py-3.5 ${
            isLight ? "border-slate-200" : "border-white/[0.08]"
          }`}
        >
          <div className="flex items-center gap-2">
            <span className="flex h-8 w-8 items-center justify-center rounded-full bg-gradient-to-tr from-violet-500 to-cyan-400 text-slate-950">
              <Headphones className="h-4 w-4" />
            </span>
            <div>
              <h2
                className={`text-sm font-bold ${
                  isLight ? "text-slate-900" : "text-white"
                }`}
              >
                {script.headline}
              </h2>
              <p
                className={`font-mono text-[10px] ${
                  isLight ? "text-blue-600" : "text-cyan-300"
                }`}
              >
                {script.segments.length} segments • ~{formatDuration(script.totalSeconds)}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-1.5">
            <button
              type="button"
              onClick={() => setMinimized(true)}
              title="Minimize and keep swiping"
              className={`rounded-full border p-1.5 ${
                isLight
                  ? "border-slate-200 bg-slate-100 text-slate-600 hover:text-slate-900"
                  : "border-white/10 bg-white/[0.04] text-slate-300 hover:text-white"
              }`}
            >
              <ChevronDown className="h-4 w-4" />
            </button>
            <button
              type="button"
              onClick={() => {
                stopSpeech();
                onClose();
              }}
              aria-label="Close audio briefing"
              className={`rounded-full border p-1.5 ${
                isLight
                  ? "border-slate-200 bg-slate-100 text-slate-600 hover:text-slate-900"
                  : "border-white/10 bg-white/[0.04] text-slate-300 hover:text-white"
              }`}
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        </div>

        {/* Mode Switcher */}
        <div
          className={`flex items-center gap-1.5 border-b px-4 py-2.5 ${
            isLight ? "border-slate-200" : "border-white/[0.06]"
          }`}
        >
          {(
            [
              { id: "top5", label: "Top 5 Audio" },
              { id: "full", label: `Full Feed (${drops.length})` },
              ...(singleDropId ? [{ id: "single", label: "This Story" }] : []),
            ] as Array<{ id: AudioBriefingMode; label: string }>
          ).map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => onModeChange(tab.id)}
              className={`rounded-full px-3 py-1 text-xs font-semibold transition ${
                mode === tab.id
                  ? isLight
                    ? "bg-blue-600 text-white"
                    : "bg-gradient-to-r from-violet-500 to-cyan-400 text-slate-950"
                  : isLight
                  ? "border border-slate-200 bg-slate-100 text-slate-700 hover:text-slate-900"
                  : "border border-white/10 bg-white/[0.04] text-slate-300 hover:text-white"
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>

        {/* Live Synchronized Transcript List */}
        <div
          className={`flex-1 overflow-y-auto px-4 py-3 ${
            isLight ? "bg-slate-50" : ""
          }`}
        >
          <div className="mb-2.5 flex items-center justify-between">
            <span
              className={`inline-flex items-center gap-1.5 font-mono text-[11px] font-semibold uppercase tracking-wider ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              <FileText
                className={`h-3.5 w-3.5 ${
                  isLight ? "text-blue-600" : "text-cyan-400"
                }`}
              />
              Live Synchronized Transcript
            </span>
            <button
              type="button"
              onClick={handleCopyTranscript}
              className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-0.5 text-[11px] ${
                isLight
                  ? "border-slate-200 bg-white text-slate-600 hover:text-slate-900"
                  : "border-white/10 bg-white/[0.04] text-slate-300 hover:text-white"
              }`}
            >
              {copied ? (
                <>
                  <Check className="h-3 w-3 text-emerald-500" />
                  Copied
                </>
              ) : (
                <>
                  <Copy className="h-3 w-3" />
                  Copy
                </>
              )}
            </button>
          </div>

          {!speechSupported && (
            <p
              className={`mb-3 rounded-xl border px-3 py-2 text-xs ${
                isLight
                  ? "border-amber-200 bg-amber-50 text-amber-800"
                  : "border-amber-400/30 bg-amber-500/10 text-amber-200"
              }`}
            >
              Browser Speech Synthesis is unavailable here, but the full Top 5
              news transcript is ready to read below.
            </p>
          )}

          <div className="space-y-2.5">
            {script.segments.map((segment, index) => {
              const isCurrent = index === activeIndex;
              return (
                <button
                  key={segment.id}
                  ref={(el) => {
                    segmentRefs.current[index] = el;
                  }}
                  type="button"
                  onClick={() => speakFromIndex(index)}
                  className={`block w-full rounded-2xl border p-3.5 text-left transition ${
                    isCurrent
                      ? isLight
                        ? "border-blue-300 bg-blue-50/70 shadow-sm"
                        : "border-cyan-400/50 bg-cyan-500/12 shadow-[0_0_20px_rgba(56,189,248,0.14)]"
                      : isLight
                      ? "border-slate-200 bg-white hover:border-slate-300"
                      : "border-white/[0.06] bg-[#131C31]/80 hover:border-white/15"
                  }`}
                >
                  <div className="flex items-center justify-between gap-2">
                    <div className="flex items-center gap-2">
                      <span
                        className={`rounded-md px-2 py-0.5 font-mono text-[10px] font-bold ${
                          isCurrent
                            ? isLight
                              ? "bg-blue-600 text-white"
                              : "bg-cyan-400 text-slate-950"
                            : isLight
                            ? "bg-slate-100 text-blue-700"
                            : "bg-white/10 text-cyan-300"
                        }`}
                      >
                        {segment.badge}
                      </span>
                      <span
                        className={`line-clamp-1 text-xs font-bold ${
                          isLight ? "text-slate-900" : "text-white"
                        }`}
                      >
                        {segment.title}
                      </span>
                    </div>

                    {isCurrent && isPlaying && (
                      <Volume2
                        className={`h-3.5 w-3.5 shrink-0 animate-pulse ${
                          isLight ? "text-blue-600" : "text-cyan-400"
                        }`}
                      />
                    )}
                  </div>

                  <p
                    className={`mt-2 text-[13px] leading-relaxed ${
                      isLight ? "text-slate-700" : "text-slate-300"
                    }`}
                  >
                    {renderHighlightedSegment(
                      segment.spokenText,
                      charIndex,
                      isCurrent && isPlaying,
                      isLight
                    )}
                  </p>

                  {segment.dropId && (
                    <div className="mt-2 flex items-center justify-between">
                      <span
                        className={`font-mono text-[10px] ${
                          isLight ? "text-slate-400" : "text-slate-500"
                        }`}
                      >
                        ~{segment.estimatedSeconds}s
                      </span>
                      <Link
                        href={`/drop/${segment.dropId}`}
                        onClick={(e) => {
                          e.stopPropagation();
                          setMinimized(true);
                        }}
                        className={`font-mono text-[11px] font-semibold hover:underline ${
                          isLight ? "text-blue-600" : "text-cyan-300"
                        }`}
                      >
                        Open Full Story →
                      </Link>
                    </div>
                  )}
                </button>
              );
            })}
          </div>
        </div>

        {/* Bottom Audio Transport Controls */}
        <div
          className={`border-t px-4 pb-5 pt-3.5 ${
            isLight
              ? "border-slate-200 bg-white"
              : "border-white/[0.08] bg-[#0B1120]"
          }`}
        >
          {/* Voice selector if multiple English voices exist */}
          {voices.length > 1 && (
            <div className="mb-3 flex items-center justify-between gap-2">
              <span className="font-mono text-[10px] uppercase tracking-wider text-slate-500">
                Voice
              </span>
              <select
                aria-label="Select narrator voice"
                value={selectedVoiceUri}
                onChange={(e) => {
                  setSelectedVoiceUri(e.target.value);
                  if (isPlaying) {
                    setTimeout(() => speakFromIndex(activeIndex), 60);
                  }
                }}
                className={`max-w-[240px] truncate rounded-lg border px-2 py-1 text-[11px] focus:outline-none ${
                  isLight
                    ? "border-slate-300 bg-slate-50 text-slate-800 focus:border-blue-500"
                    : "border-white/10 bg-[#131C31] text-slate-200 focus:border-cyan-400/50"
                }`}
              >
                {voices.slice(0, 12).map((v) => (
                  <option key={v.voiceURI} value={v.voiceURI}>
                    {v.name} ({v.lang})
                  </option>
                ))}
              </select>
            </div>
          )}

          <div className="flex items-center justify-between">
            <button
              type="button"
              onClick={handleCycleSpeed}
              className={`rounded-full border px-3 py-1.5 font-mono text-xs font-bold ${
                isLight
                  ? "border-slate-300 bg-slate-100 text-blue-700 hover:border-blue-400"
                  : "border-white/15 bg-white/[0.05] text-cyan-300 hover:border-cyan-400/40"
              }`}
            >
              {playbackRate}x
            </button>

            <div className="flex items-center gap-3">
              <button
                type="button"
                onClick={() => speakFromIndex(Math.max(0, activeIndex - 1))}
                aria-label="Previous story"
                className={`flex h-10 w-10 items-center justify-center rounded-full border ${
                  isLight
                    ? "border-slate-200 bg-slate-100 text-slate-700 hover:text-slate-900"
                    : "border-white/10 bg-white/[0.05] text-slate-200 hover:text-white"
                }`}
              >
                <SkipBack className="h-4 w-4" />
              </button>

              <button
                type="button"
                disabled={!speechSupported || script.segments.length === 0}
                onClick={handleTogglePlay}
                aria-label={isPlaying ? "Pause briefing" : "Play briefing"}
                className="cta-gradient flex h-13 w-13 items-center justify-center rounded-full p-3.5 text-slate-950 shadow-glow transition hover:brightness-110 active:scale-95 disabled:opacity-40"
              >
                {isPlaying ? (
                  <Pause className="h-5 w-5 fill-current" />
                ) : (
                  <Play className="h-5 w-5 translate-x-0.5 fill-current" />
                )}
              </button>

              <button
                type="button"
                onClick={() =>
                  speakFromIndex(
                    Math.min(script.segments.length - 1, activeIndex + 1)
                  )
                }
                aria-label="Next story"
                className={`flex h-10 w-10 items-center justify-center rounded-full border ${
                  isLight
                    ? "border-slate-200 bg-slate-100 text-slate-700 hover:text-slate-900"
                    : "border-white/10 bg-white/[0.05] text-slate-200 hover:text-white"
                }`}
              >
                <SkipForward className="h-4 w-4" />
              </button>
            </div>

            <span
              className={`font-mono text-xs ${
                isLight ? "text-slate-500" : "text-slate-400"
              }`}
            >
              {Math.min(activeIndex + 1, Math.max(1, script.segments.length))}/
              {script.segments.length}
            </span>
          </div>
        </div>
      </div>
    </div>
  );
}

