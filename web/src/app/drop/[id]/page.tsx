import type { Metadata } from "next";
import { notFound, redirect } from "next/navigation";

import { getDropByIdAdmin } from "@/lib/services/admin-service";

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
      b.replace(
        /^(what happened|results?|key results?|impact|why it matters)\s*:\s*/i,
        ""
      )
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

export default async function DropRedirectPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;
  const drop = await getDropByIdAdmin(id);
  if (!drop) {
    notFound();
  }

  // Open directly in the Home feed at this exact story (no separate Squad Chat screen)
  redirect(`/?drop=${encodeURIComponent(id)}`);
}
