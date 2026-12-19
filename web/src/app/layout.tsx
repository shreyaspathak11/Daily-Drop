import { Analytics } from "@vercel/analytics/next";
import type { Metadata, Viewport } from "next";
import { Plus_Jakarta_Sans } from "next/font/google";

import { AuthProvider } from "@/components/auth/auth-provider";
import { AppDataProvider } from "@/components/pwa/app-data-provider";
import { BookmarksProvider } from "@/components/pwa/bookmarks-provider";
import { PwaRegistrar } from "@/components/pwa/pwa-registrar";
import { QueryProvider } from "@/components/pwa/query-provider";
import { PreferencesProvider } from "@/components/settings/preferences-provider";
import "@/app/globals.css";

const plusJakartaSans = Plus_Jakarta_Sans({
  subsets: ["latin"],
  weight: ["400", "500", "600", "700", "800"],
  variable: "--font-plus-jakarta",
  display: "swap",
});

const rawAppUrl = process.env.NEXT_PUBLIC_APP_URL || "";
const canonicalAppUrl =
  rawAppUrl && !rawAppUrl.includes("localhost") && !rawAppUrl.includes("127.0.0.1")
    ? rawAppUrl
    : "https://daily-drop-kappa.vercel.app";

const APP_TITLE = "Daily Drop — 60-Second AI & Tech News Shorts";
const APP_DESCRIPTION =
  "Swipe through today's top AI, engineering & startup breakthroughs in plain English, listen to Top News Audio, and contribute stories live.";

export const metadata: Metadata = {
  metadataBase: new URL(canonicalAppUrl),
  title: {
    default: APP_TITLE,
    template: "%s | Daily Drop",
  },
  description: APP_DESCRIPTION,
  applicationName: "Daily Drop",
  keywords: [
    "AI news",
    "tech news shorts",
    "Daily Drop",
    "software engineering",
    "machine learning",
    "startup news",
  ],
  openGraph: {
    type: "website",
    url: "/",
    siteName: "Daily Drop",
    title: APP_TITLE,
    description: APP_DESCRIPTION,
    images: [
      {
        url: "/opengraph-image",
        width: 1200,
        height: 630,
        alt: APP_TITLE,
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: APP_TITLE,
    description: APP_DESCRIPTION,
    images: ["/opengraph-image"],
  },
  manifest: "/manifest.json",
  appleWebApp: {
    capable: true,
    statusBarStyle: "default",
    title: "Daily Drop",
  },
  icons: {
    icon: "/logo.png",
    apple: "/icon-192.png",
  },
};

export const viewport: Viewport = {
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#F8FAFC" },
    { media: "(prefers-color-scheme: dark)", color: "#0B1120" },
  ],
  width: "device-width",
  initialScale: 1,
  maximumScale: 1,
  viewportFit: "cover",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="en"
      data-theme="light"
      className={plusJakartaSans.variable}
      suppressHydrationWarning
    >
      <body
        suppressHydrationWarning
        className="min-h-dvh bg-[#F1F5F9] font-sans text-slate-900 antialiased selection:bg-blue-500/20 selection:text-blue-900"
      >
        <AuthProvider>
          <QueryProvider>
            <PreferencesProvider>
              <BookmarksProvider>
                <AppDataProvider>
                  <PwaRegistrar />
                  {children}
                </AppDataProvider>
              </BookmarksProvider>
            </PreferencesProvider>
          </QueryProvider>
        </AuthProvider>
        <Analytics />
      </body>
    </html>
  );
}

