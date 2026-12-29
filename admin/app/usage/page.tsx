"use client";

import * as React from "react";
import { RefreshCw } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { UsageItem } from "@/lib/types";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";

export default function UsagePage() {
  const [items, setItems] = React.useState<UsageItem[]>([]);
  const [loading, setLoading] = React.useState(true);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<UsageItem[]>("/bff/admin/usage");
      setItems(res.data);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load usage");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  return (
    <AdminShell
      title="External API Usage"
      description="Daily outbound calls to third-party reputation and enrichment providers (UTC day)"
      permission="system.read"
      actions={
        <Button variant="outline" size="sm" onClick={load} disabled={loading}>
          <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          Refresh
        </Button>
      }
    >
      <Card>
        <CardHeader>
          <CardTitle className="text-sm">Provider Quotas Today</CardTitle>
          <CardDescription>
            Tracks daily rate caps configured by REPUTATION_DAILY_QUOTA.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          {items.length === 0 ? (
            <p className="text-sm text-muted-foreground">
              No outbound reputation provider calls recorded yet today.
            </p>
          ) : (
            items.map((item) => {
              const pct = Math.min(
                100,
                Math.round(
                  (item.calls_today / Math.max(1, item.daily_quota)) * 100,
                ),
              );
              return (
                <div key={item.provider} className="space-y-1.5">
                  <div className="flex items-center justify-between text-sm">
                    <span className="font-mono font-medium">
                      {item.provider}
                    </span>
                    <span className="font-mono text-xs text-muted-foreground">
                      {item.calls_today} / {item.daily_quota} ({pct}%)
                    </span>
                  </div>
                  <div className="h-2 w-full overflow-hidden rounded-full bg-muted">
                    <div
                      className={`h-full rounded-full ${
                        pct >= 90 ? "bg-destructive" : "bg-primary"
                      }`}
                      style={{ width: `${pct}%` }}
                    />
                  </div>
                </div>
              );
            })
          )}
        </CardContent>
      </Card>
    </AdminShell>
  );
}
