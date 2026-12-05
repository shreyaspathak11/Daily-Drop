export const GUEST_FREE_STORY_LIMIT = 2;
export const DEFAULT_AUDIO_VOICE = "en-US-AndrewNeural";
export const DAILY_BRIEFING_UTC_OFFSET_HOURS = 5.5; // IST (UTC+05:30)
export const DEFAULT_DAILY_TOKEN_LIMIT = 100000;
export const CREATOR_LINKEDIN_URL = "https://www.linkedin.com/in/shreyas-pathak-11s/";
export const CONTACT_EMAIL = "shreyaspathak.ofc@gmail.com";

export const LINK_PREVIEW_BOT_RE =
  /whatsapp|facebookexternalhit|facebot|twitterbot|linkedinbot|slackbot|discordbot|telegrambot|applebot|googlebot|bingbot|preview|crawler/i;

export function getTodayEditionKey(): string {
  const istNow = new Date(
    Date.now() + DAILY_BRIEFING_UTC_OFFSET_HOURS * 60 * 60 * 1000
  );
  return `daily-${istNow.toISOString().slice(0, 10)}`;
}
