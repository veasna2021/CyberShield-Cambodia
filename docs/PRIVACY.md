# Privacy & Data Protection Notice — CyberShield Cambodia

## Data Minimization Principles

CyberShield Cambodia is designed so citizens can check suspicious messages, URLs, QR codes, and file hashes **without creating an account** and with minimal data exposure:

1. **Guest Usage:** Message, URL, QR/KHQR, hash, and file scans work without registration. Guests receive an opaque `result_token` required to fetch asynchronous results (`X-Result-Token`).
2. **File Privacy First:** The mobile app computes a file's SHA-256 fingerprint on device and offers **Hash-Only Check** first so the file never leaves the phone. Full file upload (`POST /scan/file`) requires explicit user consent (`consent=true`), is analyzed on an isolated worker without internet access, and is deleted from quarantine after scanning.
3. **Screenshot OCR Privacy:** Uploading a screenshot for OCR (`POST /scan/message/ocr`) requires explicit user consent (`consent=true`). The image is deleted from quarantine immediately in a `finally` block once text is extracted, and the user reviews/edits the extracted text before choosing whether to analyze it.
4. **Ephemeral AI Assistant:** Assistant chat messages (`POST /assistant/chat`) are **not stored** in the server database.
5. **Redaction & Consent Before External AI:**
   - Before any message or chat text is sent to an external AI provider, the server runs deterministic redaction (`backend/app/security/redact.py`) removing email addresses, Cambodian phone numbers (`+855` / `0xx`), 13–19 digit card/account numbers, OTP/PIN/password codes (both Latin and Khmer numerals), and URL query strings.
   - External AI is **never** invoked unless the user grants explicit consent (`allow_external_ai=true`), which is recorded in `user_consents`.
   - **Anthropic Retention Disclosure:** The default Anthropic model configured in CyberShield Cambodia, **`claude-opus-5-6`**, requires **30-day data retention** by Anthropic under Anthropic's model retention terms. Operators deploying external AI with `claude-opus-5-6` must disclose this 30-day retention period to users prior to consent, or configure a self-hosted Ollama model (`AI_PROVIDER=ollama`) if zero external data retention is required.
6. **Fraud Reports & Anonymity:**
   - Citizens may submit fraud reports anonymously (`anonymous=true`). Anonymous reports omit the reporter's account link, contact info, and network metadata from the audit trail.
   - Uploaded evidence is encrypted with authenticated encryption (`DATA_ENCRYPTION_KEY`) bound to the report ID.
   - Partner organization referrals share only an analyst-written summary (never raw evidence) and require **both** explicit reporter consent (`share_consent=true`) and an active data-sharing agreement reference on the target organization.
   - Geographic statistics on the Admin Overview suppress provinces with fewer than `5` reports (`MIN_GROUP = 5`) to prevent re-identifying individual victims.
7. **Configurable Retention Windows:**
   - Controlled by `super_admin` via `/admin/settings/retention` and enforced automatically by Celery Beat (`scan_days`, `guest_scan_days`, `audit_days`, `indicator_expired_days`).
8. **Account Deletion:**
   - Authenticated users can permanently delete their account (`DELETE /api/v1/users/me`), removing scan history, learning progress, devices, and sessions while disassociating any prior fraud reports (`user_id=NULL`, `contact=NULL`).
