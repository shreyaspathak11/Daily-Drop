import { Loader2 } from "lucide-react";

export default function AppLoading() {
  return (
    <div className="flex min-h-dvh flex-col items-center justify-center gap-4 px-6 text-center">
      <div className="relative flex items-center justify-center">
        <span
          aria-hidden
          className="animate-dd-ring absolute h-20 w-20 rounded-3xl border-2 border-cyan-400/45"
        />
        <img
          src="/logo.png"
          alt="Daily Drop"
          className="h-16 w-16 rounded-2xl border border-white/15 shadow-lg"
        />
      </div>
      <div className="flex items-center gap-2 text-sm font-semibold opacity-80">
        <Loader2 className="h-4 w-4 animate-spin text-sky-500" />
        <span>Loading Daily Drop...</span>
      </div>
    </div>
  );
}

