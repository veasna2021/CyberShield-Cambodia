"use client";

import * as React from "react";
import { Pencil, Plus, RefreshCw, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { AdminShell } from "@/components/admin-shell";
import { bffFetch } from "@/lib/client";
import { useEffectLoad } from "@/lib/use-effect-load";
import type { CourseRow, LessonRow, QuestionRow } from "@/lib/types";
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
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Textarea } from "@/components/ui/textarea";

export default function CoursesPage() {
  const [courses, setCourses] = React.useState<CourseRow[]>([]);
  const [selectedId, setSelectedId] = React.useState<string | null>(null);
  const [loading, setLoading] = React.useState(true);

  // Course modal
  const [courseDialog, setCourseDialog] = React.useState(false);
  const [editCourseId, setEditCourseId] = React.useState<string | null>(null);
  const [cForm, setCForm] = React.useState({
    title_en: "",
    title_km: "",
    summary_en: "",
    summary_km: "",
    published: true,
    position: 100,
  });

  // Lesson modal
  const [lessonDialog, setLessonDialog] = React.useState(false);
  const [editLessonId, setEditLessonId] = React.useState<string | null>(null);
  const [lForm, setLForm] = React.useState({
    title_en: "",
    title_km: "",
    body_en: "",
    body_km: "",
    video_url: "",
    position: 100,
  });

  // Question modal
  const [qDialog, setQDialog] = React.useState(false);
  const [editQId, setEditQId] = React.useState<string | null>(null);
  const [qForm, setQForm] = React.useState({
    prompt_en: "",
    prompt_km: "",
    choicesJson: JSON.stringify(
      [
        { en: "Option A", km: "ជម្រើស ក" },
        { en: "Option B", km: "ជម្រើស ខ" },
      ],
      null,
      2,
    ),
    correct_index: 0,
    explanation_en: "",
    explanation_km: "",
    position: 100,
  });

  const load = React.useCallback(async () => {
    setLoading(true);
    try {
      const res = await bffFetch<CourseRow[]>("/bff/admin/courses");
      setCourses(res.data);
      setSelectedId((prev) => prev || res.data[0]?.id || null);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Failed to load courses");
    } finally {
      setLoading(false);
    }
  }, []);

  useEffectLoad(load);

  const active = courses.find((c) => c.id === selectedId) || courses[0] || null;

  function openNewCourse() {
    setEditCourseId(null);
    setCForm({
      title_en: "",
      title_km: "",
      summary_en: "",
      summary_km: "",
      published: true,
      position: (courses.length + 1) * 10,
    });
    setCourseDialog(true);
  }

  function openEditCourse(c: CourseRow) {
    setEditCourseId(c.id);
    setCForm({
      title_en: c.title_en,
      title_km: c.title_km,
      summary_en: c.summary_en,
      summary_km: c.summary_km,
      published: c.published,
      position: c.position,
    });
    setCourseDialog(true);
  }

  async function saveCourse(e: React.FormEvent) {
    e.preventDefault();
    try {
      if (editCourseId) {
        await bffFetch(`/bff/admin/courses/${editCourseId}`, {
          method: "PUT",
          body: JSON.stringify(cForm),
        });
        toast.success("Course updated");
      } else {
        const res = await bffFetch<CourseRow>("/bff/admin/courses", {
          method: "POST",
          body: JSON.stringify(cForm),
        });
        setSelectedId(res.data.id);
        toast.success("Course created");
      }
      setCourseDialog(false);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Save failed");
    }
  }

  function openLesson(lesson?: LessonRow) {
    setEditLessonId(lesson?.id || null);
    setLForm({
      title_en: lesson?.title_en || "",
      title_km: lesson?.title_km || "",
      body_en: lesson?.body_en || "",
      body_km: lesson?.body_km || "",
      video_url: lesson?.video_url || "",
      position: lesson?.position ?? ((active?.lessons.length || 0) + 1) * 10,
    });
    setLessonDialog(true);
  }

  async function saveLesson(e: React.FormEvent) {
    e.preventDefault();
    if (!active) return;
    const payload = {
      ...lForm,
      video_url: lForm.video_url.trim() || null,
      position: Number(lForm.position),
    };
    try {
      if (editLessonId) {
        await bffFetch(`/bff/admin/lessons/${editLessonId}`, {
          method: "PUT",
          body: JSON.stringify(payload),
        });
      } else {
        await bffFetch(`/bff/admin/courses/${active.id}/lessons`, {
          method: "POST",
          body: JSON.stringify(payload),
        });
      }
      toast.success("Lesson saved");
      setLessonDialog(false);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Save failed");
    }
  }

  function openQuestion(q?: QuestionRow) {
    setEditQId(q?.id || null);
    setQForm({
      prompt_en: q?.prompt_en || "",
      prompt_km: q?.prompt_km || "",
      choicesJson: JSON.stringify(
        q?.choices || [
          { en: "Choice 1", km: "ជម្រើស ១" },
          { en: "Choice 2", km: "ជម្រើស ២" },
        ],
        null,
        2,
      ),
      correct_index: q?.correct_index ?? 0,
      explanation_en: q?.explanation_en || "",
      explanation_km: q?.explanation_km || "",
      position: q?.position ?? ((active?.questions.length || 0) + 1) * 10,
    });
    setQDialog(true);
  }

  async function saveQuestion(e: React.FormEvent) {
    e.preventDefault();
    if (!active) return;
    let choices: Array<{ en: string; km: string }>;
    try {
      choices = JSON.parse(qForm.choicesJson) as Array<{ en: string; km: string }>;
    } catch {
      toast.error("Choices must be valid JSON");
      return;
    }
    const payload = {
      kind: "choice",
      prompt_en: qForm.prompt_en,
      prompt_km: qForm.prompt_km,
      choices,
      correct_index: Number(qForm.correct_index),
      explanation_en: qForm.explanation_en,
      explanation_km: qForm.explanation_km,
      position: Number(qForm.position),
    };
    try {
      if (editQId) {
        await bffFetch(`/bff/admin/questions/${editQId}`, {
          method: "PUT",
          body: JSON.stringify(payload),
        });
      } else {
        await bffFetch(`/bff/admin/courses/${active.id}/questions`, {
          method: "POST",
          body: JSON.stringify(payload),
        });
      }
      toast.success("Question saved");
      setQDialog(false);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Save failed");
    }
  }

  async function deleteItem(kind: "lessons" | "questions", id: string) {
    try {
      await bffFetch(`/bff/admin/${kind}/${id}`, { method: "DELETE" });
      toast.success("Item deleted");
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : "Delete failed");
    }
  }

  return (
    <AdminShell
      title="Academy Courses & Quizzes"
      description="Manage bilingual security literacy courses, lessons, and quiz assessments"
      permission="courses.manage"
      actions={
        <div className="flex gap-2">
          <Button size="sm" onClick={openNewCourse}>
            <Plus className="size-3.5" /> New Course
          </Button>
          <Button variant="outline" size="sm" onClick={load} disabled={loading}>
            <RefreshCw className={`size-3.5 ${loading ? "animate-spin" : ""}`} />
          </Button>
        </div>
      }
    >
      <div className="grid gap-6 lg:grid-cols-3">
        <Card className="lg:col-span-1">
          <CardHeader>
            <CardTitle className="text-sm">Courses ({courses.length})</CardTitle>
          </CardHeader>
          <CardContent className="space-y-1.5 max-h-[70vh] overflow-y-auto">
            {courses.map((c) => (
              <button
                key={c.id}
                type="button"
                onClick={() => setSelectedId(c.id)}
                className={`w-full rounded-lg border p-2.5 text-left transition-colors ${
                  active?.id === c.id
                    ? "border-primary bg-primary/5"
                    : "hover:bg-muted/50"
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="truncate text-sm font-medium">
                    {c.title_en}
                  </span>
                  <Badge variant={c.published ? "default" : "secondary"}>
                    {c.published ? "Live" : "Hidden"}
                  </Badge>
                </div>
                <div className="truncate text-xs text-muted-foreground">
                  {c.title_km}
                </div>
                <div className="mt-1 text-[11px] text-muted-foreground">
                  {c.lessons.length} lessons • {c.questions.length} quiz questions
                </div>
              </button>
            ))}
          </CardContent>
        </Card>

        <Card className="lg:col-span-2">
          {active ? (
            <>
              <CardHeader className="flex flex-row items-start justify-between gap-2">
                <div>
                  <CardTitle className="text-base">{active.title_en}</CardTitle>
                  <CardDescription>{active.title_km}</CardDescription>
                </div>
                <Button
                  variant="outline"
                  size="sm"
                  onClick={() => openEditCourse(active)}
                >
                  <Pencil className="size-3.5" /> Edit Course
                </Button>
              </CardHeader>
              <CardContent>
                <Tabs defaultValue="lessons">
                  <TabsList>
                    <TabsTrigger value="lessons">
                      Lessons ({active.lessons.length})
                    </TabsTrigger>
                    <TabsTrigger value="questions">
                      Quiz Questions ({active.questions.length})
                    </TabsTrigger>
                  </TabsList>

                  <TabsContent value="lessons" className="mt-4 space-y-3">
                    <div className="flex justify-end">
                      <Button size="sm" onClick={() => openLesson()}>
                        <Plus className="size-3.5" /> Add Lesson
                      </Button>
                    </div>
                    {active.lessons.map((l) => (
                      <div
                        key={l.id}
                        className="flex items-start justify-between gap-3 rounded-lg border p-3"
                      >
                        <div className="min-w-0">
                          <div className="font-medium text-sm">{l.title_en}</div>
                          <div className="text-xs text-muted-foreground">
                            {l.title_km}
                          </div>
                          {l.video_url && (
                            <div className="mt-1 truncate text-[11px] text-primary">
                              Video: {l.video_url}
                            </div>
                          )}
                        </div>
                        <div className="flex shrink-0 gap-1">
                          <Button
                            variant="ghost"
                            size="icon-sm"
                            onClick={() => openLesson(l)}
                          >
                            <Pencil className="size-3.5" />
                          </Button>
                          <Button
                            variant="ghost"
                            size="icon-sm"
                            onClick={() => void deleteItem("lessons", l.id)}
                          >
                            <Trash2 className="size-3.5 text-destructive" />
                          </Button>
                        </div>
                      </div>
                    ))}
                  </TabsContent>

                  <TabsContent value="questions" className="mt-4 space-y-3">
                    <div className="flex justify-end">
                      <Button size="sm" onClick={() => openQuestion()}>
                        <Plus className="size-3.5" /> Add Question
                      </Button>
                    </div>
                    {active.questions.map((q, idx) => (
                      <div
                        key={q.id}
                        className="flex items-start justify-between gap-3 rounded-lg border p-3"
                      >
                        <div className="min-w-0 space-y-1">
                          <div className="text-sm font-medium">
                            Q{idx + 1}: {q.prompt_en}
                          </div>
                          <div className="text-xs text-muted-foreground">
                            {q.prompt_km}
                          </div>
                          <div className="text-[11px] text-muted-foreground">
                            {q.choices.length} choices • Correct index:{" "}
                            {q.correct_index}
                          </div>
                        </div>
                        <div className="flex shrink-0 gap-1">
                          <Button
                            variant="ghost"
                            size="icon-sm"
                            onClick={() => openQuestion(q)}
                          >
                            <Pencil className="size-3.5" />
                          </Button>
                          <Button
                            variant="ghost"
                            size="icon-sm"
                            onClick={() => void deleteItem("questions", q.id)}
                          >
                            <Trash2 className="size-3.5 text-destructive" />
                          </Button>
                        </div>
                      </div>
                    ))}
                  </TabsContent>
                </Tabs>
              </CardContent>
            </>
          ) : (
            <CardContent className="p-8 text-center text-sm text-muted-foreground">
              Select a course to manage lessons and quizzes.
            </CardContent>
          )}
        </Card>
      </div>

      {/* Course Dialog */}
      <Dialog open={courseDialog} onOpenChange={setCourseDialog}>
        <DialogContent className="sm:max-w-lg">
          <DialogHeader>
            <DialogTitle>
              {editCourseId ? "Edit Course" : "Create Course"}
            </DialogTitle>
          </DialogHeader>
          <form onSubmit={saveCourse} className="space-y-3">
            <div className="space-y-1">
              <Label>Title (EN)</Label>
              <Input
                required
                value={cForm.title_en}
                onChange={(e) => setCForm({ ...cForm, title_en: e.target.value })}
              />
            </div>
            <div className="space-y-1">
              <Label>Title (KM)</Label>
              <Input
                required
                value={cForm.title_km}
                onChange={(e) => setCForm({ ...cForm, title_km: e.target.value })}
              />
            </div>
            <div className="space-y-1">
              <Label>Summary (EN)</Label>
              <Textarea
                rows={2}
                value={cForm.summary_en}
                onChange={(e) =>
                  setCForm({ ...cForm, summary_en: e.target.value })
                }
              />
            </div>
            <div className="space-y-1">
              <Label>Summary (KM)</Label>
              <Textarea
                rows={2}
                value={cForm.summary_km}
                onChange={(e) =>
                  setCForm({ ...cForm, summary_km: e.target.value })
                }
              />
            </div>
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Switch
                  checked={cForm.published}
                  onCheckedChange={(v) => setCForm({ ...cForm, published: v })}
                />
                <Label className="text-xs">Published</Label>
              </div>
              <div className="flex items-center gap-2">
                <Label className="text-xs">Order</Label>
                <Input
                  type="number"
                  className="w-20"
                  value={cForm.position}
                  onChange={(e) =>
                    setCForm({ ...cForm, position: Number(e.target.value) })
                  }
                />
              </div>
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setCourseDialog(false)}
              >
                Cancel
              </Button>
              <Button type="submit">Save</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Lesson Dialog */}
      <Dialog open={lessonDialog} onOpenChange={setLessonDialog}>
        <DialogContent className="sm:max-w-2xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>
              {editLessonId ? "Edit Lesson" : "Add Lesson"}
            </DialogTitle>
          </DialogHeader>
          <form onSubmit={saveLesson} className="space-y-3">
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Title (EN)</Label>
                <Input
                  required
                  value={lForm.title_en}
                  onChange={(e) =>
                    setLForm({ ...lForm, title_en: e.target.value })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Title (KM)</Label>
                <Input
                  required
                  value={lForm.title_km}
                  onChange={(e) =>
                    setLForm({ ...lForm, title_km: e.target.value })
                  }
                />
              </div>
            </div>
            <div className="space-y-1">
              <Label>Body (EN)</Label>
              <Textarea
                required
                minLength={10}
                rows={4}
                value={lForm.body_en}
                onChange={(e) => setLForm({ ...lForm, body_en: e.target.value })}
              />
            </div>
            <div className="space-y-1">
              <Label>Body (KM)</Label>
              <Textarea
                required
                minLength={10}
                rows={4}
                value={lForm.body_km}
                onChange={(e) => setLForm({ ...lForm, body_km: e.target.value })}
              />
            </div>
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Optional Video URL</Label>
                <Input
                  type="url"
                  value={lForm.video_url}
                  onChange={(e) =>
                    setLForm({ ...lForm, video_url: e.target.value })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Position</Label>
                <Input
                  type="number"
                  value={lForm.position}
                  onChange={(e) =>
                    setLForm({ ...lForm, position: Number(e.target.value) })
                  }
                />
              </div>
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setLessonDialog(false)}
              >
                Cancel
              </Button>
              <Button type="submit">Save Lesson</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>

      {/* Question Dialog */}
      <Dialog open={qDialog} onOpenChange={setQDialog}>
        <DialogContent className="sm:max-w-2xl max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>
              {editQId ? "Edit Quiz Question" : "Add Quiz Question"}
            </DialogTitle>
          </DialogHeader>
          <form onSubmit={saveQuestion} className="space-y-3">
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Prompt (EN)</Label>
                <Textarea
                  required
                  rows={2}
                  value={qForm.prompt_en}
                  onChange={(e) =>
                    setQForm({ ...qForm, prompt_en: e.target.value })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Prompt (KM)</Label>
                <Textarea
                  required
                  rows={2}
                  value={qForm.prompt_km}
                  onChange={(e) =>
                    setQForm({ ...qForm, prompt_km: e.target.value })
                  }
                />
              </div>
            </div>
            <div className="space-y-1">
              <Label>Choices (JSON array of {"{en, km}"})</Label>
              <Textarea
                rows={5}
                className="font-mono text-xs"
                value={qForm.choicesJson}
                onChange={(e) =>
                  setQForm({ ...qForm, choicesJson: e.target.value })
                }
              />
            </div>
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Correct Choice Index (0-based)</Label>
                <Input
                  type="number"
                  min={0}
                  max={5}
                  value={qForm.correct_index}
                  onChange={(e) =>
                    setQForm({
                      ...qForm,
                      correct_index: Number(e.target.value),
                    })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Position</Label>
                <Input
                  type="number"
                  value={qForm.position}
                  onChange={(e) =>
                    setQForm({ ...qForm, position: Number(e.target.value) })
                  }
                />
              </div>
            </div>
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Explanation (EN)</Label>
                <Textarea
                  rows={2}
                  value={qForm.explanation_en}
                  onChange={(e) =>
                    setQForm({ ...qForm, explanation_en: e.target.value })
                  }
                />
              </div>
              <div className="space-y-1">
                <Label>Explanation (KM)</Label>
                <Textarea
                  rows={2}
                  value={qForm.explanation_km}
                  onChange={(e) =>
                    setQForm({ ...qForm, explanation_km: e.target.value })
                  }
                />
              </div>
            </div>
            <DialogFooter>
              <Button
                type="button"
                variant="outline"
                onClick={() => setQDialog(false)}
              >
                Cancel
              </Button>
              <Button type="submit">Save Question</Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </AdminShell>
  );
}
