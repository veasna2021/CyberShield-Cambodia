"use client";

import * as React from "react";
import { FlaskConical, Pencil, RefreshCw } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { RuleRow } from "@/lib/types";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import {
  Dialog,
  DialogContent,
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
import { Textarea } from "@/components/ui/textarea";

interface TestResult {
  score: number;
  hits: Array<{ code: string; weight: number; evidence: string | null }>;
}

export default function RulesPage() {
  const [rules, setRules] = React.useState<RuleRow[]>([]);
  const [loading, setLoading] = React.useState(true);

  const [sampleText, setSampleText] = React.useState("");
  const [testing, setTesting] = React.useState(false);
  const [testResult, setTestResult] = React.useState<TestResult | null>(null);

  const [editing, setEditing] = React.useState<RuleRow | null>(null);
  const [editWeight, setEditWeight] = React.useState(20);
  const [editEnabled, setEditEnabled] = React.useState(true);
  const [editGroupsJson, setEditGroupsJson] = React.useState("[]");
  const [editNegation, setEditNegation] = React.useState("");

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<RuleRow[]>("/bff/admin/rules");
      setRules(res.data);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load rules");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  async function runTester(e: React.FormEvent) {
    e.preventDefault();
    if (!sampleText.trim()) return;
    setTesting(true);
    try {
      const res = await bffFetch<TestResult>("/bff/admin/rules/test", {
        method: "POST",
        body: JSON.stringify({ text: sampleText }),
      });
      setTestResult(res.data);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Rule test failed");
    } finally {
      setTesting(false);
    }
  }

  function openEdit(r: RuleRow) {
    setEditing(r);
    setEditWeight(r.weight);
    setEditEnabled(r.enabled);
    setEditGroupsJson(JSON.stringify(r.groups, null, 2));
    setEditNegation(r.negation || "");
  }

  async function saveRule(e: React.FormEvent) {
    e.preventDefault();
    if (!editing) return;
    let parsedGroups: string[][];
    try {
      parsedGroups = JSON.parse(editGroupsJson) as string[][];
    } catch {
      toast.error("Pattern groups must be valid JSON (array of string arrays)");
      return;
    }
    try {
      await bffFetch(`/bff/admin/rules/${editing.id}`, {
        method: "PATCH",
        body: JSON.stringify({
          weight: Number(editWeight),
          enabled: editEnabled,
          groups: parsedGroups,
          negation: editNegation,
        }),
      });
      toast.success(`Rule ${editing.code} updated`);
      setEditing(null);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to save rule");
    }
  }

  async function quickToggle(r: RuleRow, enabled: boolean) {
    try {
      await bffFetch(`/bff/admin/rules/${r.id}`, {
        method: "PATCH",
        body: JSON.stringify({ enabled }),
      });
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Toggle failed");
    }
  }

  return (
    <AdminShell
      title="Detection Rules & Tester"
      description="Tune Khmer/English scam heuristic rules and validate regex patterns safely"
      permission="rules.manage"
      actions={
        <Button variant="outline" size="sm" onClick={load} disabled={loading}>
          <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          Refresh
        </Button>
      }
    >
      <div className="space-y-6">
        <Card>
          <CardHeader>
            <CardTitle className="flex items-center gap-2 text-sm">
              <FlaskConical className="size-4" /> Live Rule Tester
            </CardTitle>
            <CardDescription>
              Test any Khmer or English message against the active detection
              rules without storing a scan record.
            </CardDescription>
          </CardHeader>
          <CardContent className="space-y-4">
            <form onSubmit={runTester} className="space-y-3">
              <Textarea
                rows={3}
                value={sampleText}
                onChange={(e) => setSampleText(e.target.value)}
                placeholder="Paste a synthetic Khmer or English scam message to test..."
              />
              <Button type="submit" size="sm" disabled={testing || !sampleText.trim()}>
                {testing ? "Testing..." : "Run Rule Test"}
              </Button>
            </form>
            {testResult && (
              <div className="rounded-lg border bg-muted/30 p-3 space-y-2">
                <div className="flex items-center justify-between text-sm">
                  <span className="font-medium">Heuristic Score</span>
                  <Badge
                    variant={
                      testResult.score >= 60
                        ? "destructive"
                        : testResult.score >= 30
                          ? "secondary"
                          : "outline"
                    }
                  >
                    {testResult.score} / 100
                  </Badge>
                </div>
                {testResult.hits.length === 0 ? (
                  <p className="text-xs text-muted-foreground">
                    No rules matched this text.
                  </p>
                ) : (
                  <div className="space-y-1.5">
                    {testResult.hits.map((h) => (
                      <div
                        key={h.code}
                        className="flex flex-wrap items-center justify-between gap-2 rounded border bg-background px-2.5 py-1.5 text-xs"
                      >
                        <span className="font-mono font-medium">{h.code}</span>
                        <span className="text-muted-foreground">
                          {h.evidence || "matched"}
                        </span>
                        <Badge variant="outline">+{h.weight}</Badge>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            )}
          </CardContent>
        </Card>

        <Card>
          <CardContent className="pt-4">
            <div className="overflow-x-auto">
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Code</TableHead>
                    <TableHead>Title (EN / KM)</TableHead>
                    <TableHead>Category</TableHead>
                    <TableHead>Weight</TableHead>
                    <TableHead>Enabled</TableHead>
                    <TableHead className="text-right">Edit</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {rules.map((r) => (
                    <TableRow key={r.id}>
                      <TableCell className="font-mono text-xs font-medium">
                        {r.code}
                      </TableCell>
                      <TableCell className="text-xs">
                        <div>{r.title.en}</div>
                        <div className="text-muted-foreground">{r.title.km}</div>
                      </TableCell>
                      <TableCell>
                        <Badge variant="outline">{r.category}</Badge>
                      </TableCell>
                      <TableCell className="font-mono text-xs">
                        {r.weight}
                      </TableCell>
                      <TableCell>
                        <Switch
                          checked={r.enabled}
                          onCheckedChange={(v) => void quickToggle(r, v)}
                        />
                      </TableCell>
                      <TableCell className="text-right">
                        <Button
                          variant="ghost"
                          size="icon-sm"
                          onClick={() => openEdit(r)}
                        >
                          <Pencil className="size-3.5" />
                        </Button>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </div>
          </CardContent>
        </Card>
      </div>

      <Dialog open={Boolean(editing)} onOpenChange={(o) => !o && setEditing(null)}>
        <DialogContent className="sm:max-w-xl">
          <DialogHeader>
            <DialogTitle>Edit Rule: {editing?.code}</DialogTitle>
          </DialogHeader>
          <form onSubmit={saveRule} className="space-y-3">
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label>Weight (0-100)</Label>
                <Input
                  type="number"
                  min={0}
                  max={100}
                  value={editWeight}
                  onChange={(e) => setEditWeight(Number(e.target.value))}
                />
              </div>
              <div className="flex items-end gap-2 pb-1">
                <Switch checked={editEnabled} onCheckedChange={setEditEnabled} />
                <Label className="text-xs">Enabled</Label>
              </div>
            </div>
            <div className="space-y-1">
              <Label>Pattern Groups (JSON array of regex arrays)</Label>
              <Textarea
                rows={7}
                className="font-mono text-xs"
                value={editGroupsJson}
                onChange={(e) => setEditGroupsJson(e.target.value)}
              />
            </div>
            <div className="space-y-1">
              <Label>Negation Regex (optional)</Label>
              <Input
                className="font-mono text-xs"
                value={editNegation}
                onChange={(e) => setEditNegation(e.target.value)}
                placeholder="Regex that suppresses a false positive..."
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
              <Button type="submit">Save Rule</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AdminShell>
  );
}
