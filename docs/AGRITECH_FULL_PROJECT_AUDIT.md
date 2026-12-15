# AgriTech — Full Project Audit Report

**Audit Date:** 2026-12-14
**Workspace Root:** `c:\Users\PC\StudioProjects\agritech`
**Audit Scope:** Full multi-project ecosystem inspection prior to making any code or database modifications.

---

## 1. Accessible Components & Workspace Structure

The workspace root (`c:\Users\PC\StudioProjects\agritech`) is organized as a multi-project container holding four active component directories (the legacy root `lib/` directory is empty — 0 files):

| Component | Path | Technology Stack | Accessibility |
|---|---|---|---|
| **Flutter Mobile App** | `c:\Users\PC\StudioProjects\agritech\AgriTech` | Flutter 3.32.4 / Dart 3.8.1, Material 3, Dio, Firebase Core/Auth, Google Sign-In, Flutter Facebook Auth | **Accessible & Inspected** (72 `.dart` files) |
| **Laravel Central Backend** | `c:\Users\PC\StudioProjects\agritech\agritech_backend` | Laravel 13, PHP 8.5.13, Laravel Sanctum, SQLite (`database/database.sqlite`), PHPUnit | **Accessible & Inspected** (34 migrations, 54 tests) |
| **React Web Marketplace (AgriMarket)** | `c:\Users\PC\StudioProjects\agritech\agritech-coffee-web` | React 19, Vite 8, Tailwind CSS 3, React Router 7, Firebase Web SDK, Framer Motion | **Accessible & Inspected** (`node_modules` not installed) |
| **AI Leaf Disease Model Artifacts** | `c:\Users\PC\StudioProjects\agritech\AgriTech_Team` | TFLite (`coffee_model_adapted_v5.tflite`, `gatekeeper_leaf_filter.tflite`, `labels.txt`, `coffee_classifier_service.dart`) | **Accessible (Read-Only — Do Not Retrain/Modify)** |
| **ESP32 Firmware Source (`.ino` / ESP-IDF)** | *Not present in workspace* | N/A | **Inaccessible / Not Present** |
| **v1.6 Agricultural Rules Handoff Package** | *Not present in workspace* (only `reference/AgriTech_Backend_Design_Package_v1.4.0.zip` and `docs/marketplace_handoff_reference/` exist) | N/A | **Inaccessible / Not Present** |

> **Workspace Note:** A separate older directory exists at `C:\Users\PC\StudioProjects\agritech_backend` (31 migrations, 51 tests). The active, newer backend inside this workspace is `c:\Users\PC\StudioProjects\agritech\agritech_backend` (34 migrations, 54 tests, including Dec 11 farm image upload, field updates, and admin moderation endpoints). All backend work targets the active workspace copy.

---

## 2. Baseline Health, Git Status & Test Results (Pre-Edit)

### 2.1 Git Status (Preserved)
- `.git` exists only at the root `c:\Users\PC\StudioProjects\agritech` (10 pre-existing staged/untracked entries: `.flutter-plugins-dependencies`, `agritech.iml`, `android/` generated/wrapper files, and 2 compiled Laravel Blade views). All pre-existing uncommitted changes are preserved untouched.

### 2.2 Laravel Backend Baseline (`agritech_backend`)
- **PHPUnit Suite:** **54 passed, 544 assertions** (`21.86s`).
- **SQLite Integrity (`database/database.sqlite`):** `PRAGMA integrity_check` = `ok`; `PRAGMA foreign_key_check` = `0` violations.
- **Migration Status:** 31 migrations `[Ran]`, **3 migrations `[Pending]`**:
  1. `2026_12_11_000001_add_verification_fields_to_disease_case_logs_table`
  2. `2026_12_11_000002_remove_crop_type_from_farms_table`
  3. `2026_12_11_000003_add_image_url_to_farms_table`
- **Public Storage Symlink (`public/storage`):** **MISSING (`False`)** — uploaded farm images under `storage/app/public/farms/` cannot be served over HTTP until `php artisan storage:link` is run.
- **Firebase Configuration:** `.env` has `FIREBASE_PROJECT_ID` configured (`agritech-yemen`, verified without printing secrets).

### 2.3 Flutter App Baseline (`AgriTech`)
- **`flutter analyze` / `flutter test`:** **FAILED (P0 Build Blockers)**:
  1. `AgriTech/pubspec.yaml` pins `image_picker: ^1.2.2`, which requires Dart SDK `>=3.9.0`, whereas installed Flutter 3.32.4 ships Dart SDK `3.8.1` — `pub get` version solving fails immediately.
  2. `AgriTech/lib/services/storage/secure_token_storage.dart` is **missing** (the `lib/services/storage/` directory is absent inside `AgriTech/`), breaking imports in `main.dart`, `app_state.dart`, `api_client.dart`, `auth_repository.dart`, and `test/auth_integration_test.dart`.
- **Firebase / Meta Android Config:**
  - `AgriTech/android/app/google-services.json` is valid (`agritech-yemen`, `com.agritech.agritech`, OAuth `client_type: 1` and `client_type: 3` present).
  - Meta/Facebook values in `AgriTech/android/app/src/main/res/values/strings.xml` are still placeholders with `AutoInitEnabled=false` (must remain `false` until real Meta App ID and Client Token are configured).

### 2.4 React Web Baseline (`agritech-coffee-web`)
- **`npm.cmd run lint` / `npm.cmd run build`:** **FAILED** — `'oxlint'` and `'vite'` not recognized because `agritech-coffee-web/node_modules` is not installed (`Test-Path` = `False`).

---

## 3. Database Schema & Backend API Audit (`agritech_backend`)

### 3.1 Existing Tables (34 Migrations)
Core tables exist for: `users`, `personal_access_tokens`, `farmers`, `buyers`, `farms`, `fields`, `esp32_devices`, `sensors`, `sensor_readings`, `agricultural_rules`, `agricultural_recommendations`, `agricultural_references`, `diseases`, `treatments`, `disease_treatments`, `disease_case_logs`, `products`, `product_images`, `carts`, `cart_items`, `reservation_orders`, `reservation_order_items`, `product_reviews`, `support_tickets`, `notifications`, `user_devices`, `app_settings`, `audit_logs`.

### 3.2 Schema & Backend Gaps Identified
1. **Pending Migrations (P0):** 3 Dec 11 migrations have not yet been applied to `database/database.sqlite` (must back up SQLite first, then run `php artisan migrate` without `migrate:fresh`).
2. **Missing Reference Data Tables (P1):** No database tables exist for normalized bilingual reference catalogs (`governorates`, `districts`, `crop_categories`, `crops`, `crop_varieties`). Flutter and React currently hardcode governorates, districts, crop varieties, and product categories in UI source code.
3. **Product Image Local Upload Missing (P1):** `ProductImageController::store` only accepts an `image_url` string (`StoreProductImageRequest`). Unlike `FarmController` + `FarmImageService`, it does not yet accept multipart image file uploads stored in `storage/app/public/products/...` with cleanup on deletion.
4. **Diagnosis Private Image Storage Missing (P1):** `DiagnosisController::store` only accepts a plain `image_url` string. It does not support uploading diagnosis leaf photos to **private** server storage (`storage/app/private/diagnoses/...`, inaccessible via `/storage`) or authorized streaming (`GET /api/v1/diagnoses/{caseLog}/image` for owning farmer or admin only).
5. **Product Edit Moderation Rule (P1/P2):** `ProductController::update` currently saves farmer edits without verifying whether an `approved` product should revert to `pending` when modified by a farmer (must verify against existing tests before tightening).
6. **Agricultural Rules Engine vs Approved Scientific Design (P2):**
   - `SensorReadingService::evaluateRulesForReading()` currently evaluates every individual raw reading on ingestion (`$value >= $rule->min_threshold && $value <= $rule->max_threshold`), does not require `is_active`/`is_approved` flags, does not aggregate over time windows, and evaluates raw `soil_humidity` without calibration guards.
   - Note: `ApiIotAndAgricultureEndpointsTest` and `Esp32AndDatabaseIntegrityTest` assert the current v1.4/v2.0 contract behavior; any hardening must preserve backward compatibility with passing tests and clearly document the remaining v1.6 vs v6 architecture alignment requirements.

---

## 4. Flutter Screen-by-Screen & Feature Audit (`AgriTech`)

`AppState` (`lib/core/config/app_state.dart`) has been substantially migrated to `AgriTechApiService` (`lib/services/api/agritech_api_service.dart`), clearing demo lists on login and calling `syncFromServer()`. However, significant gaps remain:

| Area / Screens | Data Source Classification | Localization Status | Reference Data / Issues |
|---|---|---|---|
| **Auth** (`login_page`, `register_page`, `forgot_password_page`, `buyer_home_page`) | **Real API** (`POST /auth/login`, `/auth/register`, `/auth/social`, `/auth/logout`, `/auth/me`) | Hardcoded Arabic + `TextDirection.rtl` | Social auth wired for Google & Facebook via Firebase -> Laravel `/auth/social`; Meta credentials pending |
| **Farmer Home & Farms** (`home_page`, `my_farms_page`, `farm_fields_page`) | **Real API** (`GET/POST/PUT/DELETE /farms`, `/farms/{id}/fields`, farm multipart image upload) | Hardcoded Arabic + `TextDirection.rtl` | `farm_fields_page.dart` has hardcoded `_cropOptions`; `my_farms_page.dart` uses free-text governorate/district instead of DB dropdowns |
| **Monitoring & Rules** (`monitoring_page`, `sensor_details_page`, `recommendations_page`) | **Real API** (`GET /farms/{id}/latest-readings`, `/farms/{id}/recommendations`) | Hardcoded Arabic + `TextDirection.rtl` | Sensor labels/units/ranges hardcoded in Arabic inside `_mapLatestReadingToSensors` |
| **Products** (`my_products_page`) | **Real API** (`GET/POST/PUT/DELETE /farmer/products`, `/products`) | Hardcoded Arabic + `TextDirection.rtl` | Hardcoded location hints/categories; product images still use local static asset placeholder instead of uploaded `/storage/products/...` URLs |
| **Diagnosis** (`diagnosis_page`, `diagnosis_result_page`, `diagnosis_history_page`) | **Partial API + Local Mock** (history fetched from `GET /diagnoses`, creation wired to `POST /diagnoses`, TFLite inference not yet invoked in `diagnosis_page` UI) | Hardcoded Arabic + `TextDirection.rtl` | Local TFLite integration in `AgriTech_Team/coffee_classifier_service.dart` not yet integrated into Flutter UI |
| **Profile & Settings** (`my_account_page`, `settings_page`, `general_settings_page`, `agritech_modals`) | **Real API** (`PUT /auth/me` for profile; local mock for support tickets) | **Partially localized** (`settings_page`, `general_settings_page`, `agritech_modals` use `AppStrings`, but `my_account_page` is hardcoded Arabic) | `my_account_page.dart` hardcodes `governorates` & `districts`; selected language is **not persisted** across app restarts |
| **Admin (13 screens)** (`admin_dashboard`, `admin_farmers`, `admin_products`, `admin_product_details`, `admin_devices`, `admin_diseases`, `admin_treatments`, `admin_rules`, `admin_content`, `admin_diagnosis_history`, `admin_reports`, `admin_system_settings`, `admin_account`) | **Real API** (synced via `_syncAdminData()` to `/admin/*` endpoints; demo fallback arrays remain in `AdminDemoRepository` before login) | Hardcoded Arabic + `TextDirection.rtl` | All 13 admin screens ignore `AppStrings` and force `TextDirection.rtl` |
| **Offline-First SQLite** | **Not Implemented** (`sqflite` not in `pubspec.yaml`, no local DB or `sync_queue` yet) | N/A | Requires local SQLite foundation + reference data cache + persistent sync queue |

---

## 5. React AgriMarket Audit (`agritech-coffee-web`)

| Page / Module | Current State | Critical Gaps & API Contract Mismatches |
|---|---|---|
| `src/services/api.js` | `USE_MOCK_API` defaults to **`true`** (`!== 'false'`) | 1. Wrong auth paths (`/login`, `/register`, `/logout`, `/me` instead of `/auth/login`, `/auth/register`, `/auth/logout`, `/auth/me`, `/auth/social`).<br>2. Login sends `{ phone, password }` instead of `{ email, password }`.<br>3. Wrong order paths (`/orders` instead of `/cart`, `/cart/items`, `/reservation-orders`).<br>4. Wrong public settings path (`/settings` instead of `/settings/exchange-rate`).<br>5. `formatApiProduct` does not decode Laravel scaled integers (`price / 100`, `available_quantity / 1000`, `display_prices`). |
| `src/config/firebase.js` & `AuthContext.jsx` & `AuthModal.jsx` | Google Sign-In only; local mock fallback; phone-based login form | Missing **Facebook Sign-In** (`FacebookAuthProvider`), sends phone instead of email, and does not consistently exchange Firebase ID tokens through `POST /api/v1/auth/social` (`{ provider, id_token }`) for buyer-only Sanctum session creation. |
| `src/pages/StorePage.jsx`, `HomePage.jsx`, `OriginsPage.jsx`, `FarmersPage.jsx` | Connected to `mockProducts` / `YEMENI_ORIGINS` / `CATEGORIES` | Hardcoded categories and origins (`mockData.js`, `OriginsPage.jsx`). Needs dynamic loading from Laravel `/api/v1/products` and `/api/v1/reference-data` with clean fallback/empty/error states. |
| `src/pages/BuyerDashboard.jsx`, `CartDrawer.jsx`, `ProductModal.jsx` | LocalStorage cart + mock orders; WhatsApp integration exists | Needs alignment with `/api/v1/cart`, `/api/v1/reservation-orders`, and `POST /api/v1/products/{id}/reviews` (only via valid order detail). |
| `src/data/translations.js` & `SettingsContext.jsx` | Bilingual `ar`/`en` with `localStorage` persistence & `dir="rtl"/"ltr"` switching | Well-structured; needs audit for any remaining hardcoded Arabic/English strings in new/updated UI components (e.g., Facebook auth button, email login labels, reference data filters). |

---

## 6. Prioritized Implementation Plan

### P0 — Critical Unblockers (Immediate)
1. **Flutter Build Fix:** Restore `AgriTech/lib/services/storage/secure_token_storage.dart`; adjust `image_picker` to `^1.1.2` (Dart 3.8.1 compatible) and add `shared_preferences`, `sqflite`, `path`, `uuid`; verify `flutter pub get`, `flutter analyze`, and `flutter test`.
2. **Laravel Database & Storage Fix:** Back up `agritech_backend/database/database.sqlite`, apply the 3 pending Dec 11 migrations (`php artisan migrate`), create `public/storage` symlink (`php artisan storage:link`), verify SQLite integrity and PHPUnit suite.
3. **React API & Auth Contract Fix:** Align `agritech-coffee-web/src/services/api.js`, `firebase.js`, `AuthContext.jsx`, and `AuthModal.jsx` with Laravel `/api/v1/auth/*`, `/auth/social` (Google + Facebook), `/products`, `/cart`, `/reservation-orders`, `/settings/exchange-rate`, and scaled integer formatting.

### P1 — High-Priority Architecture & Integration
1. **Database-Driven Bilingual Reference Data:** Add safe Laravel migrations, models, verified seeder (`ReferenceDataSeeder`), public `GET /api/v1/reference-data` + granular endpoints, and Admin CRUD endpoints (`/api/v1/admin/reference-data/*`) for `governorates`, `districts`, `crop_categories`, `crops`, `crop_varieties`. Wire Flutter (with local SQLite cache) and React to load from API.
2. **Local Image Storage Completion:**
   - Enable multipart file upload in `ProductImageController` (`storage/app/public/products/...`) while preserving `image_url` compatibility, with disk cleanup on delete.
   - Enable private file upload & authorized owner/admin download endpoint (`GET /api/v1/diagnoses/{caseLog}/image`) in `DiagnosisController` using `storage/app/private/diagnoses/...` (never publicly exposed).
3. **Complete Arabic & English Localization (Flutter + React):**
   - Persist language selection in Flutter via `shared_preferences`.
   - Expand `AppStrings` and eliminate hardcoded Arabic text / hardcoded `TextDirection.rtl` across all Flutter screens (Auth, Farmer, Buyer, Settings, and all 13 Admin screens) so live AR (RTL) <-> EN (LTR) switching updates the entire UI seamlessly.
   - Complete any missing bilingual strings in React `translations.js` and updated auth/store components.

### P2 — Offline-First Foundation, Rules Hardening & OpenAPI
1. **Flutter Offline-First SQLite Foundation:** Create `AgriTech/lib/services/database/app_database.dart` with cached reference data tables, cached farms/fields/products tables, and a transactional `sync_queue` table (`client_event_id`, retry count, backoff timestamp, payload, status).
2. **Agricultural Rules & Sensor Guard:** Document v1.6 vs v6 gaps clearly and add safe `is_active` / duplicate-prevention guards without breaking existing test contracts.
3. **OpenAPI Documentation Update:** Update `agritech_backend/docs/AgriTech_API_v2.0.0.yaml` and mirror to `AgriTech/docs/backend-contract/AgriTech_API_v2.0.0.yaml`.

### P3 — Final Verification & Reports
1. Execute full PHPUnit, SQLite integrity, Flutter analyze/test, and React build/lint (if `node_modules` can be installed cleanly) checks.
2. Produce `docs/AGRITECH_IMPLEMENTATION_CHANGELOG.md`, `docs/AGRITECH_REMAINING_TASKS.md`, and `docs/AGRITECH_TEST_RESULTS.md`.
