"use client";

import * as React from "react";
import Link from "next/link";
import { ExternalLink, RefreshCw } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { ReportRow } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader } from "@/components/ui/card";
import {
  NativeSelect,
  NativeSelectOption,
} from "@/components/ui/native-select";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";

const STATUSES = [
  "",
  "submitted",
  "under_review",
  "investigating",
  "verified",
  "unsubstantiated",
  "resolved",
  "closed",
];

const CATEGORIES = [
  "",
  "banking_fraud",
  "telegram_scam",
  "facebook_scam",
  "phishing_website",
  "malicious_apk",
  "investment_scam",
  "identity_theft",
  "account_compromise",
  "shopping_fraud",
  "other",
];

export default function ReportsPage() {
  const [rows, setRows] = React.useState<ReportRow[]>([]);
  const [total, setTotal] = React.useState(0);
  const [page, setPage] = React.useState(1);
  const [status, setStatus] = React.useState("");
  const [category, setCategory] = React.useState("");
  const [loading, setLoading] = React.useState(true);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const params = new URLSearchParams({
        page: String(page),
        page_size: "20",
      });
      if (status) params.set("status", status);
      if (category) params.set("category", category);
      const res = await bffFetch<ReportRow[]>(
        `/bff/admin/reports?${params.toString()}`,
      );
      setRows(res.data);
      setTotal(res.meta?.total ?? res.data.length);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load reports");
    } finally {
      setLoading(false);
    }
  }, [page, status, category]);

  useEffectLoad(load);

  return (
    <AdminShell
      title="Fraud Reports"
      description="Citizen incident reports, encrypted evidence review, and partner referrals"
      permission="reports.read"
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
            <NativeSelect
              value={status}
              onChange={(e) => {
                setStatus(e.target.value);
                setPage(1);
              }}
            >
              <NativeSelectOption value="">All statuses</NativeSelectOption>
              {STATUSES.filter(Boolean).map((s) => (
                <NativeSelectOption key={s} value={s}>
                  {s.replace(/_/g, " ")}
                </NativeSelectOption>
              ))}
            </NativeSelect>
            <NativeSelect
              value={category}
              onChange={(e) => {
                setCategory(e.target.value);
                setPage(1);
              }}
            >
              <NativeSelectOption value="">All categories</NativeSelectOption>
              {CATEGORIES.filter(Boolean).map((c) => (
                <NativeSelectOption key={c} value={c}>
                  {c.replace(/_/g, " ")}
                </NativeSelectOption>
              ))}
            </NativeSelect>
          </div>
          <span className="text-xs text-muted-foreground">
            {total.toLocaleString()} reports
          </span>
        </CardHeader>
        <CardContent>
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Tracking ID</TableHead>
                  <TableHead>Category</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead>Province</TableHead>
                  <TableHead>Loss</TableHead>
                  <TableHead>Evidence</TableHead>
                  <TableHead>Submitted</TableHead>
                  <TableHead className="text-right">Inspect</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.length === 0 ? (
                  <TableRow>
                    <TableCell colSpan={8} className="text-center text-muted-foreground">
                      No matching reports found.
                    </TableCell>
                  </TableRow>
                ) : (
                  rows.map((r) => (
                    <TableRow key={r.id}>
                      <TableCell className="font-mono text-xs font-medium">
                        {r.tracking_id}
                      </TableCell>
                      <TableCell className="capitalize text-xs">
                        {r.category.replace(/_/g, " ")}
                      </TableCell>
                      <TableCell>
                        <Badge variant="outline" className="capitalize">
                          {r.status.replace(/_/g, " ")}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-xs">
                        {r.province || "—"}
                      </TableCell>
                      <TableCell className="font-mono text-xs">
                        {r.loss_amount
                          ? `${r.loss_amount} ${r.loss_currency || ""}`
                          : "—"}
                      </TableCell>
                      <TableCell className="text-xs">
                        {r.evidence_count} file(s)
                      </TableCell>
                      <TableCell className="text-xs text-muted-foreground">
                        {new Date(r.created_at).toLocaleString()}
                      </TableCell>
                      <TableCell className="text-right">
                        <Link
                          href={`/reports/${r.id}`}
                          className="inline-flex items-center gap-1 text-xs font-medium text-primary hover:underline"
                        >
                          Open <ExternalLink className="size-3" />
                        </Link>
                      </TableCell>
                    </TableRow>
                  ))
                )}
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
                disabled={page * 20 >= total}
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
