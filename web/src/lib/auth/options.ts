import type { NextAuthOptions } from "next-auth";
import GitHubProvider from "next-auth/providers/github";
import GoogleProvider from "next-auth/providers/google";
import LinkedInProvider from "next-auth/providers/linkedin";

import { isAdminEmail } from "@/lib/auth/admin-policy";
import { upsertProfileToStorage } from "@/lib/services/profile-sync-service";

export interface ConfiguredOAuthProviders {
  google: boolean;
  github: boolean;
  linkedin: boolean;
}

export function getConfiguredOAuthProviders(): ConfiguredOAuthProviders {
  return {
    google: Boolean(
      process.env.GOOGLE_CLIENT_ID && process.env.GOOGLE_CLIENT_SECRET
    ),
    github: Boolean(
      process.env.GITHUB_CLIENT_ID && process.env.GITHUB_CLIENT_SECRET
    ),
    linkedin: Boolean(
      process.env.LINKEDIN_CLIENT_ID && process.env.LINKEDIN_CLIENT_SECRET
    ),
  };
}

function buildProviders(): NextAuthOptions["providers"] {
  const providers: NextAuthOptions["providers"] = [];

  if (process.env.GOOGLE_CLIENT_ID && process.env.GOOGLE_CLIENT_SECRET) {
    providers.push(
      GoogleProvider({
        clientId: process.env.GOOGLE_CLIENT_ID,
        clientSecret: process.env.GOOGLE_CLIENT_SECRET,
      })
    );
  }

  if (process.env.GITHUB_CLIENT_ID && process.env.GITHUB_CLIENT_SECRET) {
    providers.push(
      GitHubProvider({
        clientId: process.env.GITHUB_CLIENT_ID,
        clientSecret: process.env.GITHUB_CLIENT_SECRET,
        authorization: { params: { scope: "read:user user:email" } },
      })
    );
  }

  if (process.env.LINKEDIN_CLIENT_ID && process.env.LINKEDIN_CLIENT_SECRET) {
    providers.push(
      LinkedInProvider({
        clientId: process.env.LINKEDIN_CLIENT_ID,
        clientSecret: process.env.LINKEDIN_CLIENT_SECRET,
        wellKnown:
          "https://www.linkedin.com/oauth/.well-known/openid-configuration",
        authorization: {
          params: { scope: "openid profile email" },
        },
        issuer: "https://www.linkedin.com/oauth",
        jwks_endpoint: "https://www.linkedin.com/oauth/openid/jwks",
        profile(rawProfile) {
          const oidc = rawProfile as unknown as {
            sub?: string;
            id?: string;
            name?: string;
            given_name?: string;
            family_name?: string;
            email?: string;
            picture?: string;
          };
          const fullName =
            oidc.name ||
            [oidc.given_name, oidc.family_name].filter(Boolean).join(" ") ||
            "LinkedIn User";
          return {
            id: oidc.sub || oidc.id || "",
            name: fullName,
            email: oidc.email ?? null,
            image: oidc.picture ?? null,
          };
        },
      })
    );
  }

  return providers;
}

export const authOptions: NextAuthOptions = {
  providers: buildProviders(),
  secret: process.env.NEXTAUTH_SECRET || "daily-drop-local-nextauth-secret",
  session: {
    strategy: "jwt",
  },
  pages: {
    signIn: "/login",
    error: "/login",
  },
  callbacks: {
    async signIn({ user }) {
      if (!user.email) {
        return false;
      }

      await upsertProfileToStorage({
        email: user.email,
        displayName: user.name || user.email.split("@")[0],
        avatarUrl: user.image ?? null,
      });
      return true;
    },
    async jwt({ token, user, account }) {
      if (user?.email) {
        const stored = await upsertProfileToStorage({
          email: user.email,
          displayName: user.name || user.email.split("@")[0],
          avatarUrl: user.image ?? null,
        });
        token.sub = stored.id;
        token.email = stored.email;
        token.name = stored.display_name;
        token.picture = stored.avatar_url;
        token.role = isAdminEmail(stored.email) ? "admin" : "member";
      } else if (token.email) {
        token.role = isAdminEmail(String(token.email)) ? "admin" : "member";
      }

      if (account?.provider) {
        token.provider = account.provider;
      }
      return token;
    },
    async session({ session, token }) {
      if (session.user) {
        session.user.id = String(token.sub || "");
        session.user.email = token.email ? String(token.email) : "";
        session.user.name = token.name ? String(token.name) : "Member";
        session.user.image = token.picture ? String(token.picture) : null;
        session.user.role = isAdminEmail(session.user.email)
          ? "admin"
          : "member";
        session.user.provider = token.provider ? String(token.provider) : undefined;
      }
      return session;
    },
  },
};
