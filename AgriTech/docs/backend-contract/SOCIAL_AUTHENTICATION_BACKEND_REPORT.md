# AgriTech Backend — Google & Facebook Social Authentication Report

- **Date:** 2026-12-05
- **Project:** `C:\Users\PC\StudioProjects\agritech_backend` (Laravel 13.17, Sanctum 4.0, SQLite 3.50.4, PHP 8.5.13)
- **Database Changes:** **None required** (existing v6 + auth migration already provides nullable unique `users.firebase_uid`, nullable unique `users.phone`, and nullable `users.password_hash`).
- **Complete PHPUnit Suite Result:** **`OK (51 tests, 508 assertions)`** (`0` failures, `0` errors).
- **Flutter Project Status:** Untouched (strictly backend-only task).

---

## 1. Files Inspected

- [`app/Http/Controllers/Api/AuthController.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php)
- [`routes/api.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/routes/api.php)
- [`app/Services/GoogleAuthService.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/GoogleAuthService.php)
- [`app/Contracts/Firebase/FirebaseIdTokenVerifierInterface.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Contracts/Firebase/FirebaseIdTokenVerifierInterface.php)
- [`app/Services/Firebase/FirebaseIdTokenVerifier.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/Firebase/FirebaseIdTokenVerifier.php)
- [`app/Services/Firebase/InvalidFirebaseIdTokenException.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/Firebase/InvalidFirebaseIdTokenException.php)
- [`app/Services/Firebase/FirebaseNotConfiguredException.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/Firebase/FirebaseNotConfiguredException.php)
- [`app/Http/Requests/Auth/GoogleAuthRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Auth/GoogleAuthRequest.php)
- [`app/Http/Requests/Auth/LoginRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Auth/LoginRequest.php)
- [`app/Http/Requests/Auth/RegisterRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Auth/RegisterRequest.php)
- [`app/Models/User.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Models/User.php)
- [`config/firebase.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/config/firebase.php)
- [`app/Providers/AppServiceProvider.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Providers/AppServiceProvider.php)
- [`tests/Fakes/FakeFirebaseIdTokenVerifier.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Fakes/FakeFirebaseIdTokenVerifier.php)
- [`tests/Feature/AuthenticationAndCheckoutPhoneTest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Feature/AuthenticationAndCheckoutPhoneTest.php)
- [`docs/AgriTech_API_v2.0.0.yaml`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/AgriTech_API_v2.0.0.yaml)
- [`docs/postman/AgriTech_API_v2.0.0.postman_collection.json`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/postman/AgriTech_API_v2.0.0.postman_collection.json)
- [`docs/API_TESTING_GUIDE.md`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/API_TESTING_GUIDE.md)

---

## 2. Files Created or Modified

### Created
1. [`app/Services/SocialAuthService.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/SocialAuthService.php) — Unified buyer-only social authentication service supporting `google` (`google.com`) and `facebook` (`facebook.com`) through server-side Firebase ID Token verification, transactional account creation/linking, verified-email enforcement, role isolation, UID conflict protection, and Sanctum token issuance.
2. [`app/Http/Requests/Auth/SocialAuthRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Auth/SocialAuthRequest.php) — Strict request validation for `POST /api/v1/auth/social` accepting only `provider` (`google` | `facebook`) and `id_token`.
3. [`tests/Feature/SocialAuthenticationTest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Feature/SocialAuthenticationTest.php) — 9 feature and RS256 cryptographic tests covering Facebook & Google social sign-in, provider mismatch, unsupported providers, unverified/missing Facebook email, buyer linking, duplicate prevention, farmer/admin rejection, UID conflicts, Sanctum token usage & logout revocation, and unconfigured Firebase (`503`).
4. [`docs/SOCIAL_AUTHENTICATION_BACKEND_REPORT.md`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/SOCIAL_AUTHENTICATION_BACKEND_REPORT.md) — This report.

### Modified
1. [`app/Contracts/Firebase/FirebaseIdTokenVerifierInterface.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Contracts/Firebase/FirebaseIdTokenVerifierInterface.php) — Updated return type docblock (`email: ?string`) so missing emails from Facebook tokens propagate cleanly to `SocialAuthService` for an actionable error response.
2. [`app/Services/Firebase/FirebaseIdTokenVerifier.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/Firebase/FirebaseIdTokenVerifier.php) — Enforced `firebase.sign_in_provider` strictly in `['google.com', 'facebook.com']`, rejecting unsupported providers (`password`, `anonymous`, `apple.com`, etc.), while validating RS256 signature, `kid`, `exp`, `iat`, `auth_time`, `aud`, `iss`, and `sub`.
3. [`app/Services/GoogleAuthService.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/GoogleAuthService.php) — Refactored into a thin backwards-compatible facade delegating directly to `SocialAuthService::authenticateWithIdToken($idToken, 'google')` (zero duplicated authentication logic).
4. [`app/Http/Controllers/Api/AuthController.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php) — Added `social(SocialAuthRequest $request)` and unified `google(GoogleAuthRequest $request)` through a single private helper `authenticateSocialProvider()`.
5. [`routes/api.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/routes/api.php) — Registered `POST /api/v1/auth/social` alongside existing `POST /api/v1/auth/google`.
6. [`config/firebase.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/config/firebase.php) — Documented `FIREBASE_PROJECT_ID` usage for Google and Facebook ID Token verification.
7. [`tests/Fakes/FakeFirebaseIdTokenVerifier.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Fakes/FakeFirebaseIdTokenVerifier.php) — Supported explicit `email => null` test cases for Facebook missing-email testing.
8. [`docs/AgriTech_API_v2.0.0.yaml`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/AgriTech_API_v2.0.0.yaml) — Added `SocialAuthRequest`, `provider` on `AuthSessionResponse`, and `POST /auth/social`.
9. [`docs/postman/AgriTech_API_v2.0.0.postman_collection.json`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/postman/AgriTech_API_v2.0.0.postman_collection.json) — Added unified Facebook and Google social sign-in requests while preserving the legacy Google alias request.
10. [`docs/API_TESTING_GUIDE.md`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/API_TESTING_GUIDE.md) — Updated social sign-in testing instructions for both Google and Facebook.

---

## 3. Google Authentication Implementation Status

- **Backend Code Status:** **Implemented & Preserved (100% tested with mocks + RS256 unit test).**
- Works on both:
  - Unified endpoint: `POST /api/v1/auth/social` with `{ "provider": "google", "id_token": "..." }`
  - Existing endpoint: `POST /api/v1/auth/google` with `{ "id_token": "..." }`
- Both endpoints reuse [`SocialAuthService`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/SocialAuthService.php) and verify `firebase.sign_in_provider === 'google.com'`.
- **Live External Status:** Pending setting `FIREBASE_PROJECT_ID` in server `.env` and enabling Google Sign-In in Firebase Console.

---

## 4. Facebook Authentication Implementation Details

- **Authentication Mechanism:** Firebase Authentication (`facebook.com` sign-in provider) → client receives Firebase ID Token → sends `{ "provider": "facebook", "id_token": "..." }` to `POST /api/v1/auth/social`.
- **Server-Side Token Verification ([`FirebaseIdTokenVerifier`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/Firebase/FirebaseIdTokenVerifier.php)):**
  1. Checks `config('firebase.project_id')` — throws `FirebaseNotConfiguredException` (`503`) if unset; **never simulates live production auth**.
  2. Verifies JWT structure, `alg === 'RS256'`, and `kid` lookup against Google's official Firebase Auth X.509 certificates (`https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com`) cached per `Cache-Control: max-age`.
  3. Verifies RS256 cryptographic signature via `openssl_verify(..., OPENSSL_ALGO_SHA256)`.
  4. Validates `exp`, `iat`, `auth_time`, `aud === FIREBASE_PROJECT_ID`, `iss === https://securetoken.google.com/{FIREBASE_PROJECT_ID}`, non-empty `sub` (`uid`), and `firebase.sign_in_provider === 'facebook.com'` (rejecting mismatched or unsupported providers with `401`).
- **Account Linking & Security Rules ([`SocialAuthService`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/SocialAuthService.php)):**
  - **Client input isolation:** Never trusts client-supplied `email`, `uid`, `firebase_uid`, or `role`; all identity fields come solely from verified JWT claims.
  - **Verified email requirement:** Rejects missing or unverified Facebook emails with `403 Forbidden` and an actionable message (*"A verified email address from Facebook is required to sign in. Please verify your email address on Facebook and grant email permission, or sign in with email and password."*). Never creates an incomplete user or links an unverified email.
  - **Buyer-only restriction:** Rejects `farmer` and `admin` accounts with `403 Forbidden`.
  - **Transactional linking & duplicate prevention:** Executes lookup/link/creation inside `DB::transaction()`. Links `firebase_uid` to an existing verified-email `buyer` without creating duplicates (`200 OK`); rejects conflicting UID/email associations (`409 Conflict`); auto-creates new `buyer` accounts with `password_hash = null`, `phone = null`, `role = 'buyer'`, `account_status = 'active'` (`201 Created`).
  - **Token & secret hygiene:** Firebase ID tokens are never stored in SQLite; `password_hash` and `firebase_uid` remain hidden in [`User::$hidden`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Models/User.php#L37-L40).

---

## 5. API Endpoints and Request/Response Examples

### Active Authentication Routes (`php artisan route:list --path=api/v1/auth`)
- `POST /api/v1/auth/register` — Standard email/password registration (`buyer` or `farmer`, never `admin`)
- `POST /api/v1/auth/login` — Standard email/password login (`401` on invalid credentials or passwordless accounts)
- `POST /api/v1/auth/social` — Unified buyer-only social login/registration (`google` | `facebook`)
- `POST /api/v1/auth/google` — Existing buyer-only Google alias (reuses `SocialAuthService`)
- `POST /api/v1/auth/logout` — Revokes current Sanctum access token (`auth:sanctum`)
- `GET /api/v1/auth/me` — Returns current authenticated user (`auth:sanctum`)

### Example: `POST /api/v1/auth/social` (Facebook)
**Request:**
```json
{
  "provider": "facebook",
  "id_token": "eyJhbGciOiJSUzI1NiIsImtpZCI6Ii4uLiJ9..."
}
```
**Success Response (`201 Created` for new buyer / `200 OK` for existing or linked buyer):**
```json
{
  "success": true,
  "message": "Buyer account created and logged in with Facebook successfully.",
  "data": {
    "token": "1|laravel_sanctum_plain_text_token",
    "token_type": "Bearer",
    "provider": "facebook",
    "user": {
      "user_id": 14,
      "username": "fatima_buyer",
      "first_name": "Fatima",
      "last_name": "Al-Yemeni",
      "email": "fatima.buyer@facebookmail.com",
      "phone": null,
      "role": "buyer",
      "account_status": "active",
      "registration_date": "2026-12-05T20:30:00.000000Z",
      "farmer": null,
      "buyer": {
        "buyer_id": 8,
        "user_id": 14,
        "buyer_name": "Fatima Al-Yemeni",
        "profile_status": "incomplete"
      }
    }
  }
}
```
**Error Status Codes:**
- `401 Unauthorized` — Invalid, expired, malformed, or provider-mismatched Firebase ID token.
- `403 Forbidden` — Missing/unverified Facebook or Google email, non-buyer account (`farmer`/`admin`), or suspended/deactivated account.
- `409 Conflict` — Conflicting `firebase_uid` / email link.
- `422 Unprocessable Entity` — Unsupported `provider` or missing `id_token`.
- `503 Service Unavailable` — `FIREBASE_PROJECT_ID` is not configured on the server.

---

## 6. Firebase Configuration Requirements

### Laravel Backend (`.env`)
```dotenv
FIREBASE_PROJECT_ID=your-firebase-project-id
FIREBASE_TIMEOUT_SECONDS=10
FIREBASE_RETRY_TIMES=3
FIREBASE_RETRY_SLEEP_MS=200
```
- **No Firebase Service Account JSON or Facebook App Secret is needed inside Laravel** for ID Token verification because `FirebaseIdTokenVerifier` verifies RS256 signatures against Google's public X.509 certificates using `FIREBASE_PROJECT_ID`.
- Ensure the Laravel host has outbound HTTPS connectivity to `https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com`.

### Firebase Console Configuration (Manual)
1. Open **Firebase Console → Build → Authentication → Sign-in method**.
2. Enable **Google** provider and configure the project support email.
3. Enable **Facebook** provider and enter the Meta **App ID** and **App Secret** (obtained in Section 7).
4. Copy the Firebase **OAuth redirect URI** displayed in the Facebook provider dialog (`https://<FIREBASE_PROJECT_ID>.firebaseapp.com/__/auth/handler`).
5. Under **Authentication → Settings → User account linking**, confirm **"Prevent creation of multiple accounts with the same email address"** is enabled so a buyer signing in with both Google and Facebook using the same verified email shares a single Firebase UID (preventing `409` UID conflicts).
6. Under **Authentication → Settings → Authorized domains**, add `localhost`, the React production domain, and the backend deployment domain.

---

## 7. Meta / Facebook Developer Console Manual Setup Instructions

1. Go to [Meta for Developers](https://developers.facebook.com/) → **My Apps → Create App**.
2. Choose **Authenticate and request data from users with Facebook Login** (Consumer / Facebook Login use case).
3. In **App Settings → Basic**:
   - Copy **App ID** and **App Secret** → paste them into **Firebase Console → Authentication → Sign-in method → Facebook** (never commit App Secret to Laravel or client repos).
   - Provide **Privacy Policy URL**, **Terms of Service URL**, and **User Data Deletion Instructions URL** (required before switching the app to Live mode).
4. In **Facebook Login → Settings**:
   - Add the Firebase OAuth redirect URI (`https://<FIREBASE_PROJECT_ID>.firebaseapp.com/__/auth/handler`) to **Valid OAuth Redirect URIs**.
   - Ensure **Client OAuth Login** and **Web OAuth Login** are enabled.
5. In **App Review → Permissions and Features**:
   - Ensure `public_profile` and `email` permissions have **Advanced Access** (for live users) and that client sign-in explicitly requests the `email` scope.
6. For mobile clients (when Flutter integration starts later):
   - Add Android platform (package name, default activity class name, Debug & Release key hashes) and iOS platform (Bundle ID) in Meta App Settings.
7. Switch the Meta App from **Development** mode to **Live** mode when ready for non-tester buyers.

---

## 8. Automated Test Results

Executed complete test suite:
```powershell
php vendor/phpunit/phpunit/phpunit --testdox --no-progress
```
**Exact Output Summary:** `OK (51 tests, 508 assertions)` in `3.990s` (`0` failures, `0` errors).

Coverage verified across:
- [`SocialAuthenticationTest`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Feature/SocialAuthenticationTest.php) (**9 tests passed**):
  - Facebook buyer creation, spoofed-field immunity, Sanctum token issuance & logout revocation
  - Unified `/auth/social` (Google) + legacy `/auth/google` parity & duplicate prevention
  - Invalid token and provider mismatch (`google.com` vs `facebook.com`) rejection (`401`)
  - Unsupported provider rejection in request (`422`) and verified token claims (`401`)
  - Unverified email and missing Facebook email rejection (`403`) without account creation or unverified linking
  - Existing verified-email buyer linking & repeat-login duplicate prevention
  - Farmer and Admin Facebook social login rejection (`403`)
  - Conflicting Firebase UID rejection (`409`)
  - Real RS256 `FirebaseIdTokenVerifier` verification for `facebook.com`, rejection of `password` provider, and `503` when `FIREBASE_PROJECT_ID` is unset
- [`AuthenticationAndCheckoutPhoneTest`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Feature/AuthenticationAndCheckoutPhoneTest.php) (**16 tests passed**): Email/password registration & login, invalid credentials (`401`), duplicate email, Google flows, checkout phone enforcement, and reservation workflow regression.
- All **26 pre-existing backend tests** (`AdminEndpointsTest`, `ApiAuthAndFarmEndpointsTest`, `ApiIotAndAgricultureEndpointsTest`, `ApiMarketplaceAndOrderEndpointsTest`, `ApiSharedEndpointsTest`, `CartAndMultiFarmerOrderTest`, `Esp32AndDatabaseIntegrityTest`, `ExchangeRateAndCurrencyTest`, `FirebaseIntegrationTest`, `OrdersExpireCommandTest`, `ProductModerationAndReviewTest`, `ExampleTest`) passed with zero regressions.

---

## 9. Remaining Manual Configuration

1. **Server `.env`:** Set `FIREBASE_PROJECT_ID=<actual-project-id>` and clear/rebuild Laravel config cache (`php artisan config:clear`).
2. **Firebase Console:** Enable Google and Facebook sign-in providers, configure Meta App ID/Secret, enable single-account-per-email linking, and add authorized domains.
3. **Meta Developer Console:** Configure OAuth Redirect URI, `email` + `public_profile` permissions, Privacy Policy/Data Deletion URLs, Android key hashes / iOS Bundle ID (for Flutter), and switch Meta App to **Live** mode.
4. **Live Smoke Test:** Perform one real Google login and one real Facebook login against staging/local once `FIREBASE_PROJECT_ID` and Meta credentials are active (never simulated in code).

---

## 10. Blockers Affecting Flutter Integration (Informational Only — Flutter Not Modified)

1. **`FIREBASE_PROJECT_ID` Not Yet Configured:** Until `FIREBASE_PROJECT_ID` is set in Laravel `.env`, both `POST /api/v1/auth/social` and `POST /api/v1/auth/google` return `503 Service Unavailable`.
2. **Meta App Setup & Android Key Hashes:** Flutter Facebook Sign-In via `flutter_facebook_auth` + `firebase_auth` cannot authenticate live users until the Meta App is created, Android SHA/key hashes (and iOS URL scheme if targeting iOS) are registered, and the `email` permission is requested.
3. **Facebook Accounts Without Verified Email:** Some Facebook accounts (especially phone-only Facebook accounts) do not expose a verified email. Flutter must handle HTTP `403` responses from `POST /api/v1/auth/social` gracefully by displaying the returned server message and offering email/password registration or Google Sign-In.
4. **Checkout Phone Collection Flow:** Newly created Google/Facebook buyers have `users.phone = null`. Flutter buyer checkout (`POST /api/v1/reservation-orders`) must prompt for a phone number whenever `user.phone` is `null` and submit `phone` in the reservation request payload.
5. **Firebase Single-Account-Per-Email Setting:** If a buyer signs in with Google first and later signs in with Facebook using the same email, Firebase Console must have *"Prevent creation of multiple accounts with the same email address"* enabled (or the client must handle Firebase's `account-exists-with-different-credential` link flow); otherwise a second distinct `firebase_uid` for the same email will intentionally be rejected by Laravel with `409 Conflict`.
