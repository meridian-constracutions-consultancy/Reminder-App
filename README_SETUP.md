# Meridian Constructions Reminder App — Build & Cloud Sync Guide

## 1. Building the Android Mobile APK
```powershell
cd "d:\Reminder App"
flutter doctor --android-licenses   # Accept Android SDK licenses once
flutter build apk --release
```
Output APK path:
`d:\Reminder App\build\app\outputs\flutter-apk\app-release.apk`

## 2. Building the Windows PC `.exe`
Before compiling native Windows desktop plugins on this PC:
1. Enable **Windows Developer Mode** (`start ms-settings:developers` -> Developer Mode: **On**) so Flutter can create plugin symlinks.
2. Install **Visual Studio 2022** (or Build Tools) with the **"Desktop development with C++"** workload.
3. Run:
```powershell
cd "d:\Reminder App"
flutter build windows --release
```
Output EXE folder:
`d:\Reminder App\build\windows\x64\runner\Release\`

## 3. Setting Up PC <-> Mobile Cloud Sync (Supabase)
The app works immediately offline on each device. To sync tenders & reminders automatically between your Windows PC and Android phone:
1. Create a free project at [supabase.com](https://supabase.com).
2. Open **SQL Editor** in Supabase and run the SQL shown inside **Cloud & App -> SQL Setup** in the app.
3. Copy your **Project URL** and **Anon Public Key** from **Project Settings -> API**.
4. Enter them on both PC and Mobile under **Cloud & App**, use the same **Company Workspace Key** (default: `meridian-constructions`), tap **Test Connection**, and **Sync Now**.
