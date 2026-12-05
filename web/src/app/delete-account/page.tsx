import type { Metadata } from "next";

import { DeleteAccountClient } from "@/components/legal/delete-account-client";

export const metadata: Metadata = {
  title: "Delete Account — Daily Drop",
  description:
    "Permanently delete your Daily Drop account and associated personal data.",
};

export default function DeleteAccountPage() {
  return <DeleteAccountClient />;
}
