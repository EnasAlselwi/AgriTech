# AgriTech Backend — Authentication Architecture Implementation Report

- **Implementation Date:** 2026-12-05
- **Framework / Runtime:** Laravel 13.17, Sanctum 4.0, PHP 8.5.13, SQLite 3.50.4
- **Active Database:** `c:\Users\PC\StudioProjects\agritech_backend\database\database.sqlite`
- **Test Verification:** **42 tests, 442 assertions, 0 failures, 0 errors**

---

## 1. Backup Path and SHA-256

Before any migration or database modification was executed, a timestamped backup of the active SQLite database was created without modifying or removing any pre-existing backups:

- **Active Database Source:** `C:\Users\PC\StudioProjects\agritech_backend\database\database.sqlite`
- **Timestamped Backup Path:** `C:\Users\PC\StudioProjects\agritech_backend\database\database_backup_pre_auth_20261205_191027.sqlite`
- **SHA-256 Hash (Original & Backup Verified Identical):**
  `6DC1CC042ABD08F02039736A60C2198EBDFECDF35C71DCEBA9E39EF19B400314`
- **Preserved Prior Backups:**
  - `database/database_backup_before_rebuild.sqlite`
  - `database/database_backup_pre_v6_20261204_220831.sqlite`

---

## 2. Files Created and Modified

### Files Created
1. [`database/migrations/2026_12_05_000001_update_users_for_google_auth_and_nullable_phone.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_12_05_000001_update_users_for_google_auth_and_nullable_phone.php) — Safe SQLite table-rebuild migration making `users.phone` and `users.password_hash` nullable while preserving `UNIQUE` on `phone`, adding nullable unique `firebase_uid`, preserving all existing user records and `sqlite_sequence`, and enforcing `PRAGMA foreign_key_check`.
2. [`app/Contracts/Firebase/FirebaseIdTokenVerifierInterface.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Contracts/Firebase/FirebaseIdTokenVerifierInterface.php) — Server-side Firebase ID Token verifier contract.
3. [`app/Services/Firebase/InvalidFirebaseIdTokenException.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/Firebase/InvalidFirebaseIdTokenException.php) — Exception for invalid/malformed/expired Firebase ID tokens.
4. [`app/Services/Firebase/FirebaseIdTokenVerifier.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/Firebase/FirebaseIdTokenVerifier.php) — Firebase Admin-compatible RS256 ID token verifier validating `alg = RS256`, `kid` lookup against Google's official X.509 certificates (`https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com`) with `Cache-Control: max-age` caching, cryptographic `openssl_verify()`, `exp`, `iat`, `auth_time`, `aud`, `iss`, `sub`, `firebase.sign_in_provider`, and `email` / `email_verified`. Fails closed with `FirebaseNotConfiguredException` when `FIREBASE_PROJECT_ID` is unset.
5. [`app/Services/GoogleAuthService.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/GoogleAuthService.php) — Transactional buyer-only Google authentication service supporting new buyer creation (with `NULL` `phone` and `NULL` `password_hash`), linking existing verified-email buyers, rejecting non-buyer (`admin`/`farmer`) accounts (`403`), rejecting unverified emails (`403`), rejecting conflicting UID/email links (`409`), and issuing Laravel Sanctum bearer tokens.
6. [`app/Http/Requests/Auth/GoogleAuthRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Auth/GoogleAuthRequest.php) — Validates `id_token` strictly without accepting client-supplied `email`, `uid`, or `role`.
7. [`tests/Fakes/FakeFirebaseIdTokenVerifier.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Fakes/FakeFirebaseIdTokenVerifier.php) — Test double implementing `FirebaseIdTokenVerifierInterface` for deterministic feature tests.
8. [`tests/Feature/AuthenticationAndCheckoutPhoneTest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Feature/AuthenticationAndCheckoutPhoneTest.php) — 16 feature and cryptographic verification tests covering all required authentication, Google sign-in, and checkout phone scenarios.
9. [`docs/AUTHENTICATION_IMPLEMENTATION_REPORT.md`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/AUTHENTICATION_IMPLEMENTATION_REPORT.md) — This implementation report.

### Files Modified
1. [`app/Models/User.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Models/User.php) — Added `firebase_uid` to `$fillable` and `$hidden` (never serialized in API responses alongside `password_hash`).
2. [`app/Providers/AppServiceProvider.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Providers/AppServiceProvider.php) — Bound `FirebaseIdTokenVerifierInterface` to `FirebaseIdTokenVerifier` while preserving existing RTDB, FCM, and storage bindings untouched.
3. [`app/Http/Requests/Auth/RegisterRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Auth/RegisterRequest.php) — Added lowercase/trimmed email normalization, case-insensitive uniqueness validation, nullable unique `phone`, default `buyer` role when omitted, and continued rejection of `admin`.
4. [`app/Http/Requests/Auth/LoginRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Auth/LoginRequest.php) — Added email normalization and enforced `email` + `password` strictly (rejecting phone-only login attempts).
5. [`app/Http/Requests/Auth/UpdateUserProfileRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Auth/UpdateUserProfileRequest.php) — Normalized `phone` trimming and nullable handling.
6. [`app/Http/Controllers/Api/AuthController.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php) — Added `google()` action, standardized `register`/`login`/`google` responses with `token_type: "Bearer"`, guarded passwordless accounts (`password_hash === null`) on standard login, and returned `401 Unauthorized` on invalid credentials.
7. [`app/Http/Requests/Marketplace/CreateReservationOrderRequest.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Requests/Marketplace/CreateReservationOrderRequest.php) — Required a valid, unique `phone` during checkout when the authenticated buyer has no saved `users.phone`; allowed omitting `phone` when the buyer already has a saved phone.
8. [`app/Services/ReservationOrderService.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Services/ReservationOrderService.php) — Accepted optional `$checkoutPhone` in `createFromCart()`, validated and saved the buyer's phone to `users.phone` atomically inside the checkout `DB::transaction()` when missing, and preserved existing saved phones and all v6 reservation/stock/currency rules.
9. [`app/Http/Controllers/Api/ReservationOrderController.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/ReservationOrderController.php) — Passed validated checkout `phone` to `ReservationOrderService::createFromCart()`.
10. [`routes/api.php`](file:///c:/Users/PC/StudioProjects/agritech_backend/routes/api.php) — Registered `POST /api/v1/auth/google` and `POST /api/v1/reservation-orders` (retaining `POST /api/v1/reservation-orders/from-cart` for backwards compatibility without adding `/orders` or duplicate auth paths).
11. [`docs/AgriTech_API_v2.0.0.yaml`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/AgriTech_API_v2.0.0.yaml) — Updated authentication schemas, added `/auth/google` and `POST /reservation-orders`, documented nullable `phone`, email-only login, and checkout phone behavior.
12. [`docs/postman/AgriTech_API_v2.0.0.postman_collection.json`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/postman/AgriTech_API_v2.0.0.postman_collection.json) — Added `Google Sign-In (Buyer Only via Firebase ID Token)` and updated checkout request to `POST {{base_url}}/reservation-orders` with checkout `phone` example.
13. [`docs/API_TESTING_GUIDE.md`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/API_TESTING_GUIDE.md) — Documented email-based login, Google Sign-In flow, and checkout phone capture.

---

## 3. Database Changes and Migration Status

- **Command Executed:** `php artisan migrate --force` (incremental migration only; `migrate:fresh` was **NOT** run).
- **Migration Status:** **31 / 31 migrations Ran** (Batch 1: 30 original v6 migrations; Batch 2: `2026_12_05_000001_update_users_for_google_auth_and_nullable_phone` — `23.85ms DONE`).
- **Schema Changes Applied to `users`:**
  - `password_hash TEXT NULL` (previously `NOT NULL`)
  - `phone TEXT NULL UNIQUE` (previously `NOT NULL UNIQUE`; SQLite `UNIQUE` permits multiple `NULL` values while enforcing strict uniqueness on all non-`NULL` phone numbers)
  - `firebase_uid TEXT NULL UNIQUE` (newly added provider identifier)
- **Post-Migration Verification on Active `database/database.sqlite`:**
  - All 3 existing user accounts preserved identically (`user_id` 1 `agritech_admin`, 2 `agritech_farmer`, 3 `agritech_buyer`).
  - All 7 referencing tables (`farmers`, `products`, `buyers`, `notifications`, `user_device_tokens`, `support_tickets`, `settings`) continue referencing `users(user_id)`.
  - `sqlite_sequence` for `users`: `3`.
  - `PRAGMA foreign_key_check`: `[]` (**0 violations**).
  - `PRAGMA integrity_check`: `[('ok',)]` (**OK**).

---

## 4. Implemented Endpoints

| Method & URI | Controller Action | Behavior |
|---|---|---|
| `POST /api/v1/auth/register` | [`AuthController::register`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php#L27-L74) | Email/password registration (`farmer` or `buyer`, defaults to `buyer`, blocks `admin`), lowercase email normalization, optional unique `phone`, returns `{ success, message, data: { token, token_type: "Bearer", user } }`. |
| `POST /api/v1/auth/login` | [`AuthController::login`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php#L76-L108) | Email/password login only (rejects phone-only attempts with `422`), rejects invalid credentials and passwordless Google accounts with `401`, blocks suspended/deactivated accounts with `403`. |
| `POST /api/v1/auth/google` | [`AuthController::google`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php#L110-L141) | Accepts `{ "id_token": "<firebase-id-token>" }`, verifies server-side via `FirebaseIdTokenVerifierInterface`, buyers only (links verified email or creates new buyer with `NULL` `phone` and `NULL` `password_hash`), rejects farmer/admin (`403`), unverified email (`403`), UID conflicts (`409`), unconfigured Firebase (`503`), returns standardized Sanctum session payload. |
| `POST /api/v1/auth/logout` | [`AuthController::logout`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php#L143-L151) | Revokes current Sanctum access token. |
| `GET /api/v1/auth/me` | [`AuthController::me`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/AuthController.php#L153-L159) | Returns authenticated user with `farmer`/`buyer` profile (`password_hash` and `firebase_uid` hidden). |
| `POST /api/v1/reservation-orders` | [`ReservationOrderController::createFromCart`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Http/Controllers/Api/ReservationOrderController.php#L65-L86) | Canonical reservation checkout endpoint (with `POST /api/v1/reservation-orders/from-cart` preserved as alias). Uses buyer's saved `users.phone` if present; requires a valid unique `phone` if missing and saves it atomically inside the checkout `DB::transaction()`. |

---

## 5. Google Authentication Verification Status

- **Automated Verification (PASS):** Verified with `FakeFirebaseIdTokenVerifier` across all buyer registration, linking, unverified email, farmer/admin rejection, UID conflict, and null-phone/password flows, AND verified `FirebaseIdTokenVerifier` directly using an ephemeral 2048-bit RSA keypair + mocked Google X.509 certificate response testing RS256 signature validation, tampered signatures, expired tokens, wrong `aud`, wrong `iss`, and missing `FIREBASE_PROJECT_ID` (`503`).
- **Live Firebase Verification (NOT YET EXECUTED):** `FIREBASE_PROJECT_ID` is currently unset in `.env`. Per security rules, live Google authentication is **not** simulated and has **not** been tested against a live Firebase project yet; calling `POST /api/v1/auth/google` without `FIREBASE_PROJECT_ID` returns HTTP `503 Service Unavailable`.

---

## 6. Tests and Exact Results

Executed command:
```powershell
php vendor/phpunit/phpunit/phpunit --testdox --no-progress
```

**Exact Result:** `OK (42 tests, 442 assertions)` in `6.108s` (`0` failures, `0` errors).

New test suite [`AuthenticationAndCheckoutPhoneTest`](file:///c:/Users/PC/StudioProjects/agritech_backend/tests/Feature/AuthenticationAndCheckoutPhoneTest.php) results (16/16 passed):
1. `test_01_standard_email_registration_normalizes_email_and_blocks_admin_role` — PASS
2. `test_02_standard_email_login_accepts_normalized_email_and_rejects_phone_only_login` — PASS
3. `test_03_invalid_credentials_and_passwordless_account_return_401` — PASS
4. `test_04_duplicate_email_registration_is_rejected_case_insensitively` — PASS
5. `test_05_google_registration_of_new_buyer_ignores_client_spoofed_fields` — PASS
6. `test_06_google_login_for_existing_google_linked_buyer_does_not_duplicate` — PASS
7. `test_07_google_links_to_existing_verified_email_buyer_without_duplicate` — PASS
8. `test_08_unverified_google_email_is_rejected` — PASS
9. `test_09_google_login_is_rejected_for_farmer_and_admin_accounts` — PASS
10. `test_10_duplicate_and_conflicting_firebase_uid_protection` — PASS
11. `test_11_multiple_google_buyers_can_exist_with_null_phone_and_null_password` — PASS
12. `test_12_checkout_requires_phone_when_missing_and_saves_it_transactionally` — PASS
13. `test_13_checkout_uses_existing_saved_phone_without_requiring_phone_in_request` — PASS
14. `test_14_phone_uniqueness_is_enforced_during_registration_and_checkout` — PASS
15. `test_15_real_firebase_id_token_verifier_validates_rs256_signature_claims_and_unconfigured_state` — PASS
16. `test_16_reservation_workflow_regression_works_via_primary_endpoint_and_preserves_stock_rules` — PASS

All 26 pre-existing feature and unit tests (`AdminEndpointsTest`, `ApiAuthAndFarmEndpointsTest`, `ApiIotAndAgricultureEndpointsTest`, `ApiMarketplaceAndOrderEndpointsTest`, `ApiSharedEndpointsTest`, `CartAndMultiFarmerOrderTest`, `Esp32AndDatabaseIntegrityTest`, `ExchangeRateAndCurrencyTest`, `FirebaseIntegrationTest`, `OrdersExpireCommandTest`, `ProductModerationAndReviewTest`, `ExampleTest`) passed without regression.

---

## 7. OpenAPI and Postman Updates

- [`docs/AgriTech_API_v2.0.0.yaml`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/AgriTech_API_v2.0.0.yaml): Added `GoogleAuthRequest` and `AuthSessionResponse` schemas, updated `RegisterRequest`, `LoginRequest`, `User`, and `ReservationOrderCreate` (nullable `phone` and checkout phone requirement), added `POST /auth/google` and `POST /reservation-orders`.
- [`docs/postman/AgriTech_API_v2.0.0.postman_collection.json`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/postman/AgriTech_API_v2.0.0.postman_collection.json): Verified valid JSON (8 request groups); added `Google Sign-In (Buyer Only via Firebase ID Token)` and updated checkout request to `POST {{base_url}}/reservation-orders`.
- [`docs/API_TESTING_GUIDE.md`](file:///c:/Users/PC/StudioProjects/agritech_backend/docs/API_TESTING_GUIDE.md): Updated Postman setup and authentication instructions.

---

## 8. Remaining Configuration Requirements

To enable **live** Google Sign-In verification on staging/production:
1. Set `FIREBASE_PROJECT_ID=<your-firebase-project-id>` in the server `.env` file (ensure outbound HTTPS access to `https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com`).
2. Add the React web origin(s) (`localhost`, Vercel domain, and AlwaysData API domain) under **Firebase Console → Authentication → Settings → Authorized domains** and enable the **Google** sign-in provider.
3. Run `php artisan config:clear` (or `php artisan config:cache` in production) after updating `.env`.
4. Perform one manual end-to-end smoke test with a real Firebase Google ID token from the React client to confirm live project ID matching.

---

## 9. Unresolved Issues / Out-of-Scope Notes

- **None for this authentication phase.** All 15+ required authentication, Google sign-in, migration, checkout phone, and regression behaviors are implemented and passing.
- **Deferred to subsequent phases (intentionally untouched in this phase):**
  - React & Flutter frontend updates to call `POST /api/v1/auth/google`, email-only `POST /api/v1/auth/login`, and `POST /api/v1/reservation-orders`.
  - Laravel `storage/app/public` multipart image upload endpoint (`POST /api/v1/products/{product}/images`).
  - Route rate limiting (`throttle`), explicit `config/cors.php`, and SQLite WAL/`busy_timeout` hardening.
