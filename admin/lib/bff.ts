import { NextRequest, NextResponse } from "next/server";
import {
  SingleFlightRefresher,
  TokenPair,
  cookieOptions,
  isHttpsBaseUrl,
  isOriginAllowed,
} from "./security";

export const ACCESS_COOKIE = "cs_access";
export const REFRESH_COOKIE = "cs_refresh";
const REFRESH_MAX_AGE = 14 * 24 * 60 * 60;

// Persist refresher across HMR reloads in dev and share across all routes in prod.
const globalForRefresher = globalThis as unknown as {
  __csRefresher?: SingleFlightRefresher;
};
const refresher =
  globalForRefresher.__csRefresher ??
  (globalForRefresher.__csRefresher = new SingleFlightRefresher(5_000));

export function getApiBase(): string {
  return (process.env.API_INTERNAL_URL || "http://127.0.0.1:8000").replace(
    /\/+$/,
    "",
  );
}

export function getPublicBaseUrl(): string {
  return process.env.PUBLIC_BASE_URL || "http://localhost:18080";
}

export function isSecureCookies(): boolean {
  return isHttpsBaseUrl(getPublicBaseUrl());
}

export function enforceOrigin(request: NextRequest): NextResponse | null {
  if (!isOriginAllowed(request, getPublicBaseUrl())) {
    return NextResponse.json(
      {
        error: {
          code: "invalid_origin",
          message: "Cross-origin state-changing request rejected",
        },
      },
      { status: 403 },
    );
  }
  return null;
}

export function setAuthCookies(response: NextResponse, tokens: TokenPair): void {
  const secure = isSecureCookies();
  response.cookies.set(
    ACCESS_COOKIE,
    tokens.access_token,
    cookieOptions(Math.max(60, tokens.expires_in || 900), secure),
  );
  response.cookies.set(
    REFRESH_COOKIE,
    tokens.refresh_token,
    cookieOptions(REFRESH_MAX_AGE, secure),
  );
}

export function clearAuthCookies(response: NextResponse): void {
  const secure = isSecureCookies();
  response.cookies.set(ACCESS_COOKIE, "", cookieOptions(0, secure));
  response.cookies.set(REFRESH_COOKIE, "", cookieOptions(0, secure));
}

async function performRefresh(
  refreshToken: string,
  userAgent: string,
): Promise<TokenPair | null> {
  try {
    const res = await fetch(`${getApiBase()}/api/v1/auth/refresh`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "User-Agent": userAgent,
      },
      body: JSON.stringify({ refresh_token: refreshToken }),
      cache: "no-store",
    });
    if (!res.ok) {
      return null;
    }
    const json = (await res.json()) as { data?: TokenPair };
    return json.data ?? null;
  } catch {
    return null;
  }
}

export async function rotateRefreshToken(
  refreshToken: string,
  userAgent: string,
): Promise<TokenPair | null> {
  return refresher.refresh(refreshToken, (token) =>
    performRefresh(token, userAgent),
  );
}

export interface AuthedFetchResult {
  response: Response;
  rotatedTokens: TokenPair | null;
  shouldClearCookies: boolean;
}

export async function authedBackendFetch(
  request: NextRequest,
  apiPath: string,
  init: RequestInit = {},
): Promise<AuthedFetchResult | null> {
  let accessToken = request.cookies.get(ACCESS_COOKIE)?.value;
  const refreshToken = request.cookies.get(REFRESH_COOKIE)?.value;
  const userAgent = request.headers.get("user-agent") || "CyberShield-Admin";
  let rotatedTokens: TokenPair | null = null;

  if (!accessToken && refreshToken) {
    rotatedTokens = await rotateRefreshToken(refreshToken, userAgent);
    if (!rotatedTokens) {
      return {
        response: new Response(
          JSON.stringify({
            error: {
              code: "authentication_required",
              message: "Please sign in again",
            },
          }),
          { status: 401, headers: { "Content-Type": "application/json" } },
        ),
        rotatedTokens: null,
        shouldClearCookies: true,
      };
    }
    accessToken = rotatedTokens.access_token;
  }

  if (!accessToken) {
    return null;
  }

  const buildHeaders = (token: string) => {
    const h = new Headers(init.headers);
    h.set("Authorization", `Bearer ${token}`);
    h.set("User-Agent", userAgent);
    return h;
  };

  let response = await fetch(`${getApiBase()}/api/v1${apiPath}`, {
    ...init,
    headers: buildHeaders(accessToken),
    cache: "no-store",
  });

  if (response.status === 401 && refreshToken && !rotatedTokens) {
    const nextTokens = await rotateRefreshToken(refreshToken, userAgent);
    if (!nextTokens) {
      return {
        response,
        rotatedTokens: null,
        shouldClearCookies: true,
      };
    }
    rotatedTokens = nextTokens;
    response = await fetch(`${getApiBase()}/api/v1${apiPath}`, {
      ...init,
      headers: buildHeaders(nextTokens.access_token),
      cache: "no-store",
    });
  }

  return {
    response,
    rotatedTokens,
    shouldClearCookies: false,
  };
}
