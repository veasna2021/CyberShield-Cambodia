"use client";

import * as React from "react";
import { RefreshCw, Search } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { AuditEntry } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";

export default function AuditPage() {
  const [rows, setRows] = React.useState<AuditEntry[]>([]);
  const [total, setTotal] = React.useState(0);
  const [page, setPage] = React.useState(1);
  const [action, setAction] = React.useState("");
  const [targetId, setTargetId] = React.useState("");
  const [loading, setLoading] = React.useState(true);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const params = new URLSearchParams({
        page: String(page),
        page_size: "25",
      });
      if (action.trim()) params.set("action", action.trim());
      if (targetId.trim()) params.set("target_id", targetId.trim());
      const res = await bffFetch<AuditEntry[]>(
        `/bff/admin/audit?${params.toString()}`,
      );
      setRows(res.data);
      setTotal(res.meta?.total ?? res.data.length);
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to load audit log",
      );
    } finally {
      setLoading(false);
    }
  }, [page, action, targetId]);

  useEffectLoad(load);

  return (
    <AdminShell
      title="Append-Only Audit Log"
      description="Immutable database-enforced record of authentication, triage, evidence access, and configuration changes"
      permission="audit.read"
      actions={
        <Button variant="outline" size="sm" onClick={load} disabled={loading}>
          <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          Refresh
        </Button>
      }
    >
      <Card>
        <CardHeader className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex flex-wrap items-center gap-2">
            <div className="relative w-56">
              <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                value={action}
                onChange={(e) => {
                  setAction(e.target.value);
                  setPage(1);
                }}
                placeholder="Action prefix (e.g. auth., report.)"
                className="pl-8"
              />
            </div>
            <Input
              className="w-64 font-mono text-xs"
              value={targetId}
              onChange={(e) => {
                setTargetId(e.target.value);
                setPage(1);
              }}
              placeholder="Filter by target ID..."
            />
          </div>
          <span className="text-xs text-muted-foreground">
            {total.toLocaleString()} entries
          </span>
        </CardHeader>
        <CardContent>
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Timestamp</TableHead>
                  <TableHead>Action</TableHead>
                  <TableHead>Actor</TableHead>
                  <TableHead>Target</TableHead>
                  <TableHead>Detail</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.map((a) => (
                  <TableRow key={a.id}>
                    <TableCell className="whitespace-nowrap font-mono text-xs text-muted-foreground">
                      {new Date(a.at).toLocaleString()}
                    </TableCell>
                    <TableCell>
                      <Badge variant="outline" className="font-mono text-[11px]">
                        {a.action}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-xs">
                      {a.actor || "system / anonymous"}
                    </TableCell>
                    <TableCell className="font-mono text-[11px] text-muted-foreground">
                      {a.target_type ? `${a.target_type}:${a.target_id}` : "—"}
                    </TableCell>
                    <TableCell className="max-w-md truncate font-mono text-[11px] text-muted-foreground">
                      {Object.keys(a.detail || {}).length > 0
                        ? JSON.stringify(a.detail)
                        : "—"}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
          <div className="mt-4 flex items-center justify-between text-xs text-muted-foreground">
            <span>Page {page}</span>
            <div className="flex gap-2">
              <Button
                variant="outline"
                size="sm"
                disabled={page <= 1}
                onClick={() => setPage((p) => p - 1)}
              >
                Previous
              </Button>
              <Button
                variant="outline"
                size="sm"
                disabled={page * 25 >= total}
                onClick={() => setPage((p) => p + 1)}
              >
                Next
              </Button>
            </div>
          </div>
        </CardContent>
      </Card>
    </AdminShell>
  );
}
