# Meridian Constructions Reminder App — Complete Render & Turso Deployment Guide

This guide explains how to:
1. Create a new **Turso** (libSQL) database.
2. Deploy the Meridian backend API on **Render** and connect it to Turso.
3. Build & deploy the Android APK, Web app, and connect them to your Render backend.

---

## Step 1: Create a New Turso Database

You can create the Turso database either via the **Turso Web Dashboard** (easiest) or **Turso CLI**.

### Option A: Using the Turso Web Dashboard (No CLI needed)
1. Go to [https://app.turso.tech](https://app.turso.tech) and sign in (using GitHub or Google).
2. Click **Create Database**.
3. Enter a database name, e.g. `meridian-reminders`.
4. Choose the cloud region closest to your office/users (e.g. **Mumbai (`bom`)** or **Singapore (`sin`)**) and click **Create Database**.
5. Open your new database dashboard and click **Connect** (or **Tokens** -> **Create Token**):
   - Copy the **Database URL** (starts with `libsql://...`, e.g. `libsql://meridian-reminders-yourname.turso.io`).
   - Click **Create Token** (choose **Read & Write** access, set expiration to **Never** for continuous backend sync) and copy the generated **`TURSO_AUTH_TOKEN`**.

### Option B: Using the Turso CLI
1. Install Turso CLI (on macOS/Linux/WSL):
   ```bash
   curl -sSfL https://get.tur.so/install.sh | bash
   ```
   Or on Windows (with `winget`):
   ```powershell
   winget install turso.turso
   ```
2. Sign in:
   ```bash
   turso auth login
   ```
3. Create your database:
   ```bash
   turso db create meridian-reminders
   ```
4. Get your Database URL:
   ```bash
   turso db show meridian-reminders --url
   ```
5. Create a permanent Auth Token:
   ```bash
   turso db tokens create meridian-reminders
   ```
6. Save both values (`TURSO_DATABASE_URL` and `TURSO_AUTH_TOKEN`) safely. You do **not** need to run any manual SQL scripts — the backend automatically creates the `meridian_reminders` and `meridian_profiles` tables on startup!

---

## Step 2: Deploy the Backend on Render & Connect to Turso

The repository already includes a ready-to-deploy Node.js backend in `backend/` and a Blueprint config in `render.yaml`.

### Option A: Blueprint Deploy (Recommended — 1-Click Setup)
1. Ensure all your latest code (including `backend/` and `render.yaml`) is pushed to your GitHub repository:
   `https://github.com/meridian-constracutions-consultancy/Reminder-App`
2. Go to [https://dashboard.render.com](https://dashboard.render.com) and sign in with GitHub.
3. Click **New +** -> **Blueprint**.
4. Select your GitHub repository `Reminder-App`.
5. Render reads `render.yaml` automatically (`rootDir: backend`, `buildCommand: npm install`, `startCommand: npm start`).
6. Fill in the prompted Environment Variables:
   - `TURSO_DATABASE_URL`: paste your `libsql://...` URL from Step 1.
   - `TURSO_AUTH_TOKEN`: paste your Turso token from Step 1.
   - `MERIDIAN_API_KEY`: Render auto-generates a strong secret key (or enter your own secret key). Copy this value to enter inside the app later!
7. Click **Apply / Deploy**.

### Option B: Manual Web Service Setup on Render
1. In Render Dashboard, click **New +** -> **Web Service**.
2. Connect your GitHub repo (`Reminder-App`).
3. Configure service settings:
   - **Name**: `meridian-reminder-backend`
   - **Region**: Same region as or close to your Turso database (e.g. Singapore).
   - **Branch**: `main`
   - **Root Directory**: `backend`
   - **Runtime**: `Node`
   - **Build Command**: `npm install`
   - **Start Command**: `npm start`
   - **Health Check Path**: `/health`
4. Open the **Environment** tab and add these Environment Variables:
   - `NODE_VERSION` = `20`
   - `TURSO_DATABASE_URL` = `libsql://meridian-reminders-...turso.io`
   - `TURSO_AUTH_TOKEN` = `<your_turso_auth_token>`
   - `MERIDIAN_API_KEY` = `<your_chosen_secret_api_key>`
   - `ALLOWED_ORIGINS` = `*`
5. Click **Create Web Service**.

### Verify Render + Turso Connection
Once Render finishes deploying, copy your service URL (e.g. `https://meridian-reminder-backend.onrender.com`) and open:
`https://YOUR-RENDER-URL.onrender.com/health`

You should see:
```json
{
  "ok": true,
  "service": "meridian-reminder-backend",
  "database": "turso-libsql",
  "connected": true
}
```
At this point, `meridian_reminders` and `meridian_profiles` are automatically created inside your Turso database!

---

## Step 3: Connect the Meridian App to Render & Turso

1. Open the **Meridian Constructions Reminder App** (Android APK, Windows PC, or Web) and sign in as **Admin**.
2. On the **Home** screen, click **Cloud Sync**.
3. Enter your credentials:
   - **Render Backend URL**: `https://YOUR-RENDER-URL.onrender.com`
   - **API Key**: the `MERIDIAN_API_KEY` you set in Render Environment Variables
   - **Company Workspace ID**: `meridian-constructions` (must match across all devices that share data)
4. Click **Test Connection** — it verifies HTTPS connectivity and confirms Turso database readiness.
5. Click **Save & Sync Now**.
   - Every reminder created, updated, or deleted and every employee profile created or deleted will automatically sync to your Render -> Turso database while continuing to work 100% offline locally.

*(Optional for pre-configured builds)*: You can bake your default URL/key at build time using Dart defines:
```powershell
flutter build apk --release --dart-define=MERIDIAN_API_URL=https://YOUR-RENDER-URL.onrender.com --dart-define=MERIDIAN_API_KEY=your_api_key
```

---

## Step 4: Deploy / Distribute the Frontend Software

### A. Android Mobile APK
```powershell
cd "d:\Reminder App"
flutter build apk --release
```
Install `d:\Reminder App\build\app\outputs\flutter-apk\app-release.apk` on your Android phones, grant **Offline Alarm** permissions on Home, and set phone Battery usage to **Unrestricted** so closed-app offline alarms ring reliably.

### B. Web Version (Deploy to Render Static Site or Run Locally)
You can also host the Flutter web build on **Render** as a Static Site:
1. Build web locally: `flutter build web --release` (or connect a Static Site in Render using Flutter/Docker, or upload `build/web/`).
2. Or run locally on PC Chrome:
```powershell
cd "d:\Reminder App"
flutter run -d chrome --web-port=8099
```

### C. Windows PC `.exe`
1. Enable **Windows Developer Mode** (`start ms-settings:developers` -> **On**).
2. Install **Visual Studio 2022** with **"Desktop development with C++"**.
3. Build:
```powershell
cd "d:\Reminder App"
flutter build windows --release
```
Output executable folder: `d:\Reminder App\build\windows\x64\runner\Release\`.
