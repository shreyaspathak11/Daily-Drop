export function isSupabaseConfigured(): boolean {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL || "";
  const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY || "";
  return Boolean(
    url &&
      anonKey &&
      !url.includes("your-project-id") &&
      !anonKey.includes("your-supabase-anon-key")
  );
}

export function isLocalStoreMode(): boolean {
  return !isSupabaseConfigured();
}

export function isDemoMode(): boolean {
  return isLocalStoreMode();
}

export function getAgentServiceUrl(): string {
  return (process.env.AGENT_SERVICE_URL || "http://localhost:8000").replace(/\/$/, "");
}

export function getAdminApiKey(): string {
  return process.env.ADMIN_API_KEY || "change-me-shared-admin-secret";
}
