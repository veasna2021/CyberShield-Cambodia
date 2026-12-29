# Development Status — CyberShield Cambodia v1.0.0

Last verified: 2026-12-29

## Verified Components (Executed & Passed)

| Area | Verification Command / Action | Result |
| --- | --- | --- |
| Backend Lint | `docker compose -f docker-compose.test.yml run --rm -T tests ruff check app` | Passed (0 errors) |
| Backend Tests | `docker compose -f docker-compose.test.yml run --rm -T tests` | **125 passed** |
| Backend Live Stack | Live ClamAV EICAR detection, CISA KEV (1870), NVD (24), OpenPhish (296) sync, RDAP, `file-worker` isolation | Verified |
| Admin Unit Tests | `cd admin && npm test` | **9 passed** (CSP nonces, cookies, Origin check, path sanitization, single-flight refresh) |
| Admin Typecheck & Lint | `cd admin && npx tsc --noEmit && npm run lint` | Passed (0 errors, 0 warnings) |
| Admin Docker & Nginx E2E | `docker compose up -d --build` + live BFF E2E script against `http://localhost:18080` | Passed: standalone non-root read-only container healthy, per-request CSP nonces, 403 on missing/cross-origin writes, `HttpOnly; SameSite=strict` cookies, login -> MFA enrolment -> `/bff/admin/health` (all 5 checks `ok`) -> `/bff/admin/stats` -> logout |
| Mobile Static Analysis | `cd mobile && flutter analyze` | Passed (`No issues found!`) |
| Mobile Unit & Widget Tests | `cd mobile && flutter test` | **54 passed** (51 offline engine parity tests matching `test_engines.py`, serialized Dio refresh lock test, Khmer-default + English switch + offline scam scan widget test, full 5-tab E2E navigation test) |
| Mobile Emulator Integration Test & Screenshots | `adb reverse tcp:18080 tcp:18080` + `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d 127.0.0.1:6555` | **Passed** against live backend on Android emulator `127.0.0.1:6555` (Khmer default, live Daily Tip, live Khmer OTP scam scan returning `76/100 critical`, Threats, 12 live Academy courses, 4 verified Emergency contacts, 8 Emergency guides, live EN toggle) and captured 6 PNG screenshots in `docs/screenshots/` |
| Mobile Android Builds | `flutter build apk --release` & `.\gradlew.bat bundleRelease` | `flutter build apk --release` exited 0 (`app-release.apk`, 76.5 MB). `.\gradlew.bat bundleRelease` exited 0 (`app-release.aab`, 66.1 MB); note that `flutter build appbundle --release` exits 1 at Flutter's post-build native debug-symbol strip check on this host (where Android `cmdline-tools` are missing) even though Gradle produces `app-release.aab`. |
| iOS Project Wiring | Ruby `xcodeproj` gem in `ruby:3.3-alpine` container | `Runner.xcodeproj` updated with `kh.cybershield.app`, `Runner.entitlements`, and `ShareExtension` target |
| Backup & Restore | `python scripts/backup.py` + `python scripts/restore.py --target-db cybershield_restore_test --drop-after-verify` | Passed: SHA-256 verified, 44 tables (43 app + `alembic_version`), 12 courses, 8 roles, 7 contacts restored and verified |
| Production Compose & Nginx TLS | `docker-compose.prod.yml config --quiet` + `nginx -t` on `prod.conf.template` | Validated (`nginx: configuration file /etc/nginx/nginx.conf test is successful`) |
| Monitoring Stack | `docker compose --profile monitoring up -d prometheus grafana` | Passed: Prometheus 3.5.0 scraping `api:8000/metrics` (`health: "up"`, 4/4 alert rules `ok`), Grafana 12.1.0 healthy (`database: "ok"`) on `http://localhost:18300` |

## Not Verified (Requires External Credentials, Hardware, or Editorial Review)

The following items are implemented in code/configuration but **were not verified live** due to missing credentials, Apple hardware, or emulator availability:

1. **External AI Providers:** Anthropic (`claude-opus-5-6`), Gemini, OpenAI, and Ollama live API calls (no API keys configured).
2. **Push Notifications (FCM):** Firebase Admin / FCM delivery (no `google-services.json`, `GoogleService-Info.plist`, or service account credentials configured; mobile hides unconfigured push settings gracefully).
3. **Social Sign-In:** Google Sign-In and Sign in with Apple live token flows (no OAuth client IDs configured; hidden in mobile UI when unconfigured).
4. **Key-Based Threat Feeds & Reputation Providers:** VirusTotal, Google Safe Browsing, AbuseIPDB, URLhaus/ThreatFox (require `ABUSECH_AUTH_KEY`), PhishTank app key, AlienVault OTX, and MISP.
5. **Moodle LMS Integration:** Live course listing via `MOODLE_URL` / `MOODLE_TOKEN`.
6. **Khmer OCR Accuracy:** Tesseract `khm+eng` accuracy on real Cambodian banking/Telegram screenshots requires manual QA on representative devices.
7. **iOS IPA Build & Simulator Run:** No macOS / Xcode hardware is available on this Windows host. iOS source, entitlements, Info.plist, Swift `ShareExtension`, and `Runner.xcodeproj` target are prepared, but **no IPA was built or signed**.
8. **Production TLS Deployment:** `infrastructure/nginx/prod.conf.template` and `docker-compose.prod.yml` passed config validation, but live ACME/TLS termination requires a public DNS domain and valid certificates.
9. **Native Khmer Editorial Review:** All Khmer strings, rules, courses, and emergency guides were drafted by AI and must be reviewed by a native Khmer editor before public release.
10. **Educational Videos:** No video files were produced; lessons support an optional `video_url` field.

## Pre-Release Checklist

- [ ] Move `CyberShield Cambodia` to its own git repository root so GitHub Actions workflows run.
- [ ] Complete native Khmer editorial review of `shared/security_data.json`, `backend/app/seed/content.py`, and `mobile/lib/core/l10n/app_strings.dart`.
- [ ] Configure release Android keystore (`key.properties`) and iOS Apple Developer signing certificates on macOS.
- [ ] Review licensing/commercial terms of OpenPhish and any enabled external threat feeds prior to production enablement.
- [ ] Verify unverified emergency contacts against official institutional web pages via the Admin Console before publishing them.
