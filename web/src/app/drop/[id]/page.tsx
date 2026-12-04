import { notFound } from "next/navigation";

import { DropDetailClient } from "@/components/pwa/drop-detail-client";
import { MobileShell } from "@/components/pwa/mobile-shell";
import { getDropDetail } from "@/lib/data/repository";
import { getActiveProfile } from "@/lib/session";
import { isLocalStoreMode } from "@/lib/supabase/config";

export const dynamic = "force-dynamic";

export default async function DropDetailPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;
  const localMode = isLocalStoreMode();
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
        demoMode={localMode}
      />
    </MobileShell>
  );
}
