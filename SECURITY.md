# Security Policy

## Supported Versions

| Version | Supported |
| --- | --- |
| 1.0.x | Yes |

## Core Security Architecture

- **Secrets Management:** All signing keys, encryption keys, and third-party API keys stay exclusively on the server (`.env` / runtime secrets). Neither the mobile client nor the browser admin bundle ever receives provider keys or raw backend bearer tokens.
- **Authentication & Sessions:**
  - Argon2id password hashing with minimum password strength validation.
  - Single-use rotating refresh tokens with reuse detection (replaying a spent refresh token revokes the entire session family). Both the Admin BFF and Flutter Dio client serialize concurrent refresh requests.
  - Mandatory TOTP two-factor authentication (`mfa_enrollment_required`) for all staff and partner organization routes.
  - Admin Console stores tokens solely in `HttpOnly; SameSite=Strict` cookies behind `/bff/*` with strict `Origin` verification on state-changing requests and per-request nonce-based CSP (`script-src 'self' 'nonce-...' 'strict-dynamic'`).
- **Untrusted Input & File Isolation:**
  - `file-worker` runs on an isolated `analysis` Docker network with no database route, no application secrets, no internet egress, read-only root filesystem, dropped Linux capabilities, and PID/CPU/memory limits.
  - Outbound URL/feed/RDAP/provider requests pass through an SSRF & DNS-rebinding guard rejecting private, loopback, link-local, carrier-grade NAT, and non-HTTPS targets.
  - Scanned URLs are always defanged (`hxxp://example[.]com`) and never opened automatically by the backend or mobile app.
  - Payment QR/KHQR scanning validates structure and CRC-16 only and never initiates a payment.
- **Data Protection & Auditability:**
  - Fraud report evidence is ClamAV-scanned on upload and encrypted with authenticated encryption (`DATA_ENCRYPTION_KEY`) bound to the report ID before storage in SeaweedFS.
  - The `audit_logs` table is enforced append-only via a PostgreSQL database trigger.
  - Text sent to external AI providers is first redacted (emails, Cambodian phone numbers, cards, OTP codes including Khmer numerals, and URL query strings removed) and requires explicit per-action user consent.

## Reporting a Vulnerability

Please do **not** open public GitHub issues for security vulnerabilities.

Report suspected security issues privately to the project security maintainers with:
1. A description of the vulnerability and affected component (`backend`, `admin`, `mobile`, or `infrastructure`).
2. Step-by-step reproduction instructions using synthetic test data (never real victim data).
3. Potential impact assessment and any suggested remediation.

We aim to acknowledge reports within 48 hours and provide a remediation plan within 7 days for critical/high findings.
