import { NextRequest, NextResponse } from "next/server";
import {
  authedBackendFetch,
  clearAuthCookies,
  enforceOrigin,
  getApiBase,
  setAuthCookies,
} from "@/lib/bff";
import type { TokenPair } from "@/lib/security";
import type { AdminUser } from "@/lib/types";

export async function POST(request: NextRequest) {
  const originError = enforceOrigin(request);
  if (originError) return originError;

  const rawBody = await request.text();
  const result = await authedBackendFetch(request, "/auth/mfa/enable", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: rawBody,
  });

  if (!result) {
    return NextResponse.json(
      { error: { code: "authentication_required", message: "Please sign in" } },
      { status: 401 },
    );
  }

  const text = await result.response.text();
  if (!result.response.ok) {
    const errRes = new NextResponse(text, {
      status: result.response.status,
      headers: {
        "Content-Type":
          result.response.headers.get("content-type") || "application/json",
        "Cache-Control": "no-store",
      },
    });
    if (result.rotatedTokens) setAuthCookies(errRes, result.rotatedTokens);
    if (result.shouldClearCookies) clearAuthCookies(errRes);
    return errRes;
  }

  const tokens = (JSON.parse(text) as { data: TokenPair }).data;
  const userAgent = request.headers.get("user-agent") || "CyberShield-Admin";
  const meRes = await fetch(`${getApiBase()}/api/v1/users/me`, {
    headers: {
      Authorization: `Bearer ${tokens.access_token}`,
      "User-Agent": userAgent,
    },
    cache: "no-store",
  });

  const user = meRes.ok
    ? ((await meRes.json()) as { data: AdminUser }).data
    : null;

  const response = NextResponse.json(
    { data: { user } },
    { status: 200, headers: { "Cache-Control": "no-store" } },
  );
  setAuthCookies(response, tokens);
  return response;
}
