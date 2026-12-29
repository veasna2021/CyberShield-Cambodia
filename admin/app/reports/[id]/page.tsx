"use client";

import * as React from "react";
import Link from "next/link";
import { useParams } from "next/navigation";
import { ArrowLeft, Download, Send } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { useAuth } from "@/components/auth-provider";
import { bffFetch, defangDisplay } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { OrganizationRow, ReportDetail } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Label } from "@/components/ui/label";
import {
  NativeSelect,
  NativeSelectOption,
} from "@/components/ui/native-select";
import { Textarea } from "@/components/ui/textarea";

const STATUSES = [
  "submitted",
  "under_review",
  "investigating",
  "verified",
  "unsubstantiated",
  "resolved",
  "closed",
];

export default function ReportDetailPage() {
  const params = useParams<{ id: string }>();
  const { hasPermission } = useAuth();
  const canManage = hasPermission("reports.manage");
  const canDownloadEvidence = hasPermission("evidence.read");
  const canRefer = hasPermission("referrals.manage");
  const canListOrgs = hasPermission("orgs.manage");

  const [report, setReport] = React.useState<ReportDetail | null>(null);
  const [orgs, setOrgs] = React.useState<OrganizationRow[]>([]);
  const [loading, setLoading] = React.useState(true);

  const [nextStatus, setNextStatus] = React.useState("under_review");
  const [publicNote, setPublicNote] = React.useState("");
  const [internalNote, setInternalNote] = React.useState("");
  const [savingStatus, setSavingStatus] = React.useState(false);

  const [orgId, setOrgId] = React.useState("");
  const [refSummary, setRefSummary] = React.useState("");
  const [savingRef, setSavingRef] = React.useState(false);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<ReportDetail>(
        `/bff/admin/reports/${params.id}`,
      );
      setReport(res.data);
      setNextStatus(res.data.status);
      if (canRefer && canListOrgs) {
        const oRes = await bffFetch<OrganizationRow[]>(
          "/bff/admin/organizations",
        );
        setOrgs(oRes.data.filter((o) => o.is_active && o.agreement_reference));
      }
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load report");
    } finally {
      setLoading(false);
    }
  }, [params.id, canRefer, canListOrgs]);

  useEffectLoad(load);

  async function handleStatusUpdate(e: React.FormEvent) {
    e.preventDefault();
    setSavingStatus(true);
    try {
      await bffFetch(`/bff/admin/reports/${params.id}/status`, {
        method: "POST",
        body: JSON.stringify({
          status: nextStatus,
          public_note: publicNote.trim() || null,
          internal_note: internalNote.trim() || null,
        }),
      });
      toast.success("Report status updated");
      setPublicNote("");
      setInternalNote("");
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Status update failed");
    } finally {
      setSavingStatus(false);
    }
  }

  async function handleRefer(e: React.FormEvent) {
    e.preventDefault();
    setSavingRef(true);
    try {
      await bffFetch(`/bff/admin/reports/${params.id}/referrals`, {
        method: "POST",
        body: JSON.stringify({
          organization_id: orgId,
          summary: refSummary.trim(),
        }),
      });
      toast.success("Summary referred to partner organization");
      setRefSummary("");
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Referral failed");
    } finally {
      setSavingRef(false);
    }
  }

  return (
    <AdminShell
      title={report ? `Report ${report.tracking_id}` : "Report Detail"}
      description="Every report view and evidence download is recorded in the append-only audit log"
      permission="reports.read"
      actions={
        <Link href="/reports">
          <Button variant="outline" size="sm">
            <ArrowLeft className="size-3.5" /> Back to Reports
          </Button>
        </Link>
      }
    >
      {loading && !report ? (
        <div className="text-sm text-muted-foreground">Loading report...</div>
      ) : report ? (
        <div className="grid gap-6 lg:grid-cols-3">
          <div className="space-y-6 lg:col-span-2">
            <Card>
              <CardHeader>
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div>
                    <CardTitle className="font-mono text-base">
                      {report.tracking_id}
                    </CardTitle>
                    <CardDescription className="capitalize">
                      {report.category.replace(/_/g, " ")} •{" "}
                      {report.anonymous ? "Anonymous" : "Identified"}
                    </CardDescription>
                  </div>
                  <div className="flex gap-2">
                    <Badge variant="outline" className="capitalize">
                      {report.status.replace(/_/g, " ")}
                    </Badge>
                    <Badge variant={report.share_consent ? "default" : "secondary"}>
                      {report.share_consent
                        ? "Partner Sharing Consented"
                        : "No Sharing Consent"}
                    </Badge>
                  </div>
                </div>
              </CardHeader>
              <CardContent className="space-y-4 text-sm">
                <div>
                  <h3 className="text-xs font-semibold uppercase text-muted-foreground">
                    Description
                  </h3>
                  <p className="mt-1 whitespace-pre-wrap rounded-lg border bg-muted/30 p-3">
                    {report.description}
                  </p>
                </div>

                <div className="grid gap-3 sm:grid-cols-2">
                  <div className="rounded-lg border p-3">
                    <div className="text-xs text-muted-foreground">Platform</div>
                    <div className="font-medium">{report.platform || "—"}</div>
                  </div>
                  <div className="rounded-lg border p-3">
                    <div className="text-xs text-muted-foreground">Province</div>
                    <div className="font-medium">{report.province || "—"}</div>
                  </div>
                  <div className="rounded-lg border p-3">
                    <div className="text-xs text-muted-foreground">
                      Incident Date
                    </div>
                    <div className="font-medium">
                      {report.incident_date || "—"}
                    </div>
                  </div>
                  <div className="rounded-lg border p-3">
                    <div className="text-xs text-muted-foreground">
                      Reported Loss
                    </div>
                    <div className="font-mono font-medium">
                      {report.loss_amount
                        ? `${report.loss_amount} ${report.loss_currency || ""}`
                        : "—"}
                    </div>
                  </div>
                  <div className="rounded-lg border p-3 sm:col-span-2">
                    <div className="text-xs text-muted-foreground">
                      Suspicious URL (defanged, non-clickable)
                    </div>
                    <code className="break-all font-mono text-xs">
                      {report.suspicious_url
                        ? defangDisplay(report.suspicious_url)
                        : "—"}
                    </code>
                  </div>
                  <div className="rounded-lg border p-3">
                    <div className="text-xs text-muted-foreground">
                      Suspect Account
                    </div>
                    <div className="font-mono text-xs">
                      {report.suspect_account || "—"}
                    </div>
                  </div>
                  <div className="rounded-lg border p-3">
                    <div className="text-xs text-muted-foreground">
                      Reporter Contact
                    </div>
                    <div className="text-xs">{report.contact || "—"}</div>
                  </div>
                </div>
              </CardContent>
            </Card>

            <Card>
              <CardHeader>
                <CardTitle className="text-sm">
                  Encrypted Evidence ({report.evidence.length})
                </CardTitle>
                <CardDescription>
                  Files are decrypted on demand and served with
                  Content-Disposition: attachment.
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-2">
                {report.evidence.length === 0 ? (
                  <p className="text-xs text-muted-foreground">
                    No files attached.
                  </p>
                ) : (
                  report.evidence.map((ev) => (
                    <div
                      key={ev.id}
                      className="flex flex-wrap items-center justify-between gap-2 rounded-lg border p-3"
                    >
                      <div className="min-w-0">
                        <div className="truncate text-sm font-medium">
                          {ev.filename}
                        </div>
                        <div className="text-xs text-muted-foreground">
                          {ev.mime} • {(ev.size / 1024).toFixed(1)} KB • AV:{" "}
                          {ev.av_status}
                        </div>
                        <div className="truncate font-mono text-[11px] text-muted-foreground">
                          SHA-256: {ev.sha256}
                        </div>
                      </div>
                      {canDownloadEvidence && (
                        <a
                          href={`/bff/admin/reports/${report.id}/evidence/${ev.id}`}
                          download={ev.filename}
                        >
                          <Button variant="outline" size="sm">
                            <Download className="size-3.5" /> Download
                          </Button>
                        </a>
                      )}
                    </div>
                  ))
                )}
              </CardContent>
            </Card>

            <Card>
              <CardHeader>
                <CardTitle className="text-sm">Status History</CardTitle>
              </CardHeader>
              <CardContent className="space-y-3">
                {report.history.map((h, i) => (
                  <div key={i} className="rounded-lg border p-3 text-xs space-y-1">
                    <div className="flex items-center justify-between">
                      <Badge variant="outline" className="capitalize">
                        {h.status.replace(/_/g, " ")}
                      </Badge>
                      <span className="text-muted-foreground">
                        {new Date(h.at).toLocaleString()}
                      </span>
                    </div>
                    {h.public_note && (
                      <p>
                        <span className="font-semibold">Public note:</span>{" "}
                        {h.public_note}
                      </p>
                    )}
                    {h.internal_note && (
                      <p className="text-muted-foreground">
                        <span className="font-semibold">Internal note:</span>{" "}
                        {h.internal_note}
                      </p>
                    )}
                  </div>
                ))}
              </CardContent>
            </Card>
          </div>

          <div className="space-y-6">
            {canManage && (
              <Card>
                <CardHeader>
                  <CardTitle className="text-sm">Update Status</CardTitle>
                </CardHeader>
                <CardContent>
                  <form onSubmit={handleStatusUpdate} className="space-y-3">
                    <div className="space-y-1">
                      <Label>Status</Label>
                      <NativeSelect
                        className="w-full"
                        value={nextStatus}
                        onChange={(e) => setNextStatus(e.target.value)}
                      >
                        {STATUSES.map((s) => (
                          <NativeSelectOption key={s} value={s}>
                            {s.replace(/_/g, " ")}
                          </NativeSelectOption>
                        ))}
                      </NativeSelect>
                    </div>
                    <div className="space-y-1">
                      <Label>Public Note (visible to reporter)</Label>
                      <Textarea
                        rows={2}
                        value={publicNote}
                        onChange={(e) => setPublicNote(e.target.value)}
                        placeholder="Optional status message for the citizen..."
                      />
                    </div>
                    <div className="space-y-1">
                      <Label>Internal Analyst Note</Label>
                      <Textarea
                        rows={3}
                        value={internalNote}
                        onChange={(e) => setInternalNote(e.target.value)}
                        placeholder="Internal triage findings..."
                      />
                    </div>
                    <Button
                      type="submit"
                      className="w-full"
                      disabled={savingStatus}
                    >
                      {savingStatus ? "Updating..." : "Save Status"}
                    </Button>
                  </form>
                </CardContent>
              </Card>
            )}

            {canRefer && (
              <Card>
                <CardHeader>
                  <CardTitle className="text-sm">
                    Refer Summary to Partner
                  </CardTitle>
                  <CardDescription>
                    Shares only a written summary (never raw evidence). Requires
                    reporter sharing consent and an active agreement.
                  </CardDescription>
                </CardHeader>
                <CardContent>
                  {!report.share_consent ? (
                    <p className="text-xs text-muted-foreground">
                      Disabled: the reporter did not consent to partner sharing.
                    </p>
                  ) : (
                    <form onSubmit={handleRefer} className="space-y-3">
                      <div className="space-y-1">
                        <Label>Partner Organization</Label>
                        {orgs.length > 0 ? (
                          <NativeSelect
                            className="w-full"
                            value={orgId}
                            onChange={(e) => setOrgId(e.target.value)}
                            required
                          >
                            <NativeSelectOption value="">
                              Select organization...
                            </NativeSelectOption>
                            {orgs.map((o) => (
                              <NativeSelectOption key={o.id} value={o.id}>
                                {o.name} ({o.agreement_reference})
                              </NativeSelectOption>
                            ))}
                          </NativeSelect>
                        ) : (
                          <input
                            className="w-full rounded-lg border border-input bg-transparent px-2.5 py-1.5 text-sm"
                            placeholder="Organization UUID"
                            value={orgId}
                            onChange={(e) => setOrgId(e.target.value)}
                            required
                          />
                        )}
                      </div>
                      <div className="space-y-1">
                        <Label>Redacted Summary (min 20 chars)</Label>
                        <Textarea
                          rows={4}
                          required
                          minLength={20}
                          value={refSummary}
                          onChange={(e) => setRefSummary(e.target.value)}
                          placeholder="Write a concise summary without unnecessary personal data..."
                        />
                      </div>
                      <Button
                        type="submit"
                        className="w-full"
                        disabled={savingRef || !orgId}
                      >
                        <Send className="size-3.5" />
                        {savingRef ? "Referring..." : "Create Referral"}
                      </Button>
                    </form>
                  )}
                </CardContent>
              </Card>
            )}
          </div>
        </div>
      ) : null}
    </AdminShell>
  );
}
