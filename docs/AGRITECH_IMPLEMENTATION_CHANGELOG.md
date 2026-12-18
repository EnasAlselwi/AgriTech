# AgriTech — Implementation Changelog

**Date:** 2026-12-14
**Scope:** Priority P0, P1, and P2 integration and architecture fixes across `AgriTech/` (Flutter), `agritech_backend/` (Laravel), and `agritech-coffee-web/` (React AgriMarket).

---

## 1. P0 Fixes — Build, Database Integrity & Contract Alignment

### 1.1 Flutter Mobile Application (`AgriTech/`)
- **Created `AgriTech/lib/services/storage/secure_token_storage.dart`**:
  - Restored missing `TokenStorage` contract, `FlutterSecureTokenStorage` (encrypted device storage for Laravel Sanctum tokens only — never Firebase ID tokens), and `InMemoryTokenStorage` for tests.
- **Modified `AgriTech/pubspec.yaml`**:
  - Adjusted `image_picker` from `^1.2.2` (required Dart `>=3.9.0`) to `^1.1.2` (resolved `1.2.1`, Dart `3.8.1` compatible).
  - Added `shared_preferences: ^2.5.3`, `sqflite: ^2.4.2`, and `path: ^1.9.1` for persisted language/theme preferences and offline SQLite caching/sync queue.

### 1.2 Laravel Backend (`agritech_backend/`)
- **Backed up SQLite Database**: Created `agritech_backend/database/database.sqlite.backup_20261214_204552` before running any migration.
- **Applied Pending Migrations (`php artisan migrate --force`)**: Executed the 3 previously pending Dec 11 migrations (`add_verification_fields_to_disease_case_logs`, `remove_crop_type_from_farms`, `add_image_url_to_farms`) without resetting or deleting existing data.
- **Created Public Storage Symlink (`php artisan storage:link`)**: Connected `public/storage` -> `storage/app/public` so local farm and product images are served cleanly over HTTP.

### 1.3 React AgriMarket Web Platform (`agritech-coffee-web/`)
- **Modified `agritech-coffee-web/src/config/firebase.js`**:
  - Added `FacebookAuthProvider` (`facebookProvider`) with `email` and `public_profile` scopes alongside `GoogleAuthProvider`.
- **Modified `agritech-coffee-web/src/services/api.js`**:
  - Fixed endpoint paths to match `AgriTech_API_v2.0.0.yaml`: `/auth/register`, `/auth/login`, `/auth/social`, `/auth/google`, `/auth/logout`, `/auth/me`, `/reference-data`, `/cart`, `/cart/items`, `/reservation-orders`, `/settings/exchange-rate`, and `/products/{id}/reviews`.
  - Fixed `authApi.login` to send `{ email, password }` instead of `{ phone, password }`.
  - Added `authApi.socialLogin({ provider, id_token })`, `referenceDataApi`, `cartApi`, and `resolveMediaUrl()` for Laravel `/storage/...` images.
  - Updated `formatApiProduct()` and `formatApiOrder()` to decode Laravel scaled integers (`price / 100`, `available_quantity / 1000`, `total_amount / 100`, `requested_quantity / 1000`) and `display_prices`.
- **Modified `agritech-coffee-web/src/context/AuthContext.jsx`**:
  - Updated `login()` to authenticate via email/password against Laravel.
  - Updated `loginWithGoogle()` and added `loginWithFacebook()` to obtain Firebase ID tokens, exchange them server-side via `POST /api/v1/auth/social`, store ONLY the returned Laravel Sanctum token, and sign out of Firebase if Laravel rejects the account (`403`/`409`/`422`).
- **Modified `agritech-coffee-web/src/components/modals/AuthModal.jsx`**:
  - Replaced phone-based login input with email input (`type="email"`).
  - Made phone number optional during buyer registration (required only at checkout per backend contract).
  - Enabled both **Google** and **Facebook** buyer sign-in buttons in live API mode (no longer hidden behind `USE_MOCK_API`).

---

## 2. P1 Implementations — Bilingual Reference Data, Local/Private Image Storage & Localization

### 2.1 Database-Driven Bilingual Reference Data
- **Laravel (`agritech_backend/`)**:
  - Created migration `database/migrations/2026_12_14_000001_create_reference_data_tables.php` adding normalized bilingual (`name_ar`, `name_en`, unique `code`, `is_active`, `sort_order`) tables: `governorates`, `districts`, `crop_categories`, `crops`, `crop_varieties`.
  - Created Eloquent models: `Governorate`, `District`, `CropCategory`, `Crop`, `CropVariety`.
  - Created `database/seeders/ReferenceDataSeeder.php` (registered in `DatabaseSeeder.php`) seeding ONLY verified records already present in the project (6 governorates, 6 districts, 5 crop categories, 1 crop, 7 coffee varieties).
  - Created `app/Http/Controllers/Api/ReferenceDataController.php` and registered public endpoints (`GET /api/v1/reference-data`, `/governorates`, `/governorates/{governorate}/districts`, `/crop-categories`, `/crops`, `/crops/{crop}/varieties`) and Admin CRUD endpoints (`/api/v1/admin/reference-data/*`, protected by `Gate::authorize('admin')`).
- **Flutter (`AgriTech/`)**:
  - Created `lib/models/reference_data_models.dart` (`GovernorateRef`, `DistrictRef`, `CropCategoryRef`, `CropRef`, `CropVarietyRef`, `ReferenceCatalog`).
  - Added `AgriTechApiService.fetchReferenceData()` and cache-first `AppState.loadReferenceData()` backed by SQLite `AppDatabase`.
  - Replaced hardcoded lists in `lib/features/home/presentation/pages/farm_fields_page.dart`, `lib/features/profile/presentation/pages/my_account_page.dart`, and added DB-driven governorate/district chips in `lib/features/home/presentation/pages/my_farms_page.dart` with loading, empty, and retry states.
- **React (`agritech-coffee-web/`)**:
  - Updated `src/App.jsx` and `src/pages/StorePage.jsx` to fetch bilingual `crop_categories` from `GET /api/v1/reference-data` in live API mode and pass them to `CategoryFilters`.

### 2.2 Local Public & Private Image Storage (`agritech_backend/`)
- Created `app/Services/LocalImageStorageService.php`:
  - Public product images stored in `storage/app/public/products/<uuid>.<ext>` (returned as `/storage/products/...`, deleted from disk on record removal).
  - Private diagnosis leaf images stored strictly in `storage/app/private/diagnoses/<uuid>.<ext>` (`private:diagnoses/...`, never exposed under `/storage`).
- Updated `StoreProductImageRequest.php` and `ProductImageController.php` to support multipart `image` uploads alongside backwards-compatible `image_url`.
- Updated `StoreDiagnosisRequest.php`, `DiagnosisController.php`, and `routes/api.php` to support private `image` uploads and added authorized streaming endpoint `GET /api/v1/diagnoses/{caseLog}/image` (owning farmer or admin only).

### 2.3 Complete Arabic (RTL) & English (LTR) Localization
- **Flutter (`AgriTech/`)**:
  - Added `shared_preferences` persistence for `languageCode` (`ar`/`en`) and `themeMode` in `AppState`.
  - Expanded `lib/core/localization/app_strings.dart` with a centralized bilingual dictionary (`tr(...)`) covering Auth, Buyer, Farmer, Settings, Modals, RoleGuard, and all 13 Admin screens.
  - Added `ApiException.localizedMessage(bool isArabic)` in `lib/core/errors/api_exception.dart`.
  - Updated `AgriTechAuthHeader` & `AgriTechInternalHeader` in `lib/shared/widgets/agritech_header_banner.dart` to localize titles/subtitles automatically and added a live `EN`/`عربي` toggle button on Auth headers.
  - Localized `SocialAuthButtons`, `AdminBottomNavigation`, `RoleGuard`, `main.dart`, `LoginPage`, `ForgotPasswordPage`, `BuyerHomePage`, `HomePage`, and `AdminDashboardPage`.
  - Eliminated hardcoded `textDirection: TextDirection.rtl` overrides across **26 feature/shared files** plus `main.dart`, wiring root `Directionality(textDirection: _appState.textDirection)` in `MaterialApp.builder` so live RTL <-> LTR switching applies globally across all screens and modals.

---

## 3. P2 Implementations — Offline SQLite Foundation, Tests & OpenAPI Contract
- Created `AgriTech/lib/services/database/app_database.dart` providing local SQLite tables (`reference_cache`, `cached_entities`, `sync_queue`), RFC 4122 UUIDv4 `generateClientEventId()`, and capped exponential backoff retry helpers.
- Added Laravel feature test suite `agritech_backend/tests/Feature/ReferenceDataAndLocalImageStorageTest.php` (4 tests covering bilingual reference catalog, admin CRUD authorization, public product image upload/cleanup, and private diagnosis image access control).
- Added Flutter test suite `AgriTech/test/localization_and_reference_data_test.dart` (5 tests covering bilingual `ReferenceCatalog`, UUIDv4 `client_event_id`, live AR/EN RTL/LTR switching on `LoginPage` and `AdminDashboardPage`, and `AppStrings.tr`).
- Updated `agritech_backend/docs/AgriTech_API_v2.0.0.yaml` and mirrored it to `AgriTech/docs/backend-contract/AgriTech_API_v2.0.0.yaml`.


---

## 4. Group 1 — Critical Integration Fixes (2026-12-15)

*Full details and verification results are documented in `docs/AGRITECH_GROUP_1_IMPLEMENTATION_REPORT.md`. Pre-modification backups were saved before editing.*

### 4.1 Task A — Flutter Product Quantity Scaling (`AgriTech/`)
- **Modified `AgriTech/lib/services/api/agritech_api_service.dart`**:
  - Added `quantityScale = 1000`, `toScaledQuantity()`, `fromScaledQuantity()`, and `formatQuantity()` to align with Laravel `Product::QUANTITY_SCALE = 1000`.
  - Updated `_productPayload`, `_mapFarmerProduct`, and `_mapAdminProduct` to scale quantities on write (`2.5 -> 2500`, `0.125 -> 125`) and unscale on read without double scaling.
- **Modified `AgriTech/lib/features/home/presentation/pages/my_products_page.dart`**:
  - Replaced 3 `.toInt()` quantity truncations with `AgriTechApiService.formatQuantity(...)`, enabled decimal keyboard input (`TextInputType.numberWithOptions(decimal: true)`), and added non-negative numeric validation.
- **Created `AgriTech/test/product_quantity_scaling_test.dart`**:
  - Added unit and mocked HTTP round-trip tests covering `1 <-> 1000`, `2.5 <-> 2500`, `0.125 <-> 125`, edge/invalid inputs, and admin quantity formatting.

### 4.2 Task B — React Cart Synchronization & Reservation Checkout (`agritech-coffee-web/`)
- **Modified `agritech-coffee-web/src/services/api.js`**:
  - Removed nonexistent `ENDPOINTS.cart.checkout` (`/cart/checkout`); added `ENDPOINTS.cart.clear`, `ENDPOINTS.orders.createFromCart`, and `ENDPOINTS.settings.exchangeRate`.
  - Fixed `cartApi.addItem` and `cartApi.updateItem` to send `quantity` (scaled ×1000) matching Laravel `AddCartItemRequest` / `UpdateCartItemRequest`.
  - Added `formatApiCartItem()` and fixed `formatApiOrder()` to parse `reservation_order_id`, `details`, `display_totals`, `unit_price / 100`, `requested_quantity / 1000`, and `exchange_rate_usd_to_yer / 10000`.
  - Updated `ordersApi.createFromCart()` to submit `{ reservation_expires_at, description?, phone? }` to `POST /api/v1/reservation-orders`.
- **Modified `agritech-coffee-web/src/context/CartContext.jsx`**:
  - Synchronized authenticated live buyer carts with Laravel `/api/v1/cart` and `/api/v1/cart/items*` (load, add, update, remove, clear, reload persistence, guest-to-server merge).
- **Modified `agritech-coffee-web/src/components/modals/CartDrawer.jsx` & `agritech-coffee-web/src/App.jsx`**:
  - Added duplicate-checkout lock (`checkoutLockRef`), pre-checkout server cart refresh, missing-phone prompt, returned reservation summary rendering, and server-cart routing for single-item reservations.

### 4.3 Task C — Honest Product Category Filtering (`agritech-coffee-web/`)
- **Modified `agritech-coffee-web/src/services/api.js`, `src/App.jsx`, `src/pages/StorePage.jsx`**:
  - Stopped fabricating `'roasted'` in `formatApiProduct()`.
  - Derived live store filters honestly from actual backend `processing_method` values on approved products, and added an explicit unsupported-category empty state for invalid `?category=...` queries.

### 4.4 Task D — Dynamic Exchange Rate & `display_prices` (`agritech-coffee-web/`)
- **Modified `agritech-coffee-web/src/services/api.js` & `src/context/SettingsContext.jsx`**:
  - Added `settingsApi.getExchangeRate()` (`GET /api/v1/settings/exchange-rate`, scale `10000`) and `parseDisplayPrices()` (`usd_minor / 100`, `yer_minor / 100`).
  - Cached live exchange rate once per session in `SettingsContext` without any hardcoded `250` fallback.
- **Modified `agritech-coffee-web/src/components/home/ProductCard.jsx`, `src/components/modals/ProductModal.jsx`, `src/components/modals/CartDrawer.jsx`**:
  - Removed all hardcoded `* 250` multipliers; prices render using server `display_prices` / `display_line_totals` or live `SettingsContext` rate with loading/unavailable states.

### 4.5 Task E — Live Mode Mock Isolation (`agritech-coffee-web/`)
- **Modified `agritech-coffee-web/src/components/home/Hero.jsx`, `src/pages/HomePage.jsx`, `src/pages/StorePage.jsx`, `src/pages/BuyerDashboard.jsx`, `src/components/modals/CartDrawer.jsx`, `src/App.jsx`**:
  - Isolated all `mockProducts` usage strictly behind `USE_MOCK_API === true`.
  - Added live loading, error/retry, and empty states on homepage and store pages, and fixed `BuyerDashboard.jsx` currency formatting.

### 4.6 Verification & Cross-Application Tests
- **Created `agritech_backend/tests/Feature/Group1IntegrationScenariosTest.php`**: Cross-app Laravel integration tests for Tasks A–D (all 60 PHPUnit tests pass, 656 assertions; SQLite `integrity_check = ok`, `foreign_key_check = 0`).
- **Created `agritech-coffee-web/tests/group1-api-contract.test.mjs`**: Node contract test suite (5/5 passed).
- **Flutter:** `flutter analyze` (0 issues) and `flutter test` (32/32 passed).
- **Note:** React `npm run lint` and `npm run build` remain unverified locally due to `npm ci` failing with `ECONNRESET` against `https://registry.npmjs.org`.


---

## 5. Group 3 — Reference Data, Geographic Hierarchy, Crops, Varieties & Entity Relationships (2026-12-15)

*Full details, citations, rollback verification, and test output are documented in `docs/AGRITECH_GROUP_3_IMPLEMENTATION_REPORT.md`. Verified pre-migration SQLite backup saved at `agritech_backend/database/database.sqlite.backup_group3_20261215`.*

### 5.1 Database Schema, Triggers & Authoritative Reference Data (`agritech_backend/`)
- **Created reversible migration `database/migrations/2026_12_15_000001_add_reference_fks_to_farms_and_fields.php`**:
  - Added nullable FK columns (`ON DELETE RESTRICT`) and indexes: `farms.governorate_id`, `farms.district_id`, `fields.crop_id`, `fields.variety_id`, plus parent/composite uniqueness indexes on `districts`, `crops`, and `crop_varieties`.
  - Added safe exact-match backfill preserving all original text columns and keeping unresolved rows `NULL`.
  - Added 6 SQLite `BEFORE INSERT`/`BEFORE UPDATE` triggers enforcing `district_id -> governorate_id` and `variety_id -> crop_id` consistency at the database layer.
  - Tested `migrate --pretend`, `migrate`, trigger enforcement, and `migrate:rollback` on a disposable SQLite copy before applying to the active database (`36/36` migrations `[Ran]`, `integrity_check = ok`, `foreign_key_check = 0`).
- **Updated `database/seeders/ReferenceDataSeeder.php`**:
  - Imported verified official Yemen CSO / UN OCHA COD-AB Admin-2 districts across all 6 seeded governorates (`sanaa`: 17, `ibb`: 20, `dhamar`: 12, `taiz`: 23, `hodeidah`: 26, `lahj`: 15 → **113 total districts**, up from 6) while preserving existing IDs `1–6` and preventing duplicates.

### 5.2 Laravel Models, Validation & API Endpoints (`agritech_backend/`)
- Updated `Farm`, `Field`, `Governorate`, `District`, `CropCategory`, `Crop`, and `CropVariety` models with complete bidirectional Eloquent relationships.
- Updated `StoreFarmRequest`, `UpdateFarmRequest`, `StoreFieldRequest`, `UpdateFieldRequest`, `FarmController`, and `FieldController` to accept reference IDs (`governorate_id`, `district_id`, `crop_id`, `variety_id`), enforce cross-parent validation (`422`), allow crops with 0 varieties (`variety_id = null`), derive ownership strictly from authenticated farmer, sync canonical text snapshots, and eager-load reference relations.
- Added public read-by-ID & parent-filtered reference endpoints in `ReferenceDataController` & `routes/api.php` (`/governorates/{governorate}`, `/districts/{district}`, `/crop-categories/{category}`, `/crop-categories/{category}/crops`, `/crops/{crop}`, `/crop-varieties/{variety}`) and added `409 Conflict` guards preventing deletion/reassignment of referenced records.
- Updated `AdminFarmerFilterRequest` & `AdminDirectoryController` to support `?governorate_id=` filtering.
- Updated `agritech_backend/docs/AgriTech_API_v2.0.0.yaml` and mirrored it to `AgriTech/docs/backend-contract/AgriTech_API_v2.0.0.yaml`.

### 5.3 Flutter Reference Selectors & Offline Cache (`AgriTech/`)
- Updated `lib/models/reference_data_models.dart` and `lib/models/agritech_models.dart` with strict parent-scoped lookup helpers (`districtsForGovernorateId`, `varietiesForCropId`) and bilingual `FarmModel`/`FieldModel` reference IDs & display labels.
- Updated `lib/services/database/app_database.dart`, `lib/services/api/agritech_api_service.dart`, and `lib/core/config/app_state.dart` to preserve cached reference data offline without duplicates and pass `governorate_id`/`district_id`/`crop_id`/`variety_id` on farm/field CRUD.
- Updated `my_farms_page.dart`, `farm_fields_page.dart`, and `my_account_page.dart` to use reference-data dropdown/chip selectors that clear incompatible child selections on parent change and support crops without registered varieties.

### 5.4 Group 3 Automated Tests
- **Laravel (`tests/Feature/Group3ReferenceDataAndRelationshipsTest.php`)**: 4 new tests — full suite **64 passed, 0 failed (762 assertions)**.
- **Flutter (`test/group3_reference_selectors_test.dart`)**: 5 new unit/widget tests — `flutter analyze` **0 issues**, full suite **37 passed, 0 failed**.


---

## 6. Yemen Complete Geographic Reference Data Completion (2026-12-15)

*Full audit, source reconciliation, and test verification are documented in `docs/AGRITECH_YEMEN_GEOGRAPHIC_DATA_COMPLETION_REPORT.md`. Verified backup saved at `agritech_backend/database/database.sqlite.backup_yemen_geo_20261215`.*

- **Schema (`agritech_backend/database/migrations/2026_12_15_000002_add_official_geo_metadata_to_governorates_and_districts.php`)**: Added `admin_type` (`governorate` | `capital_municipality`), `iso_code`, and `pcode` on `governorates`, and `pcode` and `is_official` on `districts` with unique/lookup indexes. Tested `migrate`, double-seeding idempotency, and `migrate:rollback` on a disposable copy first.
- **Authoritative Dataset & Importer (`database/data/yemen_admin_divisions.json`, `database/seeders/YemenGeographicDataSeeder.php`)**: Reconciled PCGN Yemen Toponymic Factfile (Sept 2026) and `open-admin-data/yemen-administrative-divisions` (excluding 2 non-official OCHA peri-urban outskirts units `YE1319` & `YE1324`) into **21 governorates + 1 Amanat Al-Asimah (`YE-SA`/`YE13`) = 22 Admin-1 units** and **333 official active districts** (`112` existing districts reused in place, `221` added, `1` legacy non-official row `haraz` preserved inactive without deleting). `crop_categories`, `crops`, and `crop_varieties` were untouched.
- **API & Flutter**: Added `?admin_type=` filter and metadata serialization in `ReferenceDataController.php`, mirrored `AgriTech_API_v2.0.0.yaml`, and updated `GovernorateRef`/`DistrictRef` in `AgriTech/lib/models/reference_data_models.dart`.
- **Verification**: Active SQLite `integrity_check = ok`, `foreign_key_check = 0`; Laravel PHPUnit **64 passed (801 assertions)**; Flutter `flutter analyze` **0 issues** & `flutter test` **37 passed**.



---

## 7. IoT Sensor Management, Field Assignment & ESP32 Connectivity (2026-12-15)

*Full audit, architecture, ESP32 firmware contract, and test results are documented in `docs/AGRITECH_SENSOR_MANAGEMENT_AND_CONNECTIVITY_REPORT.md`. Verified backup saved at `agritech_backend/database/database.sqlite.backup_iot_sensors_20261215`.*

- **Database & Seeders (`agritech_backend/`)**: Created reversible forward migration `database/migrations/2026_12_15_000003_enhance_iot_sensor_management_schema.php` adding `sensor_types`, `esp32_devices.{farmer_id, connection_state, last_seen_at, firmware_version}`, `sensors.{connection_state, last_seen_at}`, and `sensor_readings.soil_moisture_raw_adc` (`CHECK 0..4095`). Created `SensorType` model and idempotent `SensorTypeSeeder` seeding `DHT22` and `YL-69` (zero fabricated fields, sensors, or readings).
- **Laravel API & Security (`agritech_backend/`)**: Added `Esp32DevicePolicy`, farmer-scoped ESP32 controller endpoints (`/api/v1/devices`, `/api/v1/devices/{device}`, `/api/v1/devices/{device}/status`), public `/api/v1/sensor-types`, farmer-wide `/api/v1/sensors`, per-sensor & per-field latest reading endpoints, date-filtered reading history (`?from=`, `?to=`, `?per_page=`), admin key rotation (`POST /api/v1/admin/devices/{device}/keys/rotate`), and strict sensor-type validation in `SensorReadingService` (`YL-69` raw 0–4095 ADC never converted to `%`). Mirrored `AgriTech_API_v2.0.0.yaml` byte-identically to Flutter.
- **Android BLE/Wi-Fi & Flutter IoT Layer (`AgriTech/`)**: Added SDK-scoped BLE/Wi-Fi permissions in `AndroidManifest.xml`, native Kotlin `Esp32ConnectivityChannelHandler.kt` on `com.agritech.agritech/esp32_connectivity`, Dart `IoTModels`, `Esp32ConnectivityService`, `IoTRepository` with timestamp-guarded offline SQLite cache (`cached_entities`), and 5 database-driven Farmer screens (`FieldSensorManagementPage`, `RegisterSensorPage`, `Esp32ConnectionPage`, `IoTSensorDetailsPage`, `SensorReadingHistoryPage`) wired into `AppPages`, `MonitoringPage`, and `FarmFieldsPage`.
- **Verification**: Active SQLite `integrity_check = ok`, `foreign_key_check = 0`; Laravel PHPUnit **67 passed (877 assertions)**; Flutter `flutter analyze` **0 issues** & `flutter test` **42 passed**. Physical ESP32 BLE hardware was not tested (no firmware or physical board attached).


---

## 8. Group 4 & Group 5 — Complete AR/EN Localization, Offline Sync Engine & Recommendation Rules (2026-12-15)

*Full details, test scenarios, and verification outputs are documented in `docs/AGRITECH_GROUP4_LOCALIZATION_REPORT.md` and `docs/AGRITECH_GROUP5_OFFLINE_SYNC_IOT_REPORT.md`.*

### 8.1 Group 4 — Complete Arabic & English Localization + RTL/LTR (`AgriTech/`)
- Created `lib/core/localization/app_strings_en_dict.dart` (`kAgriTechArToEn` + `translateAgriTechPatternEn`) and integrated it into `lib/core/localization/app_strings.dart`.
- Localized all 22+ remaining Auth, Farmer, Monitoring, Diagnosis, Profile, and Admin screens (25 screen files updated total) with live switching and `SharedPreferences` persistence.
- Replaced non-directional `EdgeInsets.only(left/right)` and `TextAlign.left/right` widgets with `EdgeInsetsDirectional` and `TextAlign.start/end`, and fixed all 29 English LTR `RenderFlex` overflows across 14 files (including `admin_bottom_nav.dart`).

### 8.2 Group 5 — Offline-First `sync_queue`, Sensor Idempotency & Agricultural Rules (`AgriTech/` + `agritech_backend/`)
- **Laravel:** Added `client_event_id` payload-mismatch **`409 Conflict`** detection in `SensorReadingService` and `DiagnosisController`, DHT22 minimum 2-second sampling interval enforcement, `not_in:soil_moisture_raw_adc` guard in `StoreAgriculturalRuleRequest`, exclusion of uncalibrated YL-69 raw ADC from automated recommendations, bilingual `recommendation_text_ar`/`recommendation_text_en` accessors on `AgriculturalRecommendation`, and dependency reporting in `RecommendationController`.
- **Flutter:** Completed full `sync_queue` lifecycle in `AppDatabase`, created unified `lib/services/sync/sync_engine.dart` (`pending/syncing/synced/failed`, exponential backoff, `401` safe auth pause, `409 Conflict` handling, offline restart recovery, real backend reachability check), wired `SyncEngine` and offline caching/queueing into `AppState` and `SettingsPage`, and added missing-rules/calibration transparency notice in `RecommendationsPage`.
- **Verification:** Active SQLite `integrity_check = ok`, `foreign_key_check = 0`, `0` duplicate events, `0` invalid ADC; Laravel PHPUnit **69 passed (919 assertions)**; Flutter `flutter analyze` **0 issues** & `flutter test` **46 passed**. Physical ESP32 hardware remains untested without a connected board.


---

## 9. Group 4 & Group 5 Strict Audit Remediation & Real E2E Sync Verification (2026-12-15)

*Full verification matrix, 12-mutation classification, real SQLite ↔ Laravel integration architecture, and exact test outputs are documented in `docs/AGRITECH_GROUP4_GROUP5_REMEDIATION_REPORT.md`.*

- **AR RTL & EN LTR Layout Remediation (18 UI files across Farmer/Auth/Shared & Admin):**
  - Fixed `_NavCenterCameraItem` (`agritech_bottom_nav.dart`) `4.0px`/`6.0px` vertical overflow across all 11 farmer screens at `390x844`, fixed `social_auth_buttons.dart`, and resolved all `RenderFlex` overflows across `RegisterPage`, `HomePage`, `MyProductsPage`, `MonitoringPage`, `SensorDetailsPage`, `RecommendationsPage`, `DiagnosisPage`, `DiagnosisResultPage`, `DiagnosisHistoryPage`, `AdminDashboardPage`, `AdminProductsPage`, `AdminProductDetailsPage`, `AdminContentPage`, `AdminDevicesPage`, `AdminReportsPage`, and `AdminSystemSettingsPage`.
  - Updated `AgriTech/test/group4_group5_localization_sync_test.dart` to enforce a strict **0-overflow gate across all 25 audited screens in all 4 viewports** (`AR RTL 390x844`, `EN LTR 390x844`, `AR RTL 540x1200`, `EN LTR 540x1200` — 100/100 renders passed).
- **Authenticated Sensor History Navigation (`MonitoringPage`):**
  - Updated `Key('monitoring_history_button')` so authenticated farmers navigate to real database-driven `AppRoutes.sensorReadingHistory` (1 sensor) or `AppRoutes.fieldSensors` (multiple/0 sensors) preserving farm/field/sensor IDs with zero fake values, while keeping unauthenticated `widget_test.dart` compatibility.
- **Offline Sync Lifecycle, Safe Mutation Wiring & Real On-Disk SQLite ↔ Laravel E2E Integration (`app_database.dart`, `sync_engine.dart`, `app_state.dart`, `main.dart`, `settings_page.dart`):**
  - Audited and classified all 12 sync mutations (9 safely offline-queued with server-ID/idempotency guardrails; 3 explicitly online-only: `product:create`, `product:delete`, `sensor:create`), added cached `AuthUser` metadata offline restore (Sanctum tokens remain strictly in `TokenStorage`), wired `startAutoSyncMonitor()` / `hydrateOfflineState()` / `stopAutoSyncMonitor()` lifecycle, and added distinct `pending`/`syncing`/`synced`/`failed` counters in `SyncEngineStatus` and `SettingsPage`.
  - Created `AgriTech/test/offline_sync_integration_test.dart` (**5/5 passed**) testing real on-disk SQLite `.db` files ↔ real Dio TCP HTTP ↔ running local Laravel server against a disposable DB copy across all 9 required sync/recovery/conflict scenarios.
- **Verification:** `flutter analyze` **0 issues**; `flutter test --reporter compact` **55/55 passed**; Laravel `php artisan test` **69/69 passed (919 assertions)**; active SQLite `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0`, `38/38` migrations `[Ran]`, `agricultural_rules = 0`, `agricultural_recommendations = 0`, and `EXACT_MATCH` vs `database.sqlite.backup_iot_sensors_20261215`. Physical ESP32 hardware was not tested.
