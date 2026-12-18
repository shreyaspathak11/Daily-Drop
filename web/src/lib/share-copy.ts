/**
 * Centralized social share copy for Daily Drop (Posts, App Invites).
 * Game scorecards live in `@/lib/game-ranks.ts`.
 */

export function buildPostShareText(
  title: string,
  url: string,
  includeUrl = true
): string {
  const headline = `See what I just read — an interesting AI & tech update: ${title}\n\nRead the 60-second short on Daily Drop:`;
  return includeUrl ? `${headline}\n${url}` : headline;
}

export function buildAppShareText(url: string, includeUrl = true): string {
  const body =
    "I came across this amazing app that gives you the latest AI and tech news in short. Try it out!";
  return includeUrl ? `${body}\n\n${url}` : body;
}
