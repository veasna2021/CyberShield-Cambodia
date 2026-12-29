"use client";

import * as React from "react";
import { usePathname, useRouter } from "next/navigation";
import { ApiClientError, bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { AdminUser } from "@/lib/types";

interface AuthContextValue {
  user: AdminUser | null;
  loading: boolean;
  setUser: (user: AdminUser | null) => void;
  refreshUser: () => Promise<AdminUser | null>;
  logout: () => Promise<void>;
  hasPermission: (code: string) => boolean;
}

const AuthContext = React.createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = React.useState<AdminUser | null>(null);
  const [loading, setLoading] = React.useState(true);
  const pathname = usePathname();
  const router = useRouter();

  const refreshUser = React.useCallback(async (): Promise<AdminUser | null> => {
    try {
      const res = await bffFetch<AdminUser>("/bff/auth/me");
      setUser(res.data);
      return res.data;
    } catch (err) {
      if (err instanceof ApiClientError && err.status === 401) {
        setUser(null);
      }
      return null;
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(refreshUser);

  React.useEffect(() => {
    if (loading) return;
    const isLogin = pathname === "/login";
    if (!user && !isLogin) {
      router.replace("/login");
    } else if (user && !user.mfa_enabled && !isLogin) {
      router.replace("/login?enroll=1");
    }
  }, [loading, user, pathname, router]);

  const logout = React.useCallback(async () => {
    try {
      await bffFetch("/bff/auth/logout", { method: "POST" });
    } catch {
      // ignore
    }
    setUser(null);
    router.replace("/login");
  }, [router]);

  const hasPermission = React.useCallback(
    (code: string) => Boolean(user?.permissions?.includes(code)),
    [user],
  );

  return (
    <AuthContext.Provider
      value={{ user, loading, setUser, refreshUser, logout, hasPermission }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = React.useContext(AuthContext);
  if (!ctx) {
    throw new Error("useAuth must be used inside AuthProvider");
  }
  return ctx;
}
