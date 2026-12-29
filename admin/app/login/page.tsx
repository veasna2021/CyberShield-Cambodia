"use client";

import * as React from "react";
import { useRouter, useSearchParams } from "next/navigation";
import QRCode from "qrcode";
import { Check, Copy, KeyRound, Lock, Shield, ShieldCheck } from "lucide-react";
import { toast } from "sonner";
import { ApiClientError, bffFetch } from "@/lib/client";
import type { AdminUser } from "@/lib/types";
import { useAuth } from "@/components/auth-provider";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

function LoginFormContent() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const { user, setUser, logout } = useAuth();

  const [email, setEmail] = React.useState("");
  const [password, setPassword] = React.useState("");
  const [totpCode, setTotpCode] = React.useState("");
  const [needsTotp, setNeedsTotp] = React.useState(false);
  const [submitting, setSubmitting] = React.useState(false);
  const [error, setError] = React.useState<string | null>(null);

  // MFA enrollment state
  const [enrollRequested, setEnrollRequested] = React.useState(
    searchParams.get("enroll") === "1",
  );
  const enrollMode = enrollRequested || Boolean(user && !user.mfa_enabled);
  const [mfaSecret, setMfaSecret] = React.useState<string | null>(null);
  const [mfaQrDataUrl, setMfaQrDataUrl] = React.useState<string | null>(null);
  const [mfaVerifyCode, setMfaVerifyCode] = React.useState("");
  const [copied, setCopied] = React.useState(false);

  React.useEffect(() => {
    if (user && user.mfa_enabled) {
      router.replace("/");
    }
  }, [user, router]);

  React.useEffect(() => {
    if (!enrollMode || mfaSecret) return;
    let active = true;
    bffFetch<{ secret: string; otpauth_url: string }>("/bff/auth/mfa/setup", {
      method: "POST",
    })
      .then(async (res) => {
        if (!active) return;
        setMfaSecret(res.data.secret);
        const dataUrl = await QRCode.toDataURL(res.data.otpauth_url, {
          width: 220,
          margin: 2,
        });
        if (active) setMfaQrDataUrl(dataUrl);
      })
      .catch((err) => {
        if (!active) return;
        setError(
          err instanceof ApiClientError
            ? err.message
            : "Could not initialize MFA setup",
        );
      });
    return () => {
      active = false;
    };
  }, [enrollMode, mfaSecret]);

  async function handleLogin(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      const payload: Record<string, string> = {
        email: email.trim(),
        password,
      };
      if (needsTotp && totpCode.trim()) {
        payload.totp_code = totpCode.trim();
      }
      const res = await bffFetch<{
        user: AdminUser;
        mfa_enrollment_required: boolean;
      }>("/bff/auth/login", {
        method: "POST",
        body: JSON.stringify(payload),
      });

      setUser(res.data.user);
      if (res.data.mfa_enrollment_required) {
        setEnrollRequested(true);
        toast.info("Two-factor authentication is required for staff accounts");
      } else {
        toast.success("Signed in");
        router.replace("/");
      }
    } catch (err) {
      if (err instanceof ApiClientError) {
        if (err.code === "mfa_required") {
          setNeedsTotp(true);
          setError("Enter the 6-digit code from your authenticator app.");
        } else {
          setError(err.message);
        }
      } else {
        setError("Sign-in failed. Please try again.");
      }
    } finally {
      setSubmitting(false);
    }
  }

  async function handleEnableMfa(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      const res = await bffFetch<{ user: AdminUser | null }>(
        "/bff/auth/mfa/enable",
        {
          method: "POST",
          body: JSON.stringify({ code: mfaVerifyCode.trim() }),
        },
      );
      if (res.data.user) {
        setUser(res.data.user);
      }
      toast.success("Two-factor authentication enabled");
      router.replace("/");
    } catch (err) {
      setError(
        err instanceof ApiClientError
          ? err.message
          : "Invalid verification code",
      );
    } finally {
      setSubmitting(false);
    }
  }

  async function copySecret() {
    if (!mfaSecret) return;
    await navigator.clipboard.writeText(mfaSecret);
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  }

  return (
    <div className="flex min-h-screen items-center justify-center bg-muted/40 p-4">
      <div className="w-full max-w-md space-y-4">
        <div className="flex flex-col items-center text-center">
          <div className="flex size-12 items-center justify-center rounded-xl bg-primary text-primary-foreground shadow-sm">
            <Shield className="size-6" />
          </div>
          <h1 className="mt-3 text-xl font-semibold tracking-tight">
            CyberShield Cambodia
          </h1>
          <p className="text-sm text-muted-foreground">
            Staff Security Operations Console
          </p>
        </div>

        {!enrollMode ? (
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-base">
                <Lock className="size-4" /> Staff Sign In
              </CardTitle>
              <CardDescription>
                Authenticate with your staff email, password, and authenticator
                app.
              </CardDescription>
            </CardHeader>
            <CardContent>
              <form onSubmit={handleLogin} className="space-y-4">
                {error && (
                  <div className="rounded-lg border border-destructive/30 bg-destructive/10 px-3 py-2 text-xs text-destructive">
                    {error}
                  </div>
                )}

                <div className="space-y-1.5">
                  <Label htmlFor="email">Email</Label>
                  <Input
                    id="email"
                    type="email"
                    autoComplete="username"
                    required
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder="analyst@cybershield.kh"
                  />
                </div>

                <div className="space-y-1.5">
                  <Label htmlFor="password">Password</Label>
                  <Input
                    id="password"
                    type="password"
                    autoComplete="current-password"
                    required
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                  />
                </div>

                {needsTotp && (
                  <div className="space-y-1.5">
                    <Label htmlFor="totp">Authenticator Code (6 digits)</Label>
                    <Input
                      id="totp"
                      inputMode="numeric"
                      pattern="[0-9]{6}"
                      maxLength={6}
                      autoComplete="one-time-code"
                      required
                      value={totpCode}
                      onChange={(e) =>
                        setTotpCode(e.target.value.replace(/\D/g, ""))
                      }
                      placeholder="123456"
                    />
                  </div>
                )}

                <Button type="submit" className="w-full" disabled={submitting}>
                  {submitting ? "Signing in..." : "Sign In"}
                </Button>
              </form>
            </CardContent>
          </Card>
        ) : (
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2 text-base">
                <ShieldCheck className="size-4" /> Set Up Two-Factor
                Authentication
              </CardTitle>
              <CardDescription>
                Staff accounts require TOTP two-factor authentication before
                accessing any administrative endpoint.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              {error && (
                <div className="rounded-lg border border-destructive/30 bg-destructive/10 px-3 py-2 text-xs text-destructive">
                  {error}
                </div>
              )}

              {mfaQrDataUrl ? (
                <div className="flex flex-col items-center gap-3 rounded-lg border bg-white p-4">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={mfaQrDataUrl}
                    alt="TOTP QR code"
                    className="size-48"
                  />
                  <p className="text-xs text-neutral-600 text-center">
                    Scan with Google Authenticator, 1Password, or Aegis
                  </p>
                </div>
              ) : (
                <div className="rounded-lg border p-6 text-center text-xs text-muted-foreground">
                  Generating TOTP secret...
                </div>
              )}

              {mfaSecret && (
                <div className="space-y-1">
                  <Label className="text-xs">Manual setup key</Label>
                  <div className="flex items-center gap-2">
                    <code className="flex-1 truncate rounded-md border bg-muted px-2.5 py-1.5 font-mono text-xs">
                      {mfaSecret}
                    </code>
                    <Button
                      type="button"
                      variant="outline"
                      size="icon-sm"
                      onClick={copySecret}
                      title="Copy secret"
                    >
                      {copied ? (
                        <Check className="size-3.5" />
                      ) : (
                        <Copy className="size-3.5" />
                      )}
                    </Button>
                  </div>
                </div>
              )}

              <form onSubmit={handleEnableMfa} className="space-y-3">
                <div className="space-y-1.5">
                  <Label htmlFor="mfa-verify">
                    Enter 6-digit verification code
                  </Label>
                  <Input
                    id="mfa-verify"
                    inputMode="numeric"
                    pattern="[0-9]{6}"
                    maxLength={6}
                    required
                    value={mfaVerifyCode}
                    onChange={(e) =>
                      setMfaVerifyCode(e.target.value.replace(/\D/g, ""))
                    }
                    placeholder="000000"
                  />
                </div>
                <div className="flex gap-2">
                  <Button
                    type="button"
                    variant="outline"
                    onClick={() => {
                      setEnrollRequested(false);
                      setMfaSecret(null);
                      void logout();
                    }}
                  >
                    Cancel
                  </Button>
                  <Button
                    type="submit"
                    className="flex-1"
                    disabled={submitting || mfaVerifyCode.length !== 6}
                  >
                    <KeyRound className="size-4" />
                    {submitting ? "Verifying..." : "Verify & Enable MFA"}
                  </Button>
                </div>
              </form>
            </CardContent>
          </Card>
        )}
      </div>
    </div>
  );
}

export default function LoginPage() {
  return (
    <React.Suspense
      fallback={
        <div className="flex min-h-screen items-center justify-center text-sm text-muted-foreground">
          Loading...
        </div>
      }
    >
      <LoginFormContent />
    </React.Suspense>
  );
}
