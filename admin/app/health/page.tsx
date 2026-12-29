"use client";

import * as React from "react";
import { CheckCircle2, RefreshCw, XCircle } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { HealthData } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";

export default function HealthPage() {
  const [data, setData] = React.useState<HealthData | null>(null);
  const [loading, setLoading] = React.useState(true);

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<HealthData>("/bff/admin/health");
      setData(res.data);
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : "Failed to load system health",
      );
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  return (
    <AdminShell
      title="System Health"
      description="Live probes of core services, isolated file workers, ClamAV, and optional integrations"
      permission="system.read"
      actions={
        <Button variant="outline" size="sm" onClick={load} disabled={loading}>
          <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          Re-check
        </Button>
      }
    >
      {data && (
        <div className="space-y-6">
          <div className="flex flex-wrap items-center gap-3">
            <Badge variant="outline">Version {data.version}</Badge>
            <Badge variant="secondary" className="capitalize">
              Environment: {data.environment}
            </Badge>
          </div>

          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
            {Object.entries(data.checks).map(([name, status]) => {
              const ok = status === "ok";
              return (
                <Card key={name}>
                  <CardHeader className="pb-2">
                    <CardTitle className="flex items-center justify-between text-sm capitalize">
                      <span>{name}</span>
                      {ok ? (
                        <CheckCircle2 className="size-4 text-green-600" />
                      ) : (
                        <XCircle className="size-4 text-destructive" />
                      )}
                    </CardTitle>
                  </CardHeader>
                  <CardContent>
                    <Badge variant={ok ? "default" : "destructive"}>
                      {status}
                    </Badge>
                  </CardContent>
                </Card>
              );
            })}
          </div>

          <Card>
            <CardHeader>
              <CardTitle className="text-sm">External Integrations</CardTitle>
              <CardDescription>
                Shows whether server credentials are configured in the runtime
                environment.
              </CardDescription>
            </CardHeader>
            <CardContent className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
              {Object.entries(data.integrations).map(([key, configured]) => (
                <div
                  key={key}
                  className="flex items-center justify-between rounded-lg border p-3 text-sm"
                >
                  <span className="capitalize">{key.replace(/_/g, " ")}</span>
                  <Badge variant={configured ? "default" : "secondary"}>
                    {configured ? "Configured" : "Not Set"}
                  </Badge>
                </div>
              ))}
            </CardContent>
          </Card>
        </div>
      )}
    </AdminShell>
  );
}
