# AgriTech — Group 4 & Group 5 Remediation & Verification Report

**Date:** 2026-12-15
**Scope:** Complete remediation of all failures and partial findings reported in `docs/AGRITECH_GROUP4_GROUP5_FINAL_AUDIT.md` across Arabic RTL & English LTR layouts (all 25 audited screens across 4 viewports), real offline synchronization lifecycle & safe mutation wiring, real on-disk SQLite ↔ running local Laravel HTTP integration testing, and authenticated sensor history navigation.
**Hardware Caveat:** **No physical ESP32 DevKit, DHT22, YL-69 sensor, or physical Android phone was connected or tested at the hardware layer.**

---

## Executive Verdict Summary

| Audit Area | Prior Audit Verdict | Post-Remediation Verdict | Verification Evidence |
|---|---|---|---|
| **1. Arabic RTL (25 Modified Screens)** | FAIL | **PASS** | **25/25 screens** render with **0 `RenderFlex` overflows** and verified `TextDirection.rtl` at both `390x844` and `540x1200`. |
| **2. English LTR (25 Modified Screens)** | PARTIAL | **PASS** | **25/25 screens** render with **0 `RenderFlex` overflows**, verified English headings, and `TextDirection.ltr` at both `390x844` and `540x1200`. |
| **3. Offline Synchronization (`sync_queue`)** | PARTIAL | **PASS** | Startup offline session restore (`cached_entities`), `startAutoSyncMonitor()` / `stopAutoSyncMonitor()` lifecycle, all 12 mutations audited/classified (9 safe offline-queued, 3 strictly online-only with guardrails), and **5/5 real on-disk SQLite ↔ running local Laravel HTTP integration tests** passing. |
| **4. Sensor Readings Pipeline & Navigation** | PARTIAL | **PASS** | Authenticated `MonitoringPage` (`Key('monitoring_history_button')`) routes directly to real database-driven `AppRoutes.sensorReadingHistory` (single sensor) or `AppRoutes.fieldSensors` (multiple/empty sensors) preserving farm/field/sensor IDs with zero fabricated values; unauthenticated backward compatibility preserved. |
| **5. Agricultural Recommendations** | PASS (with dependency) | **PASS (with external data dependency)** | Active `agricultural_rules = 0`, `agricultural_recommendations = 0`; uncalibrated YL-69 raw ADC blocked; `RecommendationsPage` notice (`recommendations_rules_dependency_notice`) renders cleanly with **0 overflows** in AR RTL & EN LTR at `390x844`. |
| **6. Database Integrity & Preservation** | PASS | **PASS** | `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0`, `38/38` migrations `[Ran]`, `0` duplicates, `0` invalid ADC rows, **100% row-for-row match** against `database.sqlite.backup_iot_sensors_20261215`. |

---

## 1. Every Issue Fixed

### 1.1 Farmer, Auth & Shared Widget Layout Overflows (AR RTL & EN LTR at `390x844` and `540x1200`)
1. **Shared Farmer Bottom Navigation (`AgriTechBottomNav`):** Fixed `4.0px`/`6.0px` vertical overflow in `_NavCenterCameraItem` (affecting all 11 farmer screens at `390x844`) by resizing the center camera button from `40x40` to `36x36` (icon `19`), preserving the 72dp bar height and green identity, and adding horizontal padding + `mainAxisSize: MainAxisSize.min` + `maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis` on both `_NavStandardItem` and `_NavCenterCameraItem`.
2. **Social Auth Buttons (`SocialAuthButtons`):** Wrapped button label in `Flexible` with `maxLines: 1, overflow: TextOverflow.ellipsis` (`34px`/`63px` horizontal overflows eliminated).
3. **Register Screen (`RegisterPage`):** Converted footer login row (`L548`) to a centered `Wrap` and wrapped CTA (`L502`) and divider text (`L526`) in `Flexible` (`81px` overflow eliminated).
4. **Home Screen (`HomePage`):** Converted marketplace section header (`L719`) to `Wrap` with `Flexible` title, wrapped CTA button labels (`L695`, `L922`) in `Flexible` with ellipsis, and wrapped `_ReadingMiniCard` value/unit row (`L1070`) in `FittedBox(fit: BoxFit.scaleDown)`.
5. **My Products Screen (`MyProductsPage`):** Converted product stats header (`L1332`) to `Wrap` inside a `CrossAxisAlignment.stretch` `Column` (`91px` overflow eliminated).
6. **Monitoring Screen (`MonitoringPage`):** Converted monitoring summary header (`L313`) and current readings header (`L426`) to `Wrap` with `Flexible` badge text (`4.3px` and `129px` overflows eliminated).
7. **Legacy Sensor Details Screen (`SensorDetailsPage`):** Converted current reading header + simulation chips (`L642`) to nested `Wrap` and wrapped timestamp row label (`L774`) in `Flexible` (eliminating `19px` AR `540x1200` and `169px`/`17px` `390x844` overflows).
8. **Recommendations Screen (`RecommendationsPage`):** Wrapped summary header (`L105`) in `CrossAxisAlignment.stretch` + `Flexible`, wrapped diagnosis/action headers (`L637`, `L663`) and expand toggle (`L727`) in `Expanded`, and verified `recommendations_rules_dependency_notice` renders cleanly in AR & EN at `390x844`.
9. **Diagnosis Screen (`DiagnosisPage`):** Converted leaf capture card header (`L808`) to `Wrap` with `Flexible` title (`136px` overflow eliminated).
10. **Diagnosis Result Screen (`DiagnosisResultPage`):** Wrapped farm & time metadata rows (`L227`, `L249`) in `Expanded` + `Wrap`, converted analyzed photo header (`L290`) to `Wrap` + `Flexible` (eliminating `112px` AR `540x1200` and `262px` `390x844` overflows), wrapped condition description header (`L356`) in `Expanded`, and fixed approved treatments header (`L488`) with `mainAxisSize: MainAxisSize.min` + `Flexible`.
11. **Diagnosis History Screen (`DiagnosisHistoryPage`):** Wrapped summary boxes row (`L166`) in `IntrinsicHeight` with `CrossAxisAlignment.stretch` and replaced fixed `height: 82` on `_HistorySummaryBox` (`L350`) with `BoxConstraints(minHeight: 82)` (eliminating `13px` EN bottom overflow).

### 1.2 Admin Screen Layout Overflows (AR RTL & EN LTR at `390x844` and `540x1200`)
12. **`AdminDashboardPage`:** Wrapped section heading `Text` (`L394`) in `Expanded` with header/badge spacing (`111px` overflow eliminated).
13. **`AdminProductsPage`:** Wrapped summary card title (`L115`), products banner title (`L229`), and section counter title (`L378`) in `Expanded` with spacing (eliminating `106px` AR `540x1200` and `12px`/`256px` `390x844` overflows).
14. **`AdminProductDetailsPage`:** Wrapped publishing card header (`L918`) and visibility/date/views rows (`L943`, `L987`, `L1018`) in `Expanded`/`Flexible`, wrapped modal headers in `Expanded`, and set `isExpanded: true` on category dropdown.
15. **`AdminContentPage`:** Replaced rigid card header `Row` (`L290`) with `Wrap(alignment: WrapAlignment.spaceBetween)` + flexible publish toggle button, wrapped modal header in `Expanded`, and set `isExpanded: true` on category dropdown.
16. **`AdminDevicesPage`:** Fixed device ID copy row (`L1016`) with `Flexible` + responsive `LayoutBuilder` in `_AdminDeviceCard` (`<430dp` clean 2-row layout, `>=430dp` 4-column row); made segmented tabs, add button, summary header, add-device modal (`isExpanded: true` dropdowns), and scrollable device-details bottom sheet responsive.
17. **`AdminReportsPage`:** Wrapped Detailed Reports tab label (`L522`/`L533`) in `Flexible` with horizontal pill padding (eliminating `14px` AR `540x1200` and `89px` `390x844` overflows), wrapped modal headers in `Expanded`, and set `isExpanded: true` on scope dropdown.
18. **`AdminSystemSettingsPage`:** Wrapped AI header (`L64`), confidence label (`L109`), IoT sync header (`L171`), and offline alert label (`L220`) in `Expanded` with spacing (eliminating `38px` `540x1200` and `188px`/`116px`/`148px` `390x844` overflows).
19. **Spot-checked remaining 6 Admin screens:** `AdminFarmersPage`, `AdminDiseasesPage`, `AdminTreatmentsPage`, `AdminRulesPage`, `AdminDiagnosisHistoryPage`, and `AdminAccountPage` verified at **0 overflows** across all 4 viewports.

### 1.3 Offline Synchronization Lifecycle, Safe Mutation Wiring & Real Integration Testing
20. **Real SQLite Testability & Concurrent-Open Race Fix (`AppDatabase`):** Added `AppDatabase.forTesting(databaseFactory:, dbPath:)` (production Android/iOS `sqflite` path unchanged), `isUsingRealSqlite`, `ensureInitialized()`, `close()`, `deleteCachedEntity()`, `CREATE TABLE/INDEX IF NOT EXISTS`, single-flight `_openingFuture` mutex (fixing a concurrent-open race uncovered during real on-disk E2E testing), and strict disk-source-of-truth reads when SQLite is open.
21. **Distinct Sync Queue Counters & Idempotent Deletes (`SyncEngine` & `SettingsPage`):** Added distinct `syncingCount` to `SyncEngineStatus` (`pending`, `syncing`, `synced`, `failed` tracked separately; `totalUnsynced = pending + syncing + failed`), `isAutoSyncRunning` getter, live `syncingCount` emissions, idempotent `404` handling for `field:delete` and `product:delete`, and updated `SettingsPage` Connection & Sync card with a responsive `Wrap` displaying all 4 counters (`settings_sync_pending_count`, `settings_sync_syncing_count`, `settings_sync_synced_count`, `settings_sync_failed_count`) and offline-restored session status.
22. **Offline Session Restoration & Auto-Sync Lifecycle (`AppState` & `main.dart`):** Persisted cached `AuthUser` metadata in `cached_entities` (`auth_user/current` — Sanctum token remains strictly in `TokenStorage`), wired offline session restoration (`result.networkError && !result.tokenExpired`) calling `hydrateOfflineState()`, started `syncEngine.startAutoSyncMonitor()` on login/restore, cleared auth pause + triggered sync on re-authentication, and stopped auto-sync cleanly on logout, `401` expiry, and `AppState.dispose()`.
23. **Safe Offline Mutation Wiring & Online-Only Guardrails (`AppState`):** Wired all genuinely safe offline mutations (`updateFarm`, `updateFieldInFarm`, `deleteFieldFromFarm`, `updateProduct`, `updateFieldSensor`, `submitDiagnosisOfflineSafe`, `submitLocalSupportRequest`) into the existing `sync_queue` with numeric server-ID guardrails, fixed `'sensors' -> 'sensor'` enum mapping for `support_ticket:create`, and enforced explicit online-only guardrails on unsafe mutations (`product:create`, `product:delete`, `sensor:create`, and multipart image uploads).
24. **Real On-Disk SQLite ↔ Running Local Laravel HTTP Integration Suite:** Created `AgriTech/test/offline_sync_integration_test.dart` exercising real on-disk SQLite `.db` files + real Dio TCP HTTP against a real local Laravel HTTP server backed by a disposable copy of `database.sqlite`.

### 1.4 Authenticated Sensor History Navigation Leak
25. **Eliminated Legacy Demo Route Leakage (`MonitoringPage`):** Replaced unconditional navigation to `AppRoutes.sensorDetails` on `Key('monitoring_history_button')` (`monitoring_page.dart:693-719`) for authenticated farmers with real database-driven routing to `AppRoutes.sensorReadingHistory` or `AppRoutes.fieldSensors`.

---

## 2. Exact Files Changed

### Farmer / Auth / Shared UI & Navigation (11 files)
1. `AgriTech/lib/shared/widgets/agritech_bottom_nav.dart`
2. `AgriTech/lib/shared/widgets/social_auth_buttons.dart`
3. `AgriTech/lib/features/auth/presentation/pages/register_page.dart`
4. `AgriTech/lib/features/home/presentation/pages/home_page.dart`
5. `AgriTech/lib/features/home/presentation/pages/my_products_page.dart`
6. `AgriTech/lib/features/monitoring/presentation/pages/monitoring_page.dart`
7. `AgriTech/lib/features/monitoring/presentation/pages/sensor_details_page.dart`
8. `AgriTech/lib/features/monitoring/presentation/pages/recommendations_page.dart`
9. `AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_page.dart`
10. `AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_result_page.dart`
11. `AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_history_page.dart`

### Admin UI (7 files)
12. `AgriTech/lib/features/admin/presentation/pages/admin_dashboard_page.dart`
13. `AgriTech/lib/features/admin/presentation/pages/admin_products_page.dart`
14. `AgriTech/lib/features/admin/presentation/pages/admin_product_details_page.dart`
15. `AgriTech/lib/features/admin/presentation/pages/admin_content_page.dart`
16. `AgriTech/lib/features/admin/presentation/pages/admin_devices_page.dart`
17. `AgriTech/lib/features/admin/presentation/pages/admin_reports_page.dart`
18. `AgriTech/lib/features/admin/presentation/pages/admin_system_settings_page.dart`

### Offline Sync, Database, Lifecycle & Settings UI (5 files)
19. `AgriTech/lib/services/database/app_database.dart`
20. `AgriTech/lib/services/sync/sync_engine.dart`
21. `AgriTech/lib/core/config/app_state.dart`
22. `AgriTech/lib/main.dart`
23. `AgriTech/lib/features/profile/presentation/pages/settings_page.dart`

### Automated Test Suites & Documentation (4 files)
24. `AgriTech/test/offline_sync_integration_test.dart` *(new — real on-disk SQLite ↔ local Laravel HTTP integration suite)*
25. `AgriTech/test/group4_group5_localization_sync_test.dart` *(updated — 25 screens × 4 viewports zero-overflow gate + authenticated `MonitoringPage` sensor history navigation test)*
26. `docs/AGRITECH_GROUP4_GROUP5_REMEDIATION_REPORT.md` *(new — this report)*
27. `docs/AGRITECH_IMPLEMENTATION_CHANGELOG.md` *(updated — appended Section 9 remediation summary)*

*Backend files modified during this remediation:* **0** (all existing Laravel contracts, idempotency guards, and active `agritech_backend/database/database.sqlite` remained intact and verified).

---

## 3. The 12 Mutation Call Sites & Final Offline Status

All 12 mutation types handled by `SyncEngine._dispatchItem()` were audited in `AppState` and classified according to idempotency, referential integrity, and server-authoritative moderation rules (**9 safely offline-queued**, **3 explicitly online-only**):

| # | Entity & Operation | `AppState` Call Site | Laravel Endpoint | Final Offline Status | Idempotency, Guardrails & Conflict Policy |
|---|---|---|---|---|---|
| 1 | `farm:create` | `addFarm()` | `POST /api/v1/farms` | **Offline-queued (JSON metadata only); Online-only with image** | Multipart image uploads rethrow offline (binary photo cannot serialize into JSON `sync_queue`). Local temp ID (`local_farm_<ts>`) is blocked from offline child operations. Caveat: `farms` has no server `client_event_id`, so a network drop strictly after DB commit could duplicate on retry; server refresh reconciles state post-sync. |
| 2 | `farm:update` | `updateFarm()` | `PATCH /api/v1/farms/{farm}` | **Offline-queued** | Naturally idempotent `PATCH` by numeric server `farm_id`. Rejects offline queueing for unsynced local temp IDs or multipart `imagePath`/`removeImage`. Last-write-wins + post-sync server refresh; `401` pauses safely. |
| 3 | `field:create` | `addFieldToFarm()` | `POST /api/v1/farms/{farm}/fields` | **Offline-queued (guarded by numeric server `farm_id`)** | Refuses offline queueing if parent `farmId` is an unsynced local temp ID (`!_isServerIntId(farmId)`). Server enforces `unique(farm_id, field_name)` (`422` on duplicate name). Local temp field ID (`local_fld_<ts>`) blocked from offline child operations. |
| 4 | `field:update` | `updateFieldInFarm()` | `PATCH /api/v1/fields/{field}` | **Offline-queued** | Naturally idempotent `PATCH` requiring numeric server `field_id` (`_isServerIntId(fieldId)`). Updates optimistic local farm snapshot; reconciled on server refresh. |
| 5 | `field:delete` | `deleteFieldFromFarm()` | `DELETE /api/v1/fields/{field}` | **Offline-queued** | Idempotent (`200` on first delete; `SyncEngine` treats `404` as idempotent already-deleted success). Requires numeric server `field_id`. |
| 6 | `product:create` | `addProduct()` | `POST /api/v1/products` | **Online-only** | `products` has no server `client_event_id` or unique name constraint (retries could duplicate marketplace listings), requires server-authoritative moderation initialization (`publication_status = 'pending'`), and pairs with multipart product image uploads. |
| 7 | `product:update` | `updateProduct()` | `PATCH /api/v1/products/{product}` | **Offline-queued** | Naturally idempotent `PATCH` by numeric server `product_id`. Preserves server-authoritative moderation: Laravel's `Product::updating()` hook automatically resets `approved -> pending` on substantive edits (verified end-to-end against live Laravel). |
| 8 | `product:delete` | `deleteAdminProduct()` | `DELETE /api/v1/products/{product}` | **Online-only** | Admin moderation / marketplace removal requires live authorization and active buyer-order integrity checks (`SyncEngine` dispatcher supports idempotent `404`, while `AppState` keeps admin deletion online-only). |
| 9 | `sensor:create` | `registerFieldSensor()` | `POST /api/v1/fields/{field}/sensors` | **Online-only** | Requires live server verification of global `unique(sensors.serial_number)`, `device_id` & `field_id` ownership, and server-assigned `sensor_id` + `connection_state = 'not_connected'`. No `client_event_id` deduplication. |
| 10 | `sensor:update` | `updateFieldSensor()` | `PATCH /api/v1/sensors/{sensor}` | **Offline-queued** | Naturally idempotent `PATCH` by positive numeric server `sensor_id` (`field_id`, `device_id`, `description`, `status`). Applies optimistic update in `iotSensors`; reconciled on post-sync refresh. |
| 11 | `diagnosis:create` | `submitDiagnosisOfflineSafe()` | `POST /api/v1/diagnoses` | **Offline-queued** | Strongest backend idempotency: immutable UUIDv4 `client_event_id` returns `200 {deduplicated: true}` on identical replay and `409 IDEMPOTENCY_PAYLOAD_CONFLICT` on conflicting payload (`markSyncItemConflict` halts retries while preserving record). Requires numeric synced `farm_id`. |
| 12 | `support_ticket:create` | `submitLocalSupportRequest()` | `POST /api/v1/support-tickets` | **Offline-queued** | Fixed `'sensors' -> 'sensor'` enum mapping for `StoreSupportTicketRequest` and replaced silent network error drop with `sync_queue` persistence. Caveat: `support_tickets` has no server `client_event_id` (best-effort at-least-once delivery). |

---

## 4. Startup Sync & Session Lifecycle

1. **Online Authentication (`loginWithEmail` / `registerWithEmail` / `restoreSession` online):**
   - Stores Sanctum bearer token exclusively in `TokenStorage` (`FlutterSecureTokenStorage` in production; never stored in SQLite).
   - Persists non-secret `AuthUser` metadata into SQLite `cached_entities` (`auth_user/current`).
   - Calls `syncEngine.clearAuthPaused()`, triggers `syncEngine.startAutoSyncMonitor()`, and flushes pending `sync_queue` operations via `unawaited(syncPendingNow())`.
2. **Offline Startup Restoration (`main.dart::_restoreSavedSession()` → `AppState.restoreSession()`):**
   - When `GET /api/v1/auth/me` fails with a network error (`result.networkError == true && !result.tokenExpired`) and both the Sanctum token and cached active `AuthUser` exist:
     - Restores offline authenticated user state (`_isOfflineRestoredSession = true`).
     - Calls `await hydrateOfflineState()` to load cached farms, bilingual reference catalog, cached IoT devices/sensors, and `sync_queue` metrics from on-disk SQLite.
     - Starts `syncEngine.startAutoSyncMonitor()` so pending mutations automatically flush when connectivity returns.
     - Navigates directly to the user's role home instead of locking the user out on the Login screen.
3. **Token Expiration (`401 Unauthorized` → `handleSessionExpired()`):**
   - Stops auto-sync (`syncEngine.stopAutoSyncMonitor()`), clears stored token and cached `AuthUser` metadata, sets `authPaused = true`, and **preserves all pending `sync_queue` rows untouched** (reverting any in-flight `syncing` item back to `pending`).
   - Upon re-authentication, `clearAuthPaused()` + `startAutoSyncMonitor()` + `syncPendingNow()` cleanly resume queued mutations.
4. **Logout & App Disposal (`logout()` / `AppState.dispose()`):**
   - Deterministically clears cached `AuthUser` metadata on logout and calls `syncEngine.stopAutoSyncMonitor()` on both logout and `AppState.dispose()` (preventing background timer leaks).
5. **UI Observability (`SettingsPage`):**
   - Displays distinct `pending`, `syncing`, `synced`, and `failed` counts (`settings_sync_pending_count`, `settings_sync_syncing_count`, `settings_sync_synced_count`, `settings_sync_failed_count`) and clearly distinguishes offline-restored sessions vs. reachable backend state.

---

## 5. Integration Test Architecture & Results

**File:** `AgriTech/test/offline_sync_integration_test.dart` *(clearly separated from mocked unit tests in `group4_group5_localization_sync_test.dart`)*

### Architecture
- **Real On-Disk SQLite Engine:** Implements `sqflite`'s `DatabaseFactory` / `Database` interfaces via a persistent PHP PDO SQLite worker process writing directly to real `.db` files on disk (asserted via `SQLite format 3` header and independent external PDO SQL queries). Exercises `AppDatabase`'s exact DDL (`CREATE TABLE/INDEX IF NOT EXISTS`), `UNIQUE(client_event_id)` constraints, updates, and `close()`/`open()` restart survival.
- **Real Running Local Laravel HTTP Server:** Spawns `php -S 127.0.0.1:<ephemeral_port>` routing through `agritech_backend/public/index.php` against a **temporary disposable copy** of `agritech_backend/database/database.sqlite` (isolated temp directory, cleaned up in `tearDownAll`; active `database.sqlite` asserted untouched by byte size & mtime).
- **Real TCP HTTP Transport:** Uses real `Dio` HTTP requests over `127.0.0.1` with zero mocked `HttpClientAdapter`.

### Verified End-to-End Integration Behaviors (**5/5 tests PASSED** covering all 9 required scenarios)
1. **On-disk persistence:** Local mutations persist real rows inside on-disk SQLite `sync_queue`.
2. **Restart survival:** Closing `AppDatabase` (`db1.close()`) and reopening a brand-new `AppDatabase` + `SyncEngine` against the same `.db` file preserves all pending rows.
3. **Real HTTP delivery:** Reconnection dispatches real Dio TCP HTTP requests to the live local Laravel server.
4. **Server DB persistence:** Verified directly via PDO against Laravel's temporary SQLite DB (including `product:update` resetting `publication_status` from `approved` → `pending`).
5. **Post-ack transition:** Flutter transitions `sync_queue` rows to `synced` **only after** receiving real HTTP `200`/`201` confirmation.
6. **Zero duplicates on replay:** Repeated synchronization and crash-replay (`POST /api/v1/diagnoses` returning `200 {deduplicated: true}` and `DELETE /api/v1/fields/{id}` returning idempotent `404`) create **0 duplicate rows** in Laravel.
7. **Real `401 Unauthorized` pause & recovery:** Revoked token triggers real Laravel `401`, keeps rows intact with `status = 'pending'`, sets `authPaused = true`, invokes `onAuthExpired`, and flushes cleanly after re-authentication.
8. **Real HTTP `503` transient backoff:** Marks item `failed` with exponential backoff (`next_retry_at`), skips premature retry before backoff expires, and succeeds once due and server recovers.
9. **Real Laravel `409 IDEMPOTENCY_PAYLOAD_CONFLICT`:** Reusing a `client_event_id` with a conflicting payload on `POST /api/v1/diagnoses` marks the row non-retryable (`retry_count = 99`, `CONFLICT: ...`), preserves both local and server records, and never enters an infinite retry loop.
10. **Full `AppState` lifecycle test:** Verifies online login → cached `AuthUser` without token → `dispose()` stops auto-sync → offline restart restores farmer + farms + IoT cache + auto-sync → safe offline mutations & online-only guardrails → reconnect flush → logout clears cached user & stops auto-sync.

---

## 6. AR RTL & EN LTR Rendering Results Across All 4 Viewports

Verified automatically in `AgriTech/test/group4_group5_localization_sync_test.dart` by capturing `FlutterError.onError` and `tester.takeException()` per screen, asserting **0 `RenderFlex` overflows / 0 framework errors**, exact localized heading presence, and exact `Directionality.of(...)`:

| Viewport / Locale Combination | Logical Size (dp) | Farmer/Auth Screens (12) | Admin Screens (13) | Total Screens Passed | `RenderFlex` Overflows | Directionality Verified |
|---|---:|---:|---:|---:|---:|---|
| **Arabic RTL — Phone** | `390 x 844` | 12 / 12 | 13 / 13 | **25 / 25** | **0** | `TextDirection.rtl` |
| **English LTR — Phone** | `390 x 844` | 12 / 12 | 13 / 13 | **25 / 25** | **0** | `TextDirection.ltr` |
| **Arabic RTL — Wide** | `540 x 1200` | 12 / 12 | 13 / 13 | **25 / 25** | **0** | `TextDirection.rtl` |
| **English LTR — Wide** | `540 x 1200` | 12 / 12 | 13 / 13 | **25 / 25** | **0** | `TextDirection.ltr` |

- **Total screen renders verified in gate:** **100 / 100 PASS (0 overflows)**.
- **Additional `390x844` check:** `RecommendationsPage` empty-rules & YL-69 calibration notice (`Key('recommendations_rules_dependency_notice')`) verified with **0 overflows** in both Arabic RTL and English LTR at `390x844`.
- **Admin modals/sheets check:** Verified during `ui-admin-fixer` testing across all interactive Admin modals, bottom sheets, and tabs at `390x844` AR & EN (**0 overflows**).

---

## 7. Sensor Navigation Changes (`MonitoringPage`)

Updated `Key('monitoring_history_button')` (`"عرض سجل القراءات السابقة"` / `"View Previous Readings History"`) in `AgriTech/lib/features/monitoring/presentation/pages/monitoring_page.dart:693-719`:

| User State | Selected Farm IoT Sensors | Destination Route | Route Arguments / Behavior |
|---|---|---|---|
| **Authenticated (`currentUser != null`)** | Exactly **1** real sensor | `AppRoutes.sensorReadingHistory` (`SensorReadingHistoryPage`) | Passes `realFarmSensors.first` (`IoTSensorModel` preserving exact `id`, `farmId`, `fieldId`, `serialNumber`). |
| **Authenticated (`currentUser != null`)** | **Multiple** real sensors (`> 1`) | `AppRoutes.fieldSensors` (`FieldSensorManagementPage`) | Passes `{'farm_id': selectedFarmIntId, 'farm_index': appState.selectedFarmIndex, 'field_ids': [...], 'sensor_ids': [...]}` preserving exact selected farm/field/sensor identifiers. |
| **Authenticated (`currentUser != null`)** | **0** real sensors | `AppRoutes.fieldSensors` (`FieldSensorManagementPage`) | Passes `{'farm_id': selectedFarmIntId, ..., 'sensor_ids': []}` displaying the real empty state with **zero fabricated readings**. |
| **Unauthenticated (`currentUser == null`)** | Legacy demo preview | `AppRoutes.sensorDetails` (`SensorDetailsPage`) | Preserved strictly for unauthenticated legacy preview / `test/widget_test.dart:237-279` compatibility. |

All authenticated cases are enforced automatically by **Scenario 7** in `AgriTech/test/group4_group5_localization_sync_test.dart`.

---

## 8. Laravel & Flutter Test Counts

### Flutter Static Analysis (`AgriTech/`)
- Command: `flutter analyze`
- Result: **`No issues found!`** (`0` errors, `0` warnings, `0` infos; ran in `4.5s`).

### Flutter Automated Test Suite (`AgriTech/`)
- Command: `flutter test --reporter compact`
- Result: **`+55: All tests passed!`** (`55` passed, `0` failed, `0` skipped; ran in `31s`).
  - `test/auth_integration_test.dart`: **14 passed**
  - `test/group3_reference_selectors_test.dart`: **5 passed**
  - `test/group4_group5_localization_sync_test.dart`: **8 passed** (language persistence, 4 × 25-screen viewport zero-overflow tests, offline sync scenarios 1–5, `RecommendationsPage` AR/EN `390x844` notice, `MonitoringPage` authenticated sensor history navigation)
  - `test/iot_sensor_management_test.dart`: **5 passed**
  - `test/localization_and_reference_data_test.dart`: **5 passed**
  - `test/offline_sync_integration_test.dart`: **5 passed** *(REAL on-disk SQLite ↔ running local Laravel HTTP integration suite)*
  - `test/product_quantity_scaling_test.dart`: **4 passed**
  - `test/widget_test.dart`: **9 passed**

### Laravel PHPUnit Suite (`agritech_backend/`)
- Command: `php artisan test`
- Result: **`69 passed, 0 failed (919 assertions)`** (duration `10.78s`).

---

## 9. Database Integrity & Data Preservation Results

Executed read-only verification directly against active `agritech_backend/database/database.sqlite` (`708,608` bytes) and pre-IoT backup `agritech_backend/database/database.sqlite.backup_iot_sensors_20261215`:

- `PRAGMA integrity_check`: **`ok`**
- `PRAGMA foreign_key_check`: **`0` violations**
- `php artisan migrate:status`: **`38/38` `[Ran]`**, **`0` Pending**
- `agricultural_rules`: **`0` rows** *(zero fabricated thresholds or sample rules)*
- `agricultural_recommendations`: **`0` rows**
- Duplicate `sensor_readings.client_event_id`: **`0`**
- Duplicate `disease_case_logs.client_event_id`: **`0`**
- Invalid `sensor_readings.soil_moisture_raw_adc` outside `0..4095`: **`0`**
- **Row-for-Row Comparison vs. `database.sqlite.backup_iot_sensors_20261215`:**
  - `users` (`4` rows): **`EXACT_MATCH`**
  - `farmers` (`2` rows): **`EXACT_MATCH`**
  - `buyers` (`1` row): **`EXACT_MATCH`**
  - `farms` (`1` row): **`EXACT_MATCH`**
  - `governorates` (`22` rows): **`EXACT_MATCH`**
  - `districts` (`334` rows): **`EXACT_MATCH`**
  - `crop_categories` (`5` rows): **`EXACT_MATCH`**
  - `crops` (`1` row): **`EXACT_MATCH`**
  - `crop_varieties` (`7` rows): **`EXACT_MATCH`**
- **Additional Reference Table:** `sensor_types` (`2` rows: `DHT22`, `YL-69`).
- **Transactional Tables:** `fields (0)`, `esp32_devices (0)`, `device_keys (0)`, `sensors (0)`, `sensor_readings (0)`, `diseases (0)`, `treatments (0)`, `disease_case_logs (0)`, `products (0)`, `support_tickets (0)` — zero fabricated records.

---

## 10. Remaining Limitations & External Dependencies

1. **No Physical ESP32 Hardware Testing:** No physical ESP32 DevKit, DHT22 sensor, YL-69 soil moisture sensor, BLE radio session, or physical Android phone was connected or tested during this remediation. Native Android BLE/Wi-Fi channel calls (`Esp32ConnectivityChannelHandler.kt`) and real hardware telemetry ingestion remain pending physical hardware validation.
2. **External Agronomist Configuration Required for Automated Recommendations:** Active `agricultural_rules` intentionally remains at **`0`** rows. No temperature, air humidity, or soil moisture thresholds were fabricated. Administrators must configure agronomist-approved rules via `POST /api/v1/admin/agricultural-rules`, and `YL-69` soil moisture rules require site-specific physical calibration before converting raw ADC (`0..4095`) into calibrated percentage readings.
3. **Server-Side `client_event_id` Scope:** Laravel enforces strict `client_event_id` deduplication (`200` replay / `409` payload conflict) on `sensor_readings` and `disease_case_logs`. `farms`, `fields`, and `support_tickets` do not yet have a server `client_event_id` column; while `fields` is protected by `unique(farm_id, field_name)`, a network drop occurring strictly after server DB commit on `farm:create` or `support_ticket:create` could produce a duplicate on retry (explicitly documented in Section 3).
4. **Online-Only Mutations by Design:** `product:create`, `product:delete`, `sensor:create`, and multipart image uploads (`farm:create`/`farm:update` with image attachments) intentionally require online connectivity to preserve marketplace moderation, hardware serial uniqueness, and binary media integrity.
5. **Unauthenticated Demo State in `AppState`:** Unauthenticated (`currentUser == null`) widget preview mode retains static demo fixtures (`farms`, `sensors`, `SensorDetailsPage`) solely for legacy smoke tests (`test/widget_test.dart`); authenticated sessions never display fabricated IoT readings.
