# ReelGatha — Setup Guide

This guide documents the tools installed on your Windows development machine, how to run ReelGatha right now on Chrome or an Android phone, and how future cloud services will be connected safely.

---

## 1. Environment Status (Verified)

| Tool | Status | Location / Version |
|---|---|---|
| **Git** | Installed | `2.56.1` |
| **Flutter SDK & Dart** | Installed | `Flutter 3.50.4` (`stable`), `Dart 3.14.4` at `C:\src\flutter` |
| **Java JDK 17** | Installed | `Temurin 17.0.21.1+2` at `C:\src\jdk-17` (`JAVA_HOME`) |
| **Android SDK & Tools** | Installed | `Android SDK 36.0.0`, `build-tools 36.0.0`, `platform-tools` (`adb`), `NDK 28.2.13676358` at `%LOCALAPPDATA%\Android\Sdk` (`ANDROID_HOME`) |
| **Google Chrome** | Installed | `Google Chrome` (ready for instant Flutter Web preview) |
| **Node.js & npm** | Installed | `v26.14.0` / `11.21.3` (needed later in Phase 6 for Next.js Admin) |
| **Python** | Installed | `3.14.10` |
| **VS Code** | Installed | Code editor |

User environment variables (`PATH`, `JAVA_HOME`, `ANDROID_HOME`) have been configured in your Windows User profile. **Open a new PowerShell window** whenever you want those updated variables to take effect automatically.

> **Important Note on OneDrive Folder:** Your workspace is inside `C:\Users\kotha\OneDrive\Desktop\ReelGatha`. If OneDrive ever complains or locks files inside `mobile\build\` during heavy Android builds, pause OneDrive sync temporarily while compiling.

---

## 2. Running ReelGatha Right Now (Phase 1)

### Option A: Preview Immediately in Google Chrome
Open a **new PowerShell window** and run:
```powershell
cd c:\Users\kotha\OneDrive\Desktop\ReelGatha\mobile
flutter run -d chrome
```

### Option B: Run on Your Android Phone (Recommended for Vertical Drama Feel)
1. On your Android phone, open **Settings -> About phone** and tap **Build number** 7 times to enable **Developer options**.
2. Open **Developer options** and turn on **USB debugging**.
3. Connect your phone via USB cable and tap **Allow USB debugging** on the phone prompt.
4. Verify your phone appears and launch the app:
   ```powershell
   adb devices
   cd c:\Users\kotha\OneDrive\Desktop\ReelGatha\mobile
   flutter run
   ```

### Option C: Install the Built Debug APK Manually
The verified debug APK was generated at:
`mobile\build\app\outputs\flutter-apk\app-debug.apk`

---

## 3. Running Automated Checks
```powershell
cd c:\Users\kotha\OneDrive\Desktop\ReelGatha\mobile
flutter analyze
flutter test
```

---

## 4. Future Cloud Credentials (DO NOT Add Until Phases 3–6)

Never commit API keys or secrets to Git. When we reach each integration phase, you will create accounts and provide environment config safely:
1. **Supabase (Phase 3):** Project URL + public `anon` key (mobile) and `service_role` key (backend only).
2. **Cloudflare Stream (Phase 4):** Stream API token + signing keys (backend only).
3. **Google AdMob (Phase 5):** Official **Test Ad Unit IDs** during all development/testing.
4. **Google Play Billing & RevenueCat (Phase 5):** Closed Testing products (`₹2` series unlock, `₹699/mo` optional subscription) verified on backend only.
