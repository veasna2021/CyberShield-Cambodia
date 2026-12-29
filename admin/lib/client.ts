"use client";

import type { ApiEnvelope } from "./types";

export class ApiClientError extends Error {
  code: string;
  status: number;
  details?: unknown;

  constructor(code: string, message: string, status: number, details?: unknown) {
    super(message);
    this.code = code;
    this.status = status;
    this.details = details;
  }
}

export async function bffFetch<T>(
  path: string,
  init: RequestInit = {},
): Promise<ApiEnvelope<T>> {
  const headers = new Headers(init.headers);
  if (init.body && !headers.has("Content-Type")) {
    headers.set("Content-Type", "application/json");
  }

  const res = await fetch(path, {
    ...init,
    headers,
    credentials: "same-origin",
    cache: "no-store",
  });

  const text = await res.text();
  let parsed: unknown = null;
  if (text) {
    try {
      parsed = JSON.parse(text);
    } catch {
      parsed = null;
    }
  }

  if (!res.ok) {
    const errObj =
      parsed && typeof parsed === "object" && "error" in parsed
        ? (parsed as { error?: { code?: string; message?: string; details?: unknown } }).error
        : undefined;
    throw new ApiClientError(
      errObj?.code || "request_failed",
      errObj?.message || `Request failed (${res.status})`,
      res.status,
      errObj?.details,
    );
  }

  return (parsed ?? { data: null }) as ApiEnvelope<T>;
}

export function defangDisplay(url: string | null | undefined): string {
  if (!url) return "";
  return url
    .replace(/^https?:\/\//i, (m) => m.replace("http", "hxxp"))
    .replace(/\./g, "[.]");
}
