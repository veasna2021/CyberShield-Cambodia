"use client";

import * as React from "react";
import { Download, Pencil, Plus, RefreshCw, Search } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { useAuth } from "@/components/auth-provider";
import { bffFetch, defangDisplay } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { IndicatorRow } from "@/lib/types";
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
import { Switch } from "@/components/ui/switch";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { Textarea } from "@/components/ui/textarea";

const TYPES = ["domain", "url", "ip", "sha256", "md5", "malware", "cve"];
const SEVERITIES = ["info", "low", "medium", "high", "critical"];

export default function IndicatorsPage() {
  const { hasPermission } = useAuth();
  const canManage = hasPermission("threats.manage");

  const [rows, setRows] = React.useState<IndicatorRow[]>([]);
  const [total, setTotal] = React.useState(0);
  const [page, setPage] = React.useState(1);
  const [type, setType] = React.useState("");
  const [severity, setSeverity] = React.useState("");
  const [q, setQ] = React.useState("");
  const [loading, setLoading] = React.useState(true);

  const [createOpen, setCreateOpen] = React.useState(false);
  const [newForm, setNewForm] = React.useState({
    type: "domain",
    value: "",
    severity: "high",
    confidence: 80,
    malware: "",
    description: "",
    reference: "",
    is_public: false,
  });

  const [editing, setEditing] = React.useState<IndicatorRow | null>(null);
  const [editForm, setEditForm] = React.useState({
    severity: "medium",
    confidence: 60,
    description: "",
    is_public: false,
    revoked: false,
  });

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const params = new URLSearchParams({
        page: String(page),
        page_size: "20",
      });
      if (type) params.set("type", type);
      if (severity) params.set("severity", severity);
      if (q.trim()) params.set("q", q.trim());
      const res = await bffFetch<IndicatorRow[]>(
        `/bff/admin/indicators?${params.toString()}`,
      );
      setRows(res.data);
      setTotal(res.meta?.total ?? res.data.length);
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to load indicators",
      );
    } finally {
      setLoading(false);
    }
  }, [page, type, severity, q]);

  useEffectLoad(load);

  async function handleCreate(e: React.FormEvent) {
    e.preventDefault();
    try {
      await bffFetch("/bff/admin/indicators", {
        method: "POST",
        body: JSON.stringify({
          ...newForm,
          confidence: Number(newForm.confidence),
          malware: newForm.malware.trim() || null,
          reference: newForm.reference.trim() || null,
        }),
      });
      toast.success("Indicator created");
      setCreateOpen(false);
      setNewForm({
        type: "domain",
        value: "",
        severity: "high",
        confidence: 80,
        malware: "",
        description: "",
        reference: "",
        is_public: false,
      });
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Create failed");
    }
  }

  function openEdit(row: IndicatorRow) {
    setEditing(row);
    setEditForm({
      severity: row.severity,
      confidence: row.confidence,
      description: row.description,
      is_public: row.is_public,
      revoked: row.revoked,
    });
  }

  async function handleEdit(e: React.FormEvent) {
    e.preventDefault();
    if (!editing) return;
    try {
      await bffFetch(`/bff/admin/indicators/${editing.id}`, {
        method: "PATCH",
        body: JSON.stringify({
          ...editForm,
          confidence: Number(editForm.confidence),
        }),
      });
      toast.success("Indicator updated");
      setEditing(null);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Update failed");
    }
  }

  const exportParams = type ? `&type=${encodeURIComponent(type)}` : "";

  return (
    <AdminShell
      title="Threat Indicators"
      description="Manage malicious domains, URLs, IPs, hashes, and CVEs with STIX 2.1 / CSV export"
      permission="threats.read"
      actions={
        <div className="flex flex-wrap items-center gap-2">
          {canManage && (
            <>
              <a
                href={`/bff/admin/indicators/export?format=stix${exportParams}`}
                download="indicators.stix.json"
              >
                <Button variant="outline" size="sm">
                  <Download className="size-3.5" /> STIX 2.1
                </Button>
              </a>
              <a
                href={`/bff/admin/indicators/export?format=csv${exportParams}`}
                download="indicators.csv"
              >
                <Button variant="outline" size="sm">
                  <Download className="size-3.5" /> CSV
                </Button>
              </a>
              <Button size="sm" onClick={() => setCreateOpen(true)}>
                <Plus className="size-3.5" /> Add Indicator
              </Button>
            </>
          )}
          <Button variant="outline" size="sm" onClick={load} disabled={loading}>
            <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          </Button>
        </div>
      }
    >
      <Card>
        <CardHeader className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div className="flex flex-wrap items-center gap-2">
            <div className="relative w-64">
              <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                value={q}
                onChange={(e) => {
                  setQ(e.target.value);
                  setPage(1);
                }}
                placeholder="Search indicator or malware..."
                className="pl-8"
              />
            </div>
            <NativeSelect
              value={type}
              onChange={(e) => {
                setType(e.target.value);
                setPage(1);
              }}
            >
              <NativeSelectOption value="">All types</NativeSelectOption>
              {TYPES.map((t) => (
                <NativeSelectOption key={t} value={t}>
                  {t}
                </NativeSelectOption>
              ))}
            </NativeSelect>
            <NativeSelect
              value={severity}
              onChange={(e) => {
                setSeverity(e.target.value);
                setPage(1);
              }}
            >
              <NativeSelectOption value="">All severities</NativeSelectOption>
              {SEVERITIES.map((s) => (
                <NativeSelectOption key={s} value={s}>
                  {s}
                </NativeSelectOption>
              ))}
            </NativeSelect>
          </div>
          <span className="text-xs text-muted-foreground">
            {total.toLocaleString()} indicators
          </span>
        </CardHeader>
        <CardContent>
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Type</TableHead>
                  <TableHead>Value (defanged)</TableHead>
                  <TableHead>Severity</TableHead>
                  <TableHead>Conf.</TableHead>
                  <TableHead>Sources</TableHead>
                  <TableHead>Flags</TableHead>
                  <TableHead>Last Seen</TableHead>
                  {canManage && <TableHead className="text-right">Edit</TableHead>}
                </TableRow>
              </TableHeader>
              <TableBody>
                {rows.map((r) => (
                  <TableRow key={r.id}>
                    <TableCell>
                      <Badge variant="outline" className="font-mono text-[11px]">
                        {r.type}
                      </Badge>
                    </TableCell>
                    <TableCell className="max-w-xs truncate font-mono text-xs">
                      {["domain", "url", "ip"].includes(r.type)
                        ? defangDisplay(r.value)
                        : r.value}
                      {r.malware && (
                        <div className="text-[11px] text-muted-foreground">
                          {r.malware}
                        </div>
                      )}
                    </TableCell>
                    <TableCell>
                      <Badge
                        variant={
                          r.severity === "critical" || r.severity === "high"
                            ? "destructive"
                            : "secondary"
                        }
                        className="capitalize"
                      >
                        {r.severity}
                      </Badge>
                    </TableCell>
                    <TableCell className="font-mono text-xs">
                      {r.confidence}%
                    </TableCell>
                    <TableCell className="text-xs text-muted-foreground">
                      {r.sources.join(", ") || "—"}
                    </TableCell>
                    <TableCell>
                      <div className="flex gap-1">
                        {r.is_public && <Badge variant="default">Public</Badge>}
                        {r.revoked && (
                          <Badge variant="destructive">Revoked</Badge>
                        )}
                      </div>
                    </TableCell>
                    <TableCell className="text-xs text-muted-foreground">
                      {new Date(r.last_seen).toLocaleDateString()}
                    </TableCell>
                    {canManage && (
                      <TableCell className="text-right">
                        <Button
                          variant="ghost"
                          size="icon-sm"
                          onClick={() => openEdit(r)}
                        >
                          <Pencil className="size-3.5" />
                        </Button>
                      </TableCell>
                    )}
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
                disabled={page * 20 >= total}
                onClick={() => setPage((p) => p + 1)}
              >
                Next
              </Button>
            </div>
          </div>
        </CardContent>
      </Card>

      {/* Create Dialog */}
      <Dialog open={createOpen} onOpenChange={setCreateOpen}>
        <DialogContent className="sm:max-w-lg">
          <DialogHeader>
            <DialogTitle>Add Threat Indicator</DialogTitle>
          </DialogHeader>
          <form onSubmit={handleCreate} className="space-y-3">
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label>Type</Label>
                <NativeSelect
                  className="w-full"
                  value={newForm.type}
                  onChange={(e) =>
                    setNewForm({ ...newForm, type: e.target.value })
                  }
                >
                  {TYPES.map((t) => (
                    <NativeSelectOption key={t} value={t}>
                      {t}
                    </NativeSelectOption>
                  ))}
                </NativeSelect>
              </div>
              <div className="space-y-1">
                <Label>Severity</Label>
                <NativeSelect
                  className="w-full"
                  value={newForm.severity}
                  onChange={(e) =>
                    setNewForm({ ...newForm, severity: e.target.value })
                  }
                >
                  {SEVERITIES.map((s) => (
                    <NativeSelectOption key={s} value={s}>
                      {s}
                    </NativeSelectOption>
                  ))}
                </NativeSelect>
              </div>
            </div>
            <div className="space-y-1">
              <Label>Value</Label>
              <Input
                required
                value={newForm.value}
                onChange={(e) =>
                  setNewForm({ ...newForm, value: e.target.value })
                }
                placeholder="example-scam.tld or SHA-256 hash"
              />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label>Confidence (0-100)</Label>
                <Input
                  type="number"
                  min={0}
                  max={100}
                  value={newForm.confidence}
                  onChange={(e) =>
                    setNewForm({
                      ...newForm,
                      confidence: Number(e.target.value),
                    })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Malware / Campaign</Label>
                <Input
                  value={newForm.malware}
                  onChange={(e) =>
                    setNewForm({ ...newForm, malware: e.target.value })
                  }
                />
              </div>
            </div>
            <div className="space-y-1">
              <Label>Description</Label>
              <Textarea
                rows={2}
                value={newForm.description}
                onChange={(e) =>
                  setNewForm({ ...newForm, description: e.target.value })
                }
              />
            </div>
            <div className="flex items-center gap-2">
              <Switch
                checked={newForm.is_public}
                onCheckedChange={(v) => setNewForm({ ...newForm, is_public: v })}
              />
              <Label className="text-xs">Visible on public threat feed (defanged)</Label>
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setCreateOpen(false)}
              >
                Cancel
              </Button>
              <Button type="submit">Create Indicator</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Edit Dialog */}
      <Dialog open={Boolean(editing)} onOpenChange={(o) => !o && setEditing(null)}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Edit Indicator</DialogTitle>
          </DialogHeader>
          <form onSubmit={handleEdit} className="space-y-3">
            <div className="rounded bg-muted p-2 font-mono text-xs break-all">
              {editing?.value}
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label>Severity</Label>
                <NativeSelect
                  className="w-full"
                  value={editForm.severity}
                  onChange={(e) =>
                    setEditForm({ ...editForm, severity: e.target.value })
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
                <Label>Confidence</Label>
                <Input
                  type="number"
                  min={0}
                  max={100}
                  value={editForm.confidence}
                  onChange={(e) =>
                    setEditForm({
                      ...editForm,
                      confidence: Number(e.target.value),
                    })
                  }
                />
              </div>
            </div>
            <div className="space-y-1">
              <Label>Description</Label>
              <Textarea
                rows={3}
                value={editForm.description}
                onChange={(e) =>
                  setEditForm({ ...editForm, description: e.target.value })
                }
              />
            </div>
            <div className="flex items-center justify-between">
              <Label className="text-xs">Public threat feed</Label>
              <Switch
                checked={editForm.is_public}
                onCheckedChange={(v) =>
                  setEditForm({ ...editForm, is_public: v })
                }
              />
            </div>
            <div className="flex items-center justify-between">
              <Label className="text-xs">Revoked (false positive / expired)</Label>
              <Switch
                checked={editForm.revoked}
                onCheckedChange={(v) => setEditForm({ ...editForm, revoked: v })}
              />
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setEditing(null)}
              >
                Cancel
              </Button>
              <Button type="submit">Save Changes</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AdminShell>
  );
}
