# Coiny Backend — Setup, Onboarding & Testing Guide

Modular Python + FastAPI + PostgreSQL + SQLAlchemy 2.0 + Alembic backend providing unified user identity, multi-method authentication (Google Sign-In, Email/Password, Email OTP, Phone OTP), controlled invitation onboarding, rotating refresh sessions, CSRF protection for browser cookies, role-based access control (RBAC), student device pairing, and security audit logging for **Coiny**.

---

## 1. Prerequisites

- **Python 3.11+**
- **PostgreSQL 14+** (for local development, staging, and production; automated `pytest` runs in-memory on SQLite)
- **Flutter SDK** (for running and building the Android, Windows, and Web apps)

---

## 2. Quick Local Setup (Windows PowerShell)

### Step 1: Start PostgreSQL & create the database
Ensure the PostgreSQL Windows service is running (e.g. `postgresql-x64-18`), and create a database `coiny_db` and user `coiny_user` (or use your local Postgres credentials).

### Step 2: Set up the Python virtual environment
From the repository root (`Coiny/`):

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
```

### Step 3: Configure `backend/.env` (Backend-Only Secrets)
```powershell
Copy-Item .env.example .env
```

Edit `backend/.env` and set your values. **Never commit `backend/.env` to Git and never bundle it into Flutter builds.**

#### Clear Separation of Configuration

| Location | What Goes Here | Committed to Git? |
|---|---|---|
| **`backend/.env`** (Backend-Only Secrets) | `DATABASE_URL`, `JWT_SECRET_KEY`, `GOOGLE_WINDOWS_CLIENT_SECRET`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMS_API_KEY`, `GOOGLE_CLIENT_IDS`, `CORS_ALLOWED_ORIGINS` | **NO** (gitignored) |
| **Flutter `--dart-define`** (Public Client Config) | `COINY_API_BASE_URL`, `COINY_GOOGLE_WEB_CLIENT_ID`, `COINY_GOOGLE_WINDOWS_CLIENT_ID` | Passed at build/run time |

> **Local dev tips:**
> - Set `APP_ENV=development` and `COOKIE_SECURE=false` for local `http://127.0.0.1:8000` testing.
> - Keep `COOKIE_SECURE=true` and `APP_ENV=production` in production (the server fails fast if insecure defaults are left enabled in production).
> - With `EMAIL_PROVIDER=mock` and `SMS_PROVIDER=mock` in `APP_ENV=development`, dispatched invitation tokens and OTP codes are written to **`backend/dev_outbox.log`** (gitignored, strictly disabled in `production`).

### Step 4: Apply Database Migrations
From `backend/`:

```powershell
.\.venv\Scripts\alembic.exe upgrade head
```

### Step 5: Create the First Platform Administrator

**Production / manual bootstrap** (interactive password prompt; never exposed via public API):

```powershell
.\.venv\Scripts\python.exe scripts/bootstrap_platform_admin.py --email admin@your-org.org --name "Platform Administrator"
```

**Fast Local Development Seed** (development only — refuses to run if `APP_ENV=production`):

```powershell
.\.venv\Scripts\python.exe scripts/seed_dev_data.py
```

This creates clearly marked development accounts (`dev.platform@coiny.example`, `dev.admin@vidyasagar-dev.example`, `dev.teacher@vidyasagar-dev.example`), a verified dev institution (`Vidya Sagar Dev Centre`), two clusters (`Grade 1 - A`, `Grade 2 - B`), sample students, and prints a fresh teacher invitation token for immediate testing.

### Step 6: Start the FastAPI Server

```powershell
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Verify health: open `http://127.0.0.1:8000/health` (should return `{"status": "ok"}`).

---

## 3. Using Swagger UI (`/docs`) Correctly

Open `http://127.0.0.1:8000/docs` (Swagger is automatically disabled when `APP_ENV=production`).

1. Expand **`POST /api/v1/auth/login`** → click **Try it out** → sign in with your Platform Admin, Institution Admin, or Teacher email & password → click **Execute**.
2. Copy the `access_token` value from the JSON response (without quotes).
3. Click the green **Authorize** button at the top right of Swagger UI.
4. Under **`BearerAuth (http, Bearer)`**, paste your `access_token` and click **Authorize** → **Close**.
5. Swagger will now automatically send `Authorization: Bearer <access_token>` on all protected requests.

> **Why did `csrf_validation_failed` happen previously?**
> Browser cookie-authenticated requests (`coiny_access_token` cookie without a Bearer header) strictly enforce double-submit CSRF protection (`X-CSRF-Token` header matching `coiny_csrf_token` cookie). Using Swagger's **Authorize** button attaches the `Authorization: Bearer` header so Swagger requests succeed without weakening browser cookie CSRF protection.

---

## 4. Complete Onboarding & Role Workflows

Coiny **never** allows unrestricted public registration. All registered accounts originate from an authorised workflow:

### A. Multi-Institution Onboarding & Approval Workflow (No Manual DB Edits Required)
Coiny supports multiple independent institutions (Vidya Sagar and any future schools/centres) on one shared FastAPI backend and central PostgreSQL database with strict tenant isolation (`institution_id` foreign keys on all institutional tables).

1. **Institution Registration Request (`POST /api/v1/institution-registrations`)**:
   - An institution representative opens Coiny → **Admin** → **"New institution? Request onboarding"** and submits: Institution Name, Address (optional), Contact Email, Contact Phone (optional), Primary Administrator Name, and Administrator Email.
   - The request enters **`pending`** status and **never** grants immediate administrative access.
2. **Platform Administrator Review (`/platform/admin` & `GET /api/v1/platform/institution-registrations`)**:
   - Platform Admin navigates to **`/platform/admin`** (dedicated Platform Administration login rejecting Institution Admins and Teachers) or signs in via **Admin** → lands on the 4-tab **Platform Administration Dashboard** (Overview, Institution Requests, Approved Institutions, Administration — strictly separated from children's learning data).
   - Reviews pending requests (with search, status filter, full details modal, and confirmation dialogs) and selects **Approve & Invite Admin** (`POST .../approve`, which atomically creates the verified `Institution` and emails a single-use `institution_admin` invitation) OR **Reject** (`POST .../reject` with a reason, notifying the applicant by email).
   - Platform Admins can also directly register institutions, edit contact details, view activated Institution Admins, verify/suspend/reactivate institutions (without deleting data), and list/resend/revoke Institution Admin invitations.

### B. Institution Administrator — Activate & Manage School
1. Open Coiny → **Admin** → **"Have an invitation? Activate your account"**.
2. Paste the invitation token → verify → enter registered email/phone and choose a password → activate.
3. Sign in via **Admin** to open the **Institution Admin Dashboard**:
   - **Clusters**: Create clusters (e.g. `Grade 1 - A`), edit names/descriptions, or deactivate/reactivate clusters.
   - **Teachers**: Invite teachers to specific clusters, resend/revoke pending invitations, assign additional clusters, remove cluster chips, or deactivate/reactivate teachers.
   - **Students**: Add students (KG–Class 5), edit details, assign or **transfer students between clusters** (preserving all learning progress), or deactivate students (revoking paired devices without deleting progress history).
   - **Devices**: Pair student tablets/desktops (`X-Device-Token`) and revoke lost or retired pairings.

### C. Teacher — Classroom View
1. Activate teacher invitation via **Teacher** → **"Have an invitation? Activate your account"**.
2. Sign in using Email/Password, Email OTP, Phone OTP, or linked Google Sign-In.
3. View only assigned clusters and students within those clusters. Teachers cannot view unauthorised clusters, other institutions, or admin endpoints.

### D. Student & Guest Mode
- **Guest Mode** works 100% offline with zero registration, storing progress locally and isolated from registered student accounts.
- **Registered Students** do not use passwords; they learn offline and sync using a paired `X-Device-Token` scoped strictly to their own `student_profile_id`.

---

## 5. Automated Testing & Postman Collection

### Backend Automated Tests (50 tests, no external credentials needed)
```powershell
cd backend
.\.venv\Scripts\python.exe -m pytest -v
```

### Flutter Analysis & Widget Tests
From the repository root (`Coiny/`):
```powershell
flutter analyze
flutter test
```

### Postman Collection
Import [coiny_postman_collection.json](docs/coiny_postman_collection.json) into Postman to run the full 15-request onboarding, cluster, student transfer, device pairing, refresh rotation, and logout sequence.

---

## 6. Building Coiny for Android, Windows & Web

Release builds enforce **HTTPS** and refuse `localhost`/`127.0.0.1` so no production artifact accidentally points to a local development server. Pass only **public** build values via `--dart-define` (never pass backend secrets):

### Android Release APK
1. Generate a release keystore once (outside Git) and copy `android/key.properties.example` → `android/key.properties`:
   ```powershell
   keytool -genkey -v -keystore android/coiny-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias coiny
   keytool -list -v -keystore android/coiny-release.jks -alias coiny
   ```
2. Register package name **`com.coiny.coiny`** and your release keystore's **SHA-1** fingerprint on your Android OAuth 2.0 Client in Google Cloud Console.
3. Ensure both the **Web OAuth Client ID** and **Android OAuth Client ID** are listed in `GOOGLE_CLIENT_IDS` in `backend/.env`.
4. Build the release APK:
   ```powershell
   flutter build apk --release `
     --dart-define=COINY_API_BASE_URL=https://api.your-domain.org `
     --dart-define=COINY_GOOGLE_WEB_CLIENT_ID=<YOUR_WEB_CLIENT_ID>.apps.googleusercontent.com
   ```

### Windows Release Build
```powershell
flutter build windows --release `
  --dart-define=COINY_API_BASE_URL=https://api.your-domain.org `
  --dart-define=COINY_GOOGLE_WINDOWS_CLIENT_ID=<YOUR_WINDOWS_CLIENT_ID>.apps.googleusercontent.com
```
*(Keep `GOOGLE_WINDOWS_CLIENT_SECRET` strictly in `backend/.env` — never pass it to Flutter.)*

### Web Release Build
```powershell
flutter build web --release `
  --dart-define=COINY_API_BASE_URL=https://api.your-domain.org `
  --dart-define=COINY_GOOGLE_WEB_CLIENT_ID=<YOUR_WEB_CLIENT_ID>.apps.googleusercontent.com
```
*(Add your deployed Web origin to `CORS_ALLOWED_ORIGINS` in `backend/.env` and to Authorized JavaScript Origins on your Web OAuth Client in Google Cloud Console. For `HttpOnly` cookies on Web, host Web and API on the same root domain, e.g. `app.your-domain.org` + `api.your-domain.org` with `COOKIE_DOMAIN=.your-domain.org` and `COOKIE_SECURE=true`.)*

---

## 7. Email & SMS Provider Setup (Production vs Dev)

### Email Delivery (`EMAIL_PROVIDER`)
- **`mock` (local dev)**: Saves Coiny invitation tokens & OTPs to gitignored `backend/dev_outbox.log`; returns `delivery_status: "mock_logged"`.
- **`brevo` *(recommended for Render Free tier — HTTPS port 443)***: Set `EMAIL_PROVIDER=brevo`, `BREVO_API_KEY`, `SMTP_FROM_ADDRESS` (must be a verified sender in Brevo — works with a verified Gmail address or custom domain), and `SMTP_FROM_NAME=Coiny`.
- **`resend` *(recommended for Render Free tier — HTTPS port 443)***: Set `EMAIL_PROVIDER=resend`, `RESEND_API_KEY`, `SMTP_FROM_ADDRESS` (must use a verified domain in Resend), and `SMTP_FROM_NAME=Coiny`.
- **`smtp` *(Render Paid tier / self-hosted with outbound port 587/465 open)***: Set `EMAIL_PROVIDER=smtp`, `SMTP_HOST`, `SMTP_PORT` (`587` with `SMTP_USE_TLS=true` or `465` with `SMTP_USE_SSL=true`), `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMTP_FROM_ADDRESS`. Sends Coiny-branded HTML + plain-text emails and returns `delivery_status: "sent"` or `"failed"`.

> **Platform Admin Notifications**: Whenever a new institution submits a registration request (`POST /api/v1/institution-registrations`), Coiny persists the pending request first and automatically emails all active, verified Platform Administrators with the institution name, administrator name, timestamp, and a link to `/platform/admin`. Registration always succeeds even if email delivery fails.

### SMS Delivery (`SMS_PROVIDER`)
SMS is used for **Phone OTP login**, **Phone number verification/linking**, and **SMS invitation delivery** (when a phone number is supplied on an invitation). Password resets use verified Email OTP.
- **`mock` (local dev)**: Saves SMS text to `backend/dev_outbox.log`; returns `mock_logged`.
- **`twilio`**: Set `SMS_PROVIDER=twilio`, `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_FROM_NUMBER`.
- **`msg91`** *(India DLT-ready)*: Set `SMS_PROVIDER=msg91`, `MSG91_AUTH_KEY`, `MSG91_TEMPLATE_ID`, `SMS_SENDER_ID`.
- **`webhook`**: Set `SMS_PROVIDER=webhook`, `SMS_API_URL`, `SMS_API_KEY`, `SMS_SENDER_ID`.

---

## 8. Deploying to Render (Staging & Production)

### Environment Matrix

| Setting | Local Development | Render Testing / Staging | Production (Institutional) |
|---|---|---|---|
| **Backend URL** | `http://127.0.0.1:8000` | `https://<service>.onrender.com` | `https://api.<your-domain>` |
| **`APP_ENV`** | `development` (Swagger `/docs` enabled) | `production` (Swagger disabled) | `production` (Swagger disabled) |
| **PostgreSQL** | Local PostgreSQL 14+ (`backend/.env`) | Render Free PostgreSQL *(expires in 30 days, 1 GB, no backups)* | Render `basic-256mb`+ (~\$6–7/mo, PITR backups, no expiry) or self-hosted Postgres |
| **`COOKIE_SECURE`** | `false` | `true` | `true` |
| **`COOKIE_SAMESITE`** | `lax` | `none` *(if Web & API are on separate `*.onrender.com` hosts)* | `lax` + `COOKIE_DOMAIN=.your-domain` *(same root domain)* or `none` |
| **`EMAIL_PROVIDER`** | `mock` (`backend/dev_outbox.log`) | `resend` *(HTTPS port 443; Render Free blocks SMTP)* | `resend` / `brevo` / `smtp` |
| **`SMS_PROVIDER`** | `mock` | `mock` *(intentionally retained during dev/testing)* | Real SMS provider when approved |

### Step 1: Deploy via Render Blueprint (`render.yaml`)
1. Push your latest `main` branch to GitHub (never commit `backend/.env`, `android/key.properties`, or `*.jks`).
2. In the **Render Dashboard**, choose **New → Blueprint**, select your `coiny` repository, and apply the root [`render.yaml`](../render.yaml).
   - Render creates PostgreSQL database **`coiny-db`** and Web Service **`coiny-backend`** (`rootDir: backend`).
   - `buildCommand`: `pip install -r requirements.txt`
   - `startCommand`: `alembic upgrade head && uvicorn app.main:app --host 0.0.0.0 --port $PORT --proxy-headers --forwarded-allow-ips='*'` *(automatically runs idempotent Alembic migrations on startup, compatible with Render's Free tier; `normalize_database_url` converts Render's `postgresql://` URL to `postgresql+psycopg://`)*
   - `healthCheckPath`: `/health` *(verifies both FastAPI and PostgreSQL `SELECT 1` without exposing DB details)*
3. Fill in the `sync: false` environment variables in the Render Dashboard for **`coiny-backend`**:
   - `CORS_ALLOWED_ORIGINS`: exact deployed Flutter Web origin (e.g. `https://coiny-web.onrender.com`, **never `*`**)
   - `FRONTEND_BASE_URL`: exact deployed Flutter Web origin (e.g. `https://coiny-web.onrender.com` — automatically drives `/platform/admin`, `/invitations/accept?token=...`, and `/reset-password?email=...` email links)
   - `GOOGLE_CLIENT_IDS`: comma-separated Web, Android, and Windows OAuth Client IDs
   - `GOOGLE_WINDOWS_CLIENT_ID` and `GOOGLE_WINDOWS_CLIENT_SECRET` *(backend-only)*
   - `RESEND_API_KEY` and `SMTP_FROM_ADDRESS` *(with `EMAIL_PROVIDER=resend` for Render Free tier HTTPS delivery; or `EMAIL_PROVIDER=brevo`/`smtp` as needed)*
   - Keep `SMS_PROVIDER=mock`.
4. Verify deployment: open `https://<your-render-service>.onrender.com/health` and confirm:
   ```json
   {"status":"ok","service":"coiny-backend","database":"connected"}
   ```

### Step 2: Provision the First Platform Administrator on Render
Open the **Shell** tab of `coiny-backend` in the Render Dashboard and run:
```bash
python scripts/bootstrap_platform_admin.py --email admin@your-org.org --name "Platform Administrator"
```
*(Never run `seed_dev_data.py` in production — it refuses to run when `APP_ENV=production`.)*

### Step 3: Deploy Flutter Web on Render Static Site (`coiny-web`) & Build Mobile/Desktop Releases

The root [`render.yaml`](../render.yaml) Blueprint now includes **`coiny-web`** as a Render Static Site alongside `coiny-backend` and `coiny-db`:

- **Runtime**: `static` (connected directly to your GitHub `main` branch for automatic redeploys)
- **Build Command**: `bash scripts/render_build_web.sh` (installs pinned Flutter `3.50.4` / Dart `3.14.4`, validates HTTPS `COINY_API_BASE_URL`, runs `flutter pub get`, and builds `build/web`)
- **Publish Directory**: `build/web`
- **SPA Rewrite Rule**: `/*` → `/index.html` (`Rewrite`). Render serves real static files (`flutter_bootstrap.js`, WASM, assets, icons) before applying rewrites, so direct navigation and browser refresh on `/platform/admin`, `/invitations/accept?token=...`, and `/reset-password?email=...` work cleanly with Flutter Web's `usePathUrlStrategy()`.
- **Frontend Environment Variables (`coiny-web` → Environment)**:
  - `FLUTTER_VERSION`: `3.50.4`
  - `COINY_API_BASE_URL`: your deployed `coiny-backend` HTTPS URL (no trailing slash)
  - `COINY_GOOGLE_WEB_CLIENT_ID`: your **public** Google Web OAuth Client ID *(never put backend secrets, DB passwords, API keys, or OAuth client secrets in `coiny-web`)*

**After `coiny-web` deploys and Render assigns its HTTPS URL (e.g. `https://coiny-web.onrender.com`):**
1. Update **`coiny-backend` → Environment**:
   - `FRONTEND_BASE_URL` = `https://<your-coiny-web-url>`
   - `CORS_ALLOWED_ORIGINS` = `https://<your-coiny-web-url>`
   - `COOKIE_SECURE=true`, `COOKIE_SAMESITE=none` *(for separate `*.onrender.com` subdomains; note that browsers with strict third-party cookie blocking such as Safari ITP or Incognito may clear cross-site cookies on full page refresh — once you have an institutional custom domain, host `app.<domain>` + `api.<domain>` with `COOKIE_SAMESITE=lax` and `COOKIE_DOMAIN=.<domain>`).*
2. Update **Google Cloud Console → Web OAuth 2.0 Client**:
   - Add `https://<your-coiny-web-url>` under **Authorized JavaScript origins**.
3. **Post-deploy verification checklist**:
   - Open `https://<your-coiny-web-url>/platform/admin` directly and refresh the browser (must load Platform Administration login without 404).
   - Sign in as Platform Admin; confirm Overview KPIs, Pending Requests, and Approved Institutions load from `coiny-backend`.
   - Verify Institution Admin and Teacher accounts are rejected on `/platform/admin`.
   - Submit a test institution registration request, approve it, and confirm the invitation email link opens `https://<your-coiny-web-url>/invitations/accept?token=...`.

**Building Android & Windows releases pointing to the same Render backend:**
Replace `https://YOUR_RENDER_URL` with your actual Render backend HTTPS URL:

```powershell
# Android Release APK
flutter build apk --release `
  --dart-define=COINY_API_BASE_URL=https://YOUR_RENDER_URL `
  --dart-define=COINY_GOOGLE_WEB_CLIENT_ID=<WEB_CLIENT_ID>.apps.googleusercontent.com

# Windows Release Executable
flutter build windows --release `
  --dart-define=COINY_API_BASE_URL=https://YOUR_RENDER_URL `
  --dart-define=COINY_GOOGLE_WINDOWS_CLIENT_ID=<WINDOWS_CLIENT_ID>.apps.googleusercontent.com

# Local Web Production Build (optional; Render Static Site builds automatically via scripts/render_build_web.sh)
flutter build web --release `
  --dart-define=COINY_API_BASE_URL=https://YOUR_RENDER_URL `
  --dart-define=COINY_GOOGLE_WEB_CLIENT_ID=<WEB_CLIENT_ID>.apps.googleusercontent.com
```

Or run the validated release helper script from the repository root (enforces HTTPS and rejects localhost):
```powershell
.\scripts\build_releases.ps1 `
  -ApiBaseUrl "https://YOUR_RENDER_URL" `
  -GoogleWebClientId "<WEB_CLIENT_ID>.apps.googleusercontent.com" `
  -GoogleWindowsClientId "<WINDOWS_CLIENT_ID>.apps.googleusercontent.com"
```

### Step 4: Run Live Deployment Verification Against Render
```powershell
cd backend
.\.venv\Scripts\python.exe scripts/verify_live_deployment.py `
  --base-url https://YOUR_RENDER_URL `
  --web-origin https://YOUR_WEB_URL `
  --expect-production `
  --email admin@your-org.org `
  --run-shared-data-check
```

### Troubleshooting Render Deployments
- **`503 {"database": "unavailable"}` on `/health`**: Verify `DATABASE_URL` is linked to `coiny-db` and confirm a Free PostgreSQL instance has not passed its 30-day expiry.
- **First request slow or times out on Free plan**: Render Free Web Services spin down after 15 minutes idle (30–50s cold start). Coiny's default client timeout is 35s and can be raised via `--dart-define=COINY_API_TIMEOUT_SECONDS=60`.
- **Web CORS or Cookie errors**: Ensure `CORS_ALLOWED_ORIGINS` exactly matches the browser origin (including `https://`, no trailing slash). If Web and API are on separate `*.onrender.com` hostnames, keep `COOKIE_SAMESITE=none` and `COOKIE_SECURE=true`.
- **404 when opening `/invitations/accept?token=...` on Render Static Site**: Add a Render Static Site **Redirect/Rewrite Rule**: Source `/*` → Destination `/index.html` → Action `Rewrite`.

### Switching Back to Local Development
Your local `backend/.env` and local PostgreSQL 18 database remain completely untouched:
```powershell
cd backend
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```
And run Flutter in debug mode without overriding `COINY_API_BASE_URL` (defaults to `http://127.0.0.1:8000` in debug mode only):
```powershell
flutter run -d windows
```

---

## 9. API Endpoint Reference

| Group | Endpoints |
|---|---|
| **Health** | `GET /health` |
| **Auth** | `POST /api/v1/auth/google`, `POST /api/v1/auth/google/desktop-exchange`, `POST /api/v1/auth/login`, `POST /api/v1/auth/register`, `POST /api/v1/auth/email-otp/request`, `POST /api/v1/auth/email-otp/verify`, `POST /api/v1/auth/phone-otp/request`, `POST /api/v1/auth/phone-otp/verify`, `POST /api/v1/auth/refresh`, `POST /api/v1/auth/logout`, `POST /api/v1/auth/password/reset/request`, `POST /api/v1/auth/password/reset/confirm`, `POST /api/v1/auth/password/change` |
| **Invitations** | `POST /api/v1/invitations`, `POST /api/v1/invitations/verify`, `POST /api/v1/invitations/accept` |
| **Account** | `GET /api/v1/users/me`, `GET /api/v1/users/me/permissions`, `POST /api/v1/users/me/link-google`, `POST /api/v1/users/me/link-email`, `POST /api/v1/users/me/link-email/confirm`, `POST /api/v1/users/me/link-phone`, `POST /api/v1/users/me/link-phone/confirm`, `DELETE /api/v1/users/me/identities/{id}` |
| **Institution Onboarding** | `POST /api/v1/institution-registrations`, `GET /api/v1/platform/institution-registrations`, `POST /api/v1/platform/institution-registrations/{id}/approve`, `POST /api/v1/platform/institution-registrations/{id}/reject` |
| **Platform Admin** | `GET/POST /api/v1/platform/institutions`, `PATCH /api/v1/platform/institutions/{id}`, `POST /api/v1/platform/institutions/{id}/verify`, `PATCH /api/v1/platform/institutions/{id}/status`, `GET /api/v1/platform/institutions/{id}/invitations`, `POST /api/v1/platform/institutions/{id}/invitations/{iid}/resend`, `POST /api/v1/platform/institutions/{id}/invitations/{iid}/revoke`, `PATCH /api/v1/platform/users/{id}/status` |
| **Institutions** | `GET /api/v1/institutions/{id}`, `GET/POST /api/v1/institutions/{id}/clusters`, `PATCH /api/v1/institutions/{id}/clusters/{cid}`, `DELETE /api/v1/institutions/{id}/clusters/{cid}/teachers/{tid}`, `GET /api/v1/institutions/{id}/clusters/{cid}/students`, `GET/POST /api/v1/institutions/{id}/students`, `GET/PATCH /api/v1/institutions/{id}/students/{sid}`, `PATCH /api/v1/institutions/{id}/students/{sid}/status`, `POST /api/v1/institutions/{id}/students/{sid}/transfer-cluster`, `GET/POST /api/v1/institutions/{id}/practice-assignments`, `PATCH /api/v1/institutions/{id}/practice-assignments/{aid}`, `GET /api/v1/institutions/{id}/teachers`, `PATCH /api/v1/institutions/{id}/teachers/{tid}/status`, `POST /api/v1/institutions/{id}/assign-teacher-cluster`, `POST /api/v1/institutions/{id}/assign-student-cluster`, `GET /api/v1/institutions/{id}/invitations`, `POST /api/v1/institutions/{id}/invitations/{iid}/resend`, `POST /api/v1/institutions/{id}/invitations/{iid}/revoke`, `GET /api/v1/institutions/{id}/devices`, `POST /api/v1/institutions/{id}/devices/pair`, `POST /api/v1/institutions/{id}/devices/{did}/revoke` |
| **Students (Paired Device)** | `GET /api/v1/students/me`, `GET/PATCH /api/v1/students/{student_id}`, `GET /api/v1/students/{student_id}/practice-assignments` |
