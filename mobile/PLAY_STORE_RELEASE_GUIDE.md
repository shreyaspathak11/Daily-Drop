# Daily Drop — Google Play Store Release Guide

Everything you need to upload, verify, and publish **Daily Drop** (`com.dailydrop.daily_drop`) on Google Play Console.

---

## 1. Release Artifacts (Ready on Disk)

| Asset | Path | Notes |
|---|---|---|
| **Signed App Bundle (`.aab`)** | `mobile/build/app/outputs/bundle/release/app-release.aab` | Upload this file to Play Console (never `.apk`) |
| **App Icon (`512×512`)** | `mobile/store-assets/app-icon-512x512.png` | Exact 512×512 PNG for Store Listing |
| **Feature Graphic (`1024×500`)** | `mobile/store-assets/feature-graphic-1024x500.png` | Exact 1024×500 PNG banner |
| **Upload Keystore (PRIVATE!)** | `mobile/android/upload-keystore.jks` | **Back up safely off-machine!** Never commit to Git |
| **Signing Config (PRIVATE!)** | `mobile/android/key.properties` | **Back up safely off-machine!** Gitignored |

> **CRITICAL:** Back up `mobile/android/upload-keystore.jks` and `mobile/android/key.properties` to a password manager or encrypted cloud backup right away. Without this upload key, updating the app requires a Play App Signing key reset.

---

## 2. Pre-Upload Production Checklist

Before submitting to Google Play review, push your latest `main` branch and make sure these production URLs return `200 OK`:
- **App Home:** `https://daily-drop-kappa.vercel.app`
- **Privacy Policy:** `https://daily-drop-kappa.vercel.app/privacy`
- **Account Deletion Page:** `https://daily-drop-kappa.vercel.app/delete-account`
- **Agent Service:** `https://agent-service-nu.vercel.app`

---

## 3. Store Listing Copy (Ready to Paste)

- **App Name:** `Daily Drop: AI & Tech Shorts`
- **Short Description (76 / 80 chars):**
  `60-second AI & tech news shorts, research papers, and studio audio briefings.`
- **Full Description:**
  ```text
  Stay ahead of AI, engineering, and startup news in 60 seconds a day.

  Daily Drop turns the biggest breakthroughs across AI research papers (arXiv & Hugging Face Daily Papers), developer launches, open-source releases, and tech news into crisp, swipeable shorts — complete with hands-free audio briefings and live synced captions.

  WHY DAILY DROP
  • 60-Second Shorts: Swipe vertically through clean, distraction-free summaries with direct links back to every original source.
  • Research Papers Included: Never miss notable new AI & ML papers from arXiv and Hugging Face Daily Papers.
  • Hands-Free Audio Briefings: Listen to the Top 5 daily broadcast or any individual story with synchronized live lyrics and adjustable speed (1x–1.75x).
  • Saved Reading Vault: Bookmark stories to revisit later in your personal reading vault.
  • Squad Chat & Reactions: React to stories, drop community tech links, and dictate messages with on-device voice-to-text.
  • Built for Readers: Light, Dark, and pure AMOLED themes, adjustable reading text size, and HD / Standard / Text-Only data saver modes.

  Zero ad trackers. Every story links directly to its original publisher.
  ```
- **Category:** `News & Magazines`
- **Contact Email:** `shreyaspathak.ofc@gmail.com`
- **Website:** `https://daily-drop-kappa.vercel.app`
- **Privacy Policy URL:** `https://daily-drop-kappa.vercel.app/privacy`

### Phone Screenshots
Capture **4–6 portrait screenshots** from your Android device or emulator (`1080×2400` or similar 9:16 portrait):
1. Home Shorts Feed (crisp AI/Tech short card)
2. Audio Briefing Sheet (live lyrics highlighted)
3. Saved Reading Vault screen
4. Squad Chat / Story Detail screen
5. Options screen (Theme / Text Size / Data Saver)

---

## 4. Play Console Policy & Form Answers

### A. App Access (Important — Guest Limit!)
- Select: **All or some functionality in my app is restricted**
- Provide Google reviewers instructions:
  - *Free guest preview allows viewing 2 stories. Full feed, Audio Briefings, Squad Chat, and Story Submission require signing in with Google/GitHub/LinkedIn or email OTP.*
  - Provide a test email/account or clear instructions so reviewers can test signed-in flows without friction.

### B. Ads
- **No, my app does not contain ads.**

### C. Content Rating (IARC)
- Category: **Reference, News, or Educational** (or **Social & Communication** because of Squad Chat comments).
- User-generated content: **Yes** (Squad Chat comments & user-submitted links — moderated via Admin Control Center).
- Expected rating: **Everyone / Teen (12+)** due to unmoderated-at-post user comments.

### D. Target Audience
- Select **13–15, 16–17, 18 and over** (do **not** select under 13 — keeps you out of Google Play Families Policy).

### E. News Apps Declaration
- **Is your app a news app?** → **Yes**
- Daily Drop aggregates and summarizes AI & tech news and research papers, attributing every article to its original publisher with a direct source link, and lists publisher contact details (`shreyaspathak.ofc@gmail.com`) in the Privacy Policy and Options screen.

### F. Data Safety Form
- **Does your app collect or share any of the required user data types?** → **Yes**
- **Is all of the user data collected by your app encrypted in transit?** → **Yes** (HTTPS/TLS via Supabase & Vercel)
- **Do you provide a way for users to request that their data is deleted?** → **Yes**
  - **Delete account URL:** `https://daily-drop-kappa.vercel.app/delete-account`
  - **In-app deletion:** Available at *Options → Privacy & Legal → Delete Account*
- **Data types collected (Collected, NOT shared with third-party advertisers, Optional except account sign-in):**
  - **Personal info → Name** (App functionality — Account management & display in comments)
  - **Personal info → Email address** (App functionality — Account management & authentication)
  - **Messages / Other user-generated content** (Squad Chat comments, reactions, story submissions, feedback — App functionality)
  - **Audio / Voice:** Not collected or stored (on-device Android speech-to-text converts speech directly to text locally).

---

## 5. Step-by-Step Upload Flow (New Personal Developer Account)

1. Sign up & verify identity at **https://play.google.com/console/signup** (\$25 one-time fee).
2. Click **Create app** → Name: `Daily Drop: AI & Tech Shorts`, Type: `App`, Free.
3. Complete all **Set up your app** tasks on the Dashboard using Section 3 & Section 4 above.
4. Go to **Testing → Closed testing → Create track** (e.g., `Alpha Testers`).
5. Upload `mobile/build/app/outputs/bundle/release/app-release.aab` and add release notes.
6. Add at least **12 testers** (by Google email list or Google Group) and share the opt-in link.
7. Once **12+ testers have stayed opted in for 14 continuous days**, click **Apply for Production access** → submit → go live on Google Play!

---

## 6. Rebuilding Future Releases

Before every new Play Store upload, increment the version in `mobile/pubspec.yaml` (the `+N` build number **must** increase each time):
```yaml
version: 1.0.1+2
```
Then run:
```powershell
Set-Location "d:\Daily Drop\mobile"
flutter build appbundle --release
```
