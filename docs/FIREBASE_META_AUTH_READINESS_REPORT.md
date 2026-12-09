# AgriTech — Firebase & Meta Authentication Readiness Report

- **Date:** 2026-12-05
- **Flutter Project:** `C:\Users\PC\StudioProjects\agritech` (Android package `com.agritech.agritech`)
- **Laravel Backend:** `C:\Users\PC\StudioProjects\agritech_backend`
- **Firebase Project:** `agritech-yemen`
- **Security Note:** No secrets, API keys, `.env` credentials, private keys, or `google-services.json` contents are exposed in this report.
- **Live Sign-In Status:** **NOT YET LIVE-VERIFIED** on a physical Android device or emulator with live Google/Meta console sign-in.

---

## 1. Completed Tasks (Verified Locally)

### Phase 1 — Firebase Android Verification
- Confirmed `android/app/google-services.json` exists and parses as valid JSON.
- Confirmed `project_id` matches `agritech-yemen` and an Android client entry exists for `com.agritech.agritech` with non-empty `project_number`, `mobilesdk_app_id`, and `api_key`.
- Confirmed `com.google.gms.google-services` (`4.4.2`) is declared in [`android/settings.gradle.kts`](file:///c:/Users/PC/StudioProjects/agritech/android/settings.gradle.kts#L23) and conditionally applied in [`android/app/build.gradle.kts`](file:///c:/Users/PC/StudioProjects/agritech/android/app/build.gradle.kts#L46-L48) whenever `android/app/google-services.json` is present.
- Confirmed `minSdk = maxOf(flutter.minSdkVersion, 23)` and `namespace = applicationId = "com.agritech.agritech"`.
- Confirmed `WidgetsFlutterBinding.ensureInitialized()` and safe `await Firebase.initializeApp()` in [`lib/main.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/main.dart#L15-L25).
- Confirmed `firebase_core`, `firebase_auth`, `google_sign_in`, and `flutter_facebook_auth` dependencies in [`pubspec.yaml`](file:///c:/Users/PC/StudioProjects/agritech/pubspec.yaml#L39-L44).

### Phase 2 — Google Authentication Verification
- Verified complete Flutter flow in [`social_auth_provider_client.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/data/social_auth_provider_client.dart) and [`auth_repository.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/data/auth_repository.dart):
  1. `GoogleSignIn(scopes: ['email', 'profile']).signIn()`
  2. `GoogleAuthProvider.credential(...)` → `FirebaseAuth.instance.signInWithCredential(...)`
  3. Fresh Firebase ID Token via `user.getIdToken(true)`
  4. Sent to Laravel `POST /api/v1/auth/social` with `{ "provider": "google", "id_token": firebaseIdToken }`
  5. Only the returned **Laravel Sanctum access token** is persisted in `FlutterSecureTokenStorage` (Firebase ID tokens are never persisted as permanent credentials).
  6. Profile retrieved via `GET /api/v1/auth/me`, session restored on startup (`MyApp(restoreSessionOnStart: true)`), and revoked/wiped cleanly on `logout()` or `401`.

### Phase 3 — Facebook Authentication Verification
- Verified [`AndroidManifest.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/AndroidManifest.xml#L42-L78) declares `com.facebook.sdk.ApplicationId`, `com.facebook.sdk.ClientToken`, `com.facebook.sdk.AutoInitEnabled="false"`, `FacebookActivity`, `CustomTabActivity`, and `<queries><provider android:authorities="com.facebook.katana.provider.PlatformProvider" /></queries>`.
- Confirmed [`android/app/src/main/res/values/strings.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/res/values/strings.xml) retains safe non-secret placeholders (`YOUR_FACEBOOK_APP_ID`, `fbYOUR_FACEBOOK_APP_ID`, `YOUR_FACEBOOK_CLIENT_TOKEN`) and `AutoInitEnabled` remains `false` until real Meta credentials are supplied.
- Confirmed `FacebookAuth.instance.login(permissions: ['email', 'public_profile'])` exchanges the token via `FacebookAuthProvider.credential(...)` → `FirebaseAuth` → `POST /api/v1/auth/social` (`provider: "facebook"`) without trusting Facebook client profile fields.
- Tightened [`social_auth_provider_client.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/data/social_auth_provider_client.dart#L128-L135) to map uninitialized Facebook SDK errors (`not initialized` / `autoinit` / `facebooksdk`) to `ApiErrorType.firebaseNotConfigured` with an explicit Arabic message.

### Phase 4 — Laravel Configuration Verification & Local Update
- Verified [`config/firebase.php`](file:///C:/Users/PC/StudioProjects/agritech_backend/config/firebase.php), [`FirebaseIdTokenVerifier.php`](file:///C:/Users/PC/StudioProjects/agritech_backend/app/Services/Firebase/FirebaseIdTokenVerifier.php), [`SocialAuthService.php`](file:///C:/Users/PC/StudioProjects/agritech_backend/app/Services/SocialAuthService.php), and [`AuthController.php`](file:///C:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php):
  - Verifies RS256 signature against Google's official public X.509 certificates without requiring any service-account private key.
  - Enforces `firebase.sign_in_provider` strictly in `['google.com', 'facebook.com']`, verified non-empty email (`403` if missing/unverified), buyer-only role (`403` for `farmer`/`admin`), UID conflict protection (`409`), and `503` when `FIREBASE_PROJECT_ID` is unset.
- Configured the public Firebase project identifier (`FIREBASE_PROJECT_ID=agritech-yemen` plus HTTP timeout/retry defaults) in `C:\Users\PC\StudioProjects\agritech_backend\.env`, cleared config cache (`php artisan config:clear`), and confirmed `config('firebase.project_id') === 'agritech-yemen'`.

---

## 2. Missing Tasks (Cannot Be Completed Without External Console / Device Steps)

1. **Re-download `android/app/google-services.json` with Android OAuth Client (`client_type: 1`):**
   - Inspection revealed that the current `android/app/google-services.json` contains a Web OAuth client (`client_type: 3`) **but NO Android OAuth client (`client_type: 1`)**.
   - Without `client_type: 1`, `Firebase.initializeApp()` works, **but Android `GoogleSignIn` will fail with `ApiException: 10 (DEVELOPER_ERROR)`**.
2. **Replace Facebook Placeholders & Enable SDK Auto-Init:**
   - Placeholders still exist in [`android/app/src/main/res/values/strings.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/res/values/strings.xml):
     - `facebook_app_id`: `YOUR_FACEBOOK_APP_ID`
     - `fb_login_protocol_scheme`: `fbYOUR_FACEBOOK_APP_ID`
     - `facebook_client_token`: `YOUR_FACEBOOK_CLIENT_TOKEN`
   - `com.facebook.sdk.AutoInitEnabled` in [`AndroidManifest.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/AndroidManifest.xml#L49-L50) intentionally remains `false` until real Meta values are entered.
3. **Live Android Device / Emulator End-to-End Smoke Tests:**
   - Real Google Sign-In, real Facebook Sign-In, and live Laravel API calls on a running Android device/emulator have not been executed yet.
4. **Release Android Signing Configuration:**
   - `buildTypes.release` currently signs with debug keys (`signingConfigs.getByName("debug")`). A dedicated release keystore + Release SHA-1/SHA-256 + Release Meta Key Hash are needed prior to store release.

---

## 3. Firebase Console Actions Required (Manual)

1. Open Firebase Console for project **`agritech-yemen`** → **Build → Authentication → Sign-in method**:
   - Enable **Google** provider and set the project support email.
   - Enable **Facebook** provider (once Meta App ID & App Secret are created below) and copy the Firebase OAuth Redirect URI: `https://agritech-yemen.firebaseapp.com/__/auth/handler`.
2. Open **Authentication → Settings → User account linking**:
   - Ensure **"Prevent creation of multiple accounts with the same email address"** is enabled so buyers using both Google and Facebook with the same verified email share one `firebase_uid` (avoiding `409 Conflict`).
3. Open **Project Settings → General → Your apps → Android (`com.agritech.agritech`)**:
   - Confirm Debug **SHA-1** and **SHA-256** are listed.
   - **Re-download `google-services.json`** *after* enabling Google Sign-In and replace `android/app/google-services.json`, then verify that an Android OAuth client (`client_type: 1`) is now present.

---

## 4. Meta Developer Console Actions Required (Manual)

1. Create/open the Meta App at [Meta for Developers](https://developers.facebook.com/) with the **Facebook Login** use case.
2. In **App Settings → Basic**:
   - Copy **App ID** and **App Secret** into Firebase Console → Authentication → Sign-in method → Facebook (never commit App Secret to Flutter or Laravel).
   - Add **Android** platform:
     - Package Name: `com.agritech.agritech`
     - Class Name: `com.agritech.agritech.MainActivity`
     - **Debug Key Hash** (Base64-encoded SHA-1 derived from `%USERPROFILE%\.android\debug.keystore`) and later **Release Key Hash**.
   - Provide Privacy Policy URL, Terms of Service URL, and User Data Deletion URL (required before Live mode).
3. In **App Settings → Advanced → Security**, copy the **Client Token**.
4. In **Facebook Login → Settings**, add `https://agritech-yemen.firebaseapp.com/__/auth/handler` to **Valid OAuth Redirect URIs**.
5. In **App Review → Permissions and Features**, confirm `public_profile` and `email` permissions are active (`email` is mandatory for Laravel verification).
6. Locally update [`android/app/src/main/res/values/strings.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/res/values/strings.xml) with the real `facebook_app_id`, `fb<APP_ID>`, and `facebook_client_token`, and then change `com.facebook.sdk.AutoInitEnabled` in [`AndroidManifest.xml`](file:///c:/Users/PC/StudioProjects/agritech/android/app/src/main/AndroidManifest.xml#L49-L50) from `false` to `true`.

---

## 5. Android Device Testing Steps (Once Console Steps Are Complete)

1. **Start Laravel Backend Locally:**
   - For Android Emulator: `php artisan serve --host=127.0.0.1 --port=8000`
   - For Physical Android Device on same Wi-Fi: `php artisan serve --host=0.0.0.0 --port=8000`
2. **Run Flutter on Android:**
   - Android Emulator: `flutter run` (defaults to `http://10.0.2.2:8000/api/v1`)
   - Physical Android Device: `flutter run --dart-define=API_BASE_URL=http://<PC_WIFI_IPV4>:8000/api/v1`
3. **Verify End-to-End Scenarios:**
   - **Email/Password:** Register a Farmer & a Buyer (`POST /api/v1/auth/register`), log out, log back in (`POST /api/v1/auth/login`), kill & relaunch app to confirm automatic session restoration (`GET /api/v1/auth/me`).
   - **Google Sign-In (after re-downloading `google-services.json` with `client_type: 1`):** Tap **المتابعة باستخدام Google** with a verified-email buyer account → confirm navigation to `BuyerHomePage`, repeat login links without duplicate user, and test a farmer/admin email to confirm `403` rejection.
   - **Facebook Sign-In (after adding real Meta credentials and setting `AutoInitEnabled=true`):** Tap **المتابعة باستخدام Facebook** with a verified-email test account → confirm `POST /api/v1/auth/social` (`provider: "facebook"`) succeeds and navigates to `BuyerHomePage`; test cancellation and logout.

---

## 6. Exact Files Modified in This Phase

1. [`C:\Users\PC\StudioProjects\agritech_backend\.env`](file:///C:/Users/PC/StudioProjects/agritech_backend/.env) — Appended `FIREBASE_PROJECT_ID=agritech-yemen` and Firebase HTTP timeout/retry defaults (no schema, route, or code changes).
2. [`lib/features/auth/data/social_auth_provider_client.dart`](file:///c:/Users/PC/StudioProjects/agritech/lib/features/auth/data/social_auth_provider_client.dart) — Added `not initialized` / `autoinit` / `facebooksdk` detection so unconfigured Facebook SDK errors map cleanly to `ApiErrorType.firebaseNotConfigured`.
3. [`docs/FIREBASE_META_AUTH_READINESS_REPORT.md`](file:///c:/Users/PC/StudioProjects/agritech/docs/FIREBASE_META_AUTH_READINESS_REPORT.md) — Created this readiness report.

---

## 7. Automated Test Results (Offline / Mocked Suites)

| Suite | Command | Result |
| :--- | :--- | :--- |
| Flutter Static Analysis | `flutter analyze` | **PASS** — `No issues found! (ran in 3.5s)` |
| Flutter Unit & Widget Tests | `flutter test` | **PASS** — **`21/21` tests passed** (`test/auth_integration_test.dart`: 12 tests; `test/widget_test.dart`: 9 tests) |
| Laravel Backend Suite | `php vendor/phpunit/phpunit/phpunit --testdox --no-progress` | **PASS** — **`OK (51 tests, 508 assertions)`** in `4.814s` (includes 9 `SocialAuthenticationTest` + 16 `AuthenticationAndCheckoutPhoneTest` + 26 regression tests) |

*Note: All tests above use mocked external HTTP/Firebase/social clients or local RS256 test keys and do **not** constitute live Google/Facebook console verification.*

---

## 8. Remaining Blockers

1. **Missing Android OAuth Client (`client_type: 1`) in `android/app/google-services.json`:** Must enable Google Sign-In in Firebase Console (`agritech-yemen`) and re-download `google-services.json` before Android Google Sign-In can succeed.
2. **Unconfigured Meta Developer Console Credentials:** `strings.xml` placeholders (`YOUR_FACEBOOK_APP_ID`, `fbYOUR_FACEBOOK_APP_ID`, `YOUR_FACEBOOK_CLIENT_TOKEN`) and `com.facebook.sdk.AutoInitEnabled="false"` block live Facebook Sign-In until real Meta credentials and Android key hashes are configured.
3. **Firebase Console Provider Enablement Unverified Remotely:** Enabling Google & Facebook providers and single-account-per-email linking in Firebase Console (`agritech-yemen`) must be confirmed manually in the browser.
4. **Live Android Device Testing Pending:** End-to-end Google and Facebook sign-in cannot be marked live-working until executed on an Android emulator/device against the running Laravel server.
