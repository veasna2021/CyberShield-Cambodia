# System Architecture — CyberShield Cambodia

## High-Level Topology

```mermaid
flowchart LR
    Mobile["Flutter App (Android / iOS)\nOffline Engine + SQLite + Secure Storage"]
    Browser["Staff Browser"]
    Nginx["Nginx 1.29 Edge\n:18080 (dev) / :80,:443 (prod)"]
    Admin["Next.js 16.5 Admin BFF\n/bff/* -> HttpOnly Cookies + Nonce CSP"]
    API["FastAPI Backend\n/api/v1/*"]
    Worker["Celery Default Worker\nFeeds, Notifications, Retention"]
    FileWorker["Celery Isolated File Worker\nClamAV, YARA, OCR, Static Inspect"]
    PG["PostgreSQL 17\n43 Tables + Append-Only Audit Trigger"]
    Redis["Redis 8\nRate Limits, Quotas, Celery Broker"]
    S3["SeaweedFS 4.05 (S3 API)\nEncrypted Evidence + Quarantine"]
    Clam["ClamAV 1.4"]
    Ext["Approved External Services\nRDAP, Threat Feeds, AI Providers"]

    Mobile -->|HTTPS /api/v1/*| Nginx
    Browser -->|HTTPS / & /bff/*| Nginx
    Nginx -->|/api/*| API
    Nginx -->|/*| Admin
    Admin -->|/api/v1/*| API
    API --> PG
    API --> Redis
    API --> S3
    API --> Ext
    Worker --> PG
    Worker --> Redis
    Worker --> Ext
    FileWorker --> Redis
    FileWorker --> S3
    FileWorker --> Clam
```

## Docker Network Segmentation

Five isolated Docker networks enforce least-privilege connectivity:

| Network | Mode | Attached Services | Purpose |
| --- | --- | --- | --- |
| `public` | External | `nginx`, `mailpit` (dev), `grafana` (monitoring) | Only ingress/published ports |
| `edge` | Internal | `nginx`, `admin`, `api`, `prometheus`, `grafana` | Reverse proxy to web/API + metrics scrape |
| `data` | Internal | `postgres`, `redis`, `storage`, `clamav`, `migrate`, `api`, `worker`, `scheduler` | Stateful storage & database access |
| `analysis` | Internal | `file-worker`, `redis`, `storage`, `clamav` | Untrusted file/image processing with zero DB, secret, or internet access |
| `egress` | External | `api`, `worker`, `clamav` | Outbound calls to approved threat feeds, RDAP, AI, and ClamAV signature updates |

## Storage Decision: SeaweedFS 4.05

MinIO no longer publishes public container images. CyberShield Cambodia uses **SeaweedFS 4.05** (`chrislusf/seaweedfs:4.05`) exposing only its authenticated S3-compatible endpoint (`storage:8333`) on internal Docker networks (`-ip.bind=127.0.0.1 -s3.ip.bind=0.0.0.0`). Internal SeaweedFS master/volume/filer ports are bound strictly to loopback (`127.0.0.1`) inside the container and cannot be reached by `file-worker` or other containers. The backend talks to SeaweedFS via the standard S3 client (`minio` Python SDK).

## Single-Source Detection Knowledge (`shared/security_data.json`)

Both the Python backend and the Flutter mobile offline engine read the exact same `shared/security_data.json` file:
- **Backend:** Mounted/copied to `/srv/shared/security_data.json` and loaded via `app.services.knowledge.security_data()`.
- **Mobile:** Exposed as a local Flutter asset package (`shared/pubspec.yaml` -> `cybershield_shared`) referenced by `mobile/pubspec.yaml` via `path: ../shared`. No copy of `security_data.json` is duplicated inside `mobile/`.

## Admin Console BFF Pattern

Nginx routes `/api/*` directly to FastAPI, while all other paths go to Next.js (`admin:3000`). To keep JWT access and refresh tokens completely inaccessible to browser JavaScript:
1. Next.js server route handlers live under `/bff/*` (`/bff/auth/*`, `/bff/admin/[...path]`, `/bff/health`).
2. `POST /bff/auth/login` and `POST /bff/auth/mfa/enable` store backend tokens in `HttpOnly; SameSite=Strict` cookies (`cs_access`, `cs_refresh`).
3. Concurrent refreshes for the same single-use refresh token are deduplicated by `SingleFlightRefresher` (with a 5-second rotation grace window) so parallel dashboard API calls never trigger backend token-family revocation.
4. `proxy.ts` (Next.js 16 convention) injects a fresh cryptographic nonce per request for `Content-Security-Policy`.
