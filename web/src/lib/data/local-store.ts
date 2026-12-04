import crypto from "crypto";
import fs from "fs";
import path from "path";

import { ADMIN_EMAIL, isAdminEmail } from "@/lib/auth/admin-policy";
import type {
  AgentRun,
  CommentWithProfile,
  Drop,
  Profile,
  PushSubscriptionRecord,
  Reaction,
  UserRole,
} from "@/types/database";

export interface LocalStoreState {
  profiles: Profile[];
  drops: Drop[];
  reactions: Reaction[];
  comments: Array<{
    id: string;
    drop_id: string;
    user_id: string;
    content: string;
    created_at: string;
  }>;
  agentRuns: AgentRun[];
  pushSubscriptions: PushSubscriptionRecord[];
  lastLiveSyncAt: string | null;
}

export const DEFAULT_ADMIN_ID = "00000000-0000-4000-8000-000000000001";

const DATA_DIR = path.join(process.cwd(), "data");
const STORE_PATH = path.join(DATA_DIR, "daily-drop-store.json");

function createEmptyStore(): LocalStoreState {
  const now = new Date().toISOString();
  return {
    profiles: [
      {
        id: DEFAULT_ADMIN_ID,
        email: ADMIN_EMAIL,
        display_name: "Shreyas Pathak",
        avatar_url: null,
        role: "admin",
        created_at: now,
      },
    ],
    drops: [],
    reactions: [],
    comments: [],
    agentRuns: [],
    pushSubscriptions: [],
    lastLiveSyncAt: null,
  };
}

const globalForStore = globalThis as unknown as {
  __dailyDropLocalStore?: LocalStoreState;
};

function loadFromDisk(): LocalStoreState {
  try {
    if (fs.existsSync(STORE_PATH)) {
      const raw = fs.readFileSync(STORE_PATH, "utf-8");
      const parsed = JSON.parse(raw) as Partial<LocalStoreState>;
      const base = createEmptyStore();
      const profiles =
        Array.isArray(parsed.profiles) && parsed.profiles.length
          ? parsed.profiles.map((p) => ({
              ...p,
              role: (isAdminEmail(p.email) ? "admin" : "member") as UserRole,
            }))
          : base.profiles;

      return {
        profiles,
        drops: Array.isArray(parsed.drops) ? parsed.drops : [],
        reactions: Array.isArray(parsed.reactions) ? parsed.reactions : [],
        comments: Array.isArray(parsed.comments) ? parsed.comments : [],
        agentRuns: Array.isArray(parsed.agentRuns) ? parsed.agentRuns : [],
        pushSubscriptions: Array.isArray(parsed.pushSubscriptions)
          ? parsed.pushSubscriptions
          : [],
        lastLiveSyncAt: parsed.lastLiveSyncAt ?? null,
      };
    }
  } catch {
    // Fall back to clean store if file is unreadable
  }
  return createEmptyStore();
}

export function getLocalStore(): LocalStoreState {
  if (!globalForStore.__dailyDropLocalStore) {
    globalForStore.__dailyDropLocalStore = loadFromDisk();
  }
  return globalForStore.__dailyDropLocalStore;
}

export function saveLocalStore(store: LocalStoreState): void {
  globalForStore.__dailyDropLocalStore = store;
  try {
    fs.mkdirSync(DATA_DIR, { recursive: true });
    const tempPath = `${STORE_PATH}.tmp`;
    fs.writeFileSync(tempPath, JSON.stringify(store, null, 2), "utf-8");
    fs.renameSync(tempPath, STORE_PATH);
  } catch {
    // Best-effort persistence on read-only filesystems
  }
}

export function upsertOAuthProfile(input: {
  email: string;
  displayName: string;
  avatarUrl: string | null;
  role: UserRole;
}): Profile {
  const store = getLocalStore();
  const normalizedEmail = input.email.trim().toLowerCase();
  const enforcedRole: UserRole = isAdminEmail(normalizedEmail)
    ? "admin"
    : "member";

  const existing = store.profiles.find(
    (p) => p.email.trim().toLowerCase() === normalizedEmail
  );

  if (existing) {
    existing.display_name = input.displayName.trim() || existing.display_name;
    if (input.avatarUrl) {
      existing.avatar_url = input.avatarUrl;
    }
    existing.role = enforcedRole;
    saveLocalStore(store);
    return existing;
  }

  const created: Profile = {
    id: crypto.randomUUID(),
    email: normalizedEmail,
    display_name: input.displayName.trim() || normalizedEmail.split("@")[0],
    avatar_url: input.avatarUrl,
    role: enforcedRole,
    created_at: new Date().toISOString(),
  };
  store.profiles.push(created);
  saveLocalStore(store);
  return created;
}

export function hydrateComment(
  comment: LocalStoreState["comments"][number],
  profiles: Profile[]
): CommentWithProfile {
  const profile = profiles.find((p) => p.id === comment.user_id) ?? {
    id: comment.user_id,
    display_name: "Community Dev",
    avatar_url: null,
  };
  return {
    ...comment,
    profile: {
      id: profile.id,
      display_name: profile.display_name,
      avatar_url: profile.avatar_url,
    },
  };
}
