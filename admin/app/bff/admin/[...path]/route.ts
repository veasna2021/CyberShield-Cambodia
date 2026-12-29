import { NextRequest, NextResponse } from "next/server";
import {
  authedBackendFetch,
  clearAuthCookies,
  enforceOrigin,
  setAuthCookies,
} from "@/lib/bff";
import { sanitizeAdminPath } from "@/lib/security";

async function proxyAdmin(
  request: NextRequest,
  context: { params: Promise<{ path: string[] }> },
) {
  const originError = enforceOrigin(request);
  if (originError) return originError;

  const { path: segments } = await context.params;
  const safePath = sanitizeAdminPath(segments);
  if (!safePath) {
    return NextResponse.json(
      { error: { code: "invalid_path", message: "Invalid admin API path" } },
      { status: 400 },
    );
  }

  const search = request.nextUrl.search || "";
  const method = request.method.toUpperCase();
  const headers = new Headers();
  const contentType = request.headers.get("content-type");
  if (contentType) {
    headers.set("Content-Type", contentType);
  }
  const accept = request.headers.get("accept");
  if (accept) {
    headers.set("Accept", accept);
  }

  const init: RequestInit = { method, headers };
  if (method !== "GET" && method !== "HEAD") {
    const buf = await request.arrayBuffer();
    if (buf.byteLength > 0) {
      init.body = buf;
    }
  }

  const result = await authedBackendFetch(
    request,
    `/admin/${safePath}${search}`,
    init,
  );

  if (!result) {
    return NextResponse.json(
      { error: { code: "authentication_required", message: "Please sign in" } },
      { status: 401, headers: { "Cache-Control": "no-store" } },
    );
  }

  const payload = await result.response.arrayBuffer();
  const responseHeaders = new Headers();
  const respType = result.response.headers.get("content-type");
  if (respType) responseHeaders.set("Content-Type", respType);
  const disposition = result.response.headers.get("content-disposition");
  if (disposition) responseHeaders.set("Content-Disposition", disposition);
  responseHeaders.set("X-Content-Type-Options", "nosniff");
  responseHeaders.set("Cache-Control", "no-store");

  const response = new NextResponse(payload, {
    status: result.response.status,
    headers: responseHeaders,
  });

  if (result.rotatedTokens) {
    setAuthCookies(response, result.rotatedTokens);
  } else if (result.shouldClearCookies) {
    clearAuthCookies(response);
  }

  return response;
}

export const GET = proxyAdmin;
export const POST = proxyAdmin;
export const PUT = proxyAdmin;
export const PATCH = proxyAdmin;
export const DELETE = proxyAdmin;
