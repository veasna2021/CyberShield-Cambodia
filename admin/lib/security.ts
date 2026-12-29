import { createHash, randomBytes } from "node:crypto";

export interface TokenPair {
  access_token: string;
  refresh_token: string;
  token_type: string;
  expires_in: number;
}

export interface RequestLike {
  method: string;
  url: string;
  headers: { get(name: string): string | null };
}

export function generateNonce(): string {
  return randomBytes(16).toString("base64");
}

export function buildCspHeader(
  nonce: string,
  options: { isDev: boolean; isHttps: boolean },
): string {
  const scriptSrc = [
    "'self'",
    `'nonce-${nonce}'`,
    "'strict-dynamic'",
    ...(options.isDev ? ["'unsafe-eval'"] : []),
  ].join(" ");

  const directives = [
    "default-src 'self'",
    `script-src ${scriptSrc}`,
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' blob: data:",
    "font-src 'self' data:",
    "connect-src 'self'",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
  ];

  if (options.isHttps) {
    directives.push("upgrade-insecure-requests");
  }

  return directives.join("; ");
}

export function isHttpsBaseUrl(publicBaseUrl?: string): boolean {
  return (publicBaseUrl ?? "").trim().toLowerCase().startsWith("https://");
}

export function cookieOptions(maxAgeSeconds: number, isHttps: boolean) {
  return {
    httpOnly: true,
    sameSite: "strict" as const,
    secure: isHttps,
    path: "/",
    maxAge: maxAgeSeconds,
  };
}

const SAFE_METHODS = new Set(["GET", "HEAD", "OPTIONS"]);

export function isOriginAllowed(
  request: RequestLike,
  publicBaseUrl?: string,
): boolean {
  if (SAFE_METHODS.has(request.method.toUpperCase())) {
    return true;
  }

  const originHeader = request.headers.get("origin");
  if (!originHeader || originHeader === "null") {
    return false;
  }

  let origin: string;
  try {
    origin = new URL(originHeader).origin;
  } catch {
    return false;
  }

  const allowed = new Set<string>();
  if (publicBaseUrl) {
    try {
      allowed.add(new URL(publicBaseUrl).origin);
    } catch {
      // ignore malformed env var
    }
  }

  const forwardedHost = request.headers.get("x-forwarded-host");
  const host = forwardedHost || request.headers.get("host");
  const proto =
    request.headers.get("x-forwarded-proto") ||
    (() => {
      try {
        return new URL(request.url).protocol.replace(":", "");
      } catch {
        return "http";
      }
    })();

  if (host) {
    allowed.add(`${proto}://${host}`);
  }

  try {
    allowed.add(new URL(request.url).origin);
  } catch {
    // ignore
  }

  return allowed.has(origin);
}

const SEGMENT_RE = /^[a-zA-Z0-9._-]+$/;

export function sanitizeAdminPath(segments: string[]): string | null {
  if (!segments || segments.length === 0) {
    return null;
  }
  for (const seg of segments) {
    if (!seg || seg === "." || seg === ".." || !SEGMENT_RE.test(seg)) {
      return null;
    }
  }
  return segments.join("/");
}

function hashToken(token: string): string {
  return createHash("sha256").update(token).digest("hex");
}

interface CacheEntry {
  tokens: TokenPair;
  expiresAt: number;
}

/**
 * Serializes concurrent refresh requests for the same single-use refresh token.
 * Also retains a brief grace cache so requests that raced just after rotation
 * receive the rotated pair instead of replaying the spent token and revoking
 * the entire session family.
 */
export class SingleFlightRefresher {
  private inflight = new Map<string, Promise<TokenPair | null>>();
  private grace = new Map<string, CacheEntry>();
  private graceMs: number;

  constructor(graceMs = 5_000) {
    this.graceMs = graceMs;
  }

  async refresh(
    refreshToken: string,
    doRefresh: (token: string) => Promise<TokenPair | null>,
  ): Promise<TokenPair | null> {
    const key = hashToken(refreshToken);
    const now = Date.now();

    const cached = this.grace.get(key);
    if (cached && cached.expiresAt > now) {
      return cached.tokens;
    }
    if (cached) {
      this.grace.delete(key);
    }

    const existing = this.inflight.get(key);
    if (existing) {
      return existing;
    }

    const promise = (async () => {
      try {
        const result = await doRefresh(refreshToken);
        if (result) {
          this.grace.set(key, {
            tokens: result,
            expiresAt: Date.now() + this.graceMs,
          });
          this.prune();
        }
        return result;
      } finally {
        this.inflight.delete(key);
      }
    })();

    this.inflight.set(key, promise);
    return promise;
  }

  private prune() {
    const now = Date.now();
    for (const [k, v] of this.grace.entries()) {
      if (v.expiresAt <= now) {
        this.grace.delete(k);
      }
    }
  }
}
