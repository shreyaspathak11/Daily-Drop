import { NextResponse, type NextRequest } from "next/server";
import { getToken } from "next-auth/jwt";

import { isAdminEmail } from "@/lib/auth/admin-policy";
import { LINK_PREVIEW_BOT_RE } from "@/lib/constants";

export async function middleware(request: NextRequest) {
  const { pathname, searchParams } = request.nextUrl;

  if (pathname === "/") {
    // Only evaluate first-visit onboarding redirect on real browser document loads
    const isRscOrPrefetch =
      request.headers.get("RSC") === "1" ||
      request.headers.get("Next-Router-Prefetch") === "1" ||
      searchParams.has("_rsc");

    if (!isRscOrPrefetch) {
      const userAgent = request.headers.get("user-agent") || "";
      const isBot = LINK_PREVIEW_BOT_RE.test(userAgent);
      const isPwaStartCheck = searchParams.get("source") === "pwa";
      const hasSessionCookie = Boolean(
        request.cookies.get("next-auth.session-token")?.value ||
          request.cookies.get("__Secure-next-auth.session-token")?.value
      );

      if (!hasSessionCookie && !isBot && !isPwaStartCheck) {
        if (request.cookies.get("dd_onboarded")?.value !== "1") {
          return NextResponse.redirect(new URL("/onboarding", request.url));
        }
        if (request.cookies.get("dd_auth_seen")?.value !== "1") {
          return NextResponse.redirect(
            new URL("/login?from=onboarding", request.url)
          );
        }
      }
    }
    return NextResponse.next();
  }

  if (pathname.startsWith("/admin")) {
    const token = await getToken({
      req: request,
      secret: process.env.NEXTAUTH_SECRET || "daily-drop-local-nextauth-secret",
    });

    const email = token?.email ? String(token.email) : null;
    if (!email || !isAdminEmail(email)) {
      const loginUrl = new URL("/login", request.url);
      loginUrl.searchParams.set("error", "admin_only");
      loginUrl.searchParams.set("next", pathname);
      return NextResponse.redirect(loginUrl);
    }
  }

  return NextResponse.next();
}

export const config = {
  matcher: ["/", "/admin/:path*"],
};
