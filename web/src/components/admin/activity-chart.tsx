"use client";

import {
  Area,
  AreaChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";

import type { WeeklyActivityPoint } from "@/types/database";

interface ActivityChartProps {
  data: WeeklyActivityPoint[];
}

export function ActivityChart({ data }: ActivityChartProps) {
  return (
    <div className="h-44 w-full">
      <ResponsiveContainer width="100%" height="100%">
        <AreaChart
          data={data}
          margin={{ top: 8, right: 6, left: -24, bottom: 0 }}
        >
          <defs>
            <linearGradient id="viewsFill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#38BDF8" stopOpacity={0.42} />
              <stop offset="65%" stopColor="#8B5CF6" stopOpacity={0.14} />
              <stop offset="100%" stopColor="#0B1120" stopOpacity={0} />
            </linearGradient>
            <linearGradient id="commentsFill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" stopColor="#A78BFA" stopOpacity={0.32} />
              <stop offset="100%" stopColor="#0B1120" stopOpacity={0} />
            </linearGradient>
          </defs>
          <CartesianGrid
            strokeDasharray="3 3"
            vertical={false}
            stroke="rgba(148, 163, 184, 0.1)"
          />
          <XAxis
            dataKey="label"
            tick={{ fill: "#64748B", fontSize: 10 }}
            axisLine={false}
            tickLine={false}
          />
          <YAxis
            tick={{ fill: "#64748B", fontSize: 10 }}
            axisLine={false}
            tickLine={false}
          />
          <Tooltip
            contentStyle={{
              backgroundColor: "#0F172A",
              border: "1px solid rgba(56, 189, 248, 0.3)",
              borderRadius: "10px",
              fontSize: "12px",
              color: "#F8FAFC",
            }}
          />
          <Area
            type="monotone"
            dataKey="views"
            name="Views"
            stroke="#38BDF8"
            strokeWidth={2.2}
            fill="url(#viewsFill)"
          />
          <Area
            type="monotone"
            dataKey="comments"
            name="Comments"
            stroke="#A78BFA"
            strokeWidth={1.8}
            fill="url(#commentsFill)"
          />
        </AreaChart>
      </ResponsiveContainer>
    </div>
  );
}

