# Threat Feeds, Reputation Providers & Integrations

All third-party API keys live exclusively on the backend server (`.env` / runtime secrets) and are never shipped to mobile or browser clients. Outbound reputation checks respect `REPUTATION_DAILY_QUOTA` (tracked per UTC day in Redis and visible in the Admin Console under **API Usage**).

## Threat Intelligence Feeds

| Feed | Adapter Slug | Auth / Key Required | Licensing & Terms Notes |
| --- | --- | --- | --- |
| **CISA KEV** | `cisa_kev` | None | US Government public domain catalog of known exploited vulnerabilities. Verified live (1,870 indicators synced). |
| **NVD** | `nvd` | Optional `NVD_API_KEY` (higher rate limit) | NIST National Vulnerability Database. Verified live (24 recent CVEs synced). |
| **OpenPhish** | `openphish` | None (community feed) | Verified live (296 indicators synced). **Check OpenPhish license/terms before commercial or production redistribution.** |
| **URLhaus (abuse.ch)** | `urlhaus` | **`ABUSECH_AUTH_KEY` required** | Requires a free/approved abuse.ch Auth-Key. Verify terms before production use. |
| **ThreatFox (abuse.ch)** | `threatfox` | **`ABUSECH_AUTH_KEY` required** | Requires an abuse.ch Auth-Key. Verify terms before production use. |
| **AlienVault OTX** | `otx` | `OTX_API_KEY` | Verify OTX terms before enabling `public_display`. |
| **MISP** | `misp` | `MISP_URL` + `MISP_API_KEY` | Connects to partner/CERT MISP instances over HTTPS. |

## On-Demand Reputation & Enrichment Providers

| Provider | Env Var | Status |
| --- | --- | --- |
| **RDAP** | `RDAP_ENABLED=true` | Verified live (domain registration age checks; flags domains < 30 days old). |
| **VirusTotal** | `VIRUSTOTAL_API_KEY` | Implemented; not verified live (no key). Review VirusTotal API commercial terms. |
| **Google Safe Browsing** | `SAFE_BROWSING_API_KEY` | Implemented; not verified live (no key). |
| **PhishTank** | `PHISHTANK_ENABLED` + `PHISHTANK_APP_KEY` | Implemented; not verified live. |
| **AbuseIPDB** | `ABUSEIPDB_API_KEY` | Implemented; not verified live. |

## AI Providers

Configured in `.env` and prioritized via the Admin Console (**AI Providers**):
- **Anthropic:** `ANTHROPIC_API_KEY`, default model `claude-opus-5-6` (**requires 30-day data retention by Anthropic — see `docs/PRIVACY.md`**).
- **Gemini:** `GEMINI_API_KEY` + `GEMINI_MODEL`.
- **OpenAI:** `OPENAI_API_KEY` + `OPENAI_MODEL`.
- **Ollama (Self-Hosted):** `OLLAMA_URL` + `OLLAMA_MODEL` (`external=False` for on-premise/zero-retention deployments).
- **Mock:** Development/testing only (`ENVIRONMENT != production`).

## Platform Integrations

- **Email (SMTP):** Development uses Mailpit (`127.0.0.1:18025`). Production requires `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_TLS`, `MAIL_FROM`.
- **Push Notifications (FCM):** `FCM_PROJECT_ID` + service account JSON mounted read-only at `./secrets`. Not verified live.
- **Google / Apple Sign-In:** `GOOGLE_CLIENT_IDS` / `APPLE_CLIENT_IDS`. Not verified live; blocked for staff accounts.
- **Moodle LMS:** `MOODLE_URL` + `MOODLE_TOKEN` for `/admin/moodle/courses`. Not verified live.
- **Object Storage:** **SeaweedFS 4.05** (`storage:8333`) via the standard S3 client (replacing MinIO, which no longer publishes public images).
