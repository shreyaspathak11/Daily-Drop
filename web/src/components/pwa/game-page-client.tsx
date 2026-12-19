"use client";

import { useRouter } from "next/navigation";

import { CatchTheDropModal } from "@/components/pwa/catch-the-drop-modal";

export function GamePageClient() {
  const router = useRouter();

  return (
    <CatchTheDropModal
      open
      onClose={() => router.push("/")}
      onJumpToDrop={(dropId) => router.push(`/drop/${dropId}`)}
    />
  );
}
