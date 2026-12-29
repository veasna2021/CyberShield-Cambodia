"use client";

import * as React from "react";
import { Plus, RefreshCw, UserPlus } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { OrganizationRow } from "@/lib/types";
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

const KINDS = [
  "bank",
  "financial",
  "company",
  "university",
  "government",
  "soc",
];

export default function OrganizationsPage() {
  const [orgs, setOrgs] = React.useState<OrganizationRow[]>([]);
  const [loading, setLoading] = React.useState(true);

  const [createOpen, setCreateOpen] = React.useState(false);
  const [form, setForm] = React.useState({
    name: "",
    kind: "bank",
    agreement_reference: "",
  });

  const [memberOrg, setMemberOrg] = React.useState<OrganizationRow | null>(null);
  const [memberForm, setMemberForm] = React.useState({
    email: "",
    role: "analyst",
  });

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<OrganizationRow[]>("/bff/admin/organizations");
      setOrgs(res.data);
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to load organizations",
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  async function createOrg(e: React.FormEvent) {
    e.preventDefault();
    try {
      await bffFetch("/bff/admin/organizations", {
        method: "POST",
        body: JSON.stringify({
          name: form.name.trim(),
          kind: form.kind,
          agreement_reference: form.agreement_reference.trim() || null,
        }),
      });
      toast.success("Organization created");
      setCreateOpen(false);
      setForm({ name: "", kind: "bank", agreement_reference: "" });
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Create failed");
    }
  }

  async function addMember(e: React.FormEvent) {
    e.preventDefault();
    if (!memberOrg) return;
    try {
      await bffFetch(`/bff/admin/organizations/${memberOrg.id}/members`, {
        method: "POST",
        body: JSON.stringify({
          email: memberForm.email.trim(),
          role: memberForm.role,
        }),
      });
      toast.success(`Added ${memberForm.email} to ${memberOrg.name}`);
      setMemberOrg(null);
      setMemberForm({ email: "", role: "analyst" });
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Add member failed");
    }
  }

  return (
    <AdminShell
      title="Partner Organizations"
      description="Tenant-isolated partner institutions for report referrals and institutional advisories"
      permission="orgs.manage"
      actions={
        <div className="flex gap-2">
          <Button size="sm" onClick={() => setCreateOpen(true)}>
            <Plus className="size-3.5" /> New Organization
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
                  <TableHead>Name</TableHead>
                  <TableHead>Kind</TableHead>
                  <TableHead>Agreement Reference</TableHead>
                  <TableHead>Status</TableHead>
                  <TableHead>Members</TableHead>
                  <TableHead className="text-right">Action</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {orgs.length === 0 ? (
                  <TableRow>
                    <TableCell colSpan={6} className="text-center text-muted-foreground">
                      No partner organizations registered yet.
                    </TableCell>
                  </TableRow>
                ) : (
                  orgs.map((o) => (
                    <TableRow key={o.id}>
                      <TableCell className="font-medium">{o.name}</TableCell>
                      <TableCell>
                        <Badge variant="outline" className="capitalize">
                          {o.kind}
                        </Badge>
                      </TableCell>
                      <TableCell className="font-mono text-xs">
                        {o.agreement_reference || "None (referrals disabled)"}
                      </TableCell>
                      <TableCell>
                        <Badge variant={o.is_active ? "default" : "secondary"}>
                          {o.is_active ? "Active" : "Inactive"}
                        </Badge>
                      </TableCell>
                      <TableCell className="font-mono text-xs">
                        {o.members}
                      </TableCell>
                      <TableCell className="text-right">
                        <Button
                          variant="outline"
                          size="sm"
                          onClick={() => setMemberOrg(o)}
                        >
                          <UserPlus className="size-3.5" /> Add Member
                        </Button>
                      </TableCell>
                    </TableRow>
                  ))
                )}
              </TableBody>
            </Table>
          </div>
        </CardContent>
      </Card>

      <Dialog open={createOpen} onOpenChange={setCreateOpen}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>New Partner Organization</DialogTitle>
          </DialogHeader>
          <form onSubmit={createOrg} className="space-y-3">
            <div className="space-y-1">
              <Label>Name</Label>
              <Input
                required
                value={form.name}
                onChange={(e) => setForm({ ...form, name: e.target.value })}
              />
            </div>
            <div className="space-y-1">
              <Label>Kind</Label>
              <NativeSelect
                className="w-full"
                value={form.kind}
                onChange={(e) => setForm({ ...form, kind: e.target.value })}
              >
                {KINDS.map((k) => (
                  <NativeSelectOption key={k} value={k}>
                    {k}
                  </NativeSelectOption>
                ))}
              </NativeSelect>
            </div>
            <div className="space-y-1">
              <Label>Data-Sharing Agreement Reference (optional)</Label>
              <Input
                value={form.agreement_reference}
                onChange={(e) =>
                  setForm({ ...form, agreement_reference: e.target.value })
                }
                placeholder="MOU-2026-001"
              />
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setCreateOpen(false)}
              >
                Cancel
              </Button>
              <Button type="submit">Create</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(memberOrg)} onOpenChange={(o) => !o && setMemberOrg(null)}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Add Member to {memberOrg?.name}</DialogTitle>
          </DialogHeader>
          <form onSubmit={addMember} className="space-y-3">
            <div className="space-y-1">
              <Label>Verified User Email</Label>
              <Input
                type="email"
                required
                value={memberForm.email}
                onChange={(e) =>
                  setMemberForm({ ...memberForm, email: e.target.value })
                }
              />
            </div>
            <div className="space-y-1">
              <Label>Organization Role</Label>
              <NativeSelect
                className="w-full"
                value={memberForm.role}
                onChange={(e) =>
                  setMemberForm({ ...memberForm, role: e.target.value })
                }
              >
                <NativeSelectOption value="viewer">Viewer</NativeSelectOption>
                <NativeSelectOption value="analyst">Analyst</NativeSelectOption>
                <NativeSelectOption value="admin">Admin</NativeSelectOption>
              </NativeSelect>
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setMemberOrg(null)}
              >
                Cancel
              </Button>
              <Button type="submit">Add Member</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AdminShell>
  );
}
