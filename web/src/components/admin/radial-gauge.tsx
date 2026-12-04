"use client";

interface RadialGaugeProps {
  label: string;
  valueLabel: string;
  sublabel?: string;
  percent: number;
  gradientId: string;
}

export function RadialGauge({
  label,
  valueLabel,
  sublabel,
  percent,
  gradientId,
}: RadialGaugeProps) {
  const clamped = Math.max(4, Math.min(100, percent));
  const radius = 38;
  const circumference = Math.PI * radius; // Semi-circle arc length
  const strokeDashoffset = circumference * (1 - clamped / 100);

  return (
    <div className="card-surface flex flex-col items-center justify-between rounded-xl px-3 py-3.5 text-center">
      <p className="text-[11px] font-medium leading-tight text-slate-300">
        {label}
      </p>

      <div className="relative mt-2 h-[64px] w-[104px]">
        <svg viewBox="0 0 100 58" className="h-full w-full overflow-visible">
          <defs>
            <linearGradient id={gradientId} x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stopColor="#8B5CF6" />
              <stop offset="55%" stopColor="#38BDF8" />
              <stop offset="100%" stopColor="#2DD4BF" />
            </linearGradient>
          </defs>
          {/* Background Track */}
          <path
            d="M 12 50 A 38 38 0 0 1 88 50"
            fill="none"
            stroke="rgba(148, 163, 184, 0.16)"
            strokeWidth="7.5"
            strokeLinecap="round"
          />
          {/* Progress Arc */}
          <path
            d="M 12 50 A 38 38 0 0 1 88 50"
            fill="none"
            stroke={`url(#${gradientId})`}
            strokeWidth="7.5"
            strokeLinecap="round"
            strokeDasharray={circumference}
            strokeDashoffset={strokeDashoffset}
            className="transition-all duration-500"
          />
        </svg>

        <div className="absolute inset-x-0 bottom-0 flex flex-col items-center">
          <span className="font-mono text-xl font-bold leading-none text-white">
            {valueLabel}
          </span>
          {sublabel && (
            <span className="mt-0.5 text-[10px] text-slate-400">{sublabel}</span>
          )}
        </div>
      </div>
    </div>
  );
}

