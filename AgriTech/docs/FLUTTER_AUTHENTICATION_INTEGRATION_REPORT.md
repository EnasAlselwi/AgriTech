# AgriTech Flutter — Authentication Integration Report

- **Date:** 2026-12-05
- **Project:** `C:\Users\PC\StudioProjects\agritech` (Flutter 3.32.4, Dart 3.8.1, AGP 8.7.3, Kotlin 2.1.0, Gradle 8.12)
- **Authoritative Backend Contract:** [`docs/backend-contract/AgriTech_API_v2.0.0.yaml`](file:///c:/Users/PC/StudioProjects/agritech/docs/backend-contract/AgriTech_API_v2.0.0.yaml) & [`docs/backend-contract/SOCIAL_AUTHENTICATION_BACKEND_REPORT.md`](file:///c:/Users/PC/StudioProjects/agritech/docs/backend-contract/SOCIAL_AUTHENTICATION_BACKEND_REPORT.md)
- **Laravel Backend Modified:** **No** (strictly Flutter-only implementation)
- **Verification Summary:** `flutter pub get` succeeded, `flutter analyze` (`No issues found!`), `flutter test` (`21/21` passed with mocked HTTP and Firebase/social clients)
- **Live Provider Status:** **Pending manual Firebase (`google-services.json` + `FIREBASE_PROJECT_ID`) and Meta Developer Console (`facebook_app_id`, `facebook_client_token`, key hashes) configuration.** Real external Google and Facebook sign-in have **not** been live-tested yet.

---

## 1. Initial Project Audit

Before modifying any files, the Flutter workspace and backend contract were inspected:

- **`pubspec.yaml`:** Contained only `flutter`, `flutter_localizations`, `cupertino_icons`, `flutter_test`, and `flutter_lints`. Zero HTTP, secure storage, Firebase, Google Sign-In, or Facebook Login packages were installed.
- **Auth & State:** `LoginPage` relied on synchronous hardcoded credentials in `DemoAuthService` (`isDemoAuthEnabled = !kReleaseMode || true`), `RegisterPage` mutated in-memory `AppState` fields without calling any API and lacked `username`, `phone`, and `buyer`/`farmer` role selection, and `SocialAuthButtons` displayed placeholder SnackBar toasts.
- **Session & Storage:** No token storage, no Sanctum Bearer interceptor, no startup session restoration, and no `401` expiration handling existed.
- **Android & Firebase:** `android/app/src/main/AndroidManifest.xml` declared only `CAMERA` (missing `INTERNET` and `ACCESS_NETWORK_STATE`); `minSdk` was `flutter.minSdkVersion`; no `google-services.json`, `lib/firebase_options.dart`, `com.google.gms.google-services` Gradle plugin, or Facebook `strings.xml` existed.
- **Backend Contract (`AgriTech_API_v2.0.0.yaml`):**
  - Base URL prefix: `/api/v1`
  - Endpoints: `POST /auth/register`, `POST /auth/login`, `POST /auth/social` (`provider`: `google` | `facebook`), `POST /auth/google`, `POST /auth/logout`, `GET /auth/me`
  - `RegisterRequest`: required `[username, first_name, last_name, email, password]`, optional `phone`, `role` in `[farmer, buyer]` (never `admin`)
  - Social auth is strictly **buyer-only** via server-verified Firebase ID Token → Laravel Sanctum Bearer token.

---

## 2. Files Created and Modified

### Created
1. [`lib/core/config/api_config.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/core/config/api_config.dart) — Configurable base URL (`--dart-define=API_BASE_URL=...`), platform-aware development defaults, timeouts, and `/api/v1/auth/*` path constants.
2. [`lib/core/errors/api_exception.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/core/errors/api_exception.dart) — Typed `ApiException` & `ApiErrorType` mapping HTTP `401`/`403`/`409`/`422`/`503`, timeouts, network errors, cancellations, and provider errors to clear Arabic messages.
3. [`lib/core/auth/auth_user.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/core/auth/auth_user.dart) — `UserRole` (`farmer`, `admin`, `buyer`), `SocialAuthProvider` (`google`, `facebook`), `FarmerProfileModel`, `BuyerProfileModel`, `AuthUser`, and `AuthSession` aligned 1:1 with OpenAPI v2.0.0 schemas.
4. [`lib/services/storage/secure_token_storage.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/services/storage/secure_token_storage.dart) — `TokenStorage` interface, `FlutterSecureTokenStorage` (encrypted Android SharedPreferences / Keychain), and `InMemoryTokenStorage` for tests.
5. [`lib/services/network/api_client.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/services/network/api_client.dart) — Centralized `Dio` client with Bearer token interceptor, timeouts, `401` unauthorized callback, and consistent error mapping.
6. [`lib/features/auth/data/social_auth_provider_client.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/data/social_auth_provider_client.dart) — `SocialIdentityClient` abstraction and `FirebaseSocialIdentityClient` implementing Google Sign-In + Firebase Auth and Facebook Login (`['email', 'public_profile']`) + Firebase Auth.
7. [`lib/features/auth/data/auth_service.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/data/auth_service.dart) — Low-level HTTP service for `/auth/login`, `/auth/register`, `/auth/social`, `/auth/google`, `/auth/me`, and `/auth/logout`.
8. [`lib/features/auth/data/auth_repository.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/data/auth_repository.dart) — Orchestrator for login, registration, Google/Facebook social exchange, secure Sanctum token persistence, `/auth/me` profile fetch, session restoration, expired token cleanup, and logout.
9. [`lib/features/auth/presentation/pages/buyer_home_page.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/presentation/pages/buyer_home_page.dart) — Minimal, on-brand authenticated Buyer landing view displaying verified buyer profile, missing-phone checkout notice, and logout.
10. [`android/app/src/main/res/values/strings.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/res/values/strings.xml) — Non-secret Android placeholder strings for Meta/Facebook Login SDK (`facebook_app_id`, `fb_login_protocol_scheme`, `facebook_client_token`).
11. [`test/auth_integration_test.dart`](file:///c:/Users/PC/StudioProjects/agritech/test/auth_integration_test.dart) — 12 automated unit and widget tests covering all authentication flows with mocked HTTP and social clients.
12. [`docs/FLUTTER_AUTHENTICATION_INTEGRATION_REPORT.md`](file:///c:/Users/PC/StudioProjects/agritech/docs/FLUTTER_AUTHENTICATION_INTEGRATION_REPORT.md) — This report.

### Modified
1. [`pubspec.yaml`](file:///c:/Users/PC/StudioProjects/agritech/pubspec.yaml) — Added `dio`, `flutter_secure_storage`, `firebase_core`, `firebase_auth`, `google_sign_in`, and `flutter_facebook_auth`.
2. [`android/settings.gradle.kts`](file:///c:/Users/PC/StudioProjects/agritech/android/settings.gradle.kts) — Declared `com.google.gms.google-services` (`4.4.2`, `apply false`).
3. [`android/app/build.gradle.kts`](file:///c:/Users/PC/StudioProjects/agritech/android/app/build.gradle.kts) — Set `minSdk = maxOf(flutter.minSdkVersion, 23)` and conditionally applied `com.google.gms.google-services` when `android/app/google-services.json` is present.
4. [`android/app/src/main/AndroidManifest.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/AndroidManifest.xml) — Added `INTERNET`, `ACCESS_NETWORK_STATE`, Facebook SDK `<meta-data>` (`AutoInitEnabled=false` until Meta credentials are configured), `FacebookActivity`, `CustomTabActivity`, and `<queries>` provider declaration.
5. [`android/app/src/debug/AndroidManifest.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/debug/AndroidManifest.xml) — Enabled `android:usesCleartextTraffic="true"` in **debug builds only** for local HTTP Laravel testing.
6. [`lib/core/auth/demo_auth_service.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/core/auth/demo_auth_service.dart) — Re-exported canonical `UserRole` from `auth_user.dart` and disabled `isDemoAuthEnabled = false`.
7. [`lib/core/auth/role_guard.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/core/auth/role_guard.dart) — Updated role redirect routing to support `farmer`, `admin`, and `buyer` via `AppRoutes.homeRouteForRole`.
8. [`lib/core/config/app_state.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/core/config/app_state.dart) — Integrated `ApiClient` & `AuthRepository` directly into the existing root `ChangeNotifier` (`AppState`) with `AuthStatus`, `currentUser`, `restoreSession()`, `loginWithEmail()`, `registerWithEmail()`, `signInWithGoogle()`, `signInWithFacebook()`, `refreshCurrentUser()`, `logout()`, and `handleSessionExpired()`.
9. [`lib/routes/app_routes.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/routes/app_routes.dart) & [`lib/routes/app_pages.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/routes/app_pages.dart) — Added `AppRoutes.buyerHome` (`/buyer/home`) and `AppRoutes.homeRouteForRole(UserRole)`.
10. [`lib/shared/widgets/social_auth_buttons.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/shared/widgets/social_auth_buttons.dart) — Added loading/disabled states and widget keys while preserving existing visual design.
11. [`lib/features/auth/presentation/pages/login_page.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/presentation/pages/login_page.dart) — Wired email/password login, Google sign-in, Facebook sign-in, loading spinners, duplicate-submit protection, expired-session notice, and Arabic error display.
12. [`lib/features/auth/presentation/pages/register_page.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/presentation/pages/register_page.dart) — Wired farmer/buyer registration (`username`, `first_name`, `last_name`, `email`, optional `phone`, `password`, `role`) and Google/Facebook buyer social sign-in.
13. [`lib/shared/dialogs/agritech_modals.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/shared/dialogs/agritech_modals.dart) — Connected logout confirmation dialog to `await appState.logout()`.
14. [`lib/main.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/main.dart) — Added safe startup `Firebase.initializeApp()`, root `navigatorKey`, automatic startup session restoration, and `401` session-expired redirect.
15. [`test/widget_test.dart`](file:///c:/Users/PC/StudioProjects/agritech/test/widget_test.dart) — Updated login RBAC test to inject mocked HTTP API responses instead of hardcoded demo credentials.

---

## 3. Authentication Architecture

```text
UI (LoginPage / RegisterPage / BuyerHomePage / LogoutDialog)
        │
        ▼
AppState (ChangeNotifier via AppStateScope)
        │
        ▼
AuthRepository
   ├──► SocialIdentityClient (FirebaseSocialIdentityClient)
   │       ├── GoogleSignIn  ──► FirebaseAuth ──► Firebase ID Token (ephemeral)
   │       └── FacebookAuth  ──► FirebaseAuth ──► Firebase ID Token (ephemeral)
   ├──► AuthService (/auth/login, /auth/register, /auth/social, /auth/me, /auth/logout)
   │       └──► ApiClient (Dio + Bearer Interceptor + 401 Handler + Timeouts)
   └──► TokenStorage (FlutterSecureTokenStorage — Sanctum Token ONLY)
```

---

## 4. API Integration Details

- **Configurable Base URL (`ApiConfig.baseUrl`):**
  - Override via `--dart-define=API_BASE_URL=http://<PC_WIFI_IPV4>:8000/api/v1` (physical Android device) or staging URL.
  - Default on Android emulator: `http://10.0.2.2:8000/api/v1`.
  - Default on Windows / desktop / iOS simulator / Web: `http://127.0.0.1:8000/api/v1`.
- **Timeouts:** Connect `15s`, Send `15s`, Receive `20s`.
- **Implemented Endpoints:**
  - `POST /api/v1/auth/login` — `{ email, password }` → stores Sanctum token → fetches `GET /api/v1/auth/me`.
  - `POST /api/v1/auth/register` — `{ username, first_name, last_name, email, password, role, phone? }` (never `admin`) → stores Sanctum token → fetches `GET /api/v1/auth/me`.
  - `POST /api/v1/auth/social` — `{ provider: "google" | "facebook", id_token }` → stores Sanctum token → fetches `GET /api/v1/auth/me`.
  - `GET /api/v1/auth/me` — Retrieves authenticated `User` with nested `farmer` and `buyer` profiles.
  - `POST /api/v1/auth/logout` — Revokes current Sanctum access token before clearing local credentials.

---

## 5. Google Integration

1. Invokes `GoogleSignIn(scopes: ['email', 'profile']).signIn()`.
2. Exchanges Google credentials via `GoogleAuthProvider.credential(...)` → `FirebaseAuth.instance.signInWithCredential(...)`.
3. Obtains a fresh Firebase ID Token via `user.getIdToken(true)`.
4. Sends `{ "provider": "google", "id_token": firebaseIdToken }` to `POST /api/v1/auth/social`.
5. Persists **only** the returned Laravel Sanctum token in `FlutterSecureTokenStorage` (never the Firebase ID token).
6. Calls `GET /api/v1/auth/me`, updates `AppState`, and routes the buyer to `AppRoutes.buyerHome`.
7. Handles user cancellation, unconfigured Firebase, network errors, non-buyer `403`, conflict `409`, and server `503` (cleaning up Firebase auth session on backend rejection).

---

## 6. Facebook Integration

1. Invokes `FacebookAuth.instance.login(permissions: ['email', 'public_profile'])`.
2. Handles `LoginStatus.cancelled`, `LoginStatus.failed` (denied permissions / missing Meta config), and missing access token.
3. Exchanges Facebook access token via `FacebookAuthProvider.credential(token)` → `FirebaseAuth.instance.signInWithCredential(...)`.
4. Obtains a fresh Firebase ID Token via `user.getIdToken(true)` without trusting Facebook client profile fields.
5. Sends `{ "provider": "facebook", "id_token": firebaseIdToken }` to `POST /api/v1/auth/social`.
6. Persists **only** the Laravel Sanctum token, fetches `GET /api/v1/auth/me`, updates `AppState`, and navigates to `AppRoutes.buyerHome`.
7. Handles missing/unverified Facebook email (`403`), non-buyer rejection (`403`), `account-exists-with-different-credential` / UID conflict (`409`), and server `503`.

---

## 7. Secure Token Management

- Backed by `flutter_secure_storage` (`AndroidOptions(encryptedSharedPreferences: true)` / Keychain). No plain `SharedPreferences` is used for tokens.
- `ApiClient` reads the Sanctum token dynamically in its request interceptor and attaches `Authorization: Bearer <token>` on authenticated requests.
- Firebase ID tokens are kept strictly in memory during the single `POST /api/v1/auth/social` exchange and are never persisted as app API tokens.
- On `POST /api/v1/auth/logout` or `401 Unauthorized`, the stored Sanctum token is immediately deleted and social providers are signed out best-effort.

---

## 8. Session Restoration

- On production startup (`MyApp(restoreSessionOnStart: true)`), `_restoreSavedSession()` runs `AppState.restoreSession()`:
  1. Reads the stored Sanctum token from `TokenStorage`. If absent, stays on `LoginPage`.
  2. Calls `GET /api/v1/auth/me` with Bearer token.
  3. On `200` with `account_status == 'active'`, hydrates `AppState` and navigates to `AppRoutes.homeRouteForRole(user.role)` (`/admin/dashboard`, `/home`, or `/buyer/home`).
  4. On `401` / `403`, deletes the stale token, marks `sessionExpired = true`, and surfaces an Arabic re-login message on `LoginPage`.
  5. On transient network/timeout errors, preserves the stored token (does not destructively wipe it) so future SQLite offline-first sessions remain intact.

---

## 9. Android Configuration

- **Permissions (`AndroidManifest.xml`):** Added `INTERNET` and `ACCESS_NETWORK_STATE`.
- **Debug HTTP Support (`android/app/src/debug/AndroidManifest.xml`):** Added `android:usesCleartextTraffic="true"` for debug builds only (keeps release HTTPS-only).
- **Min SDK (`android/app/build.gradle.kts`):** Raised to `maxOf(flutter.minSdkVersion, 23)`.
- **Google Services Plugin:** Declared `com.google.gms.google-services` `4.4.2` in `settings.gradle.kts` and conditionally applied in `app/build.gradle.kts` once `android/app/google-services.json` is added.
- **Facebook SDK Manifest & Resources:** Added `strings.xml` placeholders, `FacebookActivity`, `CustomTabActivity`, `<queries>` entry, and `com.facebook.sdk.AutoInitEnabled=false` so the app does not crash before Meta credentials are configured.

---

## 10. Commands Executed

1. `flutter --version` → Flutter `3.32.4` / Dart `3.8.1`
2. `flutter pub get` → Exited `0` (resolved `dio 5.11.1`, `flutter_secure_storage 9.2.4`, `firebase_core 3.15.2`, `firebase_auth 5.7.0`, `google_sign_in 6.3.0`, `flutter_facebook_auth 7.1.5`)
3. `dart format lib/ test/` → Formatted 58 files cleanly
4. `flutter analyze` → `No issues found! (ran in 2.8s)`
5. `flutter test` → `00:12 +21: All tests passed!`

---

## 11. Test Results

All **21 automated tests** passed (`0` failures, `0` errors):
- **`test/auth_integration_test.dart` (12 tests):**
  - Email login (`POST /auth/login` + `GET /auth/me` Bearer verification + token storage)
  - Farmer & Buyer registration (exact OpenAPI payloads, optional phone, admin role rejection)
  - Google social auth (`POST /auth/social`, Sanctum vs. Firebase token isolation, cancellation, `403` non-buyer cleanup)
  - Facebook social auth (`POST /auth/social`, `provider: 'facebook'`, missing/unverified email `403`, UID conflict `409`)
  - Invalid credentials (`401`) and network timeout error mapping
  - Token storage, startup session restoration, logout revocation & cleanup, and expired token (`401`) handling
  - `ApiClient` `401` interceptor → `AppState.handleSessionExpired()` redirect
  - UI widget flows: `LoginPage` Facebook sign-in → `BuyerHomePage` → Logout → `LoginPage`; startup session restoration → `HomePage`; `RegisterPage` Buyer registration → `BuyerHomePage`
- **`test/widget_test.dart` (9 tests):**
  - All existing Farmer, Settings, Modals, Camera/Diagnosis, Admin, and RBAC widget tests passed with mocked API authentication.

---

## 12. Manual Configuration Still Required

### Firebase Console & Flutter Project
1. Create/select the Firebase project and register Android app `com.agritech.agritech`.
2. Add both **Debug** and **Release** SHA-1 and SHA-256 signing fingerprints in Firebase Console → Project Settings → Android App.
3. Download **`google-services.json`** and place it at `android/app/google-services.json` (Gradle will automatically apply `com.google.gms.google-services`).
4. In Firebase Console → **Authentication → Sign-in method**:
   - Enable **Google** provider.
   - Enable **Facebook** provider with Meta **App ID** and **App Secret**.
   - Under **Authentication → Settings → User account linking**, enable *"Prevent creation of multiple accounts with the same email address"*.
5. Set `FIREBASE_PROJECT_ID=<your-project-id>` in the Laravel backend `.env` and run `php artisan config:clear`.

### Meta / Facebook Developer Console & Android
1. Create a Facebook Login app in [Meta for Developers](https://developers.facebook.com/).
2. Add the **Android** platform (`com.agritech.agritech`, activity `com.agritech.agritech.MainActivity`) and register Android **Debug & Release Key Hashes**.
3. Copy **App ID** and **Client Token** into [`android/app/src/main/res/values/strings.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/res/values/strings.xml) (replacing `YOUR_FACEBOOK_APP_ID`, `fbYOUR_FACEBOOK_APP_ID`, and `YOUR_FACEBOOK_CLIENT_TOKEN`).
4. Once real Meta credentials are entered in `strings.xml`, change `com.facebook.sdk.AutoInitEnabled` in [`AndroidManifest.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/AndroidManifest.xml) from `false` to `true` (or initialize explicitly).
5. Ensure `email` and `public_profile` permissions are configured and the Firebase OAuth Redirect URI (`https://<FIREBASE_PROJECT_ID>.firebaseapp.com/__/auth/handler`) is added in Facebook Login Settings.

### Running Against Local Laravel Server
- **Android Emulator:** `flutter run` (defaults to `http://10.0.2.2:8000/api/v1`)
- **Physical Android Device:** `flutter run --dart-define=API_BASE_URL=http://<PC_WIFI_IPV4>:8000/api/v1`
- **Windows Desktop:** `flutter run -d windows` (defaults to `http://127.0.0.1:8000/api/v1`)

---

## 13. Remaining Blockers

1. **Missing `android/app/google-services.json`:** Required before live Firebase Google or Facebook sign-in can execute on Android.
2. **Placeholder Meta Credentials in `strings.xml`:** Real `facebook_app_id`, `fb_login_protocol_scheme`, `facebook_client_token`, and Android key hashes are required before live Facebook sign-in can be tested.
3. **Laravel `FIREBASE_PROJECT_ID` Environment Variable:** As documented in `SOCIAL_AUTHENTICATION_BACKEND_REPORT.md`, `POST /api/v1/auth/social` returns `503 Service Unavailable` until `FIREBASE_PROJECT_ID` is configured in Laravel `.env`.
4. **Live End-to-End Smoke Test Not Yet Executed:** Automated tests verified all code paths using mocked HTTP and social clients; live device smoke tests against a running Laravel instance with configured Firebase & Meta credentials remain to be executed once manual credentials are installed.
5. **Password Reset Endpoint Absent in Contract:** `ForgotPasswordPage` remains unchanged because `AgriTech_API_v2.0.0.yaml` does not define a password reset endpoint.
