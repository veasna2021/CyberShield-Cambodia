import { NextRequest, NextResponse } from "next/server";
import {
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

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json(
      { error: { code: "invalid_json", message: "Invalid JSON body" } },
      { status: 400 },
    );
  }

  const userAgent = request.headers.get("user-agent") || "CyberShield-Admin";
  const loginRes = await fetch(`${getApiBase()}/api/v1/auth/login`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "User-Agent": userAgent,
    },
    body: JSON.stringify(body),
    cache: "no-store",
  });

  const loginText = await loginRes.text();
  if (!loginRes.ok) {
    return new NextResponse(loginText, {
      status: loginRes.status,
      headers: {
        "Content-Type":
          loginRes.headers.get("content-type") || "application/json",
        "Cache-Control": "no-store",
      },
    });
  }

  const parsed = JSON.parse(loginText) as { data: TokenPair };
  const tokens = parsed.data;

  const meRes = await fetch(`${getApiBase()}/api/v1/users/me`, {
    headers: {
      Authorization: `Bearer ${tokens.access_token}`,
      "User-Agent": userAgent,
    },
    cache: "no-store",
  });

  if (!meRes.ok) {
    const errRes = NextResponse.json(
      {
        error: {
          code: "profile_unavailable",
          message: "Signed in, but could not load account profile",
        },
      },
      { status: 502 },
    );
    clearAuthCookies(errRes);
    return errRes;
  }

  const meJson = (await meRes.json()) as { data: AdminUser };
  const user = meJson.data;

  if (!user.roles || user.roles.length === 0) {
    await fetch(`${getApiBase()}/api/v1/auth/logout`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${tokens.access_token}`,
        "User-Agent": userAgent,
      },
      cache: "no-store",
    }).catch(() => {});

    const forbiddenRes = NextResponse.json(
      {
        error: {
          code: "staff_access_required",
          message: "This account does not have staff dashboard access",
        },
      },
      { status: 403 },
    );
    clearAuthCookies(forbiddenRes);
    return forbiddenRes;
  }

  const response = NextResponse.json(
    {
      data: {
        user,
        mfa_enrollment_required: !user.mfa_enabled,
      },
    },
    { status: 200, headers: { "Cache-Control": "no-store" } },
  );
  setAuthCookies(response, tokens);
  return response;
}
