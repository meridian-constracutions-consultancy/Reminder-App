# Meridian Constructions Reminder App — Free Render Web Service & Turso Setup Guide

This software bundles **both** the Flutter Web app UI (`backend/public/`) and the Node.js + Turso backend inside `backend/`, so you can deploy the **entire software on one FREE Render Web Service**!

---

## Option 1 (Recommended): One Free Render Web Service (Web App + Backend + Turso)

1. Go to [https://dashboard.render.com](https://dashboard.render.com) and sign in with GitHub.
2. Click **New + -> Web Service** (or **New + -> Blueprint** using `render.yaml`).
3. Select your GitHub repository: `meridian-constracutions-consultancy/Reminder-App` (`main` branch).
4. Set these exact service fields (or let `render.yaml` auto-fill them):
   - **Root Directory**: `backend`
   - **Runtime**: `Node`
   - **Instance Type**: **Free** (`\$0/month`)
   - **Build Command**: `npm install`
   - **Start Command**: `npm start`
   - **Health Check Path**: `/health`
5. Under **Environment Variables**, paste your **Turso credentials**:
   - `TURSO_DATABASE_URL` = your Turso URL (e.g. `libsql://your-db-yourname.turso.io`)
   - `TURSO_AUTH_TOKEN` = your Turso Read & Write Auth Token
   - `MERIDIAN_API_KEY` = choose any strong secret password/key (or let Render auto-generate it)
   - `ALLOWED_ORIGINS` = `*`
6. Click **Create Web Service**.
   - Render serves the **live Web App** directly at `https://YOUR-APP.onrender.com/`
   - And the Turso database health check is at `https://YOUR-APP.onrender.com/health`!

---

## Option 2: Paste Keys Visually Inside the Software UI

Once you open the software (on Chrome/Web, Android APK, or Windows PC):
- **If on the Login / First-Time Admin Setup screen**: click **`Already have Turso / Render DB? Connect & Sync`** (or **`Connect / Sync Turso Database`**).
- **If already signed in as Admin on Home**: click the **`Cloud Sync`** button at the top-right of the Home banner.

Inside the **Cloud Sync (Render + Turso)** dialog, you can pick either mode:
1. **Render Web Service** *(Best security for teams — Turso token stays hidden on Render)*:
   - **Render Backend URL**: `https://YOUR-APP.onrender.com` *(auto-filled when opened from Render!)*
   - **Render MERIDIAN_API_KEY**: paste the `MERIDIAN_API_KEY` you set on Render
   - **Company Workspace ID**: `meridian-constructions`
2. **Direct Turso Database (Paste Token)** *(Connects straight to Turso with no intermediate key)*:
   - Select the **`Direct Turso Database (Paste Token)`** chip
   - **Turso Database URL**: paste your `libsql://your-db-org.turso.io` URL
   - **Turso Auth Token**: paste your `TURSO_AUTH_TOKEN`
   - **Company Workspace ID**: `meridian-constructions`

Click **Test Connection**, then **Save & Sync Now**! Your reminders, Admin account, and Employee profiles immediately store in and sync with your Turso database.

---

## Rebuilding Web / APK / Windows EXE
- **Update Web Bundle for Render**:
  ```powershell
  cd "d:\Reminder App"
  flutter build web --release
  Copy-Item -Path "d:\Reminder App\build\web\*" -Destination "d:\Reminder App\backend\public\" -Recurse -Force
  ```
- **Android APK**:
  ```powershell
  flutter build apk --release
  ```
- **Windows PC `.exe`**: Requires Windows Developer Mode On + Visual Studio 2022 C++ Desktop workload, then `flutter build windows --release`.
