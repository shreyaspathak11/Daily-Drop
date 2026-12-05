import type { Metadata } from "next";
import { notFound } from "next/navigation";

import { DropDetailClient } from "@/components/pwa/drop-detail-client";
import { MobileShell } from "@/components/pwa/mobile-shell";
import { getDropByIdAdmin } from "@/lib/services/admin-service";
import { getDropDetail } from "@/lib/services/drops-service";
import { getActiveProfile } from "@/lib/session";

export const dynamic = "force-dynamic";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ id: string }>;
}): Promise<Metadata> {
  const { id } = await params;
  const drop = await getDropByIdAdmin(id);
  if (!drop) {
    return { title: "Story Not Found" };
  }

  const description = drop.summary_bullets
    .map((b) =>
      b.replace(/^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i, "")
    )
    .join(" ")
    .slice(0, 220);

  const image = drop.og_image_url || "/opengraph-image";

  return {
    title: drop.title,
    description,
    openGraph: {
      type: "article",
      url: `/drop/${drop.id}`,
      title: drop.title,
      description,
      images: [{ url: image, alt: drop.title }],
    },
    twitter: {
      card: "summary_large_image",
      title: drop.title,
      description,
      images: [image],
    },
  };
}

export default async function DropDetailPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;
  const profile = await getActiveProfile();
  const detail = await getDropDetail(id, profile?.id ?? null);

  if (!detail) {
    notFound();
  }

  return (
    <MobileShell hideHeader hideBottomNav>
      <DropDetailClient
        initialDrop={detail.drop}
        initialComments={detail.comments}
        demoMode={false}
      />
    </MobileShell>
  );
}
