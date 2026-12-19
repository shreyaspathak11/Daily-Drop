export type UserRole = "admin" | "member";

export type DropSource =
  | "hackernews"
  | "arxiv"
  | "github"
  | "reddit"
  | "anthropic"
  | "rss"
  | "friend";

export type DropStatus = "draft" | "scheduled" | "published" | "rejected";

export type ReactionEmoji = "👍" | "💡" | "⚡" | "👎";

export type ReactionSignalType =
  | "useful"
  | "insightful"
  | "breaking"
  | "not_for_me";

export type ReactionPolarity = "positive" | "negative";

export type AgentName =
  | "hackernews"
  | "arxiv"
  | "gitradar"
  | "reddit"
  | "anthropic"
  | "tech_feeds"
  | "web_news"
  | "all";

export type AgentStatus = "idle" | "running" | "success" | "failed";

export const REACTION_EMOJIS: ReactionEmoji[] = ["👍", "💡", "⚡", "👎"];

export interface Profile {
  id: string;
  email: string;
  display_name: string;
  avatar_url: string | null;
  role: UserRole;
  created_at: string;
}

export interface Drop {
  id: string;
  title: string;
  url: string;
  source: DropSource;
  tags: string[];
  summary_bullets: string[];
  ai_priority_score: number;
  status: DropStatus;
  submitted_by: string | null;
  squad_note: string | null;
  og_image_url: string | null;
  notify_instantly: boolean;
  view_count: number;
  published_at: string | null;
  created_at: string;
}

export interface ReactionSummary {
  emoji: ReactionEmoji;
  count: number;
  reactedByMe: boolean;
}

export interface DropWithMeta extends Drop {
  submitter: Pick<Profile, "id" | "display_name" | "avatar_url"> | null;
  reactions: ReactionSummary[];
  comment_count: number;
}

export interface Reaction {
  id: string;
  drop_id: string;
  user_id: string;
  emoji: ReactionEmoji;
  signal_type?: ReactionSignalType;
  signal_weight?: number;
  polarity?: ReactionPolarity;
  created_at: string;
}

export interface CommentWithProfile {
  id: string;
  drop_id: string;
  user_id: string;
  content: string;
  parent_id: string | null;
  reply_to_user_id: string | null;
  reply_to_name: string | null;
  like_count: number;
  liked_by_me: boolean;
  created_at: string;
  profile: Pick<Profile, "id" | "display_name" | "avatar_url">;
}

export interface AgentLogEntry {
  timestamp: string;
  level: "info" | "success" | "warning" | "error";
  message: string;
}

export interface AgentRun {
  id: string;
  agent_name: AgentName;
  status: AgentStatus;
  stories_fetched: number;
  tokens_used: number;
  logs: AgentLogEntry[];
  started_at: string;
  finished_at: string | null;
}

export interface PushSubscriptionRecord {
  id: string;
  user_id: string | null;
  endpoint: string;
  p256dh: string;
  auth: string;
  created_at: string;
}

export interface ActivityEvent {
  id: string;
  type: "reaction" | "comment" | "submission";
  actor_name: string;
  actor_avatar: string | null;
  drop_id: string;
  drop_title: string;
  detail: string;
  emoji?: ReactionEmoji;
  created_at: string;
}

export interface WeeklyActivityPoint {
  label: string;
  views: number;
  comments: number;
  reactions: number;
}

export interface OgPreview {
  url: string;
  title: string;
  description: string;
  image: string | null;
  siteName: string;
}

export type ScheduleMode = "interval" | "fixed_times";

export interface AutomationSettings {
  timezone: string;
  fetch_enabled: boolean;
  fetch_mode: ScheduleMode;
  fetch_interval_hours: number;
  fetch_times: string[];
  fetch_limit_per_source: number;
  publish_enabled: boolean;
  publish_mode: ScheduleMode;
  publish_interval_hours: number;
  publish_times: string[];
  publish_batch_size: number;
  last_fetch_at: string | null;
  last_publish_at: string | null;
  updated_at: string | null;
}

export interface AdminOverviewData {
  demoMode: boolean;
  agentRuns: AgentRun[];
  dailyTokensUsed: number;
  dailyTokenLimit: number;
  totalStoriesCrawledToday: number;
  latestFetchAt: string | null;
  unpostedDrops: DropWithMeta[];
  drafts: DropWithMeta[];
  scheduledDrops: DropWithMeta[];
  publishedDrops: DropWithMeta[];
  friendSubmissions: DropWithMeta[];
  weeklyActivity: WeeklyActivityPoint[];
  recentActivity: ActivityEvent[];
  activeMembersToday: number;
  totalMembers: number;
  automationSettings: AutomationSettings;
}

