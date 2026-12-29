import assert from "node:assert/strict";
import { describe, it } from "node:test";
import {
  SingleFlightRefresher,
  buildCspHeader,
  cookieOptions,
  generateNonce,
  isOriginAllowed,
  sanitizeAdminPath,
} from "../lib/security.ts";

function makeReq(method: string, url: string, headers: Record<string, string>) {
  const map = new Map(
    Object.entries(headers).map(([k, v]) => [k.toLowerCase(), v]),
  );
  return {
    method,
    url,
    headers: {
      get: (name: string) => map.get(name.toLowerCase()) ?? null,
    },
  };
}

describe("CSP & nonce generation", () => {
  it("generates unique random nonces", () => {
    const a = generateNonce();
    const b = generateNonce();
    assert.notEqual(a, b);
    assert.ok(a.length >= 16);
  });

  it("produces strict production CSP without unsafe-eval", () => {
    const csp = buildCspHeader("abc123", { isDev: false, isHttps: true });
    assert.match(csp, /script-src 'self' 'nonce-abc123' 'strict-dynamic'/);
    assert.doesNotMatch(csp, /unsafe-eval/);
    assert.match(csp, /frame-ancestors 'none'/);
    assert.match(csp, /object-src 'none'/);
    assert.match(csp, /upgrade-insecure-requests/);
  });

  it("omits upgrade-insecure-requests on HTTP dev origins", () => {
    const csp = buildCspHeader("devnonce", { isDev: true, isHttps: false });
    assert.match(csp, /'unsafe-eval'/);
    assert.doesNotMatch(csp, /upgrade-insecure-requests/);
  });
});

describe("Cookie security attributes", () => {
  it("enforces httpOnly and SameSite=Strict", () => {
    const prod = cookieOptions(900, true);
    assert.equal(prod.httpOnly, true);
    assert.equal(prod.sameSite, "strict");
    assert.equal(prod.secure, true);
    assert.equal(prod.path, "/");

    const dev = cookieOptions(900, false);
    assert.equal(dev.httpOnly, true);
    assert.equal(dev.sameSite, "strict");
    assert.equal(dev.secure, false);
  });
});

describe("Origin validation on state-changing requests", () => {
  it("allows safe methods without Origin header", () => {
    const req = makeReq("GET", "http://admin:3000/bff/admin/stats", {});
    assert.equal(isOriginAllowed(req, "http://localhost:18080"), true);
  });

  it("accepts matching PUBLIC_BASE_URL origin on POST", () => {
    const req = makeReq("POST", "http://admin:3000/bff/auth/login", {
      origin: "http://localhost:18080",
      host: "localhost:18080",
    });
    assert.equal(isOriginAllowed(req, "http://localhost:18080"), true);
  });

  it("rejects missing, null, or cross-origin POST requests", () => {
    const missing = makeReq("POST", "http://admin:3000/bff/auth/login", {
      host: "localhost:18080",
    });
    assert.equal(isOriginAllowed(missing, "http://localhost:18080"), false);

    const nullOrigin = makeReq("DELETE", "http://admin:3000/bff/admin/contacts/1", {
      origin: "null",
      host: "localhost:18080",
    });
    assert.equal(isOriginAllowed(nullOrigin, "http://localhost:18080"), false);

    const evil = makeReq("PATCH", "http://admin:3000/bff/admin/rules/1", {
      origin: "https://attacker.example",
      host: "localhost:18080",
    });
    assert.equal(isOriginAllowed(evil, "http://localhost:18080"), false);
  });
});

describe("Admin path sanitization", () => {
  it("accepts normal admin subpaths and rejects traversal", () => {
    assert.equal(
      sanitizeAdminPath(["reports", "123e4567-e89b-12d3-a456-426614174000", "status"]),
      "reports/123e4567-e89b-12d3-a456-426614174000/status",
    );
    assert.equal(sanitizeAdminPath([]), null);
    assert.equal(sanitizeAdminPath(["..", "auth", "login"]), null);
    assert.equal(sanitizeAdminPath(["reports", "a%2fb"]), null);
  });
});

describe("SingleFlightRefresher", () => {
  it("shares a single backend refresh across parallel callers", async () => {
    const refresher = new SingleFlightRefresher(200);
    let calls = 0;

    const doRefresh = async (token: string) => {
      calls += 1;
      await new Promise((r) => setTimeout(r, 30));
      return {
        access_token: `access-${calls}-${token}`,
        refresh_token: `refresh-${calls}`,
        token_type: "bearer",
        expires_in: 900,
      };
    };

    const [a, b, c] = await Promise.all([
      refresher.refresh("same-token", doRefresh),
      refresher.refresh("same-token", doRefresh),
      refresher.refresh("same-token", doRefresh),
    ]);

    assert.equal(calls, 1);
    assert.deepEqual(a, b);
    assert.deepEqual(b, c);

    // Immediate subsequent call within grace window reuses rotated tokens
    const d = await refresher.refresh("same-token", doRefresh);
    assert.equal(calls, 1);
    assert.deepEqual(d, a);
  });
});
