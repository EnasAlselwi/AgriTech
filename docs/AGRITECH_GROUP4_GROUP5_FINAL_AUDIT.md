# AgriTech — Group 4 & Group 5 Strict Final Audit Report

**Audit Date:** 2026-12-15
**Audit Mode:** Read-only code inspection + read-only verification scripts/renders (zero application source files modified).
**Hardware Caveat:** No physical ESP32 DevKit, DHT22, YL-69, or Android phone was connected or simulated at the hardware layer.

---

## Executive Verdict Summary

| Audit Area | Verdict | Bottom-Line Evidence |
|---|---|---|
| **1. Arabic RTL (25 Modified Screens)** | **FAIL** | Rendering all 25 screens in Arabic RTL uncovered **5 overflowing screens at `540x1200`** and **19 overflowing screens at realistic phone width `390x844`** (including a `4.0px` bottom overflow in `AgriTechBottomNav` on all 11 farmer screens). |
| **2. English LTR (25 Modified Screens)** | **PARTIAL** | All 25 screens pass English translation, LTR directionality, and render with **0 overflows at `540x1200`** (`46/46` Flutter tests pass), **but 19 of 25 screens overflow at phone width `390x844`** (including `4.0px` + `6.0px` bottom overflows in `AgriTechBottomNav`). |
| **3. Offline Synchronization (`sync_queue`)** | **PARTIAL** | `AppDatabase.sync_queue` and `SyncEngine` implement real queue states, backoff, restart recovery, `401` pause, and `409` conflict handling, **but only 2 of 12 supported mutations (`farm:create`, `field:create`) are wired in `AppState`, `startAutoSyncMonitor()` and `hydrateOfflineState()` are never invoked in `main.dart` / `restoreSession()`, and verification is unit-level with mocked HTTP + in-memory `AppDatabase` mirror (not live SQLite-on-disk + live Laravel end-to-end).** |
| **4. Sensor Readings Pipeline** | **PARTIAL** | Real Laravel API → `IoTRepository` → `cached_entities` → `IoTSensorDetailsPage` / `SensorReadingHistoryPage` / authenticated `MonitoringPage` works cleanly with zero fabricated readings; **however**, `MonitoringPage`'s `"عرض سجل القراءات السابقة"` button (`monitoring_page.dart:677-681`) still routes to legacy `AppRoutes.sensorDetails` (`SensorDetailsPage`), and unauthenticated `AppState` still holds static demo `sensors`/`farms` lists. |
| **5. Agricultural Recommendations** | **PASS (with external data dependency)** | Active `agricultural_rules` count is verified as **`0`** (`agricultural_recommendations = 0`). Uncalibrated `YL-69` raw ADC (`soil_moisture_raw_adc`) is blocked both in `StoreAgriculturalRuleRequest` (`422`) and `SensorReadingService::evaluateRulesForReading()`. No thresholds or sample rules were invented. |
| **6. Database Integrity & Preservation** | **PASS** | Active `database.sqlite` passes `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0` violations, `38/38` migrations `[Ran]`, `0` duplicate `client_event_id`s, `0` invalid raw ADC rows, and **100% byte-for-byte row match** against backup `database.sqlite.backup_iot_sensors_20261215` across `users`, `farms`, `governorates`, and `districts`. |

---

## 1. Arabic RTL Audit (All 25 Modified Screens)

### 1.1 Layout Overflow Verification (Rendered in Arabic RTL)
- **File & Function Tested:** Read-only scratch test `audit_rtl_ltr_25_screens_test.dart` & `audit_ar_locations_test.dart` rendering all 25 modified screens in `Locale('ar')` + `TextDirection.rtl` at **wide viewport (`540x1200` logical dp)** and **realistic mobile phone viewport (`390x844` logical dp)**.
- **Test Evidence:**
  - **At `540x1200` (AR RTL) — 5 screens failed with horizontal `RenderFlex` overflows (6 total):**
    1. `SensorDetailsPage` (`lib/features/monitoring/presentation/pages/sensor_details_page.dart:642:25`): `19px` overflow.
    2. `DiagnosisResultPage` (`lib/features/diagnosis/presentation/pages/diagnosis_result_page.dart:290:25`): `112px` overflow.
    3. `AdminProductsPage` (`lib/features/admin/presentation/pages/admin_products_page.dart:229:30`): `106px` overflow.
    4. `AdminReportsPage` (`lib/features/admin/presentation/pages/admin_reports_page.dart:522:36`): `14px` overflow.
    5. `AdminSystemSettingsPage` (`lib/features/admin/presentation/pages/admin_system_settings_page.dart:64:25`, `:171:25`): `38px` and `38px` overflows.
  - **At `390x844` (standard phone, AR RTL) — 19 of 25 screens failed (42 total overflows):**
    - **Shared Farmer Bottom Navigation** (`lib/shared/widgets/agritech_bottom_nav.dart:182:16`, `_NavCenterCameraItem.build`): **`4.0px` bottom overflow** on ALL 11 farmer screens (`HomePage`, `MyFarmsPage`, `FarmFieldsPage`, `MyProductsPage`, `MonitoringPage`, `SensorDetailsPage`, `RecommendationsPage`, `DiagnosisPage`, `DiagnosisResultPage`, `DiagnosisHistoryPage`, `MyAccountPage`).
    - `RegisterPage`: `lib/shared/widgets/social_auth_buttons.dart:109:20` (`34px`, `63px`) + `register_page.dart:548:21` (`81px`).
    - `HomePage`: `home_page.dart:1070:22` (`2.8px`), `:719:19` (`77px`), `:913:34` (`79px`).
    - `MyProductsPage`: `my_products_page.dart:1332:25` (`91px`).
    - `MonitoringPage`: `monitoring_page.dart:313:19` (`4.3px`), `:426:19` (`129px`).
    - `SensorDetailsPage`: `sensor_details_page.dart:642:25` (`169px`), `:774:25` (`17px`).
    - `DiagnosisPage`: `diagnosis_page.dart:808:25` (`136px`).
    - `DiagnosisResultPage`: `diagnosis_result_page.dart:227:31` (`88px`), `:290:25` (`262px`), `:488:23` (`105px`).
    - `AdminDashboardPage`: `admin_dashboard_page.dart:394:19` (`111px`).
    - `AdminProductsPage`: `admin_products_page.dart:115:25` (`12px`), `:229:30` (`256px`).
    - `AdminProductDetailsPage`: `admin_product_details_page.dart:918:25` (`57px`), `:943:25` (`41px`), `:1018:25` (`5.3px`).
    - `AdminContentPage`: `admin_content_page.dart:290:29` (`6.8px`, `17px`).
    - `AdminDevicesPage`: `admin_devices_page.dart:1016:26` (`33px` × 5 rows).
    - `AdminReportsPage`: `admin_reports_page.dart:522:36` (`89px`).
    - `AdminSystemSettingsPage`: `admin_system_settings_page.dart:64:25` (`188px`), `:109:25` (`116px`), `:171:25` (`188px`), `:220:25` (`148px`).
  - **Only 6 of 25 screens rendered overflow-free at `390x844` AR RTL:** `AdminFarmersPage`, `AdminDiseasesPage`, `AdminTreatmentsPage`, `AdminRulesPage`, `AdminDiagnosisHistoryPage`, `AdminAccountPage`.
- **Verdict:** **FAIL**
- **Exact Remaining Action:**
  1. Fix `_NavCenterCameraItem.build` in `lib/shared/widgets/agritech_bottom_nav.dart:182` (reduce center circle from `40x40` to `36x36` or increase bar height slightly + `maxLines: 1, overflow: TextOverflow.ellipsis`), eliminating the `4px`/`6px` overflow across all 11 farmer screens.
  2. Fix `lib/shared/widgets/social_auth_buttons.dart:109` (`Flexible` on button label) and wrap the unflexed `Row` texts/headers listed at each exact line number above with `Expanded`/`Flexible`/`Wrap` so all 25 screens pass at `390x844` in both AR RTL and EN LTR.

### 1.2 Alignment, Directional Widgets, Icons, Forms, Dialogs & Mixed AR/EN Content
- **Files & Functions Inspected:** All files under `AgriTech/lib/` (`agritech_header_banner.dart`, `admin_bottom_nav.dart`, `agritech_bottom_nav.dart`, `register_page.dart`, `login_page.dart`, `forgot_password_page.dart`, and all 25 pages).
- **Actual Implementation Evidence:**
  - `EdgeInsets.only(left/right)` was replaced with `EdgeInsetsDirectional.only(end/start)` across all 25 pages (`0` raw `EdgeInsets.only(left/right)` left in `lib/`).
  - `TextAlign.right/left` was replaced with `TextAlign.start/end` across all 25 pages (only `login_page.dart:217` and `forgot_password_page.dart:92` use explicit `strings.isAr ? TextAlign.right : TextAlign.left` for email inputs).
  - Directional icons (`Icons.arrow_back` in `agritech_header_banner.dart:269`, `Icons.arrow_forward`, `Icons.chevron_right`) are Material auto-mirrored icons (`matchTextDirection: true`).
  - Mixed AR/EN technical identifiers (email addresses, `aiModelVersion`, sensor values) use explicit `Directionality(textDirection: TextDirection.ltr)` wrappers.
  - **Dialog/Modal Audit:** Existing `test/widget_test.dart` tests Support/Privacy/Terms modals and Farm/Product/Diagnosis modals in AR RTL, **but** no automated test currently opens every Add/Edit modal dialog in both AR RTL and EN LTR at `390x844`.
- **Verdict:** **PARTIAL** (directional widgets & icons are correct, but modal/form overflow coverage at `390x844` is incomplete until Section 1.1 overflows are resolved and modal render tests are added).
- **Exact Remaining Action:** Add widget tests opening Add/Edit forms and dialogs in both AR RTL and EN LTR at `390x844`.

---

## 2. English LTR Audit (All 25 Modified Screens)

- **Files & Functions Inspected:** `lib/core/localization/app_strings.dart`, `lib/core/localization/app_strings_en_dict.dart`, `lib/core/config/app_state.dart` (`setLanguageCode`, `loadSavedPreferences`), `test/group4_group5_localization_sync_test.dart`, plus read-only scratch run `audit_rtl_ltr_25_screens_test.dart`.
- **Actual Implementation & Test Evidence:**
  - **Language persistence:** `AppState.setLanguageCode()` + `loadSavedPreferences()` verified passing in `test/group4_group5_localization_sync_test.dart` (`ar -> en -> restart -> en/LTR -> ar -> restart -> ar/RTL`).
  - **At `540x1200` (EN LTR):** **ALL 25 screens rendered with 0 layout/runtime errors** and verified English headings + `TextDirection.ltr`.
  - **At `390x844` (standard phone, EN LTR):** **19 of 25 screens overflowed** (same root causes as AR RTL — `AgriTechBottomNav` `4px`+`6px` bottom overflow on all 11 farmer screens plus horizontal `Row` overflows on `RegisterPage`, `HomePage`, `MyProductsPage`, `MonitoringPage`, `SensorDetailsPage`, `RecommendationsPage`, `DiagnosisPage`, `DiagnosisResultPage`, `DiagnosisHistoryPage`, `AdminDashboardPage`, `AdminProductsPage`, `AdminProductDetailsPage`, `AdminContentPage`, `AdminDevicesPage`, `AdminReportsPage`, `AdminSystemSettingsPage`).
  - **Minor untranslated data-layer strings:** Static fallback strings in `auth_service.dart` / `social_auth_provider_client.dart` are stored as `userMessageAr` inside `ApiException` (translated generically in English via `ApiException.localizedMessage(false)`). Dynamic user/demo text stored inside `AppState` initial arrays (e.g., `'مزرعة البن الرئيسية'` in demo mode) remains Arabic unless replaced by real API data.
- **Verdict:** **PARTIAL**
- **Exact Remaining Action:** Fix the `390x844` `RenderFlex` overflows shared with Section 1.1 and tighten `group4_group5_localization_sync_test.dart` to test at `390x844` (not only `540x1200`).

---

## 3. Offline Synchronization Audit (`sync_queue` End-to-End Trace)

### 3.1 Real Trace: Local Operation → `sync_queue` → Laravel API
- **Files & Functions Inspected:**
  - `AgriTech/lib/services/database/app_database.dart`: `enqueueSyncOperation()`, `fetchPendingSyncItems()`, `markSyncItemSyncing()`, `resetStaleSyncingItems()`, `markSyncItemSynced()`, `markSyncItemFailed()`, `markSyncItemConflict()`, `getSyncQueueSummary()`.
  - `AgriTech/lib/services/sync/sync_engine.dart`: `enqueueOfflineOperation()`, `synchronizeNow()`, `_dispatchItem()`, `startAutoSyncMonitor()`, `clearAuthPaused()`.
  - `AgriTech/lib/core/config/app_state.dart`: `addFarm()` (`:1146-1178`), `addFieldToFarm()` (`:1267-1317`), `syncPendingNow()` (`:500-509`), `triggerManualSync()` (`:915-925`), `hydrateOfflineState()` (`:477-482`), `restoreSession()` (`:714-732`).
  - `AgriTech/lib/main.dart`: `MyAppState.initState()` (`:62-91`), `_restoreSavedSession()` (`:93-117`).
  - `AgriTech/lib/features/profile/presentation/pages/settings_page.dart`: Sync card (`:242-375`).
  - `agritech_backend/app/Services/SensorReadingService.php` (`ingestForSensor`), `agritech_backend/app/Http/Controllers/Api/DiagnosisController.php` (`store`).

### 3.2 Exact Entity Support Matrix (Dispatcher vs. Actual UI/AppState Wiring)

| Entity & Operation | `SyncEngine._dispatchItem()` | Wired in `AppState` on Offline Failure? | Laravel Endpoint | Status |
|---|---|---|---|---|
| `farm:create` | Implemented (`POST /farms`) | **YES** (`app_state.dart:1163`) | `POST /api/v1/farms` | **PARTIAL** (no `client_event_id` column on Laravel `farms`, so retry after network timeout right after server commit could duplicate!) |
| `field:create` | Implemented (`POST /farms/{id}/fields`) | **YES** (`app_state.dart:1299`) | `POST /api/v1/farms/{farm}/fields` | **PARTIAL** (fails if parent `farm_id` is still a local temp ID; no `client_event_id` on Laravel `fields`) |
| `farm:update` | Implemented (`PATCH /farms/{id}`) | **NO** (`updateFarm()` `:1204` throws) | `PATCH /api/v1/farms/{farm}` | **FAIL** |
| `field:update` | Implemented (`PATCH /fields/{id}`) | **NO** (`updateFieldInFarm()` `:1371` throws) | `PATCH /api/v1/fields/{field}` | **FAIL** |
| `field:delete` | Implemented (`DELETE /fields/{id}`) | **NO** (`deleteFieldFromFarm()` `:1442` throws) | `DELETE /api/v1/fields/{field}` | **FAIL** |
| `product:create` | Implemented (`POST /products`) | **NO** (`addProduct()` `:1882` fire-and-forget) | `POST /api/v1/products` | **FAIL** |
| `product:update` | Implemented (`PATCH /products/{id}`) | **NO** (`updateProduct()` `:1935` fire-and-forget) | `PATCH /api/v1/products/{product}` | **FAIL** |
| `product:delete` | Implemented (`DELETE /products/{id}`) | **NO** (not wired) | `DELETE /api/v1/products/{product}` | **FAIL** |
| `sensor:create` | Implemented (`POST /fields/{id}/sensors`) | **NO** (`registerFieldSensor()` `:586` throws) | `POST /api/v1/fields/{field}/sensors` | **FAIL** |
| `sensor:update` | Implemented (`PATCH /sensors/{id}`) | **NO** (`updateFieldSensor()` `:609` throws) | `PATCH /api/v1/sensors/{sensor}` | **FAIL** |
| `diagnosis:create` | Implemented (`POST /diagnoses` with `client_event_id`) | **NO** (`diagnosis_page.dart` never submits to API or `sync_queue`) | `POST /api/v1/diagnoses` (has `client_event_id` + `409` conflict!) | **PARTIAL** (backend + `SyncEngine` ready; UI not wired) |
| `support_ticket:create` | Implemented (`POST /support-tickets`) | **NO** (`submitLocalSupportRequest()` `:927` catches & drops network error instead of queueing) | `POST /api/v1/support-tickets` | **FAIL** |

### 3.3 Critical Lifecycle & Runtime Wiring Findings
1. **Queue State Transitions (`pending -> syncing -> synced | failed`):** **PASS (in `AppDatabase` & `SyncEngine`)** — Verified in `group4_group5_localization_sync_test.dart`: successful requests call `markSyncItemSynced()`, `500` errors call `markSyncItemFailed()` with exponential backoff (`30s * 2^retry`, max `1800s`), `409` calls `markSyncItemConflict()` (`retry_count = 99`), and `401` calls `resetStaleSyncingItems(onlyClientEventId:)` + sets `authPaused = true` without discarding pending events.
2. **Automatic Sync on Connectivity Return (`SyncEngine.startAutoSyncMonitor`):** **FAIL (Dead Code at Runtime)** — `startAutoSyncMonitor()` is defined at `sync_engine.dart:178` but is **never called** in `main.dart` or `AppState`. Currently synchronization only runs when the user manually taps Refresh in `SettingsPage`.
3. **Offline Restart Recovery (`AppState.hydrateOfflineState` & `restoreSession`):** **FAIL (Not Wired in Startup Path)** — `hydrateOfflineState()` (`app_state.dart:477`) is **never called** in `main.dart` or `AppState.restoreSession()`. When the app restarts offline, `main.dart:100` calls `_appState.restoreSession()` which calls `GET /auth/me`, fails with network error, leaves `_currentUser = null`, and keeps the user on the Login screen with `_restoreNetworkError = true` instead of entering cached offline mode with hydrated farms/readings/queue.
4. **Test Depth (End-to-End vs. Unit-Level):** **UNIT-LEVEL ONLY (NOT END-TO-END)** —
   - Flutter tests (`group4_group5_localization_sync_test.dart`, `iot_sensor_management_test.dart`) use Dio's `_StubAdapter` (mocked HTTP) and `AppDatabase`'s in-memory fallback (`_memorySyncQueue`, `_memoryEntityCache`) because `sqflite` native SQLite plugin throws `MissingPluginException` in the Dart VM test runner.
   - Laravel tests (`Group5OfflineSyncAndRulesTest.php`, `IoTSensorManagementAndConnectivityTest.php`) run against in-memory SQLite (`RefreshDatabase`) via Laravel HTTP test client.
   - No live Flutter-SQLite-on-disk → live HTTP Laravel server end-to-end integration test was executed.
- **Verdict:** **PARTIAL**
- **Exact Remaining Actions:**
  1. Call `_appState.syncEngine.startAutoSyncMonitor()` on authenticated startup in `main.dart` (and stop on logout/dispose).
  2. Cache the authenticated `AuthUser` metadata alongside Sanctum token so `restoreSession()` on offline restart (`result.networkError == true`) calls `hydrateOfflineState()` and allows offline farmer browsing with pending `sync_queue` intact.
  3. Wire offline `queueOfflineMutation()` fallback into `updateFarm`, `updateFieldInFarm`, `deleteFieldFromFarm`, `addProduct`, `updateProduct`, `registerFieldSensor`, `updateFieldSensor`, and `submitLocalSupportRequest`.
  4. Add real `sqflite_common_ffi` (or Android instrumentation) testing so `AppDatabase` SQLite DDL & queries are tested against an actual SQLite engine rather than only the in-memory fallback.

---

## 4. Sensor Readings Audit (Laravel → Flutter Cache → UI)

- **Files & Functions Inspected:**
  - Laravel: `SensorReadingController.php` (`index`, `latestBySensor`, `latestByField`, `latestByFarm`), `SensorReadingService.php` (`ingestForSensor`).
  - Flutter: `IoTRepository` (`fetchSensorTypes`, `fetchDevices`, `fetchSensors`, `fetchSensorDetails`, `fetchReadingHistory`), `AppDatabase` (`saveCachedEntity`, `readCachedEntity`), `FieldSensorManagementPage`, `IoTSensorDetailsPage`, `SensorReadingHistoryPage`, `MonitoringPage`, `SensorDetailsPage`, `AppState`.
- **Actual Implementation Evidence:**
  - **Real IoT Pipeline (`IoTRepository` → `cached_entities` → New IoT Screens):** **PASS**
    - `IoTRepository.fetchReadingHistory()` calls `GET /sensors/{id}/readings?page=...&per_page=...&from=...&to=...`, saves page-1 unfiltered results to `cached_entities` with `serverTimestampUtc` guard (preventing stale cache from overwriting newer server data), and returns `PaginatedReadingsResult(isFromCache: true, cachedAtUtc: ...)` when offline.
    - `IoTSensorDetailsPage` and `SensorReadingHistoryPage` display explicit offline cache banners (`sensor_details_cache_banner`, `history_cache_banner`), render exact empty state `"لا توجد قراءات حتى الآن"` / `"No readings yet"` when no reading exists, and render `YL-69` strictly as raw integer ADC (`2740 ADC`) without `%`.
    - Authenticated `MonitoringPage` (`appState.currentUser != null`) renders real `appState.iotSensors` with zero fake readings.
  - **Remaining Legacy/Fake Data Leakage Findings:** **PARTIAL**
    1. `MonitoringPage` (`lib/features/monitoring/presentation/pages/monitoring_page.dart:677-681`): The `"عرض سجل القراءات السابقة"` (`Key('monitoring_history_button')`) card **always** navigates to legacy `AppRoutes.sensorDetails` (`SensorDetailsPage`), even when `appState.currentUser != null`!
    2. `SensorDetailsPage` (`lib/features/monitoring/presentation/pages/sensor_details_page.dart`) still renders static/demo chart data (`(بيانات توضيحية تجريبية)`) and hardcoded `وقت القراءة: 10:45 ص (اليوم)` (`sensor_details_page.dart:368`) along with simulator buttons (`Key('sensor_sim_low')`).
    3. `AppState` (`app_state.dart:1044-1122`, `1465-1600`) still pre-populates in-memory demo `farms`, `sensors`, and `recommendations` when `currentUser == null` (cleared/replaced only after `_syncFarmerData()` succeeds).
- **Test Evidence:** `IoTSensorManagementAndConnectivityTest.php` (3 tests, PASS), `iot_sensor_management_test.dart` (5 tests, PASS).
- **Verdict:** **PARTIAL**
- **Exact Remaining Action:** Route authenticated users clicking `Key('monitoring_history_button')` in `monitoring_page.dart:677-681` to `AppRoutes.fieldSensors` or `AppRoutes.sensorReadingHistory` (using real `appState.iotSensors`), keeping `AppRoutes.sensorDetails` strictly for unauthenticated legacy smoke tests or migrating `widget_test.dart`.

---

## 5. Agricultural Recommendations Audit

- **Files & Functions Inspected:**
  - Active SQLite `database.sqlite` (`agricultural_rules`, `agricultural_recommendations`).
  - `agritech_backend/app/Services/SensorReadingService.php::evaluateRulesForReading()`.
  - `agritech_backend/app/Http/Requests/Agriculture/StoreAgriculturalRuleRequest.php::rules()`.
  - `agritech_backend/app/Models/AgriculturalRecommendation.php` (`getRecommendationTextArAttribute`, `getRecommendationTextEnAttribute`).
  - `agritech_backend/app/Http/Controllers/Api/RecommendationController.php::indexByFarm()`.
  - `AgriTech/lib/features/monitoring/presentation/pages/recommendations_page.dart`.
- **Actual Implementation Evidence:**
  - **Current Count of Active `agricultural_rules` in `database.sqlite`:** **`0`** (verified directly via `final_audit_db_checksums.php`).
  - **Current Count of `agricultural_recommendations` in `database.sqlite`:** **`0`**.
  - **Which Recommendations Can Currently Be Generated:**
    - With the current active database (`0` rules): **zero recommendations** will be generated until an administrator creates approved rules via `POST /api/v1/admin/agricultural-rules`.
    - Once approved rules are configured:
      - **Supported:** `temperature` (DHT22 °C), explicitly admin-configured `air_humidity` (DHT22 %), and calibrated `soil_humidity` (only when a calibrated percentage source is explicitly supplied).
      - **Explicitly Blocked:** Uncalibrated `YL-69` raw ADC (`soil_moisture_raw_adc`) is rejected at rule creation (`StoreAgriculturalRuleRequest` `'not_in:soil_moisture_raw_adc'` -> `422`) AND skipped inside `SensorReadingService::evaluateRulesForReading()`. No chemical treatment prescriptions or automatic irrigation commands are generated from sensor readings.
    - **Honest Dependency Reporting:** `RecommendationController::indexByFarm()` returns `meta.rules_configured_count`, `meta.has_calibrated_soil_rules`, and `meta.calibration_dependencies`, and `RecommendationsPage` displays `recommendations_rules_dependency_notice` in both AR and EN.
  - **Verification that NO thresholds or sample rules were invented:** Confirmed `agricultural_rules = 0` in active `database.sqlite`.
- **Test Evidence:** `Group5OfflineSyncAndRulesTest::test_dht22_enforces_minimum_sampling_interval_and_yl69_raw_adc_never_triggers_irrigation_rules` (PASS), `group4_group5_localization_sync_test.dart` Scenario 6 (PASS).
- **Verdict:** **PASS** (external configuration dependency on agronomist-approved rules & YL-69 calibration explicitly documented and preserved).
- **Exact Remaining Action:** Administrator must enter agronomist-approved temperature thresholds (and site-calibrated soil rules if/when YL-69 calibration is performed) via `/api/v1/admin/agricultural-rules`; do not invent thresholds in seeders.

---

## 6. Database Integrity & Data Preservation Audit

- **Files & Tools Executed:** `final_audit_db.php`, `final_audit_db_checksums.php`, `php artisan migrate:status` against active `agritech_backend/database/database.sqlite` and pre-IoT backup `agritech_backend/database/database.sqlite.backup_iot_sensors_20261215`.
- **Actual Verification Evidence:**
  - `PRAGMA integrity_check`: **`ok`**
  - `PRAGMA foreign_key_check`: **`0 violations`**
  - `php artisan migrate:status`: **`38` `[Ran]`, `0` `Pending`**
  - Duplicate `sensor_readings.client_event_id`: **`0`**
  - Invalid `sensor_readings.soil_moisture_raw_adc` outside `0..4095`: **`0`**
  - **Row-for-Row Preservation vs. Pre-IoT Backup:**
    - `users` (`4` rows): `exact_match = YES`
    - `farmers` (`2`), `buyers` (`1`), `farms` (`1`): `farms_exact_match = YES`
    - `governorates` (`22`), `districts` (`334`): `governorates_exact_match = YES`, `districts_exact_match = YES`
    - `crop_categories` (`5`), `crops` (`1`), `crop_varieties` (`7`): `UNCHANGED`
    - `sensor_types` (`2` rows: `DHT22`, `YL-69`): legitimate static reference data table added via forward migration.
    - All transactional tables (`fields`, `esp32_devices`, `device_keys`, `sensors`, `sensor_readings`, `agricultural_rules`, `agricultural_recommendations`, `diseases`, `treatments`, `disease_case_logs`, `products`, `support_tickets`): `0` rows (zero fabricated records inserted).
- **Verdict:** **PASS**
- **Exact Remaining Action:** None for schema/data integrity.

---

## 7. Prioritized Action Plan to Achieve Full PASS Across All 6 Areas

1. **Fix `390x844` Arabic RTL & English LTR Layout Overflows (Critical — Group 4):**
   - Fix `_NavCenterCameraItem` in `lib/shared/widgets/agritech_bottom_nav.dart:182` (`4px`/`6px` bottom overflow across all 11 farmer screens).
   - Fix `social_auth_buttons.dart:109` and the exact overflowing `Row` widgets identified in Section 1.1 across the 19 affected screens, then enforce a strict `390x844` AR RTL + EN LTR zero-overflow gate in `group4_group5_localization_sync_test.dart`.
2. **Complete Runtime Offline Wiring (Critical — Group 5):**
   - Start `SyncEngine.startAutoSyncMonitor()` on authenticated startup in `main.dart`.
   - Support offline session restoration in `AppState.restoreSession()` / `main.dart` calling `hydrateOfflineState()` when `result.networkError == true` and cached user/farms exist.
   - Wire `queueOfflineMutation()` into the remaining `AppState` mutations (`updateFarm`, `updateFieldInFarm`, `deleteFieldFromFarm`, `addProduct`, `updateProduct`, `registerFieldSensor`, `updateFieldSensor`, `submitLocalSupportRequest`) and add server-side `client_event_id` idempotency on `farms`/`fields` if offline creation retries are required.
   - Add an integration test exercising real SQLite (`sqflite_common_ffi` or Android emulator) against a running local Laravel test server.
3. **Eliminate Legacy Monitoring History Navigation Leak (Medium — Group 5):**
   - Update `monitoring_page.dart:677-681` so authenticated farmers tapping `"عرض سجل القراءات السابقة"` open the real database-driven `AppRoutes.fieldSensors` / `AppRoutes.sensorReadingHistory` instead of legacy demo `SensorDetailsPage`.
