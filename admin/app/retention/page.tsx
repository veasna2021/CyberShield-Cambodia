"use client";

import * as React from "react";
import { RefreshCw, Save } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { RetentionSettings } from "@/lib/types";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

export default function RetentionPage() {
  const [form, setForm] = React.useState<RetentionSettings>({
    scan_days: 90,
    guest_scan_days: 7,
    audit_days: 365,
    indicator_expired_days: 365,
  });
  const [loading, setLoading] = React.useState(true);
  const [saving, setSaving] = React.useState(false);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<RetentionSettings>(
        "/bff/admin/settings/retention",
      );
      setForm(res.data);
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to load retention policy",
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  async function save(e: React.FormEvent) {
    e.preventDefault();
    setSaving(true);
    try {
      await bffFetch("/bff/admin/settings/retention", {
        method: "PUT",
        body: JSON.stringify({
          scan_days: Number(form.scan_days),
          guest_scan_days: Number(form.guest_scan_days),
          audit_days: Number(form.audit_days),
          indicator_expired_days: Number(form.indicator_expired_days),
        }),
      });
      toast.success("Retention policy saved");
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Save failed");
    } finally {
      setSaving(false);
    }
  }

  return (
    <AdminShell
      title="Data Retention Policy"
      description="Control automatic scheduled cleanup windows (super_admin only)"
      permission="settings.manage"
      actions={
        <Button variant="outline" size="sm" onClick={load} disabled={loading}>
          <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          Reload
        </Button>
      }
    >
      <Card className="max-w-xl">
        <CardHeader>
          <CardTitle className="text-sm">Retention Windows (Days)</CardTitle>
          <CardDescription>
            Enforced nightly by Celery Beat. Note: uploaded screenshots for OCR
            are deleted immediately after text extraction.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <form onSubmit={save} className="space-y-4">
            <div className="space-y-1.5">
              <Label htmlFor="scan_days">
                Authenticated User Scan History (1 – 365 days)
              </Label>
              <Input
                id="scan_days"
                type="number"
                min={1}
                max={365}
                required
                value={form.scan_days}
                onChange={(e) =>
                  setForm({ ...form, scan_days: Number(e.target.value) })
                }
              />
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="guest_scan_days">
                Guest Scan History (1 – 90 days)
              </Label>
              <Input
                id="guest_scan_days"
                type="number"
                min={1}
                max={90}
                required
                value={form.guest_scan_days}
                onChange={(e) =>
                  setForm({ ...form, guest_scan_days: Number(e.target.value) })
                }
              />
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="audit_days">
                Audit Log Retention (90 – 3650 days)
              </Label>
              <Input
                id="audit_days"
                type="number"
                min={90}
                max={3650}
                required
                value={form.audit_days}
                onChange={(e) =>
                  setForm({ ...form, audit_days: Number(e.target.value) })
                }
              />
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="indicator_expired_days">
                Expired Threat Indicator Retention (1 – 3650 days)
              </Label>
              <Input
                id="indicator_expired_days"
                type="number"
                min={1}
                max={3650}
                required
                value={form.indicator_expired_days}
                onChange={(e) =>
                  setForm({
                    ...form,
                    indicator_expired_days: Number(e.target.value),
                  })
                }
              />
            </div>

            <Button type="submit" disabled={saving}>
              <Save className="size-4" />
              {saving ? "Saving..." : "Save Retention Policy"}
            </Button>
          </form>
        </CardContent>
      </Card>
    </AdminShell>
  );
}
