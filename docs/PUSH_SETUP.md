# Push notifications setup

## Why they did not show

The app only showed **local** alerts while open (API poll every 8s).  
**True push** (app closed / background) needs Firebase Cloud Messaging:

1. Device FCM token registered via `POST /push-tokens`
2. Server env `FIREBASE_SERVICE_ACCOUNT_JSON` + `SUPABASE_SERVICE_ROLE_KEY` on Vercel

Without those, nothing reaches the phone when the app is killed.

## What you must add (once)

### 1. Firebase Android app

1. Open [Firebase Console](https://console.firebase.google.com) → your project (or create one).
2. Add Android app with package name: `com.example.allo_coursier_app`
3. Download `google-services.json`
4. Put it at: `android/app/google-services.json`

### 2. Server (Vercel / alloCoursier)

Set:

```text
FIREBASE_SERVICE_ACCOUNT_JSON={"type":"service_account",...}
SUPABASE_SERVICE_ROLE_KEY=...
```

Use a Firebase **service account** JSON (Project settings → Service accounts → Generate new private key). Put it on **one line** in the env var.

### 3. Rebuild & publish APK

```bash
flutter build apk --release --split-per-abi
```

Upload `app-arm64-v8a-release.apk` as `allo-coursier.apk` to Supabase Storage `app-downloads`.

## After setup

- Login → app gets FCM token → registers with API  
- Status changes create `app_notifications` → server sends FCM  
- Foreground: also shown via local notification channel `allo_coursier_channel`
