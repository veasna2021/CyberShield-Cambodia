import { NextRequest, NextResponse } from "next/server";
import {
  authedBackendFetch,
  clearAuthCookies,
  setAuthCookies,
} from "@/lib/bff";

export async function GET(request: NextRequest) {
  const result = await authedBackendFetch(request, "/users/me", {
    method: "GET",
  });

  if (!result) {
    return NextResponse.json(
      { error: { code: "authentication_required", message: "Please sign in" } },
      { status: 401, headers: { "Cache-Control": "no-store" } },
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
