# Changelog

All notable changes to CyberShield Cambodia are documented in this file.

## [1.0.0] - 2026-12-29

### Added
- **Backend (`backend/`, `shared/`):**
  - FastAPI REST API (`/api/v1`) with 43 PostgreSQL tables (Alembic migration `0001_initial_schema.py`), append-only audit log trigger, Redis rate limiting, and Celery workers (`default` + network-isolated `isolated` file worker).
  - Single-source bilingual detection data (`shared/security_data.json`) powering both backend and mobile offline analysis.
  - Scam message rules (Khmer + English with zero-width character normalization), passive URL analyzer with homoglyph/brand detection, EMVCo/KHQR TLV + CRC-16 parser, ClamAV + YARA + APK/Office/PDF/archive static inspection, and hash-only file scanning.
  - Encrypted citizen fraud report submission and tracking (`X-Tracking-Secret`), partner organization tenant-isolated referral portal, public defanged threat feed, security advisories, push/notification preferences, 12 bilingual academy courses with quizzes and verifiable certificates, ephemeral AI assistant, and verified emergency contacts + 8 guides.
  - Adapters for Anthropic, Gemini, OpenAI, Ollama, VirusTotal, Google Safe Browsing, URLhaus, ThreatFox, PhishTank, AbuseIPDB, RDAP, CISA KEV, NVD, OpenPhish, OTX, MISP, FCM, SMTP, and Moodle.
- **Admin Operations Console (`admin/`):**
  - Next.js 16.5.3 App Router console with `/bff/*` server proxy, `HttpOnly; SameSite=Strict` cookies, single-flight refresh serialization, strict `Origin` checks on writes, and per-request nonce-based CSP (`proxy.ts`).
  - Complete permission-gated pages: Login with mandatory TOTP MFA enrolment, Operations Overview with Recharts visualizations and k-anonymity province suppression, Users & Roles, Fraud Reports & decrypted Evidence download + partner Referrals, Threat Indicators with STIX 2.1 / CSV export, Threat Feeds, Detection Rules with live tester, Security Alerts workflow (draft -> publish -> archive), Courses & Quizzes editor, Emergency Contacts verification workflow, AI Providers, Organizations, API Usage, System Health, Append-Only Audit Log, and Data Retention Policy.
  - Standalone non-root read-only Docker image (`cybershield/admin:1.0.0`) and Node 24 security unit test suite.
- **Citizen Mobile App (`mobile/`):**
  - Flutter 3.44 / Dart 3.12 application (`kh.cybershield.app`) with Khmer default + English localization, Light/Dark/System themes, bundled Noto Sans Khmer + Noto Sans fonts, Riverpod, GoRouter, Dio with serialized refresh lock, Freezed models, Secure Storage, and SQLite offline cache.
  - Pure-Dart offline engine consuming `shared/security_data.json` via local package `cybershield_shared` (zero duplication) with 51 parity unit tests matching `backend/app/tests/test_engines.py`.
  - Five tabs covering Home, Scan (Message + OCR review, URL, Camera/Manual QR/KHQR, Hash-only & Full File upload with consent), Threats & Fraud Reporting/Tracking, Academy & Ephemeral AI Assistant, and Emergency Help & Account/Biometric Settings.
  - Android native Kotlin share intents (`ACTION_SEND`), App Links, biometrics (`FlutterFragmentActivity`), and debug-only localhost cleartext network security config.
  - iOS native source with Swift `ShareExtension`, App Group (`group.kh.cybershield.app`), Universal Links, entitlements, usage descriptions, and `Runner.xcodeproj` target wired via Ruby `xcodeproj`.
- **Infrastructure & Documentation (`infrastructure/`, `scripts/`, `.github/`, `docs/`):**
  - Verified PostgreSQL backup & checksummed restore scripts (`scripts/backup.py`, `scripts/restore.py`).
  - GitHub Actions CI and weekly security audit workflows (`.github/workflows/ci.yml`, `.github/workflows/security.yml`).
  - Prometheus + Grafana monitoring stack, Nginx dev/prod configs, and full documentation suite (`docs/`).
