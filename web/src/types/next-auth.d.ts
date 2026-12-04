import type { DefaultSession } from "next-auth";

import type { UserRole } from "@/types/database";

declare module "next-auth" {
  interface Session {
    user: {
      id: string;
      role: UserRole;
      provider?: string;
    } & DefaultSession["user"];
  }
}

declare module "next-auth/jwt" {
  interface JWT {
    role?: UserRole;
    provider?: string;
  }
}

