export const ADMIN_EMAIL = (
  process.env.ADMIN_EMAIL || "shreyaspathak.ofc@gmail.com"
)
  .trim()
  .toLowerCase();

export function isAdminEmail(email?: string | null): boolean {
  if (!email) return false;
  return email.trim().toLowerCase() === ADMIN_EMAIL;
}

