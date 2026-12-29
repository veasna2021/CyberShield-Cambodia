# API Reference — CyberShield Cambodia v1.0

Base path: `/api/v1` (Interactive OpenAPI docs in development: `http://localhost:18080/api/docs`).

## Response Envelopes

- **Success:** `{ "data": <payload>, "meta": { "page": 1, "page_size": 20, "total": 42 } | null }`
- **Error:** `{ "error": { "code": "<machine_code>", "message": "<human_message>", "details": [...], "request_id": "<hex>" } }`

## Authentication & Sessions (`/api/v1/auth/*`, `/api/v1/users/me`)

| Method & Path | Auth | Notes |
| --- | --- | --- |
| `POST /auth/register` | Public | Returns `202` identically whether or not email exists (anti-enumeration). Sends 6-digit email verification code. |
| `POST /auth/verify-email` | Public | Verifies 6-digit code and returns `{access_token, refresh_token, token_type, expires_in}`. |
| `POST /auth/login` | Public | Returns tokens or `401 mfa_required` if TOTP is enabled. |
| `POST /auth/social/{google\|apple}` | Public | Verifies provider ID token (blocked for staff accounts). |
| `POST /auth/refresh` | Public | Single-use rotation. Parallel reuse of a spent token revokes the entire session family; clients **must serialize** refreshes. |
| `POST /auth/logout` | Bearer | Revokes current session family (or all sessions with `?everywhere=true`). |
| `POST /auth/forgot-password` / `POST /auth/reset-password` | Public | 6-digit reset code flow; revokes all active sessions on reset. |
| `POST /auth/mfa/setup` / `POST /auth/mfa/enable` | Bearer | Generates Base32 TOTP secret & `otpauth://` URI; enabling issues a fresh MFA-verified token pair. |
| `GET / PATCH / DELETE /users/me` | Bearer | Profile read/update and permanent account deletion (`confirm: "DELETE"`). |

## Security Scanning (`/api/v1/scan/*`)

| Method & Path | Auth | Notes |
| --- | --- | --- |
| `GET /scan/options` | Public | Reports `ai_available`, `ai_external`, `ai_provider`, `max_upload_bytes` so clients ask consent before sending `allow_external_ai: true`. |
| `POST /scan/message` | Optional | Runs Khmer/English rules + embedded URL inspection + optional redacted AI (never lowers score). |
| `POST /scan/message/ocr` | Optional | Multipart `image` + `consent=true`. Extracts text via isolated Tesseract worker and deletes screenshot immediately. Users review text before analysis. |
| `POST /scan/url` | Optional | Passive URL analysis + threat list + reputation + RDAP. Unknown URLs return `risk_level: "unknown"` (never `"safe"`). |
| `POST /scan/qr` | Optional | Parses EMVCo/KHQR (CRC-16, tags, expiry), login QRs, dangerous schemes, app links, URLs, text. |
| `POST /scan/file/hash` | Optional | Privacy-first SHA-256 fingerprint lookup; file never leaves device. |
| `POST /scan/file` | Optional | Multipart `file` + `consent=true`. Returns `202` with `id` and guest `result_token`. Runs ClamAV + YARA + static inspection on isolated `file-worker`. |
| `GET /scan/results/{id}` | Owner or Guest | Guests supply header `X-Result-Token`. |
| `GET / DELETE /scan/history` | Bearer | Paginated user scan history and bulk clear. |

## Fraud Reports (`/api/v1/reports/*`)

- `POST /reports` (Optional auth): Multipart form with field `report` (JSON string matching `ReportIn`) and optional `files` (up to 5 PNG/JPEG/WebP/PDF files, ClamAV-scanned and encrypted at rest). Returns `tracking_id` and `tracking_secret`.
- `GET /reports` (Bearer): Lists the signed-in user's reports.
- `GET /reports/{tracking_id}` (Owner or Guest): Guests supply header `X-Tracking-Secret`.

## Public Threats, Advisories, Academy, Assistant & Emergency

- `GET /threats` — Active, public, defanged indicators.
- `GET /alerts`, `GET /alerts/{id}` — Published bilingual security advisories.
- `GET /notifications`, `POST /notifications/read`, `GET/PUT /notifications/preferences`, `POST /devices/register`.
- `GET /courses`, `GET /courses/{id}`, `POST /lessons/{id}/complete`, `POST /quizzes/submit`, `GET /academy/me`, `GET /certificates/{serial}`, `GET /tips/today`.
- `POST /assistant/chat` — Ephemeral bilingual assistant (not stored on server; requires consent for external AI).
- `GET /emergency/contacts` — Strictly verified contacts (`verified_at` and `source_url` non-null).
- `GET /emergency/guides` — 8 bilingual step-by-step emergency response guides.

## Admin & Partner Organization APIs

- **Admin (`/api/v1/admin/*`):** Requires both the matching RBAC permission (`stats.read`, `users.read`, `users.manage`, `reports.read`, `reports.manage`, `evidence.read`, `referrals.manage`, `threats.read`, `threats.manage`, `feeds.manage`, `rules.manage`, `alerts.write`, `alerts.publish`, `courses.manage`, `contacts.manage`, `ai.manage`, `orgs.manage`, `audit.read`, `system.read`, `settings.manage`) **and** an MFA-authenticated session. Accessed by the Admin web UI exclusively through Next.js `/bff/admin/*`.
- **Organizations (`/api/v1/organizations/*`):** Strictly tenant-isolated via `OrgContext` (non-members receive `404` to prevent tenant enumeration; requires MFA).
