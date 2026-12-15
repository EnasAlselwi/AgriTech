# AgriTech — Sensor Management, Field Assignment & ESP32 Connectivity Report

**Date:** 2026-12-15
**Scope:** Laravel Backend (`agritech_backend/`), Active SQLite Database (`database/database.sqlite`), Flutter Android Application (`AgriTech/`), and OpenAPI Contract (`AgriTech_API_v2.0.0.yaml`)

---

## 1. Existing-System Audit Summary (Phase 1)

Before any modification, the active SQLite database, Laravel backend, Flutter application, and workspace files were inspected directly:

- **Active SQLite Schema Verified (`agritech_backend/database/database.sqlite`):**
  - `farms` (1 row), `fields` (0 rows), `esp32_devices` (0 rows), `device_keys` (0 rows), `sensors` (0 rows), `sensor_readings` (0 rows).
  - `sensors.field_id` was already `NOT NULL` with foreign key to `fields.field_id` and **no** redundant `farm_id` column.
  - `device_keys.device_id` already referenced `esp32_devices.device_id` with SHA-256 hashed credentials (`key_hash`) for board-level `X-Device-Key` authentication.
- **Identified Gaps Resolved:**
  1. No `sensor_types` reference catalog existed for `DHT22` and `YL-69`.
  2. `esp32_devices` lacked `farmer_id` ownership, `connection_state`, `last_seen_at`, and `firmware_version`; `sensors` lacked `connection_state` and `last_seen_at`.
  3. `sensor_readings` stored `soil_humidity` (percentage) without a dedicated `soil_moisture_raw_adc` integer column constrained to `0..4095`.
  4. Farmers lacked Sanctum-authenticated endpoints for listing/registering their own ESP32 controllers (`/api/v1/devices`, `/api/v1/devices/{device}/status`), listing all owned sensors (`/api/v1/sensors`), viewing per-sensor/per-field latest readings, and date-filtering reading history.
  5. Flutter lacked dedicated Field Sensor Management, Register & Assign Sensor, ESP32 BLE/Wi-Fi Connection, Database-Driven Sensor Details, and Historical Reading screens, as well as real Android BLE/Wi-Fi native platform integration.
- **ESP32 Firmware Audit:**
  - Recursive search confirmed **zero** ESP32 firmware source files (`.ino`, `.cpp`, `.c`, `platformio.ini`) exist in the workspace. Section 8 documents the exact firmware protocol required on the ESP32 board.

---

## 2. Database Backup, Forward Migration & Reference Seeders (Phase 2)

- **Verified Pre-Change Backup:**
  - `agritech_backend/database/database.sqlite.backup_iot_sensors_20261215`
  - Size: `688,128` bytes, SHA-256: `A6B61D6DCB643256EABD02CF7C5E3A45594BB62D0C8D8B4AC710FD82E9F1D572` (exact match to pre-migration `database.sqlite`).
- **Forward Reversible Migration (`agritech_backend/database/migrations/2026_12_15_000003_enhance_iot_sensor_management_schema.php`):**
  - Preserved all existing tables and rows; never used `migrate:fresh` or table rebuilds.
  - Created `sensor_types` (`sensor_type_id`, `code` UNIQUE, `name_ar`, `name_en`, `default_unit`, `measurement_fields`, `description_ar`, `description_en`, `is_active`, timestamps).
  - Safely added via `ALTER TABLE ADD COLUMN`:
    - `esp32_devices`: `farmer_id` (FK → `farmers.farmer_id` ON DELETE SET NULL), `connection_state` (`not_connected`), `last_seen_at`, `firmware_version`.
    - `sensors`: `connection_state` (`not_connected`), `last_seen_at`.
    - `sensor_readings`: `soil_moisture_raw_adc` (`INTEGER NULL CHECK (soil_moisture_raw_adc BETWEEN 0 AND 4095)`).
  - Tested forward migration, double-seeding, integrity/FK checks, and `migrate:rollback --step=1 --force` on disposable copy before applying to active `database.sqlite`.
- **Idempotent Seeder (`agritech_backend/database/seeders/SensorTypeSeeder.php`, registered in `DatabaseSeeder.php`):**
  - Seeds `DHT22` (`temperature_c`, `air_humidity_percent`, unit `°C / %`) and `YL-69` (`soil_moisture_raw_adc`, unit `ADC (0-4095)` — raw uncalibrated ADC, never converted to `%`).
  - Because active `fields` has `0` rows, **no** fabricated fields, sensors, ESP32 boards, or readings were seeded.

---

## 3. Laravel Backend API Implementation (Phase 3)

Preserved the approved relational architecture (`farmers 1:N farms 1:N fields 1:N sensors`, `esp32_devices 1:N device_keys`, `esp32_devices 1:N sensors`, `sensors 1:N sensor_readings`) and existing board-level `X-Device-Key` authentication contract.

| Method & Endpoint | Auth | Behavior |
|---|---|---|
| `GET /api/v1/sensor-types` | Public | Lists active sensor types (`DHT22`, `YL-69`) from `sensor_types` table |
| `GET /api/v1/devices` | Sanctum (Farmer/Admin) | Lists ESP32 controllers owned by authenticated farmer (all for admin) with `effective_connection_state`, `sensors_count`, `active_keys_count` |
| `POST /api/v1/devices` | Sanctum (Farmer/Admin) | Registers an ESP32 board owned by authenticated farmer (`effective_connection_state = not_connected`) |
| `GET/PATCH /api/v1/devices/{device}` | Sanctum + `Esp32DevicePolicy` | Views/updates owned ESP32 metadata and operational status |
| `GET /api/v1/devices/{device}/status` | Sanctum + `Esp32DevicePolicy` | Returns live server-verified `effective_connection_state`, `last_seen_at`, `has_active_key`, `sensor_count`, `connected_sensor_count`, `server_time` |
| `GET /api/v1/sensors` | Sanctum (Farmer/Admin) | Lists all owned sensors (`?farm_id=`, `?field_id=`, `?status=`) with `field.farm`, `device`, and `latest_reading` |
| `GET/POST /api/v1/fields/{field}/sensors` | Sanctum + `FieldPolicy` & `Esp32DevicePolicy` | Lists or registers a sensor on an owned field + owned/unassigned ESP32 board |
| `GET/PATCH/DELETE /api/v1/sensors/{sensor}` | Sanctum + `SensorPolicy` & `Esp32DevicePolicy` | Views, reassigns field/board, changes status, or deletes an owned sensor |
| `POST /api/v1/device/readings` | `X-Device-Key` (Board) | Sensor-type-validated ingestion (`DHT22`: `temperature_c` `[-40..80]`, `air_humidity_percent` `[0..100]`; `YL-69`: integer `soil_moisture_raw_adc` `[0..4095]`, rejects `%` `soil_humidity` & temp; preserves legacy `DHT22+Soil`), `client_event_id` deduplication, updates `last_seen_at` & `connection_state = connected` |
| `POST /api/v1/sensor-readings/batch` | `X-Device-Key` (Board) | Offline batch ingestion using the same strict per-sensor validation and deduplication |
| `GET /api/v1/sensors/{sensor}/readings` | Sanctum + `SensorPolicy` | Paginated historical readings with `?from=`, `?to=`, `?per_page=` |
| `GET /api/v1/sensors/{sensor}/readings/latest` | Sanctum + `SensorPolicy` | Latest reading + live connection status for a single sensor |
| `GET /api/v1/fields/{field}/readings/latest` | Sanctum + `FieldPolicy` | Latest reading per sensor installed in a specific field |
| `GET /api/v1/farms/{farm}/readings/latest` | Sanctum + `FarmPolicy` | Latest reading per sensor across all fields of a farm |
| `POST /api/v1/admin/devices/{device}/keys/rotate` | Sanctum (Admin) | Atomically revokes active keys (or sets optional grace period) and issues a new plain key returned once |

---

## 4. Flutter UI & Navigation Implementation (Phase 4)

All 5 database-driven screens preserve AgriTech's existing green theme, Cairo typography, RTL/LTR layout, Light/Dark themes, `AgriTechInternalHeader`, `AgriTechWhiteSheetContainer`, and `AgriTechBottomNav`, and are protected by `RoleGuard(requiredRole: UserRole.farmer)`:

1. **Field Sensor Management** (`AgriTech/lib/features/monitoring/presentation/pages/field_sensor_management_page.dart`, route `AppRoutes.fieldSensors`): Displays real farms & fields, sensor counts, connected vs. disconnected totals, offline cache banner when cached, and direct actions to register sensors, inspect details, or connect ESP32 boards.
2. **Register & Assign Sensor** (`AgriTech/lib/features/monitoring/presentation/pages/register_sensor_page.dart`, route `AppRoutes.registerSensor`): Enforces Farm → Field selection (`field_id` required), Sensor Type (`DHT22`/`YL-69`), Serial Number, ESP32 Controller selection (with inline controller registration dialog), and initial status.
3. **ESP32 Connection — BLE & Wi-Fi** (`AgriTech/lib/features/monitoring/presentation/pages/esp32_connection_page.dart`, route `AppRoutes.esp32Connect`): Dual-tab BLE and Wi-Fi screen using real Android hardware APIs and server-verified status checks; never fabricates connections or logs Wi-Fi passwords.
4. **Sensor Details** (`AgriTech/lib/features/monitoring/presentation/pages/iot_sensor_details_page.dart`, route `AppRoutes.iotSensorDetails`): Displays real sensor metadata, assigned field & ESP32 board, actual connection state, operational status switcher, latest real reading (`YL-69` strictly raw ADC, never `%`), and exact empty state `"لا توجد قراءات حتى الآن"` when no reading exists.
5. **Sensor Reading History** (`AgriTech/lib/features/monitoring/presentation/pages/sensor_reading_history_page.dart`, route `AppRoutes.sensorReadingHistory`): Paginated historical readings with date-range filters (`All`, `24h`, `7d`, `30d`), raw ADC display for `YL-69`, offline cached banner, empty state, and error retry.
6. **Existing Screen Integration:** `MonitoringPage` and `FarmFieldsPage` now expose direct navigation buttons to Field Sensors, Register Sensor, and ESP32 Connection; authenticated farmer sessions on `MonitoringPage` render real `appState.iotSensors` with zero fabricated readings.

---

## 5. Bluetooth BLE & Wi-Fi Architecture (Phase 5)

- **Android Manifest (`AgriTech/android/app/src/main/AndroidManifest.xml`):** Added minimal SDK-scoped BLE permissions (`BLUETOOTH`, `BLUETOOTH_ADMIN`, `ACCESS_FINE_LOCATION` with `maxSdkVersion="30"`, `BLUETOOTH_SCAN` with `neverForLocation`, `BLUETOOTH_CONNECT`) and `ACCESS_WIFI_STATE`.
- **Native Kotlin Bridge (`AgriTech/android/app/src/main/kotlin/com/agritech/agritech/Esp32ConnectivityChannelHandler.kt`, registered in `MainActivity.kt`):**
  - Channel: `com.agritech.agritech/esp32_connectivity`
  - **Real BLE operations:** `checkBluetoothStatus`, `requestBluetoothPermissions`, `scanBleDevices`, `stopBleScan`, `connectBleDevice` (real GATT connect + service discovery), `disconnectBleDevice`, and `provisionWifiOverBle` (writes JSON `{ssid, password, api_base_url}` to provisioning characteristic `beb5483e-36e1-4688-b7f5-ea07361b26a8` under service `4fafc201-1fb5-459e-8fcc-c5c9c331914b`, returning `FIRMWARE_PROTOCOL_UNSUPPORTED` honestly when absent; password never logged).
  - **Real Wi-Fi & Network operations:** `getNetworkStatus` via `ConnectivityManager` separating `hasWifiTransport` from `hasValidatedInternet`, plus `probeLocalEsp32` real TCP socket check (`192.168.4.1:80` or custom LAN IP) and `IoTRepository.checkBackendReachable()` + `fetchDeviceStatus(deviceId)`.
- **Dart Abstraction (`AgriTech/lib/services/iot/esp32_connectivity_service.dart`):** Exposes `Esp32ConnectivityDriver` so production runs on real Android hardware while automated tests use deterministic fake drivers.

---

## 6. Real Data Flow & Offline Caching (Phase 6)

- **Data Pipeline:** `Flutter UI -> AppState -> IoTRepository -> ApiClient -> Laravel REST API -> SQLite`.
- **Offline Caching (`AgriTech/lib/services/database/app_database.dart` & `iot_repository.dart`):**
  - Caches sensor types, owned devices, owned sensors, sensor details, and page-1 reading history in SQLite `cached_entities`.
  - **Timestamp Guard:** `saveCachedEntity` compares `serverTimestampUtc` against existing `updated_at_utc` so older snapshots never overwrite newer server data.
  - Whenever cached data is served due to network unavailability, UI displays a prominent offline cache banner with the last sync timestamp.
- **No Fabricated Data:** Authenticated IoT flows contain zero hardcoded readings, fake charts, or simulated connection states.

---

## 7. Security & Credential Boundaries

- **Ownership Isolation:** `Esp32DevicePolicy`, `SensorPolicy`, `FieldPolicy`, and `FarmPolicy` enforce strict farmer ownership across all device, sensor, and reading endpoints. Farmers cannot attach sensors to another farmer's field or ESP32 board.
- **Board-Level `X-Device-Key`:** Plain device keys are returned only once on admin issuance (`POST /api/v1/admin/devices/{device}/keys`) or rotation (`POST /api/v1/admin/devices/{device}/keys/rotate`), stored hashed (SHA-256) in `device_keys`, and **never** embedded in Flutter source code.
- **Wi-Fi Password Hygiene:** BLE provisioning password fields are obscured, cleared from memory immediately after transmission, and never printed to logs.

---

## 8. Required ESP32 Firmware Changes (Not Implemented — No Firmware in Workspace)

Because no ESP32 firmware files exist in this workspace, the physical ESP32 board must implement the following firmware contract to complete live hardware onboarding:

1. **BLE GATT Provisioning Service:**
   - Advertise BLE device name containing `AgriTech` or `ESP32` and expose:
     - Service UUID: `4fafc201-1fb5-459e-8fcc-c5c9c331914b`
     - Writable Wi-Fi Config Characteristic UUID: `beb5483e-36e1-4688-b7f5-ea07361b26a8`
   - Parse UTF-8 JSON payload `{ "ssid": "...", "password": "...", "api_base_url": "..." }`, persist Wi-Fi credentials in NVS, connect to Wi-Fi, and close BLE advertising once online.
2. **Board-Level Credential Storage:**
   - Store the admin-issued `X-Device-Key` securely in NVS/flash (provisioned via serial/factory setup or authenticated admin commissioning — never hardcoded in Flutter).
3. **Sensor Sampling & HTTPS Ingestion:**
   - **DHT22:** Read `temperature_c` (°C) and `air_humidity_percent` (%) and POST to `/api/v1/device/readings` with header `X-Device-Key`, matching registered `serial_number`, and a unique immutable `client_event_id` (UUIDv4) preserved across retries.
   - **YL-69:** Sample 12-bit ADC (`0–4095`) and POST integer `soil_moisture_raw_adc` (do **not** convert to `%`) with matching `serial_number` and unique `client_event_id`.
   - Use `/api/v1/sensor-readings/batch` to flush locally buffered offline readings upon Wi-Fi reconnection.
4. **Optional SoftAP Local Probe:**
   - When operating in local SoftAP mode (`192.168.4.1:80`), respond to TCP connections so the Flutter Wi-Fi tab's local reachability probe confirms board presence.

---

## 9. Verification & Automated Test Results (Phase 7)

| Verification Check | Result | Details |
|---|---|---|
| **Laravel Test Suite** (`php artisan test`) | **PASS (67/67 tests, 877 assertions)** | All 64 existing tests + 3 new comprehensive tests in `IoTSensorManagementAndConnectivityTest.php` (idempotent `SensorTypeSeeder`, ownership isolation, multi-sensor ESP32 attachment, strict `DHT22`/`YL-69` raw ADC validation, `client_event_id` dedup, key rotation, revoked/invalid/wrong-board/inactive `403`, date-filtered history) |
| **Active SQLite Integrity** (`PRAGMA integrity_check`) | **PASS (`ok`)** | Zero corruption; `PRAGMA foreign_key_check` = `0` violations; 38/38 migrations `[Ran]`; `sensor_types` = 2 (`DHT22`, `YL-69`); zero fabricated fields/sensors/readings |
| **Disposable Migration Rollback Test** | **PASS** | `migrate --force`, double `SensorTypeSeeder`, and `migrate:rollback --step=1 --force` verified on disposable copy (`ok`, `0` FK violations) |
| **Flutter Static Analysis** (`flutter analyze`) | **PASS (0 issues)** | `No issues found!` across entire `AgriTech` codebase |
| **Flutter Test Suite** (`flutter test --reporter compact`) | **PASS (42/42 tests)** | All 37 existing tests + 5 new IoT tests in `test/iot_sensor_management_test.dart` (offline timestamp-guarded cache, exact `"لا توجد قراءات حتى الآن"` empty state, strict YL-69 raw ADC display without `%`, API error + retry, BLE permissions/scan/unsupported firmware + Wi-Fi local vs. internet distinction, sensor registration validation) |
| **OpenAPI Contract Sync** | **PASS (Byte-Identical)** | `agritech_backend/docs/AgriTech_API_v2.0.0.yaml` and `AgriTech/docs/backend-contract/AgriTech_API_v2.0.0.yaml` SHA-256: `204F98BEE89B41BEA4DB4F38A13692E4BBBCAAF725FFD807BAEE5C2FF367DC2F` |
| **Physical ESP32 BLE & Live Hardware Test** | **NOT EXECUTED** | No physical Android device or flashed ESP32 board with DHT22/YL-69 sensors is attached to this environment; hardware end-to-end validation remains required on physical devices once firmware (Section 8) is flashed. |

---

## 10. Files Created & Modified

### Laravel Backend (`agritech_backend/`)
- **Created:** `database/database.sqlite.backup_iot_sensors_20261215`
- **Created:** `database/migrations/2026_12_15_000003_enhance_iot_sensor_management_schema.php`
- **Created:** `app/Models/SensorType.php`
- **Created:** `database/seeders/SensorTypeSeeder.php`
- **Created:** `app/Policies/Esp32DevicePolicy.php`
- **Created:** `tests/Feature/IoTSensorManagementAndConnectivityTest.php`
- **Modified:** `database/seeders/DatabaseSeeder.php`, `app/Models/Esp32Device.php`, `app/Models/Sensor.php`, `app/Models/SensorReading.php`, `app/Services/Esp32AuthService.php`, `app/Services/SensorReadingService.php`, `app/Http/Requests/IoT/IngestSensorReadingRequest.php`, `app/Http/Requests/IoT/BatchSensorReadingRequest.php`, `app/Http/Controllers/Api/SensorController.php`, `app/Http/Controllers/Api/Esp32DeviceController.php`, `app/Http/Controllers/Api/SensorReadingController.php`, `app/Http/Controllers/Api/FarmController.php`, `routes/api.php`, `docs/AgriTech_API_v2.0.0.yaml`.

### Flutter Mobile Application (`AgriTech/`)
- **Created:** `android/app/src/main/kotlin/com/agritech/agritech/Esp32ConnectivityChannelHandler.kt`
- **Created:** `lib/models/iot_models.dart`
- **Created:** `lib/services/iot/esp32_connectivity_service.dart`
- **Created:** `lib/services/iot/iot_repository.dart`
- **Created:** `lib/features/monitoring/presentation/pages/field_sensor_management_page.dart`
- **Created:** `lib/features/monitoring/presentation/pages/register_sensor_page.dart`
- **Created:** `lib/features/monitoring/presentation/pages/esp32_connection_page.dart`
- **Created:** `lib/features/monitoring/presentation/pages/iot_sensor_details_page.dart`
- **Created:** `lib/features/monitoring/presentation/pages/sensor_reading_history_page.dart`
- **Created:** `test/iot_sensor_management_test.dart`
- **Modified:** `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/agritech/agritech/MainActivity.kt`, `lib/services/database/app_database.dart`, `lib/routes/app_routes.dart`, `lib/routes/app_pages.dart`, `lib/core/config/app_state.dart`, `lib/features/monitoring/presentation/pages/monitoring_page.dart`, `lib/features/home/presentation/pages/farm_fields_page.dart`, `docs/backend-contract/AgriTech_API_v2.0.0.yaml`.
