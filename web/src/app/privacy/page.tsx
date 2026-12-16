import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft, ShieldCheck } from "lucide-react";

export const metadata: Metadata = {
  title: "Privacy Policy — Daily Drop",
  description:
    "How Daily Drop collects, uses, and protects your data across our Android app and Web PWA.",
};

const EFFECTIVE_DATE = "May 12, 2026";
const CONTACT_EMAIL = "shreyaspathak.ofc@gmail.com";

export default function PrivacyPolicyPage() {
  return (
    <main className="min-h-dvh bg-[#0B1120] px-4 py-8 text-slate-100 sm:px-6">
      <div className="mx-auto max-w-2xl space-y-6">
        <div className="flex items-center justify-between">
          <Link
            href="/"
            className="inline-flex items-center gap-2 rounded-full border border-white/10 bg-white/5 px-3.5 py-2 text-xs font-semibold text-slate-200 transition hover:bg-white/10"
          >
            <ArrowLeft className="h-3.5 w-3.5" />
            Back to Daily Drop
          </Link>
          <span className="inline-flex items-center gap-1.5 rounded-full border border-sky-400/25 bg-sky-500/10 px-3 py-1 text-[11px] font-semibold text-sky-300">
            <ShieldCheck className="h-3.5 w-3.5" />
            Privacy Policy
          </span>
        </div>

        <header className="space-y-2 border-b border-white/10 pb-6">
          <h1 className="text-2xl font-extrabold tracking-tight text-white sm:text-3xl">
            Daily Drop Privacy Policy
          </h1>
          <p className="text-sm text-slate-400">
            Effective Date: {EFFECTIVE_DATE} · Publisher: Shreyas Pathak (Daily Drop)
          </p>
          <p className="text-sm leading-relaxed text-slate-300">
            Daily Drop (&ldquo;we&rdquo;, &ldquo;our&rdquo;, or &ldquo;us&rdquo;) provides 60-second AI &amp; Tech news
            summaries, audio briefings, and community discussions through our Android app
            (<code className="rounded bg-white/10 px-1.5 py-0.5 text-xs text-sky-300">com.dailydrop.dailydrop</code>)
            and web application. This Privacy Policy explains what data we collect, how we use it,
            and how you can control or delete your information.
          </p>
          <div className="mt-4 rounded-2xl border border-emerald-400/30 bg-emerald-500/10 p-4 text-sm leading-relaxed text-emerald-100">
            <strong className="text-white">Your Privacy in Plain English:</strong>{" "}
            Your email address and private 👎 feedback are never visible to other users.
            Community activity hides personal names (&ldquo;Someone liked…&rdquo;), we run
            zero ads or third-party ad trackers, we never sell your data, and you can
            permanently delete your account anytime in Settings.
          </div>
        </header>

        <section className="space-y-2.5">
          <h2 className="text-lg font-bold text-white">1. Information We Collect</h2>
          <ul className="list-disc space-y-2 pl-5 text-sm leading-relaxed text-slate-300">
            <li>
              <strong className="text-white">Account Information:</strong> When you sign in (via
              Google, GitHub, LinkedIn, or email), we receive your email address, display name, and
              optional profile picture URL to create your Daily Drop profile and unlock full news
              feeds, audio briefings, reactions, comments, and story submissions.
            </li>
            <li>
              <strong className="text-white">User-Generated Content:</strong> Comments you post in
              Squad Chat, emoji reactions on stories, news links you submit, and optional feedback
              messages you send to us.
            </li>
            <li>
              <strong className="text-white">Local Device Preferences:</strong> Reading preferences
              (theme, font size, image quality, audio speed), seen-story state, and saved bookmarks
              are stored locally on your device.
            </li>
            <li>
              <strong className="text-white">Microphone / Voice Input (Optional):</strong> If you
              tap the microphone icon to dictate a comment, story note, or feedback, the app
              requests Android&apos;s <code className="text-xs text-sky-300">RECORD_AUDIO</code>{" "}
              permission. Speech recognition uses on-device speech AI whenever supported by your
              device. We do not record, upload, or store raw audio files from your microphone.
            </li>
            <li>
              <strong className="text-white">Notifications (Optional):</strong> If you enable New
              Story Alerts, we request{" "}
              <code className="text-xs text-sky-300">POST_NOTIFICATIONS</code> permission (and web
              push tokens on supported browsers) solely to alert you about newly published drops.
            </li>
          </ul>
        </section>

        <section className="space-y-2.5">
          <h2 className="text-lg font-bold text-white">2. How We Use Information</h2>
          <ul className="list-disc space-y-2 pl-5 text-sm leading-relaxed text-slate-300">
            <li>Authenticate your account and keep your session active.</li>
            <li>Display your public display name alongside comments and reactions you choose to post.</li>
            <li>Deliver curated tech news summaries, pre-rendered audio briefings, and optional alerts.</li>
            <li>Review submitted story links, prevent spam/abuse, and respond to user feedback.</li>
          </ul>
          <p className="text-sm leading-relaxed text-slate-300">
            We <strong className="text-white">do not sell</strong> your personal data and we{" "}
            <strong className="text-white">do not run third-party ad trackers</strong>.
          </p>
        </section>

        <section className="space-y-2.5">
          <h2 className="text-lg font-bold text-white">3. Service Providers &amp; Data Security</h2>
          <p className="text-sm leading-relaxed text-slate-300">
            We rely on trusted infrastructure providers to operate Daily Drop securely over HTTPS/TLS:
          </p>
          <ul className="list-disc space-y-1.5 pl-5 text-sm leading-relaxed text-slate-300">
            <li>
              <strong className="text-white">Supabase:</strong> Database, authentication, and audio
              briefing file storage.
            </li>
            <li>
              <strong className="text-white">Vercel:</strong> Hosting for our web application and
              API endpoints.
            </li>
            <li>
              <strong className="text-white">OAuth Providers (Google / GitHub / LinkedIn):</strong>{" "}
              Used only when you explicitly choose to sign in with them.
            </li>
          </ul>
        </section>

        <section className="space-y-2.5">
          <h2 className="text-lg font-bold text-white">4. News Sources &amp; Editorial Attribution</h2>
          <p className="text-sm leading-relaxed text-slate-300">
            Daily Drop curates short summaries of publicly available AI and technology news,
            open-source releases, and research papers (such as arXiv, Hugging Face Daily Papers,
            Hacker News, and official engineering blogs). Every story clearly names and links back
            to its original publisher so readers can access the full source directly.
          </p>
        </section>

        <section className="space-y-2.5">
          <h2 className="text-lg font-bold text-white">5. Account &amp; Data Deletion</h2>
          <p className="text-sm leading-relaxed text-slate-300">
            You can permanently delete your Daily Drop account and associated data at any time:
          </p>
          <ul className="list-disc space-y-1.5 pl-5 text-sm leading-relaxed text-slate-300">
            <li>
              <strong className="text-white">In the App:</strong> Open{" "}
              <em>Options → Account → Delete Account</em>.
            </li>
            <li>
              <strong className="text-white">On the Web:</strong> Visit our{" "}
              <Link
                href="/delete-account"
                className="font-semibold text-sky-400 underline underline-offset-2 hover:text-sky-300"
              >
                Account Deletion Page
              </Link>{" "}
              to delete your account immediately or submit a deletion request.
            </li>
          </ul>
          <p className="text-sm leading-relaxed text-slate-300">
            Deleting your account immediately removes your authentication credentials, profile,
            comments, reactions, and push subscriptions. Published news links you previously
            contributed remain anonymized (unlinked from your account).
          </p>
        </section>

        <section className="space-y-2.5">
          <h2 className="text-lg font-bold text-white">6. Children&apos;s Privacy</h2>
          <p className="text-sm leading-relaxed text-slate-300">
            Daily Drop is intended for general tech audiences and is not directed to children under
            13 years of age. We do not knowingly collect personal information from children under
            13. If you believe a child has provided personal data, please contact us so we can
            promptly delete it.
          </p>
        </section>

        <section className="space-y-2.5 rounded-2xl border border-white/10 bg-[#111A2E] p-5">
          <h2 className="text-base font-bold text-white">7. Contact Us</h2>
          <p className="text-sm leading-relaxed text-slate-300">
            If you have questions about this Privacy Policy, editorial attributions, or your data
            rights, contact the publisher directly at:
          </p>
          <p className="text-sm font-semibold text-sky-400">
            <a href={`mailto:${CONTACT_EMAIL}`} className="underline underline-offset-2">
              {CONTACT_EMAIL}
            </a>
          </p>
        </section>
      </div>
    </main>
  );
}
