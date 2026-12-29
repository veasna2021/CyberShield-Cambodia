"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useTheme } from "next-themes";
import {
  Activity,
  BarChart3,
  BellRing,
  BookOpen,
  Building2,
  Cpu,
  Database,
  FileWarning,
  Gauge,
  HeartPulse,
  LogOut,
  Menu,
  Moon,
  PhoneCall,
  Rss,
  Scale,
  ScrollText,
  Shield,
  ShieldAlert,
  Sun,
  Users,
  X,
} from "lucide-react";
import { cn } from "cn";
import { useAuth } from "./auth-provider";
import { Button } from "./ui/button";
import { Badge } from "./ui/badge";

interface NavItem {
  href: string;
  label: string;
  permission: string;
  icon: React.ComponentType<{ className?: string }>;
}

interface NavGroup {
  title: string;
  items: NavItem[];
}

const NAV_GROUPS: NavGroup[] = [
  {
    title: "Operations",
    items: [
      { href: "/", label: "Overview", permission: "stats.read", icon: BarChart3 },
      {
        href: "/reports",
        label: "Fraud Reports",
        permission: "reports.read",
        icon: FileWarning,
      },
      {
        href: "/indicators",
        label: "Threat Indicators",
        permission: "threats.read",
        icon: ShieldAlert,
      },
      {
        href: "/feeds",
        label: "Threat Feeds",
        permission: "threats.read",
        icon: Rss,
      },
      {
        href: "/rules",
        label: "Detection Rules",
        permission: "rules.manage",
        icon: Scale,
      },
      {
        href: "/alerts",
        label: "Security Alerts",
        permission: "alerts.write",
        icon: BellRing,
      },
    ],
  },
  {
    title: "Content & Directory",
    items: [
      {
        href: "/courses",
        label: "Courses & Quizzes",
        permission: "courses.manage",
        icon: BookOpen,
      },
      {
        href: "/contacts",
        label: "Emergency Contacts",
        permission: "contacts.manage",
        icon: PhoneCall,
      },
    ],
  },
  {
    title: "Administration",
    items: [
      {
        href: "/users",
        label: "Users & Roles",
        permission: "users.read",
        icon: Users,
      },
      {
        href: "/organizations",
        label: "Organizations",
        permission: "orgs.manage",
        icon: Building2,
      },
      {
        href: "/ai-providers",
        label: "AI Providers",
        permission: "ai.manage",
        icon: Cpu,
      },
      {
        href: "/usage",
        label: "API Usage",
        permission: "system.read",
        icon: Gauge,
      },
      {
        href: "/health",
        label: "System Health",
        permission: "system.read",
        icon: HeartPulse,
      },
      {
        href: "/audit",
        label: "Audit Log",
        permission: "audit.read",
        icon: ScrollText,
      },
      {
        href: "/retention",
        label: "Data Retention",
        permission: "settings.manage",
        icon: Database,
      },
    ],
  },
];

export function AdminShell({
  title,
  description,
  permission,
  actions,
  children,
}: {
  title: string;
  description?: string;
  permission?: string;
  actions?: React.ReactNode;
  children: React.ReactNode;
}) {
  const { user, loading, logout, hasPermission } = useAuth();
  const pathname = usePathname();
  const { resolvedTheme, setTheme } = useTheme();
  const [mobileOpen, setMobileOpen] = React.useState(false);

  if (loading || !user || !user.mfa_enabled) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background">
        <div className="flex items-center gap-2 text-sm text-muted-foreground">
          <Activity className="size-4 animate-pulse" />
          <span>Verifying staff session...</span>
        </div>
      </div>
    );
  }

  const permitted = !permission || hasPermission(permission);

  const renderNav = () => (
    <nav className="flex-1 space-y-5 overflow-y-auto px-3 py-4">
      {NAV_GROUPS.map((group) => {
        const visible = group.items.filter((item) =>
          hasPermission(item.permission),
        );
        if (visible.length === 0) return null;
        return (
          <div key={group.title} className="space-y-1">
            <p className="px-2.5 text-[11px] font-semibold uppercase tracking-wider text-muted-foreground">
              {group.title}
            </p>
            {visible.map((item) => {
              const active =
                item.href === "/"
                  ? pathname === "/"
                  : pathname === item.href ||
                    pathname.startsWith(`${item.href}/`);
              const Icon = item.icon;
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  onClick={() => setMobileOpen(false)}
                  className={cn(
                    "flex items-center gap-2.5 rounded-lg px-2.5 py-2 text-sm font-medium transition-colors",
                    active
                      ? "bg-primary text-primary-foreground"
                      : "text-muted-foreground hover:bg-muted hover:text-foreground",
                  )}
                >
                  <Icon className="size-4 shrink-0" />
                  <span>{item.label}</span>
                </Link>
              );
            })}
          </div>
        );
      })}
    </nav>
  );

  return (
    <div className="flex min-h-screen bg-muted/30">
      {/* Desktop Sidebar */}
      <aside className="hidden w-64 shrink-0 flex-col border-r bg-background lg:flex">
        <div className="flex h-14 items-center gap-2.5 border-b px-4">
          <div className="flex size-8 items-center justify-center rounded-lg bg-primary text-primary-foreground">
            <Shield className="size-4" />
          </div>
          <div className="leading-tight">
            <div className="text-sm font-semibold">CyberShield KH</div>
            <div className="text-[11px] text-muted-foreground">
              Admin Operations
            </div>
          </div>
        </div>
        {renderNav()}
        <div className="border-t p-3 space-y-2">
          <div className="px-1">
            <p className="truncate text-xs font-medium">{user.email}</p>
            <div className="mt-1 flex flex-wrap gap-1">
              {user.roles.map((r) => (
                <Badge key={r} variant="secondary" className="text-[10px]">
                  {r}
                </Badge>
              ))}
            </div>
          </div>
          <div className="flex items-center gap-1.5">
            <Button
              variant="outline"
              size="sm"
              className="flex-1"
              onClick={() =>
                setTheme(resolvedTheme === "dark" ? "light" : "dark")
              }
            >
              {resolvedTheme === "dark" ? (
                <>
                  <Sun className="size-3.5" /> Light
                </>
              ) : (
                <>
                  <Moon className="size-3.5" /> Dark
                </>
              )}
            </Button>
            <Button variant="outline" size="sm" onClick={logout}>
              <LogOut className="size-3.5" /> Sign out
            </Button>
          </div>
        </div>
      </aside>

      {/* Mobile Drawer */}
      {mobileOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div
            className="fixed inset-0 bg-black/40"
            onClick={() => setMobileOpen(false)}
          />
          <aside className="relative z-10 flex w-64 flex-col bg-background shadow-xl">
            <div className="flex h-14 items-center justify-between border-b px-4">
              <div className="flex items-center gap-2 font-semibold text-sm">
                <Shield className="size-4" /> CyberShield KH
              </div>
              <Button
                variant="ghost"
                size="icon-sm"
                onClick={() => setMobileOpen(false)}
              >
                <X className="size-4" />
              </Button>
            </div>
            {renderNav()}
            <div className="border-t p-3">
              <Button variant="outline" size="sm" className="w-full" onClick={logout}>
                <LogOut className="size-3.5" /> Sign out ({user.email})
              </Button>
            </div>
          </aside>
        </div>
      )}

      {/* Main Content */}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-20 flex h-14 items-center justify-between gap-4 border-b bg-background/95 px-4 backdrop-blur lg:px-6">
          <div className="flex min-w-0 items-center gap-3">
            <Button
              variant="ghost"
              size="icon-sm"
              className="lg:hidden"
              onClick={() => setMobileOpen(true)}
            >
              <Menu className="size-4" />
            </Button>
            <div className="min-w-0">
              <h1 className="truncate text-base font-semibold">{title}</h1>
              {description && (
                <p className="hidden truncate text-xs text-muted-foreground sm:block">
                  {description}
                </p>
              )}
            </div>
          </div>
          {actions && <div className="flex items-center gap-2">{actions}</div>}
        </header>

        <main className="flex-1 p-4 lg:p-6">
          {permitted ? (
            children
          ) : (
            <div className="mx-auto max-w-md rounded-xl border bg-background p-8 text-center">
              <ShieldAlert className="mx-auto size-10 text-destructive" />
              <h2 className="mt-3 text-base font-semibold">Access Restricted</h2>
              <p className="mt-1 text-sm text-muted-foreground">
                Your assigned role does not include the{" "}
                <code className="rounded bg-muted px-1 py-0.5 text-xs">
                  {permission}
                </code>{" "}
                permission required for this section.
              </p>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}
