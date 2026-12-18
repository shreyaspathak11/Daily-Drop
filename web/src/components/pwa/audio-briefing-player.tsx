"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  Headphones,
  Pause,
  Play,
  SkipBack,
  SkipForward,
  X,
} from "lucide-react";

import { usePreferences } from "@/components/settings/preferences-provider";
import {
  buildAudioBriefingScript,
  type AudioBriefingMode,
} from "@/lib/audio-briefing";
import {
  cacheAudioInBackground,
  getCachedAudioBlobUrl,
  pruneOldAudioCaches,
  readTodayBriefingMeta,
  writeTodayBriefingMeta,
} from "@/lib/audio-cache";
import type { DropWithMeta } from "@/types/database";

interface AudioBriefingPlayerProps {
  drops: DropWithMeta[];
  open: boolean;
  mode: AudioBriefingMode;
  singleDropId?: string;
  autoPlaySignal: number;
  onModeChange?: (mode: AudioBriefingMode) => void;
  onClose: () => void;
  onJumpToDrop?: (dropId: string) => void;
}

interface WordTiming {
  text: string;
  offsetMs: number;
  durationMs: number;
  charStart: number;
  charEnd: number;
}

interface LyricLine {
  text: string;
  charStart: number;
  charEnd: number;
}

interface BriefingApiResponse {
  scriptText?: string;
  audioUrl?: string | null;
  wordTimings?: WordTiming[];
}

const SPEEDS = [1, 1.25, 1.5, 1.75];
const SENTENCE_RE = /[^.!?]+(?:[.!?]+|$)/g;

/**
 * Splits ONE unified broadcast script into synced YouTube Music-style lyric lines
 * with exact character offsets — spoken voice and visible text come from the exact same string.
 */
function buildLyricLines(scriptText: string): LyricLine[] {
  const lines: LyricLine[] = [];
  if (!scriptText.trim()) return lines;

  SENTENCE_RE.lastIndex = 0;
  let match: RegExpExecArray | null;
  while ((match = SENTENCE_RE.exec(scriptText)) !== null) {
    const full = match[0];
    const trimmed = full.trim();
    if (!trimmed) continue;
    const leadingSpaces = full.indexOf(trimmed);
    const start = match.index + (leadingSpaces > 0 ? leadingSpaces : 0);
    lines.push({
      text: trimmed,
      charStart: start,
      charEnd: start + trimmed.length,
    });
  }

  return lines;
}

function findActiveLineIndex(lines: LyricLine[], wordStart: number): number {
  if (lines.length === 0) return -1;
  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i];
    if (wordStart >= line.charStart && wordStart < line.charEnd) {
      return i;
    }
  }
  if (wordStart > 0) {
    return lines.length - 1;
  }
  return 0;
}

function findTimingAtMs(timings: WordTiming[], currentMs: number): WordTiming | null {
  if (timings.length === 0) return null;
  let lo = 0;
  let hi = timings.length - 1;
  let best = 0;
  while (lo <= hi) {
    const mid = (lo + hi) >> 1;
    if (timings[mid].offsetMs <= currentMs) {
      best = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return timings[best] ?? null;
}

function findStartMsForChar(
  timings: WordTiming[],
  charStart: number,
  totalLength: number,
  audioDurationSec: number
): number {
  if (timings.length > 0) {
    const found = timings.find((t) => t.charStart >= charStart);
    if (found) return found.offsetMs;
    return timings[timings.length - 1].offsetMs;
  }
  if (totalLength > 0 && Number.isFinite(audioDurationSec) && audioDurationSec > 0) {
    return Math.round((charStart / totalLength) * audioDurationSec * 1000);
  }
  return 0;
}

/**
 * Classic iOS 7 SiriWaveform canvas — exact match for Flutter SiriWaveform.ios7
 * (frequency 6, 5 layered curves, accent color while speaking, crisp flat center line when paused).
 */
function IOS7SiriWaveform({
  isPlaying,
  isLight,
}: {
  isPlaying: boolean;
  isLight: boolean;
}) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const ampRef = useRef(0);
  const phaseRef = useRef(0);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    let rafId = 0;
    const accentRgb = isLight ? "37, 99, 235" : "56, 189, 248";
    const mutedRgb = isLight ? "148, 163, 184" : "100, 116, 139";

    const curves = [
      { attenuation: -2, width: 1.0, opacity: 0.14 },
      { attenuation: -6, width: 1.0, opacity: 0.22 },
      { attenuation: 4, width: 1.15, opacity: 0.38 },
      { attenuation: 2, width: 1.35, opacity: 0.62 },
      { attenuation: 1, width: 1.85, opacity: 1.0 },
    ];

    const K = 4;
    const frequency = 6;

    const draw = () => {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const width = canvas.clientWidth || 340;
      const height = canvas.clientHeight || 38;

      if (
        canvas.width !== Math.round(width * dpr) ||
        canvas.height !== Math.round(height * dpr)
      ) {
        canvas.width = Math.round(width * dpr);
        canvas.height = Math.round(height * dpr);
      }

      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, width, height);
      ctx.globalCompositeOperation = "source-over";

      const targetAmp = isPlaying ? 0.85 : 0;
      ampRef.current += (targetAmp - ampRef.current) * (isPlaying ? 0.16 : 0.28);
      if (!isPlaying && ampRef.current < 0.008) {
        ampRef.current = 0;
      }

      if (isPlaying) {
        phaseRef.current = (phaseRef.current + Math.PI * 0.16) % (Math.PI * 200);
      }

      const midY = height / 2;
      const maxY = height * 0.44;
      const rgb = isPlaying ? accentRgb : mutedRgb;

      if (ampRef.current === 0) {
        ctx.beginPath();
        ctx.lineWidth = 1.5;
        ctx.strokeStyle = `rgba(${rgb}, 0.45)`;
        ctx.moveTo(0, midY);
        ctx.lineTo(width, midY);
        ctx.stroke();
      } else {
        for (const curve of curves) {
          ctx.beginPath();
          ctx.lineWidth = curve.width;
          ctx.strokeStyle = `rgba(${rgb}, ${curve.opacity})`;

          for (let px = 0; px <= width; px += 2) {
            const x = (px / width) * 4 - 2;
            const globAtt = Math.pow(K / (K + Math.pow(x, 4)), K);
            const y =
              midY +
              globAtt *
                ((maxY * ampRef.current) / curve.attenuation) *
                Math.sin(frequency * x - phaseRef.current);

            if (px === 0) ctx.moveTo(px, y);
            else ctx.lineTo(px, y);
          }
          ctx.stroke();
        }
      }

      if (isPlaying || ampRef.current > 0) {
        rafId = window.requestAnimationFrame(draw);
      }
    };

    draw();
    return () => {
      if (rafId) window.cancelAnimationFrame(rafId);
    };
  }, [isPlaying, isLight]);

  return (
    <div className="w-full px-5">
      <canvas ref={canvasRef} aria-hidden className="block h-[38px] w-full" />
    </div>
  );
}

function LyricLineText({
  text,
  highlightWord,
  wordStart,
  wordEnd,
  isLight,
}: {
  text: string;
  highlightWord: boolean;
  wordStart: number;
  wordEnd: number;
  isLight: boolean;
}) {
  if (
    !highlightWord ||
    wordEnd <= wordStart ||
    wordStart < 0 ||
    wordEnd > text.length
  ) {
    return <span>{text}</span>;
  }

  return (
    <>
      <span>{text.slice(0, wordStart)}</span>
      <span className={isLight ? "text-blue-600" : "text-sky-400"}>
        {text.slice(wordStart, wordEnd)}
      </span>
      <span>{text.slice(wordEnd)}</span>
    </>
  );
}

export function AudioBriefingPlayer({
  drops,
  open,
  mode,
  singleDropId,
  autoPlaySignal,
  onClose,
}: AudioBriefingPlayerProps) {
  const { preferences, updatePreferences } = usePreferences();
  const isLight = preferences.theme === "light";
  const isAmoled = preferences.theme === "amoled";
  const isSingle = mode === "single";

  const [scriptText, setScriptText] = useState<string>("");
  const [audioUrl, setAudioUrl] = useState<string | null>(null);
  const [wordTimings, setWordTimings] = useState<WordTiming[]>([]);
  const [miniTitle, setMiniTitle] = useState<string>("Top News");
  const [isLoadingScript, setIsLoadingScript] = useState(false);
  const [isPlaying, setIsPlaying] = useState(false);
  const [wordStart, setWordStart] = useState(0);
  const [wordEnd, setWordEnd] = useState(0);
  const [minimized, setMinimized] = useState(false);
  const [voices, setVoices] = useState<SpeechSynthesisVoice[]>([]);
  const [selectedVoiceUri, setSelectedVoiceUri] = useState<string>("");
  const [rateIndex, setRateIndex] = useState(() => {
    const idx = SPEEDS.indexOf(preferences.audioSpeed);
    return idx >= 0 ? idx : 0;
  });

  useEffect(() => {
    const idx = SPEEDS.indexOf(preferences.audioSpeed);
    if (idx >= 0) setRateIndex(idx);
  }, [preferences.audioSpeed]);

  const lyricLines = useMemo(() => buildLyricLines(scriptText), [scriptText]);
  const activeLineIdx = useMemo(
    () => findActiveLineIndex(lyricLines, wordStart),
    [lyricLines, wordStart]
  );

  const playbackRate = SPEEDS[rateIndex];
  const playbackRateRef = useRef(playbackRate);
  playbackRateRef.current = playbackRate;
  const scriptTextRef = useRef(scriptText);
  scriptTextRef.current = scriptText;
  const lyricLinesRef = useRef(lyricLines);
  lyricLinesRef.current = lyricLines;
  const wordTimingsRef = useRef(wordTimings);
  wordTimingsRef.current = wordTimings;

  const audioElRef = useRef<HTMLAudioElement | null>(null);
  const activeBlobUrlRef = useRef<string | null>(null);
  const speakFallbackRef = useRef<
    ((lineIdx: number, opts?: { rate?: number; linesOverride?: LyricLine[] }) => void) | null
  >(null);
  const lineRefs = useRef<Array<HTMLButtonElement | null>>([]);
  const lyricsScrollRef = useRef<HTMLDivElement | null>(null);
  const loadGenRef = useRef(0);
  const speechSessionIdRef = useRef(0);
  const rafSyncRef = useRef<number | null>(null);
  const fallbackTimerRef = useRef<number | null>(null);
  const startDelayTimerRef = useRef<number | null>(null);
  const lastWordSpanRef = useRef<{ start: number; end: number }>({
    start: -1,
    end: -1,
  });

  const clearTimers = useCallback(() => {
    if (rafSyncRef.current !== null) {
      window.cancelAnimationFrame(rafSyncRef.current);
      rafSyncRef.current = null;
    }
    if (fallbackTimerRef.current !== null) {
      window.clearInterval(fallbackTimerRef.current);
      fallbackTimerRef.current = null;
    }
    if (startDelayTimerRef.current !== null) {
      window.clearTimeout(startDelayTimerRef.current);
      startDelayTimerRef.current = null;
    }
  }, []);

  // Load best local/natural browser voice as offline fallback
  useEffect(() => {
    if (typeof window === "undefined" || !("speechSynthesis" in window)) return;
    const loadVoices = () => {
      const available = window.speechSynthesis
        .getVoices()
        .filter((v) => v.lang.toLowerCase().startsWith("en"));
      setVoices(available);
      if (!selectedVoiceUri && available.length > 0) {
        const preferred =
          available.find((v) =>
            /natural|andrew|aria|jenny|guy|samantha|google us english/i.test(
              v.name
            )
          ) ||
          available.find((v) => v.lang === "en-US") ||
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

  const stopAllAudio = useCallback(() => {
    speechSessionIdRef.current += 1;
    clearTimers();
    if (audioElRef.current) {
      audioElRef.current.pause();
    }
    if (typeof window !== "undefined" && "speechSynthesis" in window) {
      window.speechSynthesis.cancel();
    }
    setIsPlaying(false);
  }, [clearTimers]);

  const resetToTopAndStop = useCallback(() => {
    stopAllAudio();
    if (audioElRef.current) {
      audioElRef.current.currentTime = 0;
    }
    lastWordSpanRef.current = { start: 0, end: 0 };
    setWordStart(0);
    setWordEnd(0);
    lyricsScrollRef.current?.scrollTo({ top: 0, behavior: "smooth" });
  }, [stopAllAudio]);

  // 60fps word-boundary sync loop for HTML5 Neural MP3 audio (only re-renders when active word changes)
  const startAudioSyncLoop = useCallback(() => {
    if (rafSyncRef.current !== null) {
      window.cancelAnimationFrame(rafSyncRef.current);
    }

    const tick = () => {
      const audio = audioElRef.current;
      if (!audio || audio.paused || audio.ended) {
        rafSyncRef.current = null;
        return;
      }

      const currentMs = audio.currentTime * 1000;
      const timings = wordTimingsRef.current;
      const fullText = scriptTextRef.current;

      let nextStart = 0;
      let nextEnd = 0;

      if (timings.length > 0) {
        const active = findTimingAtMs(timings, currentMs);
        if (active) {
          nextStart = active.charStart;
          nextEnd = active.charEnd;
        }
      } else if (fullText.length > 0 && audio.duration > 0) {
        const approx = Math.min(
          fullText.length - 1,
          Math.floor((audio.currentTime / audio.duration) * fullText.length)
        );
        const spaceBefore = fullText.lastIndexOf(" ", approx);
        nextStart = spaceBefore === -1 ? 0 : spaceBefore + 1;
        const spaceAfter = fullText.indexOf(" ", nextStart);
        nextEnd = spaceAfter === -1 ? fullText.length : spaceAfter;
      }

      if (
        nextStart !== lastWordSpanRef.current.start ||
        nextEnd !== lastWordSpanRef.current.end
      ) {
        lastWordSpanRef.current = { start: nextStart, end: nextEnd };
        setWordStart(nextStart);
        setWordEnd(nextEnd);
      }

      rafSyncRef.current = window.requestAnimationFrame(tick);
    };

    rafSyncRef.current = window.requestAnimationFrame(tick);
  }, []);

  // Play real Neural MP3 via HTML5 <audio> — streams progressively on first play
  // and plays instantaneously from local Cache Storage on repeat plays today!
  const playHtmlAudio = useCallback(
    async (srcUrl: string, startSec = 0) => {
      stopAllAudio();
      let audio = audioElRef.current;
      if (!audio) {
        audio = new Audio();
        // preload="metadata" lets the browser stream progressively without blocking on full file download
        audio.preload = "metadata";
        audioElRef.current = audio;
      }

      audio.onended = () => {
        resetToTopAndStop();
      };
      audio.onerror = () => {
        clearTimers();
        setIsPlaying(false);
        // Graceful fallback to instant on-device Web Speech if remote stream fails
        if (lyricLinesRef.current.length > 0 && !srcUrl.startsWith("blob:")) {
          speakFallbackRef.current?.(0, { linesOverride: lyricLinesRef.current });
        }
      };

      if (audio.src !== srcUrl) {
        audio.src = srcUrl;
      }
      audio.playbackRate = playbackRateRef.current;
      try {
        if (startSec > 0) {
          audio.currentTime = startSec;
        }
        await audio.play();
        setIsPlaying(true);
        startAudioSyncLoop();
      } catch {
        setIsPlaying(false);
      }
    },
    [clearTimers, resetToTopAndStop, startAudioSyncLoop, stopAllAudio]
  );

  // Clean sentence-chunked Web Speech fallback (only used when MP3 audioUrl is unavailable)
  const speakFallbackLine = useCallback(
    (
      lineIdx: number,
      options?: { rate?: number; linesOverride?: LyricLine[] }
    ) => {
      const currentLines = options?.linesOverride ?? lyricLinesRef.current;
      if (
        typeof window === "undefined" ||
        !("speechSynthesis" in window) ||
        currentLines.length === 0
      ) {
        return;
      }

      if (lineIdx < 0 || lineIdx >= currentLines.length) {
        resetToTopAndStop();
        return;
      }

      const sessionId = ++speechSessionIdRef.current;
      clearTimers();

      const synth = window.speechSynthesis;
      const wasActive = synth.speaking || synth.pending;
      synth.cancel();

      const line = currentLines[lineIdx];
      const rate = options?.rate ?? playbackRateRef.current;

      lastWordSpanRef.current = { start: line.charStart, end: line.charStart };
      setWordStart(line.charStart);
      setWordEnd(line.charStart);
      setIsPlaying(true);

      const launch = () => {
        if (sessionId !== speechSessionIdRef.current) return;
        const utterance = new SpeechSynthesisUtterance(line.text);
        utterance.rate = rate;
        utterance.pitch = 1.02;

        const chosenVoice = voices.find((v) => v.voiceURI === selectedVoiceUri);
        if (chosenVoice) utterance.voice = chosenVoice;

        let gotBoundary = false;
        const startedAt = Date.now();

        utterance.onboundary = (event) => {
          if (sessionId !== speechSessionIdRef.current) return;
          if (typeof event.charIndex === "number") {
            gotBoundary = true;
            const gStart = line.charStart + event.charIndex;
            const nextSpace = line.text.indexOf(" ", event.charIndex);
            const gEnd =
              event.charLength && event.charLength > 0
                ? gStart + event.charLength
                : nextSpace === -1
                ? line.charEnd
                : line.charStart + nextSpace;
            setWordStart(gStart);
            setWordEnd(gEnd);
          }
        };

        fallbackTimerRef.current = window.setInterval(() => {
          if (sessionId !== speechSessionIdRef.current || gotBoundary) {
            if (fallbackTimerRef.current !== null) {
              window.clearInterval(fallbackTimerRef.current);
              fallbackTimerRef.current = null;
            }
            return;
          }
          const elapsed = (Date.now() - startedAt) / 1000;
          const approx = Math.min(
            line.text.length - 1,
            Math.floor(elapsed * 15.2 * rate)
          );
          if (approx > 0) {
            const ws = line.text.lastIndexOf(" ", approx);
            const s = ws === -1 ? 0 : ws + 1;
            const ns = line.text.indexOf(" ", s);
            const e = ns === -1 ? line.text.length : ns;
            setWordStart(line.charStart + s);
            setWordEnd(line.charStart + e);
          }
        }, 200);

        utterance.onend = () => {
          if (sessionId !== speechSessionIdRef.current) return;
          clearTimers();
          if (lineIdx + 1 < lyricLinesRef.current.length) {
            speakFallbackLine(lineIdx + 1, { rate: playbackRateRef.current });
          } else {
            resetToTopAndStop();
          }
        };

        utterance.onerror = () => {
          if (sessionId !== speechSessionIdRef.current) return;
          clearTimers();
          setIsPlaying(false);
        };

        synth.speak(utterance);
      };

      if (wasActive) {
        startDelayTimerRef.current = window.setTimeout(launch, 65);
      } else {
        launch();
      }
    },
    [clearTimers, resetToTopAndStop, selectedVoiceUri, voices]
  );
  speakFallbackRef.current = speakFallbackLine;

  // Load briefing with daily local cache (<20ms repeat play) + progressive streaming on first play
  const loadAndPlay = useCallback(async () => {
    const gen = ++loadGenRef.current;
    const cacheKey =
      mode === "single" && singleDropId ? `single:${singleDropId}` : "top5";

    void pruneOldAudioCaches();

    if (mode === "single") {
      const target =
        drops.find((d) => d.id === singleDropId) ?? drops[0] ?? null;
      setMiniTitle(target?.title || "Audio");
    } else {
      setMiniTitle("Top News");
    }

    // 1. Fast path: check today's local metadata + Cache Storage MP3 blob (<20ms instant start!)
    const cachedMeta = readTodayBriefingMeta(cacheKey);
    const cachedBlobUrl = await getCachedAudioBlobUrl(cacheKey);
    if (gen !== loadGenRef.current) {
      if (cachedBlobUrl) URL.revokeObjectURL(cachedBlobUrl);
      return;
    }

    if (cachedMeta && cachedBlobUrl) {
      if (activeBlobUrlRef.current) {
        URL.revokeObjectURL(activeBlobUrlRef.current);
      }
      activeBlobUrlRef.current = cachedBlobUrl;

      const builtLines = buildLyricLines(cachedMeta.scriptText);
      setScriptText(cachedMeta.scriptText);
      setAudioUrl(cachedBlobUrl);
      setWordTimings(cachedMeta.wordTimings);
      scriptTextRef.current = cachedMeta.scriptText;
      lyricLinesRef.current = builtLines;
      wordTimingsRef.current = cachedMeta.wordTimings;
      setIsLoadingScript(false);
      await playHtmlAudio(cachedBlobUrl, 0);
      return;
    }

    // 2. First play today: show instant local script preview if cached, else fetch metadata
    if (cachedMeta) {
      const builtLines = buildLyricLines(cachedMeta.scriptText);
      setScriptText(cachedMeta.scriptText);
      setAudioUrl(cachedMeta.audioUrl);
      setWordTimings(cachedMeta.wordTimings);
      scriptTextRef.current = cachedMeta.scriptText;
      lyricLinesRef.current = builtLines;
      wordTimingsRef.current = cachedMeta.wordTimings;
      setIsLoadingScript(false);

      if (cachedMeta.audioUrl) {
        await playHtmlAudio(cachedMeta.audioUrl, 0);
        void cacheAudioInBackground(cacheKey, cachedMeta.audioUrl);
        return;
      }
    }

    setIsLoadingScript(true);
    setScriptText("");
    setAudioUrl(null);
    setWordTimings([]);
    scriptTextRef.current = "";
    wordTimingsRef.current = [];

    let data: BriefingApiResponse | null = null;
    try {
      const qs =
        mode === "single" && singleDropId
          ? `mode=single&dropId=${encodeURIComponent(singleDropId)}`
          : "mode=top5";
      const response = await fetch(`/api/audio-briefing?${qs}`, {
        cache: "no-store",
      });
      if (response.ok) {
        data = (await response.json()) as BriefingApiResponse;
      }
    } catch {
      // Handled below
    }

    if (gen !== loadGenRef.current) return;

    let finalText = (data?.scriptText || "").trim();
    if (!finalText) {
      const fallback = buildAudioBriefingScript(drops, mode, singleDropId);
      finalText = fallback.segments.map((s) => s.spokenText).join(" ").trim();
    }

    const finalAudioUrl = data?.audioUrl || null;
    const finalTimings = Array.isArray(data?.wordTimings)
      ? data.wordTimings
      : [];
    const builtLines = buildLyricLines(finalText);

    // Save today's metadata locally so repeat plays don't hit the API
    if (finalText) {
      writeTodayBriefingMeta(cacheKey, {
        scriptText: finalText,
        audioUrl: finalAudioUrl,
        wordTimings: finalTimings,
      });
    }

    setScriptText(finalText);
    setAudioUrl(finalAudioUrl);
    setWordTimings(finalTimings);
    scriptTextRef.current = finalText;
    lyricLinesRef.current = builtLines;
    wordTimingsRef.current = finalTimings;
    setIsLoadingScript(false);

    if (finalAudioUrl) {
      // Stream progressively right away AND save to local Cache Storage in background for today!
      await playHtmlAudio(finalAudioUrl, 0);
      void cacheAudioInBackground(cacheKey, finalAudioUrl);
    } else if (builtLines.length > 0) {
      speakFallbackLine(0, { linesOverride: builtLines });
    }
  }, [drops, mode, playHtmlAudio, singleDropId, speakFallbackLine]);

  // Clean up on unmount
  useEffect(() => {
    return () => {
      speechSessionIdRef.current += 1;
      clearTimers();
      if (audioElRef.current) {
        audioElRef.current.pause();
        audioElRef.current.src = "";
      }
      if (activeBlobUrlRef.current) {
        URL.revokeObjectURL(activeBlobUrlRef.current);
        activeBlobUrlRef.current = null;
      }
      if (typeof window !== "undefined" && "speechSynthesis" in window) {
        window.speechSynthesis.cancel();
      }
    };
  }, [clearTimers]);

  // Auto-play on Top News or Story Listen trigger
  const lastSignalRef = useRef(0);
  useEffect(() => {
    if (autoPlaySignal > 0 && autoPlaySignal !== lastSignalRef.current) {
      lastSignalRef.current = autoPlaySignal;
      stopAllAudio();
      setMinimized(false);
      lastWordSpanRef.current = { start: 0, end: 0 };
      setWordStart(0);
      setWordEnd(0);
      void loadAndPlay();
    }
  }, [autoPlaySignal, loadAndPlay, stopAllAudio]);

  // Silky smooth container scroll targeting ~34% from top (exact match for Flutter alignment: 0.34)
  const lastScrolledLineRef = useRef(-1);
  useEffect(() => {
    if (
      !minimized &&
      open &&
      activeLineIdx >= 0 &&
      activeLineIdx !== lastScrolledLineRef.current
    ) {
      lastScrolledLineRef.current = activeLineIdx;
      const container = lyricsScrollRef.current;
      const targetEl = lineRefs.current[activeLineIdx];
      if (container && targetEl) {
        const targetTop =
          targetEl.offsetTop - container.clientHeight * 0.34;
        container.scrollTo({
          top: Math.max(0, targetTop),
          behavior: "smooth",
        });
      }
    }
  }, [activeLineIdx, minimized, open]);

  const handleTogglePlay = async () => {
    if (isLoadingScript) return;

    if (audioUrl && audioElRef.current) {
      const audio = audioElRef.current;
      if (isPlaying) {
        audio.pause();
        clearTimers();
        setIsPlaying(false);
      } else {
        audio.playbackRate = playbackRateRef.current;
        try {
          await audio.play();
          setIsPlaying(true);
          startAudioSyncLoop();
        } catch {
          setIsPlaying(false);
        }
      }
      return;
    }

    if (audioUrl) {
      await playHtmlAudio(audioUrl, 0);
      return;
    }

    if (isPlaying) {
      stopAllAudio();
    } else {
      speakFallbackLine(Math.max(0, activeLineIdx));
    }
  };

  const handleCycleSpeed = () => {
    const nextIdx = (rateIndex + 1) % SPEEDS.length;
    const nextSpeed = SPEEDS[nextIdx];
    playbackRateRef.current = nextSpeed;
    setRateIndex(nextIdx);
    updatePreferences({ audioSpeed: nextSpeed });

    // Real HTML5 Neural MP3 -> instant live speed change with ZERO pause or stutter!
    if (audioUrl && audioElRef.current) {
      audioElRef.current.playbackRate = nextSpeed;
      return;
    }

    if (isPlaying) {
      speakFallbackLine(Math.max(0, activeLineIdx), { rate: nextSpeed });
    }
  };

  const seekToLine = (lineIdx: number) => {
    const target = lyricLines[lineIdx];
    if (!target) return;

    if (audioUrl) {
      const startMs = findStartMsForChar(
        wordTimings,
        target.charStart,
        scriptText.length,
        audioElRef.current?.duration ?? 0
      );
      lastWordSpanRef.current = {
        start: target.charStart,
        end: target.charStart,
      };
      setWordStart(target.charStart);
      setWordEnd(target.charStart);
      void playHtmlAudio(audioUrl, startMs / 1000);
      return;
    }

    speakFallbackLine(lineIdx);
  };

  const handlePreviousLine = () => {
    if (lyricLines.length === 0) return;
    seekToLine(Math.max(0, activeLineIdx - 1));
  };

  const handleNextLine = () => {
    if (lyricLines.length === 0) return;
    if (activeLineIdx + 1 < lyricLines.length) {
      seekToLine(activeLineIdx + 1);
    } else {
      resetToTopAndStop();
    }
  };

  if (!open && !isPlaying) {
    return null;
  }

  const headerTitle = isSingle ? "Audio" : "Top News";

  if (minimized) {
    return (
      <div
        onClick={() => setMinimized(false)}
        role="button"
        tabIndex={0}
        onKeyDown={(e) => {
          if (e.key === "Enter" || e.key === " ") setMinimized(false);
        }}
        className={`fixed bottom-[76px] left-1/2 z-40 flex w-[calc(100%-24px)] max-w-[416px] -translate-x-1/2 cursor-pointer items-center gap-2 rounded-[14px] border py-1.5 pl-3 pr-1.5 transition-colors ${
          isLight
            ? "border-slate-200 bg-white text-slate-900 shadow-[0_4px_14px_rgba(0,0,0,0.08)]"
            : isAmoled
            ? "border-white/12 bg-[#0B0B0C] text-white shadow-[0_4px_14px_rgba(0,0,0,0.6)]"
            : "border-white/10 bg-[#111A2E] text-white shadow-[0_4px_14px_rgba(0,0,0,0.35)]"
        }`}
      >
        <Headphones
          className={`h-4 w-4 shrink-0 ${
            isLight ? "text-blue-600" : "text-sky-400"
          }`}
        />
        <span className="min-w-0 flex-1 truncate text-[12.5px] font-semibold">
          {miniTitle}
        </span>
        <button
          type="button"
          onClick={(e) => {
            e.stopPropagation();
            void handleTogglePlay();
          }}
          aria-label={isPlaying ? "Pause audio" : "Play audio"}
          className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
            isLight ? "hover:bg-slate-100" : "hover:bg-white/10"
          }`}
        >
          {isPlaying ? (
            <Pause className="h-4 w-4" />
          ) : (
            <Play className="h-4 w-4 translate-x-0.5" />
          )}
        </button>
        <button
          type="button"
          onClick={(e) => {
            e.stopPropagation();
            stopAllAudio();
            onClose();
          }}
          aria-label="Close mini-player"
          className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
            isLight
              ? "text-slate-400 hover:bg-slate-100 hover:text-slate-700"
              : "text-slate-400 hover:bg-white/10 hover:text-white"
          }`}
        >
          <X className="h-[15px] w-[15px]" />
        </button>
      </div>
    );
  }

  return (
    <div
      onClick={() => {
        if (isPlaying) {
          setMinimized(true);
        } else {
          onClose();
        }
      }}
      className={`fixed inset-0 z-50 flex items-end justify-center ${
        isLight ? "bg-black/35" : "bg-black/65"
      }`}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        className={`flex w-full max-w-[440px] flex-col rounded-t-[28px] border-t transition-colors ${
          isSingle ? "h-[54dvh] max-h-[460px]" : "h-[64dvh] max-h-[540px]"
        } ${
          isLight
            ? "border-slate-200 bg-[#F8FAFC] text-slate-900 shadow-[0_-12px_36px_rgba(15,23,42,0.16)]"
            : isAmoled
            ? "border-white/12 bg-black text-white shadow-[0_-12px_40px_rgba(0,0,0,0.9)]"
            : "border-white/10 bg-[#0B1120] text-white shadow-[0_-12px_40px_rgba(2,6,23,0.85)]"
        }`}
      >
        {/* Subtle drag handle */}
        <div className="flex justify-center pb-1.5 pt-2.5">
          <span
            className={`h-1 w-[38px] rounded-full ${
              isLight ? "bg-slate-300" : "bg-white/20"
            }`}
          />
        </div>

        {/* Minimal Header (Headphones + Top News / Audio + X) */}
        <div className="flex items-center justify-between pb-1.5 pl-[18px] pr-2.5">
          <div className="flex items-center gap-2">
            <Headphones className="h-[17px] w-[17px] stroke-[2]" />
            <h2 className="text-[16px] font-bold tracking-tight">
              {headerTitle}
            </h2>
          </div>

          <button
            type="button"
            onClick={() => {
              if (isPlaying) {
                setMinimized(true);
              } else {
                stopAllAudio();
                onClose();
              }
            }}
            aria-label="Close audio sheet"
            className={`flex h-8 w-8 items-center justify-center rounded-full transition ${
              isLight
                ? "text-slate-500 hover:bg-slate-200/70 hover:text-slate-900"
                : "text-slate-400 hover:bg-white/10 hover:text-white"
            }`}
          >
            <X className="h-[18px] w-[18px]" />
          </button>
        </div>

        {/* Frameless Classic iOS 7 SiriWaveform */}
        <IOS7SiriWaveform isPlaying={isPlaying} isLight={isLight} />

        {/* ONE MERGED YOUTUBE MUSIC-STYLE LIVE LYRICS FLOW */}
        <div
          ref={lyricsScrollRef}
          className="dd-lyrics-mask relative flex-1 overflow-y-auto px-5 pb-20 pt-5 no-scrollbar"
        >
          {isLoadingScript ? (
            <div className="flex h-full items-center justify-center">
              <p
                className={`text-sm font-medium ${
                  isLight ? "text-slate-400" : "text-slate-500"
                }`}
              >
                Loading audio...
              </p>
            </div>
          ) : lyricLines.length === 0 ? (
            <div className="flex h-full items-center justify-center">
              <p
                className={`text-sm ${
                  isLight ? "text-slate-400" : "text-slate-500"
                }`}
              >
                No audio queued.
              </p>
            </div>
          ) : (
            <div className="space-y-3.5">
              {lyricLines.map((line, index) => {
                const isCurrent = index === activeLineIdx;
                const isPast = activeLineIdx >= 0 && index < activeLineIdx;
                const localStart = Math.max(
                  0,
                  Math.min(line.text.length, wordStart - line.charStart)
                );
                const localEnd = Math.max(
                  0,
                  Math.min(line.text.length, wordEnd - line.charStart)
                );

                return (
                  <button
                    key={line.charStart}
                    ref={(el) => {
                      lineRefs.current[index] = el;
                    }}
                    type="button"
                    onClick={() => seekToLine(index)}
                    className={`block w-full text-left tracking-[-0.015em] transition-all duration-200 ${
                      isCurrent
                        ? `text-[16.5px] font-bold leading-[1.48] ${
                            isLight ? "text-slate-900" : "text-white"
                          }`
                        : `text-[14.5px] font-medium leading-[1.48] ${
                            isLight
                              ? isPast
                                ? "text-slate-500/35 hover:text-slate-700"
                                : "text-slate-500/55 hover:text-slate-700"
                              : isPast
                              ? "text-slate-400/35 hover:text-slate-200"
                              : "text-slate-400/55 hover:text-slate-200"
                          }`
                    }`}
                  >
                    <LyricLineText
                      text={line.text}
                      highlightWord={isCurrent && isPlaying}
                      wordStart={localStart}
                      wordEnd={localEnd}
                      isLight={isLight}
                    />
                  </button>
                );
              })}
            </div>
          )}
        </div>

        {/* Minimal Clean Transport Bar */}
        <div
          className={`flex items-center justify-between border-t px-5 pb-4 pt-2.5 ${
            isLight ? "border-slate-200/80" : "border-white/[0.08]"
          }`}
        >
          <button
            type="button"
            onClick={handleCycleSpeed}
            className="w-11 text-left text-[12.5px] font-bold tabular-nums transition hover:opacity-75"
          >
            {playbackRate}x
          </button>

          <div className="flex items-center gap-3">
            {!isSingle && (
              <button
                type="button"
                onClick={handlePreviousLine}
                aria-label="Previous sentence"
                className={`flex h-9 w-9 items-center justify-center rounded-full transition active:scale-95 ${
                  isLight ? "hover:bg-slate-200/70" : "hover:bg-white/10"
                }`}
              >
                <SkipBack className="h-[18px] w-[18px]" />
              </button>
            )}

            <button
              type="button"
              disabled={isLoadingScript || !scriptText}
              onClick={() => void handleTogglePlay()}
              aria-label={isPlaying ? "Pause" : "Play"}
              className={`flex h-11 w-11 items-center justify-center rounded-full transition active:scale-95 disabled:opacity-40 ${
                isLight
                  ? "bg-[#0F172A] text-white hover:bg-slate-800"
                  : "bg-white text-[#0F172A] hover:bg-slate-200"
              }`}
            >
              {isPlaying ? (
                <Pause className="h-[19px] w-[19px] fill-current" />
              ) : (
                <Play className="h-[19px] w-[19px] translate-x-0.5 fill-current" />
              )}
            </button>

            {!isSingle && (
              <button
                type="button"
                onClick={handleNextLine}
                aria-label="Next sentence"
                className={`flex h-9 w-9 items-center justify-center rounded-full transition active:scale-95 ${
                  isLight ? "hover:bg-slate-200/70" : "hover:bg-white/10"
                }`}
              >
                <SkipForward className="h-[18px] w-[18px]" />
              </button>
            )}
          </div>

          <div className="w-11" />
        </div>
      </div>
    </div>
  );
}
