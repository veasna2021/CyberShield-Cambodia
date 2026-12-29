"use client";

import * as React from "react";
import { CheckCircle2, Pencil, Plus, RefreshCw, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { ContactRow } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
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

const EMPTY = {
  kind: "bank" as "bank" | "cyber" | "police",
  name_en: "",
  name_km: "",
  phonesText: "",
  email: "",
  website: "",
  source_url: "",
  position: 100,
};

export default function ContactsPage() {
  const [contacts, setContacts] = React.useState<ContactRow[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [open, setOpen] = React.useState(false);
  const [editingId, setEditingId] = React.useState<string | null>(null);
  const [form, setForm] = React.useState(EMPTY);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<ContactRow[]>("/bff/admin/contacts");
      setContacts(res.data);
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to load contacts",
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  function openNew() {
    setEditingId(null);
    setForm(EMPTY);
    setOpen(true);
  }

  function openEdit(c: ContactRow) {
    setEditingId(c.id);
    setForm({
      kind: c.kind,
      name_en: c.name_en,
      name_km: c.name_km,
      phonesText: c.phones.join(", "),
      email: c.email || "",
      website: c.website || "",
      source_url: c.source_url || "",
      position: c.position,
    });
    setOpen(true);
  }

  async function save(e: React.FormEvent) {
    e.preventDefault();
    const payload = {
      kind: form.kind,
      name_en: form.name_en.trim(),
      name_km: form.name_km.trim(),
      phones: form.phonesText
        .split(",")
        .map((s) => s.trim())
        .filter(Boolean),
      email: form.email.trim() || null,
      website: form.website.trim() || null,
      source_url: form.source_url.trim() || null,
      position: Number(form.position),
    };
    try {
      if (editingId) {
        await bffFetch(`/bff/admin/contacts/${editingId}`, {
          method: "PUT",
          body: JSON.stringify(payload),
        });
        toast.success("Contact updated (re-verification required)");
      } else {
        await bffFetch("/bff/admin/contacts", {
          method: "POST",
          body: JSON.stringify(payload),
        });
        toast.success("Contact added (verify before public display)");
      }
      setOpen(false);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Save failed");
    }
  }

  async function verify(id: string) {
    try {
      await bffFetch(`/bff/admin/contacts/${id}/verify`, { method: "POST" });
      toast.success("Contact verified and published to emergency directory");
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Verification failed");
    }
  }

  async function remove(id: string) {
    try {
      await bffFetch(`/bff/admin/contacts/${id}`, { method: "DELETE" });
      toast.success("Contact deleted");
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Delete failed");
    }
  }

  return (
    <AdminShell
      title="Emergency Contacts"
      description="Only contacts verified against an official source URL are shown to mobile users"
      permission="contacts.manage"
      actions={
        <div className="flex gap-2">
          <Button size="sm" onClick={openNew}>
            <Plus className="size-3.5" /> Add Contact
          </Button>
          <Button variant="outline" size="sm" onClick={load} disabled={loading}>
            <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          </Button>
        </div>
      }
    >
      <Card>
        <CardContent className="pt-4">
          <div className="overflow-x-auto">
            <Table>
              <TableHeader>
                <TableRow>
                  <TableHead>Institution</TableHead>
                  <TableHead>Type</TableHead>
                  <TableHead>Phones & Contact</TableHead>
                  <TableHead>Verification</TableHead>
                  <TableHead className="text-right">Actions</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {contacts.map((c) => (
                  <TableRow key={c.id}>
                    <TableCell>
                      <div className="font-medium text-sm">{c.name_en}</div>
                      <div className="text-xs text-muted-foreground">
                        {c.name_km}
                      </div>
                    </TableCell>
                    <TableCell>
                      <Badge variant="outline" className="capitalize">
                        {c.kind}
                      </Badge>
                    </TableCell>
                    <TableCell className="text-xs">
                      <div className="font-mono">
                        {c.phones.length > 0 ? c.phones.join(" / ") : "No phone"}
                      </div>
                      {c.email && (
                        <div className="text-muted-foreground">{c.email}</div>
                      )}
                      {c.source_url && (
                        <div className="max-w-xs truncate text-[11px] text-primary">
                          Source: {c.source_url}
                        </div>
                      )}
                    </TableCell>
                    <TableCell>
                      {c.verified_at ? (
                        <Badge variant="default">
                          Verified {new Date(c.verified_at).toLocaleDateString()}
                        </Badge>
                      ) : (
                        <Badge variant="secondary">Unverified (hidden)</Badge>
                      )}
                    </TableCell>
                    <TableCell className="text-right">
                      <div className="flex justify-end gap-1">
                        {!c.verified_at && (
                          <Button
                            size="sm"
                            variant="outline"
                            onClick={() => void verify(c.id)}
                          >
                            <CheckCircle2 className="size-3.5" /> Verify
                          </Button>
                        )}
                        <Button
                          size="icon-sm"
                          variant="ghost"
                          onClick={() => openEdit(c)}
                        >
                          <Pencil className="size-3.5" />
                        </Button>
                        <Button
                          size="icon-sm"
                          variant="ghost"
                          onClick={() => void remove(c.id)}
                        >
                          <Trash2 className="size-3.5 text-destructive" />
                        </Button>
                      </div>
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="sm:max-w-lg">
          <DialogHeader>
            <DialogTitle>
              {editingId ? "Edit Emergency Contact" : "Add Emergency Contact"}
            </DialogTitle>
          </DialogHeader>
          <form onSubmit={save} className="space-y-3">
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label>Kind</Label>
                <NativeSelect
                  className="w-full"
                  value={form.kind}
                  onChange={(e) =>
                    setForm({
                      ...form,
                      kind: e.target.value as "bank" | "cyber" | "police",
                    })
                  }
                >
                  <NativeSelectOption value="bank">Bank</NativeSelectOption>
                  <NativeSelectOption value="cyber">Cyber / CERT</NativeSelectOption>
                  <NativeSelectOption value="police">Police</NativeSelectOption>
                </NativeSelect>
              </div>
              <div className="space-y-1">
                <Label>Order</Label>
                <Input
                  type="number"
                  value={form.position}
                  onChange={(e) =>
                    setForm({ ...form, position: Number(e.target.value) })
                  }
                />
              </div>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label>Name (EN)</Label>
                <Input
                  required
                  value={form.name_en}
                  onChange={(e) =>
                    setForm({ ...form, name_en: e.target.value })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Name (KM)</Label>
                <Input
                  required
                  value={form.name_km}
                  onChange={(e) =>
                    setForm({ ...form, name_km: e.target.value })
                  }
                />
              </div>
            </div>
            <div className="space-y-1">
              <Label>Verified Phone Numbers (comma-separated)</Label>
              <Input
                value={form.phonesText}
                onChange={(e) =>
                  setForm({ ...form, phonesText: e.target.value })
                }
                placeholder="Leave blank if not yet confirmed from official source"
              />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label>Email</Label>
                <Input
                  type="email"
                  value={form.email}
                  onChange={(e) => setForm({ ...form, email: e.target.value })}
                />
              </div>
              <div className="space-y-1">
                <Label>Website</Label>
                <Input
                  type="url"
                  value={form.website}
                  onChange={(e) =>
                    setForm({ ...form, website: e.target.value })
                  }
                />
              </div>
            </div>
            <div className="space-y-1">
              <Label>Official Verification Source URL</Label>
              <Input
                type="url"
                value={form.source_url}
                onChange={(e) =>
                  setForm({ ...form, source_url: e.target.value })
                }
                placeholder="https://official-institution-page..."
              />
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setOpen(false)}
              >
                Cancel
              </Button>
              <Button type="submit">Save Contact</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AdminShell>
  );
}
