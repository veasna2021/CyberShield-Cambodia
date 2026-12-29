"use client";

import * as React from "react";
import { RefreshCw, Search, Shield } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { useAuth } from "@/components/auth-provider";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { RoleItem, UserRow } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Switch } from "@/components/ui/switch";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";

export default function UsersPage() {
  const { user: currentUser, hasPermission } = useAuth();
  const canManage = hasPermission("users.manage");

  const [users, setUsers] = React.useState<UserRow[]>([]);
  const [roles, setRoles] = React.useState<RoleItem[]>([]);
  const [total, setTotal] = React.useState(0);
  const [page, setPage] = React.useState(1);
  const [q, setQ] = React.useState("");
  const [staffOnly, setStaffOnly] = React.useState(false);
  const [loading, setLoading] = React.useState(true);

  const [editing, setEditing] = React.useState<UserRow | null>(null);
  const [selectedRoles, setSelectedRoles] = React.useState<string[]>([]);
  const [saving, setSaving] = React.useState(false);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const params = new URLSearchParams({
        page: String(page),
        page_size: "20",
      });
      if (q.trim()) params.set("q", q.trim());
      if (staffOnly) params.set("staff", "true");

      const [uRes, rRes] = await Promise.all([
        bffFetch<UserRow[]>(`/bff/admin/users?${params.toString()}`),
        bffFetch<RoleItem[]>("/bff/admin/roles"),
      ]);
      setUsers(uRes.data);
      setTotal(uRes.meta?.total ?? uRes.data.length);
      setRoles(rRes.data);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load users");
    } finally {
      setLoading(false);
    }
  }, [page, q, staffOnly]);

  useEffectLoad(load);

  function openRoleEditor(row: UserRow) {
    setEditing(row);
    setSelectedRoles([...row.roles]);
  }

  function toggleRole(name: string) {
    setSelectedRoles((prev) =>
      prev.includes(name) ? prev.filter((r) => r !== name) : [...prev, name],
    );
  }

  async function saveRoles() {
    if (!editing) return;
    setSaving(true);
    try {
      await bffFetch(`/bff/admin/users/${editing.id}/roles`, {
        method: "PUT",
        body: JSON.stringify({ roles: selectedRoles }),
      });
      toast.success("Roles updated and target sessions revoked");
      setEditing(null);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to update roles");
    } finally {
      setSaving(false);
    }
  }

  async function toggleActive(row: UserRow, next: boolean) {
    try {
      await bffFetch(`/bff/admin/users/${row.id}/active`, {
        method: "PUT",
        body: JSON.stringify({ is_active: next }),
      });
      toast.success(next ? "User activated" : "User disabled and sessions revoked");
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to update status");
    }
  }

  return (
    <AdminShell
      title="Users & Roles"
      description="Manage user accounts, role assignments, and MFA compliance"
      permission="users.read"
      actions={
        <Button variant="outline" size="sm" onClick={load} disabled={loading}>
          <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          Refresh
        </Button>
      }
    >
      <div className="space-y-6">
        <Card>
          <CardHeader className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
            <div className="flex flex-1 flex-wrap items-center gap-3">
              <div className="relative w-full max-w-xs">
                <Search className="pointer-events-none absolute top-1/2 left-2.5 size-4 -translate-y-1/2 text-muted-foreground" />
                <Input
                  value={q}
                  onChange={(e) => {
                    setQ(e.target.value);
                    setPage(1);
                  }}
                  placeholder="Search email or display name..."
                  className="pl-8"
                />
              </div>
              <div className="flex items-center gap-2">
                <Switch
                  checked={staffOnly}
                  onCheckedChange={(checked) => {
                    setStaffOnly(checked);
                    setPage(1);
                  }}
                />
                <Label className="text-xs">Staff only</Label>
              </div>
            </div>
            <div className="text-xs text-muted-foreground">
              {total.toLocaleString()} total accounts
            </div>
          </CardHeader>
          <CardContent>
            <div className="overflow-x-auto">
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>User</TableHead>
                    <TableHead>Roles</TableHead>
                    <TableHead>Security</TableHead>
                    <TableHead>Active</TableHead>
                    <TableHead>Created</TableHead>
                    {canManage && <TableHead className="text-right">Actions</TableHead>}
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {users.map((u) => {
                    const isSelf = currentUser?.id === u.id;
                    return (
                      <TableRow key={u.id}>
                        <TableCell>
                          <div className="font-medium">{u.email}</div>
                          {u.display_name && (
                            <div className="text-xs text-muted-foreground">
                              {u.display_name}
                            </div>
                          )}
                        </TableCell>
                        <TableCell>
                          <div className="flex flex-wrap gap-1">
                            {u.roles.length === 0 ? (
                              <span className="text-xs text-muted-foreground">
                                citizen
                              </span>
                            ) : (
                              u.roles.map((r) => (
                                <Badge key={r} variant="secondary">
                                  {r}
                                </Badge>
                              ))
                            )}
                          </div>
                        </TableCell>
                        <TableCell>
                          <div className="flex flex-wrap gap-1">
                            <Badge variant={u.verified ? "outline" : "destructive"}>
                              {u.verified ? "Verified" : "Unverified"}
                            </Badge>
                            <Badge variant={u.mfa_enabled ? "default" : "secondary"}>
                              {u.mfa_enabled ? "MFA On" : "No MFA"}
                            </Badge>
                          </div>
                        </TableCell>
                        <TableCell>
                          {canManage ? (
                            <Switch
                              disabled={isSelf}
                              checked={u.is_active}
                              onCheckedChange={(v) => void toggleActive(u, v)}
                            />
                          ) : (
                            <Badge variant={u.is_active ? "outline" : "destructive"}>
                              {u.is_active ? "Active" : "Disabled"}
                            </Badge>
                          )}
                        </TableCell>
                        <TableCell className="text-xs text-muted-foreground">
                          {new Date(u.created_at).toLocaleDateString()}
                        </TableCell>
                        {canManage && (
                          <TableCell className="text-right">
                            <Button
                              variant="outline"
                              size="sm"
                              disabled={isSelf}
                              onClick={() => openRoleEditor(u)}
                            >
                              <Shield className="size-3.5" /> Roles
                            </Button>
                          </TableCell>
                        )}
                      </TableRow>
                    );
                  })}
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

        <Card>
          <CardHeader>
            <CardTitle className="text-sm">Role Definitions</CardTitle>
          </CardHeader>
          <CardContent className="grid gap-3 md:grid-cols-2">
            {roles.map((role) => (
              <div key={role.name} className="rounded-lg border p-3 space-y-1.5">
                <div className="flex items-center justify-between">
                  <span className="font-mono text-xs font-semibold">
                    {role.name}
                  </span>
                  <span className="text-xs text-muted-foreground">
                    {role.permissions.length} permissions
                  </span>
                </div>
                <p className="text-xs text-muted-foreground">{role.description}</p>
                <div className="flex flex-wrap gap-1 pt-1">
                  {role.permissions.map((p) => (
                    <Badge key={p} variant="outline" className="text-[10px] font-mono">
                      {p}
                    </Badge>
                  ))}
                </div>
              </div>
            ))}
          </CardContent>
        </Card>
      </div>

      <Dialog open={Boolean(editing)} onOpenChange={(o) => !o && setEditing(null)}>
        <DialogContent className="sm:max-w-md">
          <DialogHeader>
            <DialogTitle>Edit Roles</DialogTitle>
            <DialogDescription>
              {editing?.email} — changing roles immediately revokes active sessions.
            </DialogDescription>
          </DialogHeader>
          <div className="max-h-72 space-y-2 overflow-y-auto py-1">
            {roles.map((r) => {
              const checked = selectedRoles.includes(r.name);
              return (
                <label
                  key={r.name}
                  className="flex cursor-pointer items-start gap-2.5 rounded-lg border p-2.5 hover:bg-muted/50"
                >
                  <input
                    type="checkbox"
                    checked={checked}
                    onChange={() => toggleRole(r.name)}
                    className="mt-1"
                  />
                  <div>
                    <div className="font-mono text-xs font-medium">{r.name}</div>
                    <div className="text-xs text-muted-foreground">
                      {r.description}
                    </div>
                  </div>
                </label>
              );
            })}
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setEditing(null)}>
              Cancel
            </Button>
            <Button onClick={saveRoles} disabled={saving}>
              {saving ? "Saving..." : "Save Roles"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </AdminShell>
  );
}
