"use client";

import * as React from "react";
import { Archive, Pencil, Plus, RefreshCw, Send } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { useAuth } from "@/components/auth-provider";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { AdvisoryRow } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader } from "@/components/ui/card";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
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
import { Textarea } from "@/components/ui/textarea";

const CATEGORIES = [
  "banking_scam",
  "telegram_scam",
  "phishing",
  "malicious_app",
  "data_breach",
  "vulnerability",
  "fake_service",
  "public_warning",
];
const SEVERITIES = ["info", "low", "medium", "high", "critical"];

const EMPTY_FORM = {
  category: "public_warning",
  severity: "high",
  verification: "unverified" as "verified" | "unverified",
  title_en: "",
  title_km: "",
  summary_en: "",
  summary_km: "",
  source_name: "",
  source_url: "",
};

export default function AlertsPage() {
  const { hasPermission } = useAuth();
  const canPublish = hasPermission("alerts.publish");

  const [rows, setRows] = React.useState<AdvisoryRow[]>([]);
  const [statusFilter, setStatusFilter] = React.useState("");
  const [loading, setLoading] = React.useState(true);

  const [dialogOpen, setDialogOpen] = React.useState(false);
  const [editingId, setEditingId] = React.useState<string | null>(null);
  const [form, setForm] = React.useState(EMPTY_FORM);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const qs = statusFilter ? `?status=${statusFilter}` : "";
      const res = await bffFetch<AdvisoryRow[]>(`/bff/admin/alerts${qs}`);
      setRows(res.data);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load alerts");
    } finally {
      setLoading(false);
    }
  }, [statusFilter]);

  useEffectLoad(load);

  function openNew() {
    setEditingId(null);
    setForm(EMPTY_FORM);
    setDialogOpen(true);
  }

  function openEdit(a: AdvisoryRow) {
    setEditingId(a.id);
    setForm({
      category: a.category,
      severity: a.severity,
      verification: a.verification,
      title_en: a.title_en,
      title_km: a.title_km,
      summary_en: a.summary_en,
      summary_km: a.summary_km,
      source_name: a.source_name || "",
      source_url: a.source_url || "",
    });
    setDialogOpen(true);
  }

  async function handleSave(e: React.FormEvent) {
    e.preventDefault();
    const payload = {
      ...form,
      source_name: form.source_name.trim() || null,
      source_url: form.source_url.trim() || null,
    };
    try {
      if (editingId) {
        await bffFetch(`/bff/admin/alerts/${editingId}`, {
          method: "PUT",
          body: JSON.stringify(payload),
        });
        toast.success("Draft alert updated");
      } else {
        await bffFetch("/bff/admin/alerts", {
          method: "POST",
          body: JSON.stringify(payload),
        });
        toast.success("Draft alert created");
      }
      setDialogOpen(false);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Save failed");
    }
  }

  async function transition(id: string, action: "publish" | "archive") {
    try {
      await bffFetch(`/bff/admin/alerts/${id}/${action}`, { method: "POST" });
      toast.success(
        action === "publish"
          ? "Alert published and push broadcast queued"
          : "Alert archived",
      );
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Action failed");
    }
  }

  return (
    <AdminShell
      title="Security Alerts"
      description="Draft, review, publish, and archive bilingual public advisories"
      permission="alerts.write"
      actions={
        <div className="flex items-center gap-2">
          <Button size="sm" onClick={openNew}>
            <Plus className="size-3.5" /> New Draft Alert
          </Button>
          <Button variant="outline" size="sm" onClick={load} disabled={loading}>
            <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          </Button>
        </div>
      }
    >
      <Card>
        <CardHeader className="flex flex-row items-center justify-between">
          <NativeSelect
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
          >
            <NativeSelectOption value="">All statuses</NativeSelectOption>
            <NativeSelectOption value="draft">Draft</NativeSelectOption>
            <NativeSelectOption value="published">Published</NativeSelectOption>
            <NativeSelectOption value="archived">Archived</NativeSelectOption>
          </NativeSelect>
          <span className="text-xs text-muted-foreground">
            {rows.length} advisories
          </span>
        </CardHeader>
        <CardContent>
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Title (EN / KM)</TableHead>
                  <TableHead>Category</TableHead>
                  <TableHead>Severity</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead>Verification</TableHead>
                  <TableHead className="text-right">Workflow</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.map((a) => (
                  <TableRow key={a.id}>
                    <TableCell className="max-w-sm">
                      <div className="font-medium text-sm">{a.title_en}</div>
                      <div className="text-xs text-muted-foreground">
                        {a.title_km}
                      </div>
                    </TableCell>
                    <TableCell className="text-xs capitalize">
                      {a.category.replace(/_/g, " ")}
                    </TableCell>
                    <TableCell>
                      <Badge
                        variant={
                          a.severity === "critical" || a.severity === "high"
                            ? "destructive"
                            : "secondary"
                        }
                      >
                        {a.severity}
                      </Badge>
                    </TableCell>
                    <TableCell>
                      <Badge variant="outline" className="capitalize">
                        {a.status}
                      </Badge>
                    </TableCell>
                    <TableCell>
                      <Badge
                        variant={
                          a.verification === "verified" ? "default" : "secondary"
                        }
                      >
                        {a.verification}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-right">
                      <div className="flex justify-end gap-1.5">
                        {a.status === "draft" && (
                          <Button
                            variant="outline"
                            size="sm"
                            onClick={() => openEdit(a)}
                          >
                            <Pencil className="size-3.5" /> Edit
                          </Button>
                        )}
                        {a.status === "draft" && canPublish && (
                          <Button
                            size="sm"
                            onClick={() => void transition(a.id, "publish")}
                          >
                            <Send className="size-3.5" /> Publish
                          </Button>
                        )}
                        {a.status === "published" && canPublish && (
                          <Button
                            variant="outline"
                            size="sm"
                            onClick={() => void transition(a.id, "archive")}
                          >
                            <Archive className="size-3.5" /> Archive
                          </Button>
                        )}
                      </div>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>

      <Dialog open={dialogOpen} onOpenChange={setDialogOpen}>
        <DialogContent className="sm:max-w-2xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>
              {editingId ? "Edit Draft Alert" : "Create Draft Alert"}
            </DialogTitle>
          </DialogHeader>
          <form onSubmit={handleSave} className="space-y-3">
            <div className="grid grid-cols-3 gap-3">
              <div className="space-y-1">
                <Label>Category</Label>
                <NativeSelect
                  className="w-full"
                  value={form.category}
                  onChange={(e) =>
                    setForm({ ...form, category: e.target.value })
                  }
                >
                  {CATEGORIES.map((c) => (
                    <NativeSelectOption key={c} value={c}>
                      {c.replace(/_/g, " ")}
                    </NativeSelectOption>
                  ))}
                </NativeSelect>
              </div>
              <div className="space-y-1">
                <Label>Severity</Label>
                <NativeSelect
                  className="w-full"
                  value={form.severity}
                  onChange={(e) =>
                    setForm({ ...form, severity: e.target.value })
                  }
                >
                  {SEVERITIES.map((s) => (
                    <NativeSelectOption key={s} value={s}>
                      {s}
                    </NativeSelectOption>
                  ))}
                </NativeSelect>
              </div>
              <div className="space-y-1">
                <Label>Verification</Label>
                <NativeSelect
                  className="w-full"
                  value={form.verification}
                  onChange={(e) =>
                    setForm({
                      ...form,
                      verification: e.target.value as "verified" | "unverified",
                    })
                  }
                >
                  <NativeSelectOption value="unverified">
                    Unverified
                  </NativeSelectOption>
                  <NativeSelectOption value="verified">
                    Verified (requires source URL)
                  </NativeSelectOption>
                </NativeSelect>
              </div>
            </div>

            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Title (English)</Label>
                <Input
                  required
                  minLength={3}
                  value={form.title_en}
                  onChange={(e) =>
                    setForm({ ...form, title_en: e.target.value })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Title (Khmer)</Label>
                <Input
                  required
                  minLength={3}
                  value={form.title_km}
                  onChange={(e) =>
                    setForm({ ...form, title_km: e.target.value })
                  }
                />
              </div>
            </div>

            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Summary (English)</Label>
                <Textarea
                  required
                  minLength={10}
                  rows={4}
                  value={form.summary_en}
                  onChange={(e) =>
                    setForm({ ...form, summary_en: e.target.value })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Summary (Khmer)</Label>
                <Textarea
                  required
                  minLength={10}
                  rows={4}
                  value={form.summary_km}
                  onChange={(e) =>
                    setForm({ ...form, summary_km: e.target.value })
                  }
                />
              </div>
            </div>

            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Source Name</Label>
                <Input
                  value={form.source_name}
                  onChange={(e) =>
                    setForm({ ...form, source_name: e.target.value })
                  }
                  placeholder="e.g., CamCERT"
                />
              </div>
              <div className="space-y-1">
                <Label>Official Source URL</Label>
                <Input
                  type="url"
                  value={form.source_url}
                  onChange={(e) =>
                    setForm({ ...form, source_url: e.target.value })
                  }
                  placeholder="https://..."
                />
              </div>
            </div>

            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setDialogOpen(false)}
              >
                Cancel
              </Button>
              <Button type="submit">Save Draft</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AdminShell>
  );
}
