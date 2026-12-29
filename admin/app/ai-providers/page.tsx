"use client";

import * as React from "react";
import { RefreshCw, Save } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { AiProviderRow } from "@/lib/types";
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

export default function AiProvidersPage() {
  const [rows, setRows] = React.useState<AiProviderRow[]>([]);
  const [drafts, setDrafts] = React.useState<
    Record<string, { priority: number; model: string }>
  >({});
  const [loading, setLoading] = React.useState(true);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<AiProviderRow[]>("/bff/admin/ai-providers");
      setRows(res.data);
      const next: Record<string, { priority: number; model: string }> = {};
      for (const p of res.data) {
        next[p.id] = { priority: p.priority, model: p.model };
      }
      setDrafts(next);
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to load AI providers",
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  async function patch(
    id: string,
    body: Partial<Pick<AiProviderRow, "enabled" | "priority" | "model">>,
  ) {
    try {
      await bffFetch(`/bff/admin/ai-providers/${id}`, {
        method: "PATCH",
        body: JSON.stringify(body),
      });
      toast.success("AI provider updated");
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Update failed");
    }
  }

  return (
    <AdminShell
      title="AI Providers"
      description="Configure provider priority and models. API keys stay strictly in server environment variables."
      permission="ai.manage"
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
                  <TableHead>Provider</TableHead>
                  <TableHead>Server Key</TableHead>
                  <TableHead>Enabled</TableHead>
                  <TableHead>Priority</TableHead>
                  <TableHead>Model</TableHead>
                  <TableHead className="text-right">Save</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.map((p) => {
                  const d = drafts[p.id] || {
                    priority: p.priority,
                    model: p.model,
                  };
                  return (
                    <TableRow key={p.id}>
                      <TableCell>
                        <div className="flex items-center gap-2">
                          <span className="font-mono text-sm font-medium">
                            {p.slug}
                          </span>
                          {p.active && <Badge variant="default">Active</Badge>}
                        </div>
                      </TableCell>
                      <TableCell>
                        <Badge
                          variant={p.key_configured ? "outline" : "secondary"}
                        >
                          {p.key_configured ? "Configured" : "Missing Key"}
                        </Badge>
                      </TableCell>
                      <TableCell>
                        <Switch
                          checked={p.enabled}
                          onCheckedChange={(v) =>
                            void patch(p.id, { enabled: v })
                          }
                        />
                      </TableCell>
                      <TableCell>
                        <Input
                          type="number"
                          min={1}
                          max={1000}
                          className="w-24"
                          value={d.priority}
                          onChange={(e) =>
                            setDrafts({
                              ...drafts,
                              [p.id]: {
                                ...d,
                                priority: Number(e.target.value),
                              },
                            })
                          }
                        />
                      </TableCell>
                      <TableCell>
                        <Input
                          className="w-56 font-mono text-xs"
                          value={d.model}
                          onChange={(e) =>
                            setDrafts({
                              ...drafts,
                              [p.id]: { ...d, model: e.target.value },
                            })
                          }
                        />
                      </TableCell>
                      <TableCell className="text-right">
                        <Button
                          variant="outline"
                          size="sm"
                          onClick={() =>
                            void patch(p.id, {
                              priority: d.priority,
                              model: d.model,
                            })
                          }
                        >
                          <Save className="size-3.5" /> Save
                        </Button>
                      </TableCell>
                    </TableRow>
                  );
                })}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>
    </AdminShell>
  );
}
