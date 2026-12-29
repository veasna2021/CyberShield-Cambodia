"use client";

import * as React from "react";
import {
  Bar,
  BarChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import {
  Award,
  FileWarning,
  GraduationCap,
  RefreshCw,
  ScanSearch,
  ShieldAlert,
  UserCheck,
  Users,
} from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { StatsData } from "@/lib/types";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";

export default function OverviewPage() {
  const [stats, setStats] = React.useState<StatsData | null>(null);
  const [loading, setLoading] = React.useState(true);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<StatsData>("/bff/admin/stats");
      setStats(res.data);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load stats");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  const kpis = stats
    ? [
        {
          label: "Scans (30d)",
          value: stats.totals.scans_30d,
          icon: ScanSearch,
        },
        {
          label: "Monthly Active Users",
          value: stats.totals.monthly_active_users,
          icon: UserCheck,
        },
        { label: "Total Users", value: stats.totals.users, icon: Users },
        {
          label: "Open Reports",
          value: stats.totals.reports_open,
          icon: FileWarning,
        },
        {
          label: "Active Indicators",
          value: stats.totals.active_indicators,
          icon: ShieldAlert,
        },
        {
          label: "Academy Learners",
          value: stats.totals.learners,
          icon: GraduationCap,
        },
        {
          label: "Certificates Issued",
          value: stats.totals.certificates,
          icon: Award,
        },
      ]
    : [];

  return (
    <AdminShell
      title="Operations Overview"
      description="30-day scan activity, threat distribution, fraud reports, and academy metrics"
      permission="stats.read"
      actions={
        <Button variant="outline" size="sm" onClick={load} disabled={loading}>
          <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          Refresh
        </Button>
      }
    >
      {loading && !stats ? (
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
          {Array.from({ length: 4 }).map((_, i) => (
            <Card key={i} className="h-24 animate-pulse" />
          ))}
        </div>
      ) : stats ? (
        <div className="space-y-6">
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4 xl:grid-cols-7">
            {kpis.map((item) => {
              const Icon = item.icon;
              return (
                <Card key={item.label}>
                  <CardHeader className="pb-1">
                    <CardDescription className="flex items-center justify-between text-xs">
                      <span>{item.label}</span>
                      <Icon className="size-3.5 text-muted-foreground" />
                    </CardDescription>
                  </CardHeader>
                  <CardContent>
                    <div className="text-2xl font-bold tabular-nums">
                      {item.value.toLocaleString()}
                    </div>
                  </CardContent>
                </Card>
              );
            })}
          </div>

          <div className="grid gap-4 lg:grid-cols-2">
            <Card>
              <CardHeader>
                <CardTitle className="text-sm">Daily Scans (Last 30 Days)</CardTitle>
                <CardDescription>
                  Breakdown by scan type (Asia/Phnom_Penh)
                </CardDescription>
              </CardHeader>
              <CardContent className="h-72">
                {stats.daily_scans.length === 0 ? (
                  <div className="flex h-full items-center justify-center text-sm text-muted-foreground">
                    No scan activity recorded in the last 30 days.
                  </div>
                ) : (
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart data={stats.daily_scans}>
                      <CartesianGrid strokeDasharray="3 3" opacity={0.3} />
                      <XAxis dataKey="date" tick={{ fontSize: 11 }} />
                      <YAxis allowDecimals={false} tick={{ fontSize: 11 }} />
                      <Tooltip />
                      <Bar dataKey="message" stackId="a" fill="#2563eb" name="Message" />
                      <Bar dataKey="url" stackId="a" fill="#0891b2" name="URL" />
                      <Bar dataKey="qr" stackId="a" fill="#16a34a" name="QR" />
                      <Bar dataKey="file" stackId="a" fill="#d97706" name="File" />
                    </BarChart>
                  </ResponsiveContainer>
                )}
              </CardContent>
            </Card>

            <Card>
              <CardHeader>
                <CardTitle className="text-sm">Scam Categories (Last 30 Days)</CardTitle>
                <CardDescription>
                  Detected scam categories across completed scans
                </CardDescription>
              </CardHeader>
              <CardContent className="h-72">
                {stats.scam_categories.length === 0 ? (
                  <div className="flex h-full items-center justify-center text-sm text-muted-foreground">
                    No categorized scam detections in the last 30 days.
                  </div>
                ) : (
                  <ResponsiveContainer width="100%" height="100%">
                    <BarChart
                      data={stats.scam_categories}
                      layout="vertical"
                      margin={{ left: 24 }}
                    >
                      <CartesianGrid strokeDasharray="3 3" opacity={0.3} />
                      <XAxis type="number" allowDecimals={false} tick={{ fontSize: 11 }} />
                      <YAxis
                        type="category"
                        dataKey="category"
                        width={120}
                        tick={{ fontSize: 11 }}
                      />
                      <Tooltip />
                      <Bar dataKey="count" fill="#dc2626" radius={[0, 4, 4, 0]} />
                    </BarChart>
                  </ResponsiveContainer>
                )}
              </CardContent>
            </Card>
          </div>

          <div className="grid gap-4 lg:grid-cols-3">
            <Card>
              <CardHeader>
                <CardTitle className="text-sm">Risk Levels (30d)</CardTitle>
              </CardHeader>
              <CardContent className="space-y-2">
                {stats.risk_levels.length === 0 ? (
                  <p className="text-xs text-muted-foreground">No scans yet.</p>
                ) : (
                  stats.risk_levels.map((r) => (
                    <div
                      key={r.level}
                      className="flex items-center justify-between text-sm"
                    >
                      <Badge variant="outline" className="capitalize">
                        {r.level}
                      </Badge>
                      <span className="font-mono font-medium tabular-nums">
                        {r.count.toLocaleString()}
                      </span>
                    </div>
                  ))
                )}
              </CardContent>
            </Card>

            <Card>
              <CardHeader>
                <CardTitle className="text-sm">Report Workflow Status</CardTitle>
              </CardHeader>
              <CardContent className="space-y-2">
                {stats.report_status.length === 0 ? (
                  <p className="text-xs text-muted-foreground">
                    No fraud reports submitted yet.
                  </p>
                ) : (
                  stats.report_status.map((r) => (
                    <div
                      key={r.status}
                      className="flex items-center justify-between text-sm"
                    >
                      <span className="capitalize text-muted-foreground">
                        {r.status.replace(/_/g, " ")}
                      </span>
                      <span className="font-mono font-medium tabular-nums">
                        {r.count.toLocaleString()}
                      </span>
                    </div>
                  ))
                )}
              </CardContent>
            </Card>

            <Card>
              <CardHeader>
                <CardTitle className="text-sm">Reports by Province</CardTitle>
                <CardDescription>
                  Groups smaller than {stats.minimum_group} are suppressed for
                  reporter privacy ({stats.provinces_suppressed} suppressed).
                </CardDescription>
              </CardHeader>
              <CardContent>
                {stats.provinces.length === 0 ? (
                  <p className="text-xs text-muted-foreground">
                    No province meets the k-anonymity threshold of{" "}
                    {stats.minimum_group} reports yet.
                  </p>
                ) : (
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead>Province</TableHead>
                        <TableHead className="text-right">Reports</TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {stats.provinces.map((p) => (
                        <TableRow key={p.province}>
                          <TableCell>{p.province}</TableCell>
                          <TableCell className="text-right font-mono tabular-nums">
                            {p.count}
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                )}
              </CardContent>
            </Card>
          </div>
        </div>
      ) : null}
    </AdminShell>
  );
}
