import { NextRequest, NextResponse } from "next/server";
import {
  authedBackendFetch,
  clearAuthCookies,
  enforceOrigin,
  setAuthCookies,
} from "@/lib/bff";

export async function POST(request: NextRequest) {
  const originError = enforceOrigin(request);
  if (originError) return originError;

  const result = await authedBackendFetch(request, "/auth/mfa/setup", {
    method: "POST",
  });
  if (!result) {
    return NextResponse.json(
      { error: { code: "authentication_required", message: "Please sign in" } },
      { status: 401 },
    );
  }

  const body = await result.response.text();
  const response = new NextResponse(body, {
    status: result.response.status,
    headers: {
      "Content-Type":
        result.response.headers.get("content-type") || "application/json",
      "Cache-Control": "no-store",
    },
  });

  if (result.rotatedTokens) {
    setAuthCookies(response, result.rotatedTokens);
  } else if (result.shouldClearCookies) {
    clearAuthCookies(response);
  }

  return response;
}
