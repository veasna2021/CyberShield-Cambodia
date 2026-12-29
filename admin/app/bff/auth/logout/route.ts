import { NextRequest, NextResponse } from "next/server";
import {
  ACCESS_COOKIE,
  clearAuthCookies,
  enforceOrigin,
  getApiBase,
} from "@/lib/bff";

export async function POST(request: NextRequest) {
  const originError = enforceOrigin(request);
  if (originError) return originError;

  const accessToken = request.cookies.get(ACCESS_COOKIE)?.value;
  if (accessToken) {
    await fetch(`${getApiBase()}/api/v1/auth/logout`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "User-Agent": request.headers.get("user-agent") || "CyberShield-Admin",
      },
      cache: "no-store",
    }).catch(() => {});
  }

  const response = NextResponse.json(
    { data: { status: "signed_out" } },
    { status: 200, headers: { "Cache-Control": "no-store" } },
  );
  clearAuthCookies(response);
  return response;
}
