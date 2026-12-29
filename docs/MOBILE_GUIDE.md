# Mobile App Guide (Flutter — Android & iOS)

- **Package / Bundle ID:** `kh.cybershield.app`
- **Framework:** Flutter 3.44.8 / Dart 3.12.2 (`mobile/`)
- **State & Networking:** Riverpod (`flutter_riverpod`), GoRouter (`go_router`), Dio (`dio` with serialized single-flight 401 refresh lock), Freezed (`2.5.8`), `flutter_secure_storage`, SQLite (`sqflite`)
- **Localization & Typography:** Khmer (`km`) default + English (`en`), Light/Dark/System themes, bundled `NotoSansKhmer-Regular.ttf` and `NotoSans-Regular.ttf` in `mobile/assets/fonts/`.

## Shared Detection Data & Offline Engine

- `shared/security_data.json` is referenced directly via the local path package `cybershield_shared` (`shared/pubspec.yaml`), ensuring **zero duplication** between backend and mobile.
- When the server is unreachable, message, URL, QR/KHQR, and SHA-256/filename file checks automatically fall back to the pure-Dart offline engine (`mobile/lib/core/offline/`).
- Every offline result displays an explicit offline warning banner and limitation note. Unknown URLs return `unknown`, never `safe`.
- `mobile/test/offline_engine_test.dart` runs 51 unit tests mirroring `backend/app/tests/test_engines.py` (Khmer + English scam rules including zero-width space normalization, homoglyph/Cyrillic brand detection, decimal/hex IPv4, CRC-16 vector `123456789 -> 29B1`, Khmer KHQR merchant name character counting `ហាងសុខ`, tampering detection, redaction, and SHA-256).

## Client Safety Invariants

- **Never opens scanned URLs:** URLs are displayed defanged (`hxxps://...[.]...`) inside `SelectableText`, never clickable links.
- **Never initiates payments:** KHQR/EMVCo parsing displays merchant name, city, amount, currency, and CRC validity with an explicit "Merchant identity is NOT verified" warning.
- **Never uploads without consent:** Screenshot OCR, external AI analysis, and full file upload each show an explicit consent dialog before transmission.
- **Graceful unconfigured features:** The app builds and runs without Firebase (`google-services.json` / `GoogleService-Info.plist`), Google Sign-In, or Apple Sign-In credentials. Unconfigured features remain hidden unless enabled via `--dart-define`.

## Android Configuration & Builds

- **Share Intents (`ACTION_SEND`):** `MainActivity.kt` handles shared text, URLs, and images from Telegram, Facebook, SMS, and browsers via `MethodChannel("kh.cybershield.app/share")`.
- **Deep Links / App Links:** Supports `cybershield://` and `https://cybershield.kh` (`autoVerify="true"`).
- **Biometrics:** `MainActivity` extends `FlutterFragmentActivity` for `local_auth`.
- **Cleartext HTTP Policy:** `src/main/res/xml/network_security_config.xml` sets `cleartextTrafficPermitted="false"` for all release builds. Only `src/debug/res/xml/network_security_config.xml` permits cleartext HTTP to `127.0.0.1`, `localhost`, and `10.0.2.2` for local development via `adb reverse tcp:18080 tcp:18080`.

### Build Commands (Windows PowerShell)

```powershell
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
cd mobile
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://api.cybershield.kh/api/v1
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.cybershield.kh/api/v1
```

## iOS Source Preparation (macOS Required for IPA)

> **Important:** Because this project was developed on Windows without macOS/Xcode hardware, **no iOS IPA was built or signed**. All iOS source files and Xcode project targets are prepared for compilation on macOS.

Prepared iOS files:
- `ios/Runner/Info.plist`: Khmer (`km`) + English (`en`) localizations, `cybershield://` URL scheme, ATS enforcing HTTPS (`NSAllowsArbitraryLoads = false`), camera / Face ID / photo library usage descriptions.
- `ios/Runner/Runner.entitlements`: App Group (`group.kh.cybershield.app`) and Associated Domains (`applinks:cybershield.kh`).
- `ios/Runner/AppDelegate.swift`: Reads shared payloads from App Group `UserDefaults` and delivers them over `kh.cybershield.app/share`.
- `ios/ShareExtension/`: `ShareViewController.swift`, `Info.plist`, `ShareExtension.entitlements` (wired into `ios/Runner.xcodeproj/project.pbxproj` via Ruby `xcodeproj` gem).

To build and sign on macOS:
1. Open `mobile/ios/Runner.xcworkspace` in Xcode, select your Apple Developer Team for both `Runner` (`kh.cybershield.app`) and `ShareExtension` (`kh.cybershield.app.ShareExtension`).
2. Run `cd mobile && flutter build ipa --release --dart-define=API_BASE_URL=https://api.cybershield.kh/api/v1`.

## Content Notices

- **Khmer Editorial Review:** All Khmer strings were drafted by AI and require native Khmer editor review before store submission.
- **No Educational Videos:** Academy lessons are text-based with an optional `video_url` field; no video assets were produced for v1.0.
