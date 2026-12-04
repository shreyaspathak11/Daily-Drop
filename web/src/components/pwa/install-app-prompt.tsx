"use client";

import { useEffect, useState } from "react";
import { Check, Download, Share } from "lucide-react";

interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: "accepted" | "dismissed"; platform: string }>;
}

let deferredPromptCache: BeforeInstallPromptEvent | null = null;
const listeners = new Set<() => void>();

function notifyListeners() {
  listeners.forEach((cb) => cb());
}

if (typeof window !== "undefined") {
  window.addEventListener("beforeinstallprompt", (event) => {
    event.preventDefault();
    deferredPromptCache = event as BeforeInstallPromptEvent;
    notifyListeners();
  });

  window.addEventListener("appinstalled", () => {
    deferredPromptCache = null;
    notifyListeners();
  });
}

export function usePwaInstall() {
  const [canPrompt, setCanPrompt] = useState(Boolean(deferredPromptCache));
  const [isInstalled, setIsInstalled] = useState(false);
  const [isIos, setIsIos] = useState(false);

  useEffect(() => {
    const checkStandalone = () => {
      const standalone =
        window.matchMedia("(display-mode: standalone)").matches ||
        (window.navigator as Navigator & { standalone?: boolean }).standalone === true;
      setIsInstalled(standalone);
    };

    checkStandalone();
    setIsIos(/iphone|ipad|ipod/i.test(window.navigator.userAgent));
    setCanPrompt(Boolean(deferredPromptCache));

    const onUpdate = () => {
      checkStandalone();
      setCanPrompt(Boolean(deferredPromptCache));
    };

    listeners.add(onUpdate);
    return () => {
      listeners.delete(onUpdate);
    };
  }, []);

  const triggerInstall = async (): Promise<"accepted" | "dismissed" | "unavailable"> => {
    if (!deferredPromptCache) return "unavailable";
    await deferredPromptCache.prompt();
    const choice = await deferredPromptCache.userChoice;
    if (choice.outcome === "accepted") {
      deferredPromptCache = null;
      setIsInstalled(true);
      notifyListeners();
    }
    return choice.outcome;
  };

  return { canPrompt, isInstalled, isIos, triggerInstall };
}

export function InstallAppHeaderButton({ isLight }: { isLight: boolean }) {
  const { canPrompt, isInstalled, triggerInstall } = usePwaInstall();

  if (isInstalled || !canPrompt) return null;

  return (
    <button
      type="button"
      onClick={() => void triggerInstall()}
      title="Install Daily Drop App"
      className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-1 text-[11px] font-bold transition ${
        isLight
          ? "border-blue-300 bg-blue-600 text-white shadow-sm hover:bg-blue-700"
          : "border-cyan-400/40 bg-cyan-500/20 text-cyan-200 hover:bg-cyan-500/30"
      }`}
    >
      <Download className="h-3 w-3" />
      Install
    </button>
  );
}

export function InstallAppSettingsRow({
  isLight,
  subTextColor,
}: {
  isLight: boolean;
  subTextColor: string;
}) {
  const { canPrompt, isInstalled, isIos, triggerInstall } = usePwaInstall();
  const [hint, setHint] = useState<string | null>(null);

  const handleClick = async () => {
    if (isInstalled) return;
    if (canPrompt) {
      await triggerInstall();
      return;
    }
    if (isIos) {
      setHint("On iPhone/iPad: tap the Safari Share icon, then 'Add to Home Screen'.");
      return;
    }
    setHint("In Chrome: open the ⋮ menu and tap 'Install app' or 'Add to Home screen'.");
  };

  return (
    <div>
      <button
        type="button"
        disabled={isInstalled}
        onClick={() => void handleClick()}
        className={`flex w-full items-center justify-between px-5 py-3.5 text-left transition ${
          isLight ? "hover:bg-slate-50" : "hover:bg-white/[0.03]"
        } disabled:opacity-70`}
      >
        <span className="flex items-center gap-4 text-[14.5px] font-medium">
          {isIos && !canPrompt ? (
            <Share className={`h-4 w-4 ${subTextColor}`} />
          ) : (
            <Download className={`h-4 w-4 ${subTextColor}`} />
          )}
          {isInstalled ? "Daily Drop App Installed" : "Install Daily Drop App"}
        </span>
        {isInstalled ? (
          <span className="inline-flex items-center gap-1 font-mono text-xs font-semibold text-emerald-500">
            <Check className="h-3.5 w-3.5" />
            Installed
          </span>
        ) : canPrompt ? (
          <span
            className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
              isLight
                ? "bg-blue-600 text-white"
                : "bg-cyan-400 text-slate-950"
            }`}
          >
            Install
          </span>
        ) : null}
      </button>
      {hint && (
        <p
          className={`mx-5 mb-3 rounded-xl border px-3 py-2 text-xs ${
            isLight
              ? "border-blue-200 bg-blue-50 text-blue-800"
              : "border-cyan-400/25 bg-cyan-500/10 text-cyan-200"
          }`}
        >
          {hint}
        </p>
      )}
    </div>
  );
}

