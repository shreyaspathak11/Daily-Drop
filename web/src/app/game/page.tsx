import type { Metadata } from "next";

import { GamePageClient } from "@/components/pwa/game-page-client";

export const metadata: Metadata = {
  title: "Catch the Drop — 60s Daily Tech News Game",
  description:
    "Pull real AI & tech news drops into your glass and pop the fake myths. Earn daily XP, climb the Top 10 leaderboard, and compete with friends!",
  openGraph: {
    type: "website",
    url: "/game",
    title: "Catch the Drop — Daily Drop",
    description:
      "Can you spot real AI & tech news from clever myths in 60 seconds? Play today's drops and compete!",
    images: [
      {
        url: "/opengraph-image",
        width: 1200,
        height: 630,
        alt: "Catch the Drop — Daily Drop",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "Catch the Drop — Daily Drop",
    description:
      "Can you spot real AI & tech news from clever myths in 60 seconds? Play today's drops and compete!",
    images: ["/opengraph-image"],
  },
};

export default function GamePage() {
  return <GamePageClient />;
}
