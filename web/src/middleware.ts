import { NextResponse, type NextRequest } from "next/server";
import { getToken } from "next-auth/jwt";

import { isAdminEmail } from "@/lib/auth/admin-policy";

export async function middleware(request: NextRequest) {
  if (request.nextUrl.pathname.startsWith("/admin")) {
    const token = await getToken({
      req: request,
      secret: process.env.NEXTAUTH_SECRET || "daily-drop-local-nextauth-secret",
    });

    const email = token?.email ? String(token.email) : null;
    if (!email || !isAdminEmail(email)) {
      const loginUrl = new URL("/login", request.url);
      loginUrl.searchParams.set("error", "admin_only");
      loginUrl.searchParams.set("next", request.nextUrl.pathname);
      return NextResponse.redirect(loginUrl);
    }
  }

  return NextResponse.next();
}

export const config = {
  matcher: ["/admin/:path*"],
};
