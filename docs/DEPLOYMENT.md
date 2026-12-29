# Deployment & Operations Guide

## Prerequisites

- Docker 24+ with Compose v2 (`docker compose`)
- Python 3.12+ (for helper scripts `init_env.py`, `backup.py`, `restore.py`)
- Public DNS name and TLS certificates (`fullchain.pem`, `privkey.pem`) for production

## 1. Environment Initialization

```bash
python scripts/init_env.py
```

This creates `.env` from `.env.example` with cryptographically random secrets (`POSTGRES_PASSWORD`, `REDIS_PASSWORD`, `JWT_SECRET`, `HASH_PEPPER`, `DATA_ENCRYPTION_KEY`, `S3_ACCESS_KEY`, `S3_SECRET_KEY`, `GRAFANA_PASSWORD`).

> **Critical:** Back up `DATA_ENCRYPTION_KEY` in a separate offline vault or secret manager. Without it, encrypted fraud report evidence stored in SeaweedFS cannot be decrypted. Never commit `.env` or print its contents in logs.

## 2. Development Deployment

```bash
docker compose up -d --build
docker compose exec api python -m app.cli bootstrap-admin admin@example.com
```

Ports used (chosen to avoid collisions with common local services like 3000/8000/8080/9090):
- `127.0.0.1:18080` — Nginx edge gateway (`/` -> Admin Console, `/api/*` -> FastAPI, `/health` -> API liveness)
- `127.0.0.1:18025` — Mailpit development mailbox (disabled in production)
- `127.0.0.1:18300` — Grafana (only when started with `--profile monitoring`)

## 3. Production Deployment

1. Set production values in `.env`:
   - `ENVIRONMENT=production`
   - `PUBLIC_BASE_URL=https://cybershield.example.kh`
   - `SERVER_NAME=cybershield.example.kh`
   - Configure real SMTP (`SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `MAIL_FROM`).
2. Place TLS certificates in `infrastructure/nginx/certs/fullchain.pem` and `infrastructure/nginx/certs/privkey.pem` (or mount Certbot/ACME webroot via `infrastructure/nginx/acme`).
3. Validate and start with the production override (disables Mailpit, binds ports `80` and `443` with HTTP->HTTPS redirect, TLS 1.2/1.3, HSTS):

```bash
docker compose -f docker-compose.yml -f docker-compose.prod.yml config --quiet
docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d --build
```

## 4. Monitoring (Prometheus & Grafana)

```bash
docker compose --profile monitoring up -d prometheus grafana
```

- Prometheus scrapes `api:8000/metrics` every 15 seconds and loads alerting rules from `infrastructure/monitoring/alerts.yml` (`ApiDown`, `HighErrorRate`, `SlowRequests`, `ManyFailedLogins`).
- Grafana is pre-provisioned with the Prometheus datasource (`infrastructure/monitoring/grafana/datasources/prometheus.yml`) and API dashboard (`infrastructure/monitoring/grafana/dashboards/api.json`) at `http://localhost:18300` (user: `admin`, password: `GRAFANA_PASSWORD` from `.env`).

## 5. Backup & Restore Runbook

### Create a Checksummed Backup

```bash
python scripts/backup.py --out-dir backups
```

Produces `backups/cybershield-<UTC-timestamp>/postgres.dump` and `manifest.json` (with SHA-256 hash). Also back up the SeaweedFS volume (`storage`) and store `DATA_ENCRYPTION_KEY` separately.

### Verify a Backup (Non-Destructive Scratch Restore)

```bash
python scripts/restore.py backups/cybershield-<timestamp> --target-db cybershield_restore_test --drop-after-verify
```

### Restore Production Database

1. Stop writers: `docker compose stop api worker scheduler`
2. Restore with explicit confirmation:
   ```bash
   python scripts/restore.py backups/cybershield-<timestamp> --target-db cybershield --confirm
   ```
3. Restart services: `docker compose start api worker scheduler`

## 6. GitHub Actions CI/CD Requirement

Workflows are located in `.github/workflows/ci.yml` (lint, unit tests, dependency audit, mobile builds, compose validation) and `.github/workflows/security.yml` (weekly scheduled `pip-audit`, `npm audit`, Trivy scan).

**Important:** GitHub Actions only executes workflows placed at the root of a git repository. Because the local workspace folder currently resides inside a parent directory (`D:\Self-System`) containing unrelated projects, initialize `CyberShield Cambodia` as its own standalone git repository before pushing to GitHub.
