# Deploying CyberShield Cambodia on GitHub + Vercel (24/7 Free Tier)

This guide deploys **both** the FastAPI Backend API (`api/index.py`) and the Next.js Admin Console (`admin/`) to **Vercel** using **Neon** (free PostgreSQL), **Upstash** (free Redis), and **VirusTotal** (70+ antivirus engines via SHA-256 hash lookup) — **\$0/month, no credit card, 24/7 online**.

> **Important:** The parent folder `D:\Self-System` may be a separate Git repository holding other projects. Initialize a **dedicated** Git repository inside `D:\Self-System\CyberShield Cambodia` before pushing to GitHub. `.gitignore` already excludes `.env`, `secrets/`, `mobile/build/`, `*.apk`, `*.aab`, and `node_modules/`.

---

## Step 1: Push `CyberShield Cambodia` to Its Own GitHub Repository

1. Create a new empty repository on GitHub (e.g. `cybershield-cambodia`, private or public). Do **not** initialize with README or `.gitignore`.
2. In PowerShell inside `D:\Self-System\CyberShield Cambodia`:

```powershell
Set-Location "D:\Self-System\CyberShield Cambodia"
git init -b main
git status   # Confirm .env, secrets/, mobile/build/, *.apk are NOT listed!
git add .
git commit -m "Initial CyberShield Cambodia v1.0"
git remote add origin https://github.com/<YOUR_USERNAME>/cybershield-cambodia.git
git push -u origin main
```

---

## Step 2: Create Free Cloud PostgreSQL (Neon) & Redis (Upstash)

1. **PostgreSQL (Neon):**
   - Sign up free at https://neon.tech (no card required) → create project `cybershield` (Region: **Singapore**).
   - Copy the **Connection String** (e.g. `postgresql://user:pass@ep-xxxx.ap-southeast-1.aws.neon.tech/neondb?sslmode=require`).
   - *(The backend automatically normalizes `postgresql://` to `postgresql+psycopg://`.)*

2. **Redis (Upstash):**
   - Sign up free at https://upstash.com (no card required) → create Redis database `cybershield` (Region: **Singapore**).
   - Copy the **`rediss://default:...@....upstash.io:6379`** URL.

3. **Generate Fresh Production Secrets** (run in PowerShell — do not reuse local dev secrets):

```powershell
python -c "import secrets, base64; print('JWT_SECRET=' + secrets.token_urlsafe(48)); print('HASH_PEPPER=' + secrets.token_urlsafe(48)); print('DATA_ENCRYPTION_KEY=' + base64.urlsafe_b64encode(secrets.token_bytes(32)).decode())"
```

---

## Step 3: Initialize the Cloud Database (Migrations + Seed + Super Admin)

Run this **once** from your PC using your existing local backend Docker image so all 43 tables, 12 bilingual courses, 8 emergency guides, 4 verified contacts, and your Super Admin account are created in Neon:

```powershell
Set-Location "D:\Self-System\CyberShield Cambodia"
docker compose run --rm --no-deps -T `
  -e DATABASE_URL="postgresql+psycopg://<YOUR_NEON_URL_WITHOUT_SCHEME>" `
  -e JWT_SECRET="<YOUR_NEW_JWT_SECRET>" `
  -e HASH_PEPPER="<YOUR_NEW_HASH_PEPPER>" `
  -e DATA_ENCRYPTION_KEY="<YOUR_NEW_DATA_ENCRYPTION_KEY>" `
  -e ENVIRONMENT="production" `
  -e PUBLIC_BASE_URL="https://cybershield-api.vercel.app" `
  api sh -c "alembic upgrade head && python -m app.cli seed && python -m app.cli bootstrap-admin your-email@example.com"
```

Save the generated temporary password printed by `bootstrap-admin` (you will set up MFA on first login).

---

## Step 4: Deploy Backend API on Vercel (Project 1)

1. Go to https://vercel.com/new → **Import** your `cybershield-cambodia` GitHub repository.
2. **Project Name:** e.g. `cybershield-api`
3. **Root Directory:** leave as **`.` (repository root)** (required so `api/index.py`, `vercel.json`, `requirements.txt`, `backend/app/`, and `shared/security_data.json` are bundled together).
4. **Framework Preset:** `Other` (or `FastAPI` if auto-detected).
5. **Environment Variables:**

| Key | Value |
| :--- | :--- |
| `ENVIRONMENT` | `production` |
| `DATABASE_URL` | Your Neon PostgreSQL URL |
| `REDIS_URL` | Your Upstash `rediss://...` URL |
| `CELERY_BROKER_URL` | Same Upstash `rediss://...` URL |
| `CELERY_RESULT_URL` | Same Upstash `rediss://...` URL |
| `JWT_SECRET` | Generated in Step 2 |
| `HASH_PEPPER` | Generated in Step 2 |
| `DATA_ENCRYPTION_KEY` | Generated in Step 2 |
| `PUBLIC_BASE_URL` | `https://cybershield-api.vercel.app` *(update to your actual Vercel URL after first deploy if different)* |
| `VIRUSTOTAL_API_KEY` | Your VirusTotal API key |
| `RDAP_ENABLED` | `true` |
| `AI_PROVIDER` | `none` *(or `gemini` / `anthropic` / `openai` + matching API key)* |

6. Click **Deploy** and test:
   - `https://cybershield-api.vercel.app/health/ready` → should return `{"status":"ok","checks":{"database":"ok","redis":"ok"}}`
   - `https://cybershield-api.vercel.app/api/v1/academy/courses` → should return the 12 bilingual courses.

---

## Step 5: Deploy Admin Dashboard on Vercel (Project 2)

1. Go to https://vercel.com/new → **Import** the **same** `cybershield-cambodia` GitHub repository again.
2. **Project Name:** e.g. `cybershield-admin`
3. **Root Directory:** click **Edit** → select **`admin`**
4. **Framework Preset:** `Next.js` (auto-detected)
5. **Environment Variables:**

| Key | Value |
| :--- | :--- |
| `API_INTERNAL_URL` | `https://cybershield-api.vercel.app` *(your Project 1 URL, no trailing slash)* |
| `PUBLIC_BASE_URL` | `https://cybershield-admin.vercel.app` *(your Project 2 URL, no trailing slash)* |

6. Click **Deploy** → open `https://cybershield-admin.vercel.app` and sign in with the Super Admin email & password from Step 3.

---

## Step 6: Build Your Standalone Android APK for Any Phone (24/7 Cloud)

```powershell
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
Set-Location "D:\Self-System\CyberShield Cambodia\mobile"
flutter build apk --release --dart-define=API_BASE_URL=https://cybershield-api.vercel.app/api/v1
```

Install `mobile\build\app\outputs\flutter-apk\app-release.apk` on any Android phone — it now works 24/7 over 4G/5G/Wi-Fi with your PC completely off.

---

## Notes on Serverless Mode (Vercel)
- **Works 24/7:** Message scam scan, Share/Highlight-to-Scan, URL scan (rules + RDAP + VirusTotal), QR/KHQR scan, File Antivirus via SHA-256 + VirusTotal (70+ engines), Scam Reporting & Tracking, Academy, Emergency Help, Alerts, and Admin Console.
- **Requires full Docker VPS (not available on Vercel):** Self-hosted ClamAV full file upload scanning (`/scan/file` returns `503` guiding users to Hash-Only Check) and isolated Tesseract OCR (`/scan/message/ocr`).
