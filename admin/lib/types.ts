export interface Text2 {
  en: string;
  km: string;
}

export interface ApiMeta {
  page?: number;
  page_size?: number;
  total?: number;
  unread?: number;
}

export interface ApiEnvelope<T> {
  data: T;
  meta?: ApiMeta | null;
}

export interface AdminUser {
  id: string;
  email: string;
  display_name: string;
  locale: "km" | "en";
  xp: number;
  mfa_enabled: boolean;
  has_password: boolean;
  roles: string[];
  permissions: string[];
  created_at: string;
}

export interface StatsData {
  totals: {
    scans_30d: number;
    monthly_active_users: number;
    users: number;
    reports_open: number;
    active_indicators: number;
    certificates: number;
    learners: number;
  };
  daily_scans: Array<{
    date: string;
    message?: number;
    url?: number;
    qr?: number;
    file?: number;
  }>;
  scam_categories: Array<{ category: string; count: number }>;
  risk_levels: Array<{ level: string; count: number }>;
  report_status: Array<{ status: string; count: number }>;
  provinces: Array<{ province: string; count: number }>;
  provinces_suppressed: number;
  minimum_group: number;
}

export interface HealthData {
  checks: Record<string, string>;
  version: string;
  environment: string;
  integrations: Record<string, boolean>;
}

export interface UsageItem {
  provider: string;
  calls_today: number;
  daily_quota: number;
}

export interface AuditEntry {
  id: string;
  at: string;
  action: string;
  actor: string | null;
  target_type: string | null;
  target_id: string | null;
  detail: Record<string, unknown>;
}

export interface RoleItem {
  name: string;
  description: string;
  permissions: string[];
}

export interface UserRow {
  id: string;
  email: string;
  display_name: string;
  is_active: boolean;
  roles: string[];
  mfa_enabled: boolean;
  verified: boolean;
  last_active_at: string | null;
  created_at: string;
}

export interface ReportRow {
  id: string;
  tracking_id: string;
  category: string;
  status: string;
  platform: string | null;
  province: string | null;
  loss_amount: string | null;
  loss_currency: string | null;
  evidence_count: number;
  share_consent: boolean;
  created_at: string;
  updated_at: string;
}

export interface ReportDetail extends ReportRow {
  description: string;
  incident_date: string | null;
  suspicious_url: string | null;
  suspect_account: string | null;
  contact: string | null;
  anonymous: boolean;
  evidence: Array<{
    id: string;
    filename: string;
    size: number;
    mime: string;
    sha256: string;
    av_status: string;
  }>;
  history: Array<{
    status: string;
    public_note: string | null;
    internal_note: string | null;
    at: string;
  }>;
}

export interface IndicatorRow {
  id: string;
  type: string;
  value: string;
  severity: string;
  confidence: number;
  malware: string | null;
  description: string;
  tags: string[];
  is_public: boolean;
  revoked: boolean;
  sources: string[];
  first_seen: string;
  last_seen: string;
  expires_at: string | null;
}

export interface FeedRow {
  id: string;
  slug: string;
  name: string;
  homepage: string | null;
  license_note: string | null;
  enabled: boolean;
  public_display: boolean;
  interval_minutes: number;
  last_sync_at: string | null;
  last_status: string | null;
  last_error: string | null;
  last_count: number;
  automatic: boolean;
}

export interface RuleRow {
  id: string;
  code: string;
  category: string;
  weight: number;
  enabled: boolean;
  groups: string[][];
  negation: string | null;
  title: Text2;
}

export interface AdvisoryRow {
  id: string;
  category: string;
  severity: string;
  status: "draft" | "published" | "archived";
  verification: "verified" | "unverified";
  title_en: string;
  title_km: string;
  summary_en: string;
  summary_km: string;
  source_name: string | null;
  source_url: string | null;
  created_at: string;
  published_at: string | null;
}

export interface ContactRow {
  id: string;
  kind: "bank" | "cyber" | "police";
  name_en: string;
  name_km: string;
  phones: string[];
  email: string | null;
  website: string | null;
  source_url: string | null;
  position: number;
  verified_at: string | null;
}

export interface LessonRow {
  id: string;
  title_en: string;
  title_km: string;
  body_en: string;
  body_km: string;
  video_url: string | null;
  position: number;
}

export interface QuestionRow {
  id: string;
  kind: "choice" | "simulation";
  prompt_en: string;
  prompt_km: string;
  choices: Text2[];
  correct_index: number;
  explanation_en: string;
  explanation_km: string;
  position: number;
}

export interface CourseRow {
  id: string;
  slug: string;
  title_en: string;
  title_km: string;
  summary_en: string;
  summary_km: string;
  published: boolean;
  position: number;
  moodle_course_id: number | null;
  lessons: LessonRow[];
  quiz_id: string | null;
  questions: QuestionRow[];
}

export interface AiProviderRow {
  id: string;
  slug: string;
  enabled: boolean;
  priority: number;
  model: string;
  key_configured: boolean;
  active: boolean;
}

export interface RetentionSettings {
  scan_days: number;
  guest_scan_days: number;
  audit_days: number;
  indicator_expired_days: number;
}

export interface OrganizationRow {
  id: string;
  name: string;
  kind: string;
  is_active: boolean;
  agreement_reference: string | null;
  members: number;
}
