# AgriTech — Group 5 Completion Report: Offline-First Synchronization, Sensor Readings & Agricultural Recommendation Rules

**Date:** 2026-12-15
**Scope:** Flutter Offline Sync Engine (`sync_queue`, `cached_entities`, `SyncEngine`, `AppState`, `SettingsPage`) and Laravel Backend (`SensorReadingService`, `DiagnosisController`, `StoreAgriculturalRuleRequest`, `AgriculturalRecommendation`, `RecommendationController`).

---

## 1. Existing Architecture Audit & Reused Components

Before implementation, all existing SQLite tables, Laravel services/controllers, and Flutter repositories were inspected:

- **Reused Flutter SQLite Foundation (`AgriTech/lib/services/database/app_database.dart`):**
  - Existing `sync_queue` table (`id`, `client_event_id UNIQUE`, `entity_type`, `operation`, `payload_json`, `status`, `retry_count`, `next_retry_at_utc`, `last_error`, `created_at_utc`, `updated_at_utc`) was **reused** without creating a second queue table.
  - Existing `cached_entities` table (`entity_type`, `entity_id`, `payload_json`, `updated_at_utc`) and `reference_cache` table were reused with timestamp-guarded writes so older cached data never overwrites newer server snapshots.
  - Existing `IoTRepository`, `ApiClient`, `AgriTechApiService`, and native Android `Esp32ConnectivityDriver` (`ConnectivityManager` Wi-Fi/Cellular/ValidatedInternet + BLE GATT) were reused directly.
- **Reused Laravel Backend & Database (`agritech_backend/`):**
  - No destructive migrations, no `migrate:fresh`, no database resets, and **zero** schema changes were needed for Group 5; existing `sensor_readings`, `sensors`, `esp32_devices`, `device_keys`, `disease_case_logs`, `agricultural_rules`, and `agricultural_recommendations` tables were preserved intact.

---

## 2. Files Created & Modified

### Created
- `AgriTech/lib/services/sync/sync_engine.dart` — Unified real offline-first `SyncEngine` operating on `AppDatabase.sync_queue` with connectivity/reachability detection, exponential backoff, `401` safe auth pause, `409 Conflict` handling, crash/restart `syncing -> pending` recovery, and periodic auto-sync monitor.
- `agritech_backend/tests/Feature/Group5OfflineSyncAndRulesTest.php` — Laravel feature tests for Scenario 5 (`client_event_id` dedup vs. `409 Conflict`), DHT22 2-second sampling interval, YL-69 raw ADC rule rejection, and bilingual recommendation metadata.
- `AgriTech/test/group4_group5_localization_sync_test.dart` — Flutter tests covering offline Scenarios 1–6 and recommendation dependency display.

### Modified
- **Laravel (`agritech_backend/`):**
  - `app/Services/SensorReadingService.php`:
    - Added payload equivalence verification on duplicate `client_event_id`: identical retries return `200 OK` (`deduplicated: true`); reused `client_event_id` with a different payload is rejected with **`409 Conflict`** (`IDEMPOTENCY_PAYLOAD_CONFLICT`).
    - Added DHT22 hardware minimum sampling interval enforcement (**2 seconds** between distinct readings for the same `DHT22` sensor -> `422 Unprocessable Entity`).
    - Excluded uncalibrated `soil_moisture_raw_adc` from `evaluateRulesForReading()` so uncalibrated YL-69 readings NEVER generate automatic irrigation or chemical recommendations.
  - `app/Http/Controllers/Api/DiagnosisController.php` — Enforced identical-vs-conflicting payload verification on `client_event_id` (`200` deduplicated vs. `409 Conflict`).
  - `app/Http/Requests/Agriculture/StoreAgriculturalRuleRequest.php` — Added `'not_in:soil_moisture_raw_adc'` rule guard blocking uncalibrated raw ADC rules (`422`).
  - `app/Models/AgriculturalRecommendation.php` — Added bilingual computed attributes `recommendation_text_ar` and `recommendation_text_en` while preserving `recommendation_text`.
  - `app/Http/Controllers/Api/RecommendationController.php` — Added `meta.rules_configured_count`, `meta.has_calibrated_soil_rules`, and `meta.calibration_dependencies` to distinguish absence of triggered recommendations from missing approved rules/calibration.
- **Flutter (`AgriTech/`):**
  - `lib/services/database/app_database.dart` — Completed full `sync_queue` lifecycle (`enqueueSyncOperation` returning `SyncQueueItem`, `markSyncItemSyncing`, `resetStaleSyncingItems`, `markSyncItemSynced`, `markSyncItemFailed` with exponential backoff `30s * 2^retry` capped at 30m, `markSyncItemConflict`, `fetchPendingSyncItems`, `fetchAllSyncItems`, `getSyncQueueSummary`) with isolated in-memory test mirror.
  - `lib/core/config/app_state.dart` — Wired `SyncEngine`, offline `farms`/`fields` snapshot caching & hydration (`hydrateOfflineState()`), offline mutation queuing fallback in `addFarm` / `addFieldToFarm`, and real `syncPendingNow()` / `triggerManualSync()`.
  - `lib/features/profile/presentation/pages/settings_page.dart` — Connected `Connection & Sync` card to live `appState.syncStatus` (real backend reachability, pending/failed counts, `authPaused` warning, and manual sync execution).
  - `lib/features/monitoring/presentation/pages/recommendations_page.dart` — Added explicit bilingual notice (`recommendations_rules_dependency_notice`) distinguishing missing approved rules and uncalibrated YL-69 raw ADC calibration dependencies from active recommendations.

---

## 3. Synchronization & Conflict-Handling Architecture

- **Outbox Lifecycle (`sync_queue`):** `pending -> syncing -> synced | failed`.
- **Idempotency:** Every queued operation receives an immutable RFC 4122 UUIDv4 `client_event_id`; duplicate enqueueing ignores duplicates via `UNIQUE(client_event_id)`. On Laravel, re-sending identical payloads returns `200` (`deduplicated: true`), while reusing a `client_event_id` with a different payload returns **`409 Conflict`**.
- **Reachability Honesty:** `SyncEngine` checks both Android `ConnectivityManager` transport (`hasWifiTransport`/`hasCellularTransport`/`hasValidatedInternet`) AND live Laravel API reachability (`IoTRepository.checkBackendReachable()`). It never assumes Wi-Fi availability guarantees API reachability.
- **Conflict Policy by Entity:**
  - **Sensor readings (`ESP32 -> Laravel -> Flutter SQLite cache`):** Append-only; never overwritten; cached page-1 history guarded by `serverTimestampUtc`.
  - **Farms & fields:** Ownership-enforced on Laravel; offline creates/updates queue cleanly and hydrate from `cached_entities` offline.
  - **Products:** Server-authoritative moderation (`approved -> pending` enforced in Laravel `Product::booted()`).
  - **Diagnoses:** Append-only historical records with `client_event_id` idempotency and `409` conflict guard.
  - **Auth expiration (`401`):** Restores in-flight `syncing` item back to `pending`, sets `authPaused = true`, triggers `handleSessionExpired()`, and preserves all pending events until re-authentication.

---

## 4. Hardware & Agricultural Rules Compliance

- **ESP32 DevKit:** Board-level `X-Device-Key` authentication preserved; BLE + Wi-Fi native Android bridge intact; no pH sensor, no water pump, and no automatic irrigation control added.
- **DHT22:** Validates `temperature_c` `[-40..80]`, `air_humidity_percent` `[0..100]`, and enforces minimum 2-second sampling interval.
- **YL-69:** Preserves raw 12-bit integer `soil_moisture_raw_adc` (`0–4095`); never converts raw ADC to percentages or volumetric water content; never generates irrigation or chemical prescriptions from raw ADC values.
- **Missing Rules / Calibration Transparency:** Active `database.sqlite` currently has `0` rows in `agricultural_rules`. Rather than inventing humidity or soil thresholds, both Laravel (`meta.calibration_dependencies`) and Flutter (`RecommendationsPage`) explicitly report the missing approved rules and YL-69 site-calibration dependency.

---

## 5. Offline & Recovery Scenarios Verification Results

| Scenario | Automated Test Coverage | Actual Result |
|---|---|---|
| **Scenario 1 — Normal Online Operation** | `iot_sensor_management_test.dart`, `IoTSensorManagementAndConnectivityTest.php` | **PASS** — Fetches real readings from Laravel, caches in `cached_entities`, displays latest values (`isFromCache: false`) |
| **Scenario 2 — Internet Disconnection** | `iot_sensor_management_test.dart`, `group4_group5_localization_sync_test.dart` | **PASS** — Displays cached readings (`isFromCache: true`), saves offline operations to `sync_queue` with immutable UUIDv4 `client_event_id`, never drops pending items |
| **Scenario 3 — Internet Restoration** | `group4_group5_localization_sync_test.dart` | **PASS** — Detects restored reachability, syncs pending items, applies exponential backoff on `500` failures, pauses safely on `401` without losing pending events, resumes after re-auth |
| **Scenario 4 — App Restart While Offline** | `group4_group5_localization_sync_test.dart` | **PASS** — New `SyncEngine` instance after simulated offline restart preserves cached data and all pending `sync_queue` events and flushes on reconnection |
| **Scenario 5 — Duplicate Event & Payload Conflict** | `Group5OfflineSyncAndRulesTest.php`, `group4_group5_localization_sync_test.dart` | **PASS** — Identical `client_event_id` deduplicates (`200`, 1 DB row); different payload with same `client_event_id` rejected (`409 Conflict`, marked non-retryable in Flutter) |
| **Scenario 6 — ESP32 Not Available** | `iot_sensor_management_test.dart`, `group4_group5_localization_sync_test.dart` | **PASS** — Displays disconnected/unavailable state, exact `"لا توجد قراءات حتى الآن"` / `"No readings yet"` empty state, zero fake readings, and honest firmware/rule dependency notices |

---

## 6. Test Suites & Database Integrity Results

| Verification Check | Result | Details |
|---|---|---|
| **Laravel PHPUnit (`php artisan test`)** | **PASS (69/69 tests, 919 assertions)** | All 67 prior tests + 2 new tests in `Group5OfflineSyncAndRulesTest.php` |
| **Flutter Static Analysis (`flutter analyze`)** | **PASS (0 issues)** | `No issues found! (ran in 4.3s)` |
| **Flutter Test Suite (`flutter test --reporter compact`)** | **PASS (46/46 tests)** | All 42 prior tests + 4 new tests in `group4_group5_localization_sync_test.dart` |
| **SQLite `PRAGMA integrity_check`** | **PASS (`ok`)** | Zero database corruption |
| **SQLite `PRAGMA foreign_key_check`** | **PASS (`0` violations)** | All foreign keys intact |
| **Duplicate Sensor Events / Invalid Raw ADC** | **PASS (`0` duplicates, `0` invalid ADC)** | Verified directly against active `database.sqlite`; existing `users=4`, `farms=1`, `governorates=22`, `districts=334`, `sensor_types=2` preserved untouched |

---

## 7. Remaining Limitations & Dependencies

1. **Physical ESP32 Hardware Not Tested:** No physical ESP32 DevKit, DHT22, YL-69, or Android phone was attached during this session; end-to-end physical BLE/Wi-Fi telemetry must still be tested on hardware once the ESP32 firmware (documented in `docs/AGRITECH_SENSOR_MANAGEMENT_AND_CONNECTIVITY_REPORT.md`, Section 8) is flashed.
2. **Approved Agricultural Rules & YL-69 Site Calibration:** Active `agricultural_rules` currently has `0` rows. Agronomist-approved temperature thresholds and site-specific YL-69 soil calibration curves must be configured by the administrator via `/api/v1/admin/agricultural-rules` before automated recommendations will trigger in production.
3. **Database Migrations:** Zero new migrations were required for Group 5; all 38 existing migrations remain `[Ran]` and valid.
