# Igris Frontend

Flutter frontend for the Igris execution planner.

## Runtime configuration

All API calls use `AppConfig.apiBaseUrl`. Configure it at build or run time with:

```bash
--dart-define=API_BASE_URL=https://your-railway-backend.example/api/v1
```

The `/api/v1` suffix is added when omitted. The timeline WebSocket URL is derived from the API URL and automatically uses `wss` for HTTPS. Core app flows use REST and remain available if the WebSocket is disconnected.

Local web:

```bash
flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

Android emulator:

```bash
flutter run -d android --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

## Release builds

Vercel web:

```bash
flutter build web --release --dart-define=API_BASE_URL=https://your-railway-backend.example/api/v1
```

Deploy `build/web`. `vercel.json` provides the SPA route fallback.
Set the Vercel project root to `frontend` and configure `API_BASE_URL`. The
build script installs pinned Flutter `3.41.6` when Flutter is not available.

Android APK:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://your-railway-backend.example/api/v1
```

APK output:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Production builds must use an HTTPS backend URL. Localhost defaults are development fallbacks only.

The MVP APK is debug-signed for direct beta distribution. Replace the signing
configuration before a Play Store release.
