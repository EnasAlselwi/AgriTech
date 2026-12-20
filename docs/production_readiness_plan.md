# AgriTech Production Readiness Plan (Mobile App + Backend + AI Model)

> **Scope:** `d:\AgriTech\AgriTech` (Flutter mobile app — Farmer, Buyer, Auth, and Admin), `d:\AgriTech\agritech_backend` (Laravel 13 REST API + IoT/Firebase), and `d:\AgriTech\AgriTech_Team` (TFLite coffee leaf disease AI model).
> **Excluded per request:** `d:\AgriTech\agritech-coffee-web`.

---

## Executive Summary & Current Readiness Matrix

The platform has strong foundational scaffolding (Laravel Sanctum RBAC, 54 passing PHPUnit tests, 23 passing Flutter tests, real Farm/Field CRUD with compressed local image upload, and **verified, ready-to-run Float16 TFLite models in `AgriTech_Team`**). However, it is **not production-ready** because several core user flows are still hardcoded or local-only, 3 of 4 Firebase services are dead code in the backend, all 24 domain migrations are SQLite-only raw SQL, and security/release hardening is incomplete.

| Subsystem | Current State | Biggest Gaps to Production |
|---|---|---|
| **AI Diagnosis (`AgriTech_Team` + App + API)** | **Models ready; UI & API disconnected** | Both Float16 TFLite models + Dart classifier exist in `AgriTech_Team`, and DB `diseases.name_en` matches 1:1 — but `diagnosis_page.dart` shows a placeholder dialog, `diagnosis_result_page.dart` is 100% static Rust/94% mock data, and `POST /diagnoses` has no file upload. |
| **IoT Monitoring & Rules** | **Partially live** | `SensorReadingService` triggers alerts when values are **inside** `[min, max]` (inverted logic!), emits hardcoded English text, and never triggers notifications/FCM/RTDB. `sensor_details_page.dart` draws hardcoded chart coordinates and exposes dev simulation buttons (`منخفض/طبيعي/مرتفع`). |
| **Marketplace (Farmer & Buyer Mobile)** | **Half-implemented** | Farmer products lack image upload, farm/location pickers, delete UI, and reservations/orders wiring (`'$'` vs `'USD'` bug converts USD to YER). `buyer_home_page.dart` is a static placeholder. |
| **Admin Module (13 Screens)** | **KPIs live; CRUD/Settings/Reports half-wired** | `admin_system_settings_page.dart` is 100% local-only; `admin_reports_page.dart` has fake period/tab switches & static charts; `PATCH /admin/references/{id}` always fails HTTP 422; `admin_rules_page.dart` sends hardcoded Arabic text as `metric_type`; support tickets & device API keys have no UI; 15+ Admin mutations swallow errors via `catch (_) {}`. |
| **Auth & Profile** | **Core login/register live** | Forgot/Reset/Change Password & Email Verification are missing (`forgot_password_page.dart` is a fake `SnackBar`). `governorate`/`district` edits in `my_account_page.dart` are local-only. Settings (theme/language/alerts) reset on restart. Facebook credentials in `strings.xml` are placeholders. |
| **Backend Data Integrity & Security** | **Local dev only** | All 24 domain migrations use SQLite-only raw DDL (`AUTOINCREMENT`, `COLLATE NOCASE`, plus a table-ordering FK bug). Deleting farms/fields/sensors/products with children returns HTTP 500. Zero rate limiting, wildcard CORS, cross-tenant IDOR on `client_event_id` & `device_id`, missing `lockForUpdate()` on order stock. |
| **Release & Infrastructure** | **Not configured** | Android release signed with debug key, defaults to cleartext LAN IP `http://192.168.43.148:8000`, no iOS folder. Backend runs on SQLite + `php -S` with `MAIL_MAILER=log`, no Redis/queue worker/cron/cloud storage, and unguarded demo seeders. |

---

## Architecture Overview (Target Production Flow)

```mermaid
flowchart LR
    Mobile["Flutter App (Farmer / Admin / Buyer)"] -->|HTTPS + Sanctum Bearer| API["Laravel API (Nginx + PHP-FPM)"]
    Mobile -->|On-Device 2-Stage TFLite| AI["Gatekeeper + CoffeeNet v5 (7.09 MB)"]
    ESP32["ESP32 Sensor Boards"] -->|HTTPS + X-Device-Key| API
    API --> DB["PostgreSQL 16+ (Primary DB)"]
    API --> Redis["Redis (Cache, Queues, Rate Limits)"]
    API --> Storage["Cloud Object Storage (S3 / R2 / Firebase Storage)"]
    Redis --> Worker["Laravel Queue Worker + Cron"]
    Worker --> FCM["Firebase Cloud Messaging (Push)"]
    Worker --> RTDB["Firebase Realtime DB (Live Telemetry)"]
    Worker --> Mail["SMTP / SES / Postmark (Reset & Verification)"]
```

---

## Phase 0: Critical Bugs & Live Data-Loss Fixes (Fix Immediately)

These are active defects in features that already appear "connected":

1. **Fix Inverted Agricultural Rule Evaluation** ([SensorReadingService.php](file:///d:/AgriTech/agritech_backend/app/Services/SensorReadingService.php#L77-L89))
   - **Bug:** Triggers when `$value >= $rule->min_threshold && $value <= $rule->max_threshold` (inside optimal range) instead of outside, and writes hardcoded English `"Rule '...' triggered..."`.
   - **Fix:** Add `condition_type` (`outside_range`, `below_min`, `above_max`, `within_range`), `severity`, `recommendation_template_ar`, `recommendation_template_en`, and `is_active` to `agricultural_rules`; restrict `metric_type` to `['temperature', 'air_humidity', 'soil_humidity']` in [StoreAgriculturalRuleRequest.php](file:///d:/AgriTech/agritech_backend/app/Http/Requests/Agriculture/StoreAgriculturalRuleRequest.php).
2. **Fix HTTP 422 on Reference Toggle & Enum Mismatch** ([AgriculturalReferenceController.php](file:///d:/AgriTech/agritech_backend/app/Http/Controllers/Api/AgriculturalReferenceController.php#L35), [admin_content_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_content_page.dart#L97))
   - **Bug:** `update()` validates with `StoreReferenceRequest` (requiring `title` & `reference_type`), so Flutter's `PATCH {'is_active': ...}` fails 422 silently. Flutter dropdowns (`دليل زراعي`, `مرجع علمي`, `نشرة موسمية`) also fail to match backend enum (`disease | treatment | general`), breaking filters and forcing every create to `'general'`.
   - **Fix:** Create `UpdateReferenceRequest` using `sometimes`; map Arabic UI labels 1:1 to `disease | treatment | general`.
3. **Fix Broken Rule `metric_type` in Admin UI** ([admin_rules_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_rules_page.dart#L41))
   - **Bug:** Hardcodes `parameter = 'رطوبة التربة (YL-69)'` with no selector and sends that Arabic string as `metric_type` to the backend.
   - **Fix:** Replace with a dropdown bound to `soil_humidity`, `temperature`, `air_humidity` and wire the `is_active` toggle to backend `PATCH /admin/agricultural-rules/{rule}`.
4. **Fix Product Currency & Status Mapping Bugs**
   - [my_products_page.dart](file:///d:/AgriTech/AgriTech/lib/features/home/presentation/pages/my_products_page.dart#L870-L895) sends `'$'` while [agritech_api_service.dart](file:///d:/AgriTech/AgriTech/lib/services/api/agritech_api_service.dart#L506) checks `== 'USD'`, silently saving USD prices as `'YER'`. Also align `price` (`MONEY_SCALE=100`) and `available_quantity` (`QUANTITY_SCALE=1000`) with backend `display_prices`.
   - [admin_products_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_products_page.dart#L69-L77) & [admin_models.dart](file:///d:/AgriTech/AgriTech/lib/models/admin_models.dart#L227-L237) ignore `'suspended'` status (falls through to `'مرفوض'`).
   - [admin_product_details_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_product_details_page.dart#L748-L749) prints `product.farmName` under the `'المزارع:'` label instead of `product.farmerName`.
   - [admin_devices_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_devices_page.dart#L466) & [admin_reports_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_reports_page.dart#L244) check `d.status == 'offline'` while mapper sets `'disconnected'` (offline count always `0`).
   - [admin_treatments_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_treatments_page.dart#L108-L120) crashes if `adminDiseases` is empty (`DropdownButtonFormField` value assertion).
5. **Fix HTTP 500 Crashes on Deleting Parent Records** ([FarmController.php](file:///d:/AgriTech/agritech_backend/app/Http/Controllers/Api/FarmController.php#L73-L83), `FieldController`, `SensorController`, `ProductController`)
   - **Fix:** Add `SoftDeletes` to `User`, `Farm`, `Field`, `Sensor`, `Product`, `Disease`, `DiseaseCaseLog`; set `ON DELETE CASCADE` on child assets (`product_images`, `cart_items`, `agricultural_recommendations`); return `409 Conflict` when active orders block deletion; delete old farm images only **after** `$farm->save()` succeeds.
6. **Fix Cross-Tenant IDOR & Security Holes**
   - Scope `client_event_id` deduplication to `(farm_id, client_event_id)` in [DiagnosisController.php](file:///d:/AgriTech/agritech_backend/app/Http/Controllers/Api/DiagnosisController.php#L40-L52) and `(sensor_id, client_event_id)` in [SensorReadingService.php](file:///d:/AgriTech/agritech_backend/app/Services/SensorReadingService.php#L25-L37).
   - Add ownership validation for `esp32_devices.device_id` in `StoreSensorRequest`/`UpdateSensorRequest` so a farmer cannot attach sensors to another farmer's board.
   - Add `EnsureAccountIsActive` middleware to `auth:sanctum` and `->middleware('can:admin')` to `/api/v1/admin/*`.
   - Block public reviews (`GET /products/{product}/reviews`) on non-`approved` products.
   - Fix [RoleGuard](file:///d:/AgriTech/AgriTech/lib/core/auth/role_guard.dart#L20-L26) to require `appState.isAuthenticated`, and clear all domain collections in `AppState.signOutSession()`.

---

## Phase 1: Activate All Core Farmer, AI & Auth Features (Zero Hardcoded Data)

### 1A. AI Plant Disease Diagnosis Pipeline (Recommended: On-Device TFLite + Laravel Sync)

> [!TIP]
> **Why On-Device TFLite (Option A) is strongly recommended:** `AgriTech_Team` already ships both verified Float16 TFLite binaries totaling just **7.09 MB** (`gatekeeper_leaf_filter.tflite` 2.20 MB + `coffee_model_adapted_v5.tflite` 4.89 MB), `labels.txt` (`Fungal_Disease`, `Healthy`, `Miner`, `Phoma`), and a working `coffee_classifier_service.dart` (5x TTA + EXIF fix). Running inference on-device works **offline in remote Yemeni coffee highlands**, adds zero ML server hosting cost, rejects non-leaf photos instantaneously before upload, and matches `DiagnosisController::store`'s existing `client_event_id` offline-sync design and `diseases.name_en` rows 1:1.

- **Backend (`agritech_backend`):**
  1. Create `app/Services/DiagnosisImageService.php` (mirroring [FarmImageService.php](file:///d:/AgriTech/agritech_backend/app/Services/FarmImageService.php), max `1280px`, JPEG quality `82`) and `app/Services/DiseaseLabelResolver.php` mapping `predicted_label` (`Fungal_Disease`, `Miner`, `Phoma`, `Healthy`) authoritatively to `diseases.disease_id` (or `null` for `Healthy`).
  2. Update [StoreDiagnosisRequest.php](file:///d:/AgriTech/agritech_backend/app/Http/Requests/Agriculture/StoreDiagnosisRequest.php) & [DiagnosisController.php](file:///d:/AgriTech/agritech_backend/app/Http/Controllers/Api/DiagnosisController.php) to accept multipart `image` upload, store compressed photo, resolve `disease_id`, return `['farm', 'disease.treatments', 'disease.reference']`, and delete stored image on `destroy()`.
  3. Add optional telemetry columns (`gatekeeper_score`, `probabilities_json`) to `disease_case_logs` for Yemeni field-accuracy monitoring and v6 active-learning curation.
  4. Fix `AdminReportController::diagnoses()` line 175 so `healthy_count` filters `whereNull('disease_id')->where('predicted_label', 'Healthy')`.
- **Flutter (`AgriTech`):**
  1. Bundle `gatekeeper_leaf_filter.tflite`, `coffee_model_adapted_v5.tflite`, and `labels.txt` in `lib/assets/models/`; add `tflite_flutter`, `image`, `uuid` to [pubspec.yaml](file:///d:/AgriTech/AgriTech/pubspec.yaml); add `androidResources { noCompress += "tflite" }` in [build.gradle.kts](file:///d:/AgriTech/AgriTech/android/app/build.gradle.kts).
  2. Integrate `lib/services/ai/coffee_classifier_service.dart` running preprocessing + 5x TTA off the UI thread (`IsolateInterpreter` / `compute`), stamping `model_version = 'coffee_model_adapted_v5+gk_v1_tta5'`.
  3. Wire [diagnosis_page.dart](file:///d:/AgriTech/AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_page.dart): replace placeholder `_handleStartDiagnosis()` with live inference handling 3 outcomes — **Not a Leaf** (`gatekeeper < 0.25`, retake prompt, no upload), **Uncertain** (`confidence < 0.85`, guided retake), and **Accepted** (`>= 0.85`, upload via `POST /api/v1/diagnoses` multipart with offline retry queue via `client_event_id`). Replace hardcoded `'2400×2400'`, `'تركيز البؤرة: 98%'`, `'v2.4'`, and static disease chips with live camera metadata & `/diseases`. Clean up temp files in Android `cacheDir`.
  4. Refactor [diagnosis_result_page.dart](file:///d:/AgriTech/AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_result_page.dart) (currently 100% static Rust/94% mock) to render dynamic `DiagnosisRecordModel` + API `treatments` + captured/network photo + distinct Healthy vs. Diseased states.
  5. Fix [diagnosis_history_page.dart](file:///d:/AgriTech/AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_history_page.dart): replace hardcoded `'12'`, `'75%'`, `'موسم 2024'`, `'مزرعة البن الرئيسية'`, and `sample_leaf_rust.png` with live `diagnosisHistory`, dynamic farm filters, and resolved `image_url`.

### 1B. IoT Monitoring, Historical Charts & Push Notifications
- **Backend:**
  1. Extend `GET /api/v1/sensors/{sensor}/readings` with `from`, `to`, `per_page`, and add `GET /api/v1/sensors/{sensor}/readings/summary?range=24h|7d|30d` returning bucketed averages/min/max for charts.
  2. Add `POST /api/v1/device/heartbeat`, `last_seen_at` on `esp32_devices`, scheduled offline-device check command, and farmer-scoped `GET /api/v1/devices`.
  3. Optimize `SensorReadingController::batch()` to authenticate the ESP32 device key once per batch instead of per reading (eliminating up to 800 queries/request).
  4. Wire the 3 dead Firebase adapters (`SendFcmNotificationJob` via `DB::afterCommit()`, `HttpFirebaseRealtimeDatabaseService` for live telemetry/presence, and fix `SendFcmNotificationJob` to throw on transient FCM errors so `$tries`/`$backoff` actually retry).
  5. Add `PATCH /api/v1/recommendations/{id}/complete` (or `status` column), `PATCH /api/v1/notifications/read-all`, `GET /api/v1/notifications/unread-count`, `DELETE /api/v1/notifications/{id}`.
- **Flutter:**
  1. Remove dev simulation chips (`منخفض/طبيعي/مرتفع`) from [sensor_details_page.dart](file:///d:/AgriTech/AgriTech/lib/features/monitoring/presentation/pages/sensor_details_page.dart#L670-L707) and hardcoded Arabic strings (`في حقل البن الجنوبي`, `04:00 عصراً`) from [agritech_models.dart](file:///d:/AgriTech/AgriTech/lib/models/agritech_models.dart#L330-L482).
  2. Replace static `_SensorAreaChartPainter` `Offset` arrays and `'10:45 ص (اليوم)'` in `sensor_details_page.dart` with live data from `/sensors/{id}/readings/summary` and `/sensors/{id}/readings`; wire real CSV export using `path_provider` + `share_plus`.
  3. Fix [agritech_api_service.dart](file:///d:/AgriTech/AgriTech/lib/services/api/agritech_api_service.dart#L546-L733): map real sensor `type` (soil/temp/humidity), real `isOnline`/`protocol`/`updateInterval`/thresholds from backend, real `priority` & Arabic `metricTitle` on recommendations, and persist `completeRecommendation()` to the backend.
  4. Add `firebase_messaging` + `flutter_local_notifications` + `POST_NOTIFICATIONS` permission; register/deactivate FCM tokens on login/logout (`POST /device-tokens`, `DELETE /device-tokens`); add an in-app Notifications screen/badge.

### 1C. Marketplace: Products, Media Uploads & Reservations/Orders
- **Backend:**
  1. Upgrade [ProductImageController.php](file:///d:/AgriTech/agritech_backend/app/Http/Controllers/Api/ProductImageController.php) to accept compressed multipart `image` uploads (and delete underlying files on `destroy()` + product deletion) and add `PATCH /products/{product}/images/{image}` for primary selection.
  2. Add search, filters (`currency`, `governorate`, `processing_method`, `min_price`, `max_price`, `in_stock`, `sort`), ratings (`withAvg`/`withCount`), and pagination to `GET /api/v1/products`.
  3. Trigger DB `Notification` + `SendFcmNotificationJob` on product moderation (`approve`/`reject`/`suspend`) and every reservation order transition (`created`, `confirmed`, `completed`, `cancelled`, `expired`).
  4. Add `POST /api/v1/reservation-orders/{order}/cancel` for atomic buyer bulk-cancel and remove duplicate checkout route.
- **Flutter:**
  1. In [my_products_page.dart](file:///d:/AgriTech/AgriTech/lib/features/home/presentation/pages/my_products_page.dart): remove `_previewEmptyState` dev toggle (`L1466`), remove fake pre-filled defaults (`80`, `50`, `مناخة`), add real Farm dropdown + `image_picker` multipart upload + network image rendering, wire `deleteProduct`, fix `'$'`/`'USD'` currency handling, and wire incoming farmer reservations (`GET /farmer/order-details`, confirm/complete/cancel actions) so Home & My Products show live reservation counts.
  2. Add **Farm deletion** UI + `DELETE /farms/{id}` in [my_farms_page.dart](file:///d:/AgriTech/AgriTech/lib/features/home/presentation/pages/my_farms_page.dart), wire the sync button (`L1040`) to `syncFromServer()`, and replace hardcoded `'● نشطة'` badge with `farm.isActive`.
  3. **Buyer mobile experience ([buyer_home_page.dart](file:///d:/AgriTech/AgriTech/lib/features/auth/presentation/pages/buyer_home_page.dart)):** Either implement full Buyer Marketplace screens (Catalog, Product Details, Cart, Reservation Orders, Profile/Phone completion) or explicitly decide to keep Buyer on web-only with deep-link + profile/phone editing on mobile.

### 1D. Auth Lifecycle & Profile / Settings Persistence
- **Backend:**
  1. Implement `POST /api/v1/auth/forgot-password`, `POST /api/v1/auth/reset-password`, `PATCH /api/v1/users/me/password`, `POST /api/v1/auth/logout-all`, `DELETE /api/v1/users/me` (App Store / Play Store compliance), and email verification (`email_verified_at` + `MustVerifyEmail`).
  2. Configure real SMTP/SES/Postmark mail provider (replacing `MAIL_MAILER=log`) with queued Mailables.
  3. Support `governorate`, `district`, and `avatar` upload on `PATCH /farmers/me` & `PATCH /users/me`, and user notification/language preferences endpoint.
- **Flutter:**
  1. Wire [forgot_password_page.dart](file:///d:/AgriTech/AgriTech/lib/features/auth/presentation/pages/forgot_password_page.dart) to real reset flow + OTP/new-password screen; add Change Password & Delete Account in [my_account_page.dart](file:///d:/AgriTech/AgriTech/lib/features/profile/presentation/pages/my_account_page.dart).
  2. Fix `userPhone` empty placeholder bug (`'غير مضاف بعد'` pre-filling the edit field) and persist `governorate`/`district` via backend.
  3. Persist theme, language, and notification toggles with `shared_preferences` (plus backend preferences sync); fix `settings_page.dart` server-status badge using `connectivity_plus` + health ping; read real app version via `package_info_plus`; fix misleading mock-mode text in `app_strings.dart:195-197`; align `issue_type` enum keys for support tickets and add `GET /support-tickets` history view.
  4. Replace placeholder Facebook credentials in [strings.xml](file:///d:/AgriTech/AgriTech/android/app/src/main/res/values/strings.xml#L5-L7) or disable Facebook login button until Meta App ID/Client Token are provisioned. Strengthen password/email/phone validators in `register_page.dart` and `login_page.dart`.

---

## Phase 2: Activate All Admin Module Features (Zero Fabrications)

1. **System Settings & Exchange Rate ([admin_system_settings_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_system_settings_page.dart)):**
   - Hydrate via `GET /admin/settings` inside `_syncAdminData()` and persist via `PUT /admin/settings` when tapping `'حفظ إعدادات النظام'` (both methods already exist in `AgriTechApiService` as dead code!).
   - Add USD→YER exchange rate management (`PUT /admin/settings/exchange-rate`) and show live `model_version` instead of hardcoded `'AgriTech-CoffeeNet v2.4'`.
2. **Real Reports & Charts ([admin_reports_page.dart](file:///d:/AgriTech/AgriTech/lib/features/admin/presentation/pages/admin_reports_page.dart)):**
   - Wire `7`/`30`/`90` day selector to pass `from_date`/`to_date` to `/admin/reports/{overview,products,diagnoses,devices}`.
   - Implement the `'التقارير التفصيلية'` tab (`_selectedViewTab == 1`) instead of showing identical content.
   - Replace static `_EnvironmentChartPainter` arrays (`L1371-1373`) with real `avg_temperature`/`avg_air_humidity`/`avg_soil_humidity` (plus a backend daily trend endpoint) and fix `_DonutChartPainter.shouldRepaint`.
   - Implement real CSV/PDF export (`share_plus`) and remove or backend-persist `createAdminCustomReport` (currently hardcoded date `'2026-11-28'`).
3. **Full Knowledge-Base CRUD & Schema Alignment:**
   - Add **Edit** modals (`PATCH`) for Diseases, Treatments (including `disease_ids[]` & all 5 `treatment_type` enum values), Rules (`metric_type` + `is_active` + Delete button), and References (`source_url`, `publication_year`, delete confirmation).
   - Remove UI fields that don't exist in DB (`viewsCount`, `batteryPercent`, `incubationPeriod`, `dosage`, `safetyInterval`, admin `governorate`/`district`) **or** add explicit migrations so UI and DB match 1:1.
4. **Fix Backend Eager-Loading & Admin Mappers:**
   - `AdminDirectoryController::farmers`: include `user.phone`, `withCount('farms')`, device/product counts; keep both `farmer_id` and `user_id`; add `GET /admin/farmers/{farmer}` farms/fields detail view, `deactivated` status action, and an **All Users / Buyers** screen (`GET /admin/users`).
   - `Esp32DeviceController::index`: eager-load `sensors.field.farm`; display `device_code` instead of numeric PK; populate the `'الحساسات'` tab with real sensors; add **Device Edit** + **API Key Issue/Revoke** (`POST /admin/devices/{id}/keys`, `DELETE /admin/device-keys/{key}`); remove fake `'معايرة القياسات'` SnackBar & hardcoded farm dropdown.
   - `DiagnosisController::index`: eager-load `farm.farmer`; render real `image_url`; support `'rejected'`/`'pending'` verification + admin `DELETE`.
   - `ProductController::indexAdmin`: render real product `images[]`, `farm.image_url`, `display_prices`, and add `moderation_note` input on reject/suspend; remove local-only `updateAdminProductDetails` (or authorize admins in `ProductPolicy::update` + wire API).
5. **Surface Support Tickets Management:**
   - Add `AdminSupportTicketsPage` (`GET /admin/support-tickets`, `PATCH /admin/support-tickets/{id}/status`, plus admin reply notes & user notification) linked from `AdminDashboardPage` with live `open_support_tickets` count.

---

## Phase 3: Mobile App Reliability, Cleanup & Store Release Hardening

1. **Eliminate All Fire-and-Forget Swallowed Errors in [app_state.dart](file:///d:/AgriTech/AgriTech/lib/core/config/app_state.dart):**
   - Convert every farmer and admin mutation (`addProduct`, `updateProduct`, `approve/reject/deleteAdminProduct`, `add/delete` disease/treatment/rule/reference/device, `updateAdminFarmerStatus`, `verifyAdminDiagnosisLog`, `submitLocalSupportRequest`) to `Future<void>` that awaits the API, surfaces `ApiException` to the UI, and rolls back (or waits for server confirmation) on failure.
   - Add per-feature loading/error states, `RefreshIndicator` pull-to-refresh across screens, and parallelize `_syncFarmerData()` (avoiding the sequential N+1 farm loop).
2. **Delete Prototype & Demo Code:**
   - Remove `DemoAuthService` (which embeds plaintext passwords in the release binary), `AdminDemoRepository`, initial mock seed arrays in `AppState`, `MyHomePage` counter template in `main.dart:219-303`, and `lib/shared/widgets/phase1_verification_page.dart`.
3. **Fix Navigation, Pagination, Offline Cache & Localization:**
   - Change `AgriTechBottomNavigation` and `AdminBottomNavigation` from `Navigator.pushNamed` to root-tab switching (`pushReplacementNamed` / `IndexedStack`) to stop unbounded route stack growth; fix header back-fallback for `UserRole.buyer`.
   - Add pagination support (`page`, `per_page`, load-more) to list screens and lightweight offline caching (`shared_preferences` / `hive` / `drift`) so authenticated sessions open cleanly offline.
   - Complete `AppStrings` localization across all screens (or lock UI to Arabic until English translations are complete so switching language doesn't leave 80% of screens Arabic).
   - Replace name-based joins (`farmName` equality) with `farmId`.
4. **Android Release Build & Security:**
   - Enforce HTTPS in [api_config.dart](file:///d:/AgriTech/AgriTech/lib/core/config/api_config.dart): fail fast in `kReleaseMode` if `API_BASE_URL` is unset or non-HTTPS; remove LAN IP `192.168.43.148` and `10.0.2.2` fallbacks from release builds.
   - Configure release keystore signing, `isMinifyEnabled = true`, `isShrinkResources = true`, ProGuard rules (keeping `tflite_flutter` / Firebase classes), final `applicationId`, proper `@string/app_name` in `AndroidManifest.xml`, and register release keystore SHA-1/SHA-256 in Firebase Console (`google-services.json`).
   - Add crash reporting (`firebase_crashlytics` or `sentry_flutter`) and `cached_network_image`.
   - *(If targeting iOS)*: Run `flutter create --platforms=ios`, configure `GoogleService-Info.plist`, `Info.plist` camera/photo/notification keys, `KeychainAccessibility` in `SecureTokenStorage`, and replace the Android-only `MethodChannel` camera in `diagnosis_page.dart` with cross-platform `camera` / `image_picker`.

---

## Phase 4: Backend Data Integrity, Security & Production Infrastructure

1. **Database Migration to PostgreSQL 16+ (or MySQL 8+):**
   - Rewrite all 24 SQLite-only raw DDL migrations (`AUTOINCREMENT`, `COLLATE NOCASE`, `datetime('now')`) into cross-DB Laravel `Blueprint` migrations.
   - Fix migration ordering bug where `notifications` references `reservation_orders` before `reservation_orders` is created.
   - Add missing FK (`disease_case_logs.verified_by -> users`), CHECK constraints, and missing query indexes (`farms(governorate)`, `users(role, account_status)`, `products(currency, created_at)`, `sensor_readings(reading_timestamp)`, `reservation_orders(order_date)`, `disease_case_logs(detected_at)`).
   - Add `lockForUpdate()` inside transactions in `ReservationOrderService` (`createFromCart`, `transitionItemStatus`, `expireOverdueItems`) and `CartService::addItem` to prevent stock overselling and race-condition 500s.
2. **Security & API Hardening:**
   - Add named `RateLimiter` groups (`auth`, `iot`, `api`) across `routes/api.php`.
   - Publish and lock `config/cors.php` to production origins (remove `'*'`).
   - Harden Sanctum (`SANCTUM_EXPIRATION` env var, token prefix, role-scoped abilities, scheduled `sanctum:prune-expired`).
   - Harden `$fillable` arrays (remove `role`, `account_status`, `firebase_uid`, `password_hash`, `publication_status`, `moderated_*`, `verification_*`, `ticket_status` from mass assignment).
   - Enforce `Password::min(8)->mixedCase()->numbers()->symbols()->uncompromised()`, HTTPS URL validation on `image_url`, and `dimensions:max_width=6000,max_height=6000` on image uploads.
   - Standardize API responses via `app/Http/Resources/*`, unified `{success, message?, data, meta?}` pagination across all 18 currently unpaginated list endpoints, and global JSON exception handlers in `bootstrap/app.php` (hiding internal model/SQL details). Remove leftover `/api/user` and update `docs/AgriTech_API_v2.0.0.yaml`.
3. **Cloud Storage & Production Infrastructure:**
   - Migrate `FarmImageService` (and new `DiagnosisImageService` / `ProductImageService`) from local `public` disk to S3 / Cloudflare R2 / Firebase Storage with CDN URLs (and signed URLs for private diagnosis images).
   - Provision **Nginx + PHP-FPM 8.3/8.4** (with `gd`, `exif`, `pdo_pgsql`, `redis`, `opcache`), **Redis** (`CACHE_STORE=redis`, `QUEUE_CONNECTION=redis`, `SESSION_DRIVER=redis`), **Supervisor queue worker**, **Cron** (`schedule:run` every minute for `orders:expire`, offline-device check, token/job pruning), **HTTPS/TLS** + `TrustProxies` + security headers (`HSTS`, `X-Content-Type-Options`, `X-Frame-Options`), structured daily/stderr logging + Sentry, `/api/v1/health` (DB+Redis check), automated DB backups, and CI/CD (`Dockerfile`, GitHub Actions).
4. **Gate Demo Seeders:**
   - Split `BaselineDemoDataSeeder` into `ProductionCatalogSeeder` (real diseases, treatments, corrected rules, valid reference URLs) and `DemoDataSeeder` (gated to `local`/`testing` only).
   - Change `ExchangeRateSettingSeeder` from `updateOrCreate` to `firstOrCreate` so running seeders never overwrites the live exchange rate.
   - Replace hardcoded demo admin accounts with an Artisan `app:create-admin` command.

---

## Phase 5: Automated Testing & Launch Checklist

- **Backend (`agritech_backend`):**
  - Run the full PHPUnit suite against **PostgreSQL** (not only SQLite `:memory:`) in CI.
  - Add feature tests for: `POST /sensor-readings/batch`, full `Cart` & `ReservationOrder` HTTP lifecycle + concurrency stock tests, `POST /diagnoses` multipart upload + `DiseaseLabelResolver` + idempotency, delete-with-children (`SoftDeletes`/`409`), rate limiting, CORS, suspended-user token blocking, cross-tenant IDOR prevention, and `Http::fake()` tests for all 3 Firebase HTTP adapters.
- **Mobile (`AgriTech`):**
  - Add unit tests for every `AgriTechApiService` method & JSON mapper (catching currency/status/field regressions).
  - Add widget tests for Farms/Fields/Products CRUD + error rollback, on-device TFLite diagnosis outcomes (`Not_A_Leaf`, `Uncertain`, `Accepted`), Sensor Details charts, Forgot Password, and Admin Settings/Reports/Support Tickets.
  - Add an Android `integration_test/` smoke suite against a staging API and perform a release-mode APK/AAB install test on a physical Android device (testing Google Sign-In with release SHA-1, camera capture, TFLite inference speed, push notifications, and offline recovery).

---

## Decisions Needed Before Execution

1. **Buyer Mobile App Scope:** Should Buyers get full marketplace browsing, cart, and order tracking inside the Flutter app, or remain web-only (with mobile limited to profile/phone setup + web link)?
2. **AI Diagnosis Mode:** Confirm **Option A (On-device TFLite + Laravel sync)** so diagnosis works offline in Yemeni farms (or let me know if you prefer a Dockerized server-side FastAPI service instead).
3. **Target Production Database & Storage:** Do you want to target **PostgreSQL 16 + S3/Cloudflare R2** (cleanest match for existing CHECK/partial-index constraints) or **MySQL 8 + Firebase Storage**?
4. **Target Mobile Platforms:** Are you launching **Android only** first, or do you also need **iOS** initialized and supported?
