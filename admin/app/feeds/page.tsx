"use client";

import * as React from "react";
import { Play, RefreshCw } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { useAuth } from "@/components/auth-provider";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { FeedRow } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Switch } from "@/components/ui/switch";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";

export default function FeedsPage() {
  const { hasPermission } = useAuth();
  const canManage = hasPermission("feeds.manage");

  const [feeds, setFeeds] = React.useState<FeedRow[]>([]);
  const [loading, setLoading] = React.useState(true);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<FeedRow[]>("/bff/admin/feeds");
      setFeeds(res.data);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load feeds");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  async function patchFeed(
    id: string,
    body: Partial<Pick<FeedRow, "enabled" | "public_display" | "interval_minutes">>,
  ) {
    try {
      await bffFetch(`/bff/admin/feeds/${id}`, {
        method: "PATCH",
        body: JSON.stringify(body),
      });
      toast.success("Feed updated");
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Update failed");
    }
  }

  async function syncFeed(id: string, name: string) {
    try {
      await bffFetch(`/bff/admin/feeds/${id}/sync`, { method: "POST" });
      toast.success(`Sync queued for ${name}`);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Sync request failed");
    }
  }

  return (
    <AdminShell
      title="Threat Intelligence Feeds"
      description="Configure external feed synchronization schedules, attribution, and public visibility"
      permission="threats.read"
      actions={
        <Button variant="outline" size="sm" onClick={load} disabled={loading}>
          <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          Refresh
        </Button>
      }
    >
      <Card>
        <CardContent className="pt-4">
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Source</TableHead>
                  <TableHead>Enabled</TableHead>
                  <TableHead>Public</TableHead>
                  <TableHead>Interval (min)</TableHead>
                  <TableHead>Last Sync</TableHead>
                  <TableHead>Status</TableHead>
                  {canManage && <TableHead className="text-right">Action</TableHead>}
                </TableRow>
              </TableHeader>
              <TableBody>
                {feeds.map((f) => (
                  <TableRow key={f.id}>
                    <TableCell>
                      <div className="font-medium">{f.name}</div>
                      <div className="font-mono text-[11px] text-muted-foreground">
                        {f.slug}
                      </div>
                      {f.license_note && (
                        <div className="max-w-xs text-[11px] text-muted-foreground">
                          {f.license_note}
                        </div>
                      )}
                    </TableCell>
                    <TableCell>
                      <Switch
                        disabled={!canManage}
                        checked={f.enabled}
                        onCheckedChange={(v) => void patchFeed(f.id, { enabled: v })}
                      />
                    </TableCell>
                    <TableCell>
                      <Switch
                        disabled={!canManage}
                        checked={f.public_display}
                        onCheckedChange={(v) =>
                          void patchFeed(f.id, { public_display: v })
                        }
                      />
                    </TableCell>
                    <TableCell>
                      <Input
                        type="number"
                        min={15}
                        max={10080}
                        disabled={!canManage}
                        defaultValue={f.interval_minutes}
                        className="w-24"
                        onBlur={(e) => {
                          const val = Number(e.target.value);
                          if (val !== f.interval_minutes && val >= 15) {
                            void patchFeed(f.id, { interval_minutes: val });
                          }
                        }}
                      />
                    </TableCell>
                    <TableCell className="text-xs text-muted-foreground">
                      {f.last_sync_at
                        ? new Date(f.last_sync_at).toLocaleString()
                        : "Never"}
                      <div className="font-mono text-[11px]">
                        {f.last_count} items
                      </div>
                    </TableCell>
                    <TableCell>
                      {f.last_status ? (
                        <Badge
                          variant={
                            f.last_status === "ok" ? "default" : "destructive"
                          }
                        >
                          {f.last_status}
                        </Badge>
                      ) : (
                        <span className="text-xs text-muted-foreground">—</span>
                      )}
                      {f.last_error && (
                        <div className="mt-1 max-w-xs truncate text-[11px] text-destructive">
                          {f.last_error}
                        </div>
                      )}
                    </TableCell>
                    {canManage && (
                      <TableCell className="text-right">
                        <Button
                          variant="outline"
                          size="sm"
                          disabled={!f.automatic}
                          onClick={() => void syncFeed(f.id, f.name)}
                        >
                          <Play className="size-3.5" /> Sync
                        </Button>
                      </TableCell>
                    )}
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>
    </AdminShell>
  );
}
