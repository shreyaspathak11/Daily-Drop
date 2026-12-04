import type { Metadata, Viewport } from "next";
import { Inter, JetBrains_Mono } from "next/font/google";

import { AuthProvider } from "@/components/auth/auth-provider";
import { PwaRegistrar } from "@/components/pwa/pwa-registrar";
import { PreferencesProvider } from "@/components/settings/preferences-provider";
import "@/app/globals.css";

const inter = Inter({
  subsets: ["latin"],
  variable: "--font-inter",
  display: "swap",
});

const jetbrainsMono = JetBrains_Mono({
  subsets: ["latin"],
  variable: "--font-jetbrains-mono",
  display: "swap",
});

export const metadata: Metadata = {
  title: "Daily Drop — Tech & AI News",
  description:
    "Curated daily AI & software engineering drops with real-time discussion.",
  manifest: "/manifest.json",
  appleWebApp: {
    capable: true,
    statusBarStyle: "black-translucent",
    title: "Daily Drop",
  },
  icons: {
    icon: "/logo.png",
    apple: "/icon-192.png",
  },
};

export const viewport: Viewport = {
  themeColor: "#0B1120",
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
      className={`${inter.variable} ${jetbrainsMono.variable} dark`}
    >
      <body className="min-h-dvh bg-[#0B1120] font-sans text-slate-100 antialiased selection:bg-cyan-500/30 selection:text-cyan-100">
        <AuthProvider>
          <PreferencesProvider>
            <PwaRegistrar />
            {children}
          </PreferencesProvider>
        </AuthProvider>
      </body>
    </html>
  );
}

