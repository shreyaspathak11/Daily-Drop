"use client";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";

import {
  getTodayIstEditionDate,
  type DailyGameResponse,
  type DailyGameStats,
  type DailyQuestId,
  type LeaderboardEntry,
} from "@/lib/game-ranks";
import { fetchJsonWithAbort, queryKeys } from "@/lib/query-keys";
import type { ActivityEvent } from "@/types/database";

export interface ActivityFeedResponse {
  events: ActivityEvent[];
  activeMembersToday: number;
  totalMembers: number;
}

export function useActivityFeedQuery() {
  return useQuery<ActivityFeedResponse>({
    queryKey: queryKeys.activity(),
    queryFn: ({ signal }) =>
      fetchJsonWithAbort<ActivityFeedResponse>("/api/activity", signal),
    staleTime: 90 * 1000,
    gcTime: 15 * 60 * 1000,
  });
}

export function useDailyGameQuery(enabled = true) {
  const editionDate = getTodayIstEditionDate();
  return useQuery<DailyGameResponse>({
    queryKey: queryKeys.gameToday(editionDate),
    queryFn: ({ signal }) =>
      fetchJsonWithAbort<DailyGameResponse>("/api/game/today", signal, 14_000),
    enabled,
    staleTime: 3 * 60 * 1000,
    gcTime: 30 * 60 * 1000,
  });
}

interface SubmitGameScorePayload {
  editionDate: string;
  score: number;
  totalRounds: number;
  results: boolean[];
}

interface SubmitGameScoreResponse {
  saved?: boolean;
  stats?: DailyGameStats;
  leaderboard?: LeaderboardEntry[];
}

export function useSubmitGameScoreMutation() {
  const queryClient = useQueryClient();

  return useMutation<SubmitGameScoreResponse, Error, SubmitGameScorePayload>({
    mutationFn: async (payload) => {
      const resp = await fetch("/api/game/today", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });
      if (!resp.ok) {
        throw new Error(`Failed to save game score (${resp.status})`);
      }
      return (await resp.json()) as SubmitGameScoreResponse;
    },
    onSuccess: (saved, variables) => {
      const key = queryKeys.gameToday(variables.editionDate);
      queryClient.setQueryData<DailyGameResponse>(key, (prev) => {
        if (!prev) return prev;
        return {
          ...prev,
          stats: saved.saved && saved.stats ? saved.stats : prev.stats,
          leaderboard: Array.isArray(saved.leaderboard)
            ? saved.leaderboard
            : prev.leaderboard,
        };
      });
    },
  });
}

interface ClaimQuestPayload {
  editionDate: string;
  questId: DailyQuestId;
  rushScore?: number;
}

interface ClaimQuestResponse {
  saved?: boolean;
  questId?: DailyQuestId;
  bonusAwarded?: number;
  stats?: DailyGameStats;
  leaderboard?: LeaderboardEntry[];
}

export function useClaimGameQuestMutation() {
  const queryClient = useQueryClient();

  return useMutation<ClaimQuestResponse, Error, ClaimQuestPayload>({
    mutationFn: async (payload) => {
      const resp = await fetch("/api/game/today", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "claim_quest",
          editionDate: payload.editionDate,
          questId: payload.questId,
          rushScore: payload.rushScore,
        }),
      });
      if (!resp.ok) {
        throw new Error(`Failed to claim quest (${resp.status})`);
      }
      return (await resp.json()) as ClaimQuestResponse;
    },
    onSuccess: (saved, variables) => {
      const key = queryKeys.gameToday(variables.editionDate);
      queryClient.setQueryData<DailyGameResponse>(key, (prev) => {
        if (!prev) return prev;
        return {
          ...prev,
          stats: saved.saved && saved.stats ? saved.stats : prev.stats,
          leaderboard: Array.isArray(saved.leaderboard)
            ? saved.leaderboard
            : prev.leaderboard,
        };
      });
    },
  });
}
