# AgriTech Flutter — Laravel REST API Integration Readiness Audit

- **Audit Date:** 2026-12-04
- **Audit Mode:** Strictly Read-Only / Audit-Only (No application source files or backend files modified)
- **Flutter Project Root:** `C:\Users\PC\StudioProjects\agritech`
- **Laravel Backend Root (Read-Only Reference):** `C:\Users\PC\StudioProjects\agritech_backend`
- **Authoritative API Contract:** `C:\Users\PC\StudioProjects\agritech_backend\docs\AgriTech_API_v2.0.0.yaml` (OpenAPI 3.0.3, Base URL `/api/v1`)
- **Cross-Verified Against:** `routes/api.php`, `app/Http/Controllers/Api/*`, `app/Http/Requests/*`, and `app/Models/*` in `agritech_backend`

---

## Executive Summary

The AgriTech Flutter application has a **complete presentation layer** (28 routed screens: 3 Auth, 10 Farmer, 2 Settings, 13 Admin; Arabic RTL / English LTR in Settings; Light/Dark themes; bundled Cairo fonts; and native Android Camera2 + Gallery capture for plant diagnosis).

However, from a backend integration and Offline-First perspective, the Flutter application is currently a **UI prototype backed by volatile in-memory mock data**:

- **API Integration Readiness:** **0%** (0 of 28 screens connected to Laravel API; zero HTTP/networking packages installed; `INTERNET` permission missing from `AndroidManifest.xml`).
- **Local Persistence & Offline-First Readiness:** **0%** (0 SQLite tables, 0 sync queues, no `sqflite` / `flutter_secure_storage` / `connectivity_plus` / `uuid` dependencies; `lib/services/*` contains 0 Dart files).
- **Push Notifications & FCM Readiness:** **0%** (no Firebase/FCM packages, no token registration/deactivation, no in-app Notifications screen).
- **Contract Alignment:** Multiple critical schema, enum, numeric scaling (`price ×100`, `quantity ×1000`, `exchange_rate ×10,000`), and missing-endpoint gaps exist between current Flutter UI forms/actions and `AgriTech_API_v2.0.0.yaml` (detailed in Sections 3 and 6).

---

## 1. Current Flutter Architecture

### 1.1 Directory Structure & Layer Inventory

| Directory / Path | Files Found | Status | Purpose / Findings |
| :--- | :---: | :--- | :--- |
| `lib/main.dart` | 1 | Active (+ legacy widget) | Bootstraps `MyApp` with `AppStateScope`, `AppTheme`, `Locale`, `AppPages.routes`. Still contains unused Flutter template `MyHomePage` counter widget (lines 93–177). |
| `lib/core/auth/` | 2 | Mock / Client-Only | `demo_auth_service.dart` (4 hardcoded plaintext demo accounts) and `role_guard.dart` (in-memory role check). |
| `lib/core/config/` | 2 | Mock / In-Memory | `app_state.dart` (1,151-line monolithic `ChangeNotifier`) and `admin_demo_repository.dart` (530-line static Admin seed lists). |
| `lib/core/localization/` | 1 | Active | `app_strings.dart` (Arabic/English localization used mainly by Settings, General Settings, and shared modals; most Farmer/Admin pages still have hardcoded Arabic strings and `Directionality(textDirection: TextDirection.rtl)`). |
| `lib/core/theme/` | 3 | Active | `app_colors.dart`, `app_text_styles.dart`, `app_theme.dart`. |
| `lib/core/constants/`, `errors/`, `utils/` | 0 | **Empty** | No API base URL constants, exception/failure hierarchy, or serialization/formatting helpers. |
| `lib/models/` | 2 | Mock Only | `agritech_models.dart` (Farmer models) and `admin_models.dart` (Admin models). Zero `fromJson` / `toJson` methods; string mock IDs; display-formatted strings instead of structured fields. |
| `lib/routes/` | 2 | Active | `app_routes.dart` (28 named routes + `adminOnlyRoutes` / `farmerOnlyRoutes`) and `app_pages.dart` (wraps Farmer and Admin routes in `RoleGuard`). |
| `lib/features/auth/presentation/pages/` | 3 | UI Complete / Mock | `login_page.dart`, `register_page.dart`, `forgot_password_page.dart`. |
| `lib/features/home/presentation/pages/` | 3 | UI Complete / Mock | `home_page.dart`, `my_farms_page.dart`, `my_products_page.dart`. |
| `lib/features/monitoring/presentation/pages/` | 3 | UI Complete / Mock | `monitoring_page.dart`, `sensor_details_page.dart`, `recommendations_page.dart`. |
| `lib/features/diagnosis/presentation/pages/` | 3 | UI Complete / Partial | `diagnosis_page.dart` (real Android Camera2/Gallery capture), `diagnosis_result_page.dart`, `diagnosis_history_page.dart`. |
| `lib/features/profile/presentation/pages/` | 3 | UI Complete / Partial | `my_account_page.dart`, `settings_page.dart`, `general_settings_page.dart`. |
| `lib/features/admin/presentation/pages/` | 13 | UI Complete / Mock | All 13 Admin screens (`admin_dashboard_page.dart` through `admin_account_page.dart`). |
| `lib/features/{auth,diagnosis,monitoring}/{data,domain}/` | 0 | **Empty** | Zero repositories, DTOs, data sources, or domain use cases. |
| `lib/features/splash/presentation/pages/` | 0 | **Empty** | No splash/bootstrap screen to restore tokens or hydrate cached session state. |
| `lib/services/{ai,database,notifications,sensors,storage}/` | 0 | **Empty** | Entire `lib/services/` tree has **0 files**. |
| `lib/shared/dialogs/` & `lib/shared/widgets/` | 6 | Active (+ legacy widget) | `agritech_modals.dart`, `agritech_bottom_nav.dart`, `admin_bottom_nav.dart`, `agritech_header_banner.dart`, `social_auth_buttons.dart`, and unused `phase1_verification_page.dart`. |
| `lib/shared/{animations,extensions}/` | 0 | **Empty** | No shared animations or extensions. |
| `lib/assets/` | 15 | Active | 4 `Cairo-*.ttf` font files, 10 PNG sample/banner images, 1 logo PNG. |
| `android/app/src/main/` | 2 | Partial Native | `AndroidManifest.xml` (only `CAMERA` permission; missing `INTERNET`), `MainActivity.kt` (497-line native Camera2 + Gallery + EXIF fix + 1:1 center-crop handler). |
| `test/` | 1 | Active | `widget_test.dart` (UI/navigation/modal smoke tests against mock `AppState`). |

### 1.2 Dependencies (`pubspec.yaml`)

- **SDK:** Dart `^3.8.1`, Flutter SDK.
- **Runtime Dependencies:** `flutter`, `flutter_localizations`, `cupertino_icons: ^1.0.8`.
- **Dev Dependencies:** `flutter_test`, `flutter_lints: ^5.0.0`.
- **Missing Critical Packages for Integration:**
  - HTTP / REST client (`dio` or `http`)
  - Secure token storage (`flutter_secure_storage`)
  - Simple local preferences (`shared_preferences`)
  - Local SQLite database (`sqflite` + `path`, or `drift`)
  - Network connectivity monitoring (`connectivity_plus`)
  - Client event UUID generation (`uuid`)
  - Push notifications (`firebase_core`, `firebase_messaging`, `flutter_local_notifications`)
  - Device info for FCM `device_name` (`device_info_plus`)
  - Image picking / multipart upload support (or extending `MainActivity.kt` + iOS support)
  - On-device AI inference (`tflite_flutter` + image tensor preprocessing, when model is integrated)

### 1.3 State Management

- Centralized in a single `ChangeNotifier`: `AppState` (`lib/core/config/app_state.dart`) exposed through `AppStateScope` (`InheritedNotifier<AppState>`).
- Holds all application state in volatile memory: UI preferences (`themeMode`, `languageCode`, `agriculturalNotifications`), active session profile (`_activeRole`, `userFullName`, `userEmail`, `userPhone`, `userGovernorate`, `userDistrict`), Farmer lists (`farms`, `sensors`, `diagnosisHistory`, `recommendations`, `products`, `localSupportRequests`), and Admin lists (`adminFarmers`, `adminDiseases`, `adminTreatments`, `adminRules`, `adminContentReferences`, `adminDiagnosisLogs`, `adminProducts`, `adminDevices`, `adminCustomReports`, `adminSystemSettings`).
- Contains no loading states, error states, pagination cursors, or async repository calls.

### 1.4 Authentication & Token Storage

- **Current implementation:** `DemoAuthService` (`lib/core/auth/demo_auth_service.dart`) validates credentials synchronously against 4 hardcoded accounts (`admin@agritech.test`, `farmer1@agritech.test`, `farmer2@agritech.test`, `farmer3@agritech.test`).
- **Token storage:** None. No Sanctum Bearer token is obtained, persisted, attached to HTTP headers, refreshed, or revoked on logout.
- **Role Guard (`lib/core/auth/role_guard.dart`):** Enforces only `appState.activeRole == requiredRole` in memory. Does **not** verify whether the user is authenticated (there is no `isAuthenticated` flag or token check), and defaults to `UserRole.farmer` if `appState` is absent.

### 1.5 Image Handling

- **Diagnosis Capture (`MainActivity.kt` + `DiagnosisPage`):** Implemented natively on Android via `MethodChannel('com.agritech.agritech/diagnosis_media')`:
  - Methods: `startCameraPreview`, `captureCameraPhoto`, `stopCameraPreview`, `pickGalleryImage`.
  - Reads EXIF orientation, rotates image upright, saves full-aspect JPEG (`95%` quality) and a 1:1 center-cropped JPEG (`92%` quality) to `context.cacheDir`.
  - Fallback on non-Android/tests loads bundled `asset:lib/assets/images/sample_leaf_rust.png`.
- **Product Images (`MyProductsPage`):** The `"صورة المنتج (معرض الصور)"` box in `_showProductFormSheet` (lines 958–1004) is a static non-interactive `Container` with no `InkWell`/`GestureDetector` and no gallery/camera picker; all product images are static asset paths.
- **Remote Image Rendering:** Every screen renders images via `Image.asset(...)` (except `DiagnosisPage` which supports `FileImage` for local paths). None of the Farm, Product, Diagnosis History, Diagnosis Result, or Admin screens support `Image.network(...)` / cached network images.

### 1.6 Notifications & Local Database

- **Local Database:** Completely absent (`lib/services/database/` is empty).
- **Notifications:** Completely absent (`lib/services/notifications/` is empty). The `agriculturalNotifications` toggle on `SettingsPage` / `GeneralSettingsPage` only flips an in-memory boolean. No in-app notification inbox exists, and no FCM token lifecycle exists.

---

## 2. Screen-by-Screen Implementation Status

Classification Legend:
- **Connected to an API** — Reads/writes live data from Laravel REST API.
- **Connected to local SQLite** — Persists and reads from a local SQLite database.
- **Uses static or mock data** — Driven entirely by hardcoded UI literals, `AppState` mock lists, or `AdminDemoRepository`.
- **Partially implemented** — Contains real device/runtime behavior (e.g., native camera/gallery or runtime theme/locale switching) alongside mock or missing backend/persistence integration.
- **Not implemented** — Required by the Laravel API contract for Farmer/Admin workflows, but no Flutter screen exists yet.

### 2.1 Authentication Screens (3 Screens)

| # | Screen & File | Route | Classification | Verified Data Source & Notes |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `LoginPage` (`lib/features/auth/presentation/pages/login_page.dart`) | `/login` | **Uses static or mock data** | Calls synchronous `DemoAuthService.authenticate()`; social Google/Facebook buttons show fake SnackBar toasts. |
| 2 | `RegisterPage` (`lib/features/auth/presentation/pages/register_page.dart`) | `/register` | **Uses static or mock data** | Writes `userFullName` and `userEmail` into in-memory `AppState` and navigates to `/home` without any API call or token. Missing `username`, `first_name`, `last_name`, `phone` fields required by API. |
| 3 | `ForgotPasswordPage` (`lib/features/auth/presentation/pages/forgot_password_page.dart`) | `/forgot-password` | **Uses static or mock data** | Displays a static SnackBar claiming a reset link was sent. No matching backend endpoint exists in `AgriTech_API_v2.0.0.yaml`. |

### 2.2 Farmer Application Screens (10 Screens)

| # | Screen & File | Route | Classification | Verified Data Source & Notes |
| :-: | :--- | :--- | :--- | :--- |
| 4 | `HomePage` (`lib/features/home/presentation/pages/home_page.dart`) | `/home` | **Uses static or mock data** | Reads `appState.farms.length` and `appState.products` for product/reservation counts, but hardcodes `'18'` connected sensors, `'1'` active alert, a static soil-moisture alert card (`24%`), and a static priority recommendation card. |
| 5 | `MonitoringPage` (`lib/features/monitoring/presentation/pages/monitoring_page.dart`) | `/monitoring` | **Uses static or mock data** | Allows switching `selectedFarmIndex` from mock `appState.farms`, but hardcodes summary counts (`18`, `16`, `2`) and sensor reading cards (`24.5°C`, etc.) regardless of selected farm. |
| 6 | `SensorDetailsPage` (`lib/features/monitoring/presentation/pages/sensor_details_page.dart`) | `/sensor-details` | **Uses static or mock data** | Reads `appState.sensors[selectedSensorIndex]`; runs client-side mock `evaluateReading()` with debug Low/Normal/High simulation buttons (`sensor_sim_low`, etc.). |
| 7 | `DiagnosisPage` (`lib/features/diagnosis/presentation/pages/diagnosis_page.dart`) | `/diagnosis` | **Partially implemented** | Real native Android Camera2 live preview, still capture, and gallery selection via `MethodChannel`, producing upright original + 1:1 cropped JPEGs in `cacheDir`. AI inference and `POST /diagnoses` submission are explicitly not implemented (shows informational dialog). |
| 8 | `DiagnosisResultPage` (`lib/features/diagnosis/presentation/pages/diagnosis_result_page.dart`) | `/diagnosis-result` | **Uses static or mock data** | 100% hardcoded `'صدأ أوراق البن'`, `94%`, `'مزرعة البن الرئيسية'`, `'lib/assets/images/sample_leaf_rust.png'`. Does not accept a selected diagnosis record via route arguments or state. |
| 9 | `DiagnosisHistoryPage` (`lib/features/diagnosis/presentation/pages/diagnosis_history_page.dart`) | `/diagnosis-history` | **Uses static or mock data** | Filters static `const` list `appState.diagnosisHistory` (3 items), while summary boxes hardcode `'12'` total checks, `'اليوم 11:20 ص'`, `'75%'`, and `'موسم 2024'`. |
| 10 | `RecommendationsPage` (`lib/features/monitoring/presentation/pages/recommendations_page.dart`) | `/recommendations` | **Uses static or mock data** | Reads `appState.recommendations` (3 items), toggles `isCompleted` in memory only, hardcodes summary counts (`3`, `2`, `5`) and filter chip labels (`الكل (5)`), plus a hardcoded 5-item completed list. Mock text references palm/wheat crops instead of coffee. |
| 11 | `MyFarmsPage` (`lib/features/home/presentation/pages/my_farms_page.dart`) | `/my-farms` | **Uses static or mock data** | In-memory CRUD (`addFarm`, `updateFarm`) on `appState.farms`. No delete action, no `fields` sub-entity UI, single free-text `location` instead of `governorate` + `district`. |
| 12 | `MyProductsPage` (`lib/features/home/presentation/pages/my_products_page.dart`) | `/my-products` | **Uses static or mock data** | In-memory CRUD (`addProduct`, `updateProduct`) on `appState.products`. Image upload box is non-interactive. Reservations sheet displays read-only mock `ProductReservationModel` items with no confirm/cancel/complete action. |
| 13 | `MyAccountPage` (`lib/features/profile/presentation/pages/my_account_page.dart`) | `/my-account` | **Uses static or mock data** | Reads/updates volatile `AppState` user fields. Hardcodes `'12.5 هكتار'` total area instead of summing farms/fields. |

### 2.3 Settings & Shared Modals (2 Screens + 1 Shared Modal Module)

| # | Screen & File | Route | Classification | Verified Data Source & Notes |
| :-: | :--- | :--- | :--- | :--- |
| 14 | `SettingsPage` (`lib/features/profile/presentation/pages/settings_page.dart`) | `/settings` | **Partially implemented** | Working runtime Arabic/English (RTL/LTR) and Light/Dark/System theme switching in memory, but preferences are lost on restart. Connection status (`متصل بالخادم`) is hardcoded; manual sync only changes `_lastSyncText`; notification toggle is local-only; Support modal saves to volatile `localSupportRequests`. |
| 15 | `GeneralSettingsPage` (`lib/features/profile/presentation/pages/general_settings_page.dart`) | `/general-settings` | **Partially implemented** | Same working in-memory language/theme switching (unpersisted) and local-only notification toggle + Support modal. |
| — | Shared Modals (`lib/shared/dialogs/agritech_modals.dart`) | Modal | **Uses static or mock data** | Logout clears only in-memory `AppState` (no `/auth/logout` or `DELETE /device-tokens`). Support modal appends to volatile `localSupportRequests`. Privacy/Terms/User Guide are static localized strings. |

### 2.4 Administrator Screens (13 Screens)

| # | Screen & File | Route | Classification | Verified Data Source & Notes |
| :-: | :--- | :--- | :--- | :--- |
| 16 | `AdminDashboardPage` (`lib/features/admin/presentation/pages/admin_dashboard_page.dart`) | `/admin/dashboard` | **Uses static or mock data** | Hardcodes KPIs `'52'` farmers, `'116'` products, `'29'` devices, `'236'` diagnoses; computes pending/maintenance counts from `AdminDemoRepository`. |
| 17 | `AdminFarmersPage` (`lib/features/admin/presentation/pages/admin_farmers_page.dart`) | `/admin/farmers` | **Uses static or mock data** | Reads `appState.adminFarmers`; Activate/Suspend actions mutate in-memory status only. |
| 18 | `AdminDiseasesPage` (`lib/features/admin/presentation/pages/admin_diseases_page.dart`) | `/admin/diseases` | **Uses static or mock data** | In-memory add/delete on `appState.adminDiseases` (no edit form). |
| 19 | `AdminTreatmentsPage` (`lib/features/admin/presentation/pages/admin_treatments_page.dart`) | `/admin/treatments` | **Uses static or mock data** | In-memory add/delete on `appState.adminTreatments` (no edit form; single disease name string instead of `disease_ids[]`). |
| 20 | `AdminRulesPage` (`lib/features/admin/presentation/pages/admin_rules_page.dart`) | `/admin/rules` | **Uses static or mock data** | In-memory add/toggle/delete on `appState.adminRules` (no edit form for thresholds). |
| 21 | `AdminContentPage` (`lib/features/admin/presentation/pages/admin_content_page.dart`) | `/admin/content` | **Uses static or mock data** | In-memory add/toggle/delete on `appState.adminContentReferences` (no edit form). |
| 22 | `AdminDiagnosisHistoryPage` (`lib/features/admin/presentation/pages/admin_diagnosis_history_page.dart`) | `/admin/diagnosis-history` | **Uses static or mock data** | Reads `appState.adminDiagnosisLogs`; verification/note action mutates memory only. |
| 23 | `AdminSystemSettingsPage` (`lib/features/admin/presentation/pages/admin_system_settings_page.dart`) | `/admin/system-settings` | **Uses static or mock data** | Mutates in-memory `AdminSystemSettingsModel` (7 local fields; does not include `usd_to_yer_exchange_rate` control). |
| 24 | `AdminProductsPage` (`lib/features/admin/presentation/pages/admin_products_page.dart`) | `/admin/products` | **Uses static or mock data** | Reads `appState.adminProducts` and adds hardcoded offsets (`111 + len`, `95 + approved`, `11 + pending`, `5 + rejected`). |
| 25 | `AdminProductDetailsPage` (`lib/features/admin/presentation/pages/admin_product_details_page.dart`) | `/admin/product-details` | **Uses static or mock data** | Mutates `appState.adminProducts` (approve, reject, toggle publish, full edit, delete) in memory only. |
| 26 | `AdminReportsPage` (`lib/features/admin/presentation/pages/admin_reports_page.dart`) | `/admin/reports` | **Uses static or mock data** | Static `_kpiByPeriod` map (`7`/`30`/`90` days) and in-memory `adminCustomReports`. |
| 27 | `AdminDevicesPage` (`lib/features/admin/presentation/pages/admin_devices_page.dart`) | `/admin/devices` | **Uses static or mock data** | In-memory add/status update on `appState.adminDevices`. No ESP32 key issuance/revocation UI. |
| 28 | `AdminAccountPage` (`lib/features/admin/presentation/pages/admin_account_page.dart`) | `/admin/account` | **Uses static or mock data** | Reads/updates in-memory `AppState` admin profile. |

### 2.5 Backend-Supported Features Missing Dedicated Flutter Screens

| Feature in `AgriTech_API_v2.0.0.yaml` | Relevant Role | Status |
| :--- | :--- | :--- |
| Notifications Inbox & Read-State Management (`/notifications`, `/notifications/{id}/read`) | Farmer & Admin | **Not implemented** |
| Support Tickets History & Admin Ticket Resolution (`/support-tickets`, `/admin/support-tickets*`) | Farmer & Admin | **Not implemented** (only a submit-only modal exists) |
| Farm Fields & Field-Level Sensor Assignment (`/farms/{farm}/fields`, `/fields/{field}/sensors`) | Farmer & Admin | **Not implemented** |
| Admin Exchange Rate Configuration (`PUT /admin/settings/exchange-rate`) | Admin | **Not implemented** |
| Admin ESP32 Board Key Issuance & Revocation (`POST /admin/devices/{device}/keys`, `DELETE /admin/device-keys/{key}`) | Admin | **Not implemented** |
| Farmer Reservation Order Item Status Management (`PATCH /order-details/{id}/status`) | Farmer | **Not implemented** (current modal is read-only) |
| Admin User Directory & Reservation Order Oversight (`/admin/users`, `/reservation-orders`) | Admin | **Not implemented** |

---

## 3. Backend API Endpoint Mapping (`AgriTech_API_v2.0.0.yaml`)

### Global API Conventions (Verified from Contract & Laravel Controllers)

- **Base Path:** `/api/v1`
- **Authentication Schemes:**
  - `sanctumBearer`: `Authorization: Bearer <plainTextToken>` (Laravel Sanctum)
  - `esp32DeviceKey`: `X-Device-Key: <boardKey>` (ESP32 hardware boards only — **not** used by Flutter)
- **Standard JSON Response Envelope:**
  - Success: `{ "success": true, "message"?: string, "data": <object|array>, "meta"?: { "current_page", "last_page", "per_page"?, "total" } }`
  - Validation Error (`422`): Laravel standard `{ "message": string, "errors": { "<field>": [string] } }`
  - Auth/Forbidden (`401`/`403`): `{ "success": false, "message": string }` or Laravel `{ "message": string }`
- **Numeric Scaling Conventions (Enforced by Backend):**
  - Product/Order `price` / `unit_price` / `total_price`: **integer minor units (`×100`)**
  - Product/Order `available_quantity` / `requested_quantity`: **integer milli-units (`×1000`)**
  - `exchange_rate_usd_to_yer`: **integer scaled `×10,000`** (display-only conversion; no payment gateway)

---

### 3.1 Authentication

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/auth/register` | `POST` | Public (`security: []`) | `username` (req), `first_name` (req), `last_name` (req), `email` (req), `password` (req, min 8), `phone` (req), `role` (req: `farmer` \| `buyer`; Flutter must send `farmer`) | `201`: `{ token, user: { user_id, username, first_name, last_name, email, phone, role, account_status, registration_date, farmer, buyer } }` | Mock only (`RegisterPage`) | Add/map `username`, `first_name`, `last_name`, `phone` inputs; POST with `role: 'farmer'`; store Sanctum token securely; map `422` field errors. |
| `/auth/login` | `POST` | Public (`security: []`) | `email` (req), `password` (req) | `200`: `{ token, user (+ farmer, buyer) }`; `403`: account suspended/deactivated | Mock only (`LoginPage` + `DemoAuthService`) | Replace `DemoAuthService`; call API; persist token; reject `buyer` role inside Flutter mobile (or handle per business rules); handle `403` suspended account cleanly; register FCM token post-login. |
| `/auth/logout` | `POST` | `sanctumBearer` (Any auth) | None | `200`: `{ success: true, message }` | Local reset only (`showAgriTechLogoutDialog`) | Deactivate FCM token (`DELETE /device-tokens`), call `POST /auth/logout`, wipe secure token & user-scoped local cache. |
| `/auth/me` | `GET` | `sanctumBearer` (Any auth) | None | `200`: `User` with nested `farmer` / `buyer` | Not implemented | Call on app startup / session resume to validate token, confirm `account_status == 'active'`, and enforce server-derived `role`. |

*Gap Note:* `ForgotPasswordPage` and `SocialAuthButtons` (Google/Facebook) have **no endpoints** in `AgriTech_API_v2.0.0.yaml`.

---

### 3.2 User & Farmer Profiles

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/users/me` | `PATCH` | `sanctumBearer` (Any auth) | `username`?, `first_name`?, `last_name`?, `phone`? (unique checks on `username`/`phone`) | `200`: updated `User` with `farmer` / `buyer` | Mock only (`MyAccountPage`, `AdminAccountPage`) | Wire profile edit sheet to `PATCH /users/me`; split full name or align fields; remove/disable non-API `email` edit or clarify backend support. |
| `/farmers/me` | `GET` | `sanctumBearer` (`farmer`) | None | `200`: `{ farmer_id, user_id, full_name }` | Not implemented | Hydrate farmer profile on login/account open. |
| `/farmers/me` | `PATCH` | `sanctumBearer` (`farmer`) | `full_name` (req) | `200`: updated `FarmerProfile` | Mock only (`MyAccountPage`) | Call `PATCH /farmers/me` alongside `PATCH /users/me` when farmer updates `full_name`. |
| `/buyers/me` | `GET` / `PATCH` | `sanctumBearer` (`buyer`) | `buyer_name`, `profile_status` | `200`: `BuyerProfile` | Out of Flutter scope | Used by separate AgriMarket React web app. |

---

### 3.3 Farms & Fields

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/farms` | `GET` | `sanctumBearer` (`farmer` own / `admin` all) | None | `200`: `Farm[]` (`farm_id`, `farmer_id`, `farm_name`, `governorate`, `district`, `address`, `crop_type`, `fields[]`) | Mock (`MyFarmsPage`, `HomePage`, `MonitoringPage`) | Fetch farms, cache locally in SQLite, compute area from nested `fields[]`. |
| `/farms` | `POST` | `sanctumBearer` (`farmer`) | `farm_name` (req), `governorate` (req), `district` (req), `address`?, `crop_type`? | `201`: created `Farm` | Mock (`MyFarmsPage`) | Map form to `governorate` + `district` + `address` (currently a single `location` field); sync creation. |
| `/farms/{farm}` | `GET` | `sanctumBearer` (owner / `admin`) | Path: `farm` (`farm_id`) | `200`: `Farm` with `fields[]` | Mock | Load single farm details & nested fields. |
| `/farms/{farm}` | `PATCH` | `sanctumBearer` (owner / `admin`) | `farm_name`?, `governorate`?, `district`?, `address`?, `crop_type`? | `200`: updated `Farm` | Mock (`MyFarmsPage`) | Wire edit farm modal to `PATCH /farms/{farm}`. |
| `/farms/{farm}` | `DELETE` | `sanctumBearer` (owner / `admin`) | Path: `farm` | `200`: `{ success, message }` | Not implemented | Add delete action if required by farmer workflow. |
| `/farms/{farm}/fields` | `GET` | `sanctumBearer` (owner / `admin`) | Path: `farm` | `200`: `Field[]` (`field_id`, `farm_id`, `field_name`, `area_value`, `area_unit`, `crop_type`, `notes`) | Not implemented | Fetch fields per farm to calculate total area and list field sensors. |
| `/farms/{farm}/fields` | `POST` | `sanctumBearer` (owner / `admin`) | `field_name` (req), `area_value`?, `area_unit`? (`m2`\|`hectare`\|`acre`), `crop_type`?, `notes`? | `201`: created `Field` | Not implemented | Required because `area_value`, `notes`, and `sensors` belong to `Field` in Laravel, not `Farm`. |
| `/fields/{field}` | `GET` / `PATCH` / `DELETE` | `sanctumBearer` (owner / `admin`) | `FieldWrite` fields on `PATCH` | `200`: `Field` (with `sensors[]` on `GET`) / delete confirmation | Not implemented | Needed for field management & viewing sensors attached to a field. |

---

### 3.4 Sensors & ESP32 Devices

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/fields/{field}/sensors` | `GET` | `sanctumBearer` (owner / `admin`) | Path: `field` | `200`: `Sensor[]` (`sensor_id`, `field_id`, `device_id`, `serial_number`, `sensor_type`, `description`, `unit_of_measure`, `status`, `installation_date`, `device`) | Mock (`MonitoringPage`, `MyFarmsPage`) | Load real sensors per field for Farmer monitoring and farm detail sheets. |
| `/fields/{field}/sensors` | `POST` | `sanctumBearer` (owner / `admin`) | `device_id` (req), `serial_number` (req), `sensor_type` (req), `description`?, `unit_of_measure` (req), `status`? (`active`\|`inactive`\|`maintenance`\|`error`), `installation_date`? | `201`: created `Sensor` with `device` | Mock (`AdminDevicesPage` mixed modal) | Connect sensor registration in Admin flow to field + ESP32 `device_id`. |
| `/sensors/{sensor}` | `GET` / `PATCH` / `DELETE` | `sanctumBearer` (owner / `admin`) | `PATCH`: updatable sensor fields + optional `field_id` | `200`: `Sensor` (with `field`, `device`) | Mock (`SensorDetailsPage`, `AdminDevicesPage`) | Fetch sensor metadata and allow status/field updates via `PATCH /sensors/{sensor}`. |
| `/admin/devices` | `GET` | `sanctumBearer` (`admin`) | None | `200`: `Esp32Device[]` (`device_id`, `device_code`, `device_name`, `status`, `sensors[]`, `device_keys[]`) | Mock (`AdminDevicesPage`) | Replace `adminDevices` demo list; map `active`/`inactive`/`maintenance`/`retired` statuses. |
| `/admin/devices` | `POST` | `sanctumBearer` (`admin`) | `device_code` (req), `device_name`?, `status`? (`active`\|`inactive`\|`maintenance`\|`retired`) | `201`: created `Esp32Device` | Mock (`AdminDevicesPage`) | Wire Add ESP32 Board modal to `POST /admin/devices`. |
| `/admin/devices/{device}/keys` | `POST` | `sanctumBearer` (`admin`) | `expires_at`? (date-time) | `201`: `{ key_id, device_id, plain_key, issued_at, expires_at, revoked }` (`plain_key` returned once!) | Not implemented | Add key issuance flow + one-time copy dialog for technician ESP32 provisioning. |
| `/admin/device-keys/{deviceKey}` | `DELETE` | `sanctumBearer` (`admin`) | Path: `deviceKey` (`key_id`) | `200`: revoked `DeviceKey` | Not implemented | Add key revocation button on device key list. |

---

### 3.5 Sensor Readings

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/farms/{farm}/readings/latest` | `GET` | `sanctumBearer` (owner / `admin`) | Path: `farm` | `200`: `[{ sensor_id, serial_number, field_id, field_name, latest_reading: { reading_id, sensor_id, temperature, air_humidity, soil_humidity, reading_timestamp, sync_status, client_event_id } \| null }]` | Mock (`HomePage`, `MonitoringPage`) | Fetch latest readings when selected farm changes; replace hardcoded reading cards & counts; cache last readings in SQLite for offline viewing. |
| `/sensors/{sensor}/readings` | `GET` | `sanctumBearer` (owner / `admin`) | Path: `sensor`; Query: `page` (50/page) | `200`: `data: SensorReading[]` (with nested `recommendations[]`) + `meta: { current_page, last_page, total }` | Mock (`SensorDetailsPage`) | Fetch paginated history for chart & recent readings log; remove debug simulation buttons in production mode. |
| `/device/readings` | `POST` | `esp32DeviceKey` (`X-Device-Key`) | `serial_number` (req), `client_event_id`?, `temperature`?, `air_humidity`?, `soil_humidity`?, `reading_timestamp`? | `201`/`200`: `{ deduplicated, recommendations_created, data: SensorReading }` | Hardware only (N/A for Flutter) | Called directly by ESP32 firmware, not Flutter app. |
| `/sensor-readings/batch` | `POST` | `esp32DeviceKey` (`X-Device-Key`) | `readings: ReadingIngest[]` | `201`: per-entry `{ reading_id, client_event_id, deduplicated, recommendations_created }` | Hardware only (N/A for Flutter) | Called directly by ESP32 firmware for offline batch flush. |

---

### 3.6 Agricultural Rules & Recommendations

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/agricultural-rules` | `GET` | Public (`security: []`) | None | `200`: `AgriculturalRule[]` (`rule_id`, `rule_name`, `metric_type`, `min_threshold`, `max_threshold`, `created_at`, `updated_at`) | Mock (`SensorDetailsPage`, `AdminRulesPage`) | Fetch & cache rules locally so sensor thresholds match backend rules instead of hardcoded `SensorItemModel` thresholds. |
| `/admin/agricultural-rules` | `POST` | `sanctumBearer` (`admin`) | `rule_name` (req), `metric_type` (req), `min_threshold` (req), `max_threshold` (req) | `201`: created `AgriculturalRule` | Mock (`AdminRulesPage`) | Map Admin Add Rule form to exact 4 backend fields. |
| `/admin/agricultural-rules/{rule}` | `PATCH` | `sanctumBearer` (`admin`) | `rule_name`?, `metric_type`?, `min_threshold`?, `max_threshold`? | `200`: updated `AgriculturalRule` | Not implemented | Add Edit Rule modal in `AdminRulesPage`. Note: no `DELETE` endpoint exists in backend. |
| `/farms/{farm}/recommendations` | `GET` | `sanctumBearer` (owner / `admin`) | Path: `farm`; Query: `page` (50/page) | `200`: `data: AgriculturalRecommendation[]` (`recommendation_id`, `reading_id`, `rule_id`, `recommendation_text`, `recommended_at`, nested `rule`, `reading.sensor.field`) + `meta` | Mock (`HomePage`, `RecommendationsPage`) | Replace hardcoded recommendations & counts; paginate; cache locally for offline access. Note: backend has no "mark recommendation completed" endpoint. |

---

### 3.7 Diseases, Treatments, References & Diagnosis Records

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/diseases` | `GET` | Public (`security: []`) | None | `200`: `Disease[]` (`disease_id`, `name_ar`, `name_en`, `scientific_name`, `description`, `reference_id`, nested `reference`, `treatments[]`) | Mock (`AdminDiseasesPage`, `DiagnosisResultPage`) | Fetch & cache disease catalog locally for offline diagnosis result lookup and Admin management. |
| `/diseases/{disease}` | `GET` | Public (`security: []`) | Path: `disease` (`disease_id`) | `200`: `Disease` with `reference` and `treatments.reference` | Not implemented | Fetch detailed disease info + linked treatments on `DiagnosisResultPage`. |
| `/diagnoses` | `GET` | `sanctumBearer` (`farmer` own farms / `admin` all) | None | `200`: `DiseaseCaseLog[]` (`case_id`, `farm_id`, `disease_id`, `detected_at`, `confidence_score`, `image_url`, `client_event_id`, `predicted_label`, `model_version`, nested `farm`, `disease.treatments`) | Mock (`DiagnosisHistoryPage`, `AdminDiagnosisHistoryPage`) | Load real diagnosis logs for Farmer and Admin; pass selected `case_id` to `DiagnosisResultPage`. |
| `/diagnoses` | `POST` | `sanctumBearer` (`farmer` own farm / `admin`) | `farm_id` (req), `confidence_score` (req, `0.0..1.0`), `disease_id`?, `detected_at`?, `image_url`?, `client_event_id`?, `predicted_label`?, `model_version`? | `201` (new) / `200` (`deduplicated: true`): `{ deduplicated, data: DiseaseCaseLog }` | Not implemented (`DiagnosisPage` stops after photo confirm) | Integrate on-device AI inference (or clarify flow), generate UUID `client_event_id`, queue offline in SQLite, upload image (once upload endpoint/storage is defined), POST to `/diagnoses`. |
| `/diagnoses/{caseLog}` | `GET` / `DELETE` | `sanctumBearer` (owner / `admin`) | Path: `caseLog` (`case_id`) | `200`: `DiseaseCaseLog` / delete confirmation | Not implemented | Load detail on `DiagnosisResultPage`; optional delete action. |
| `/admin/diseases` | `POST` | `sanctumBearer` (`admin`) | `name_ar` (req), `name_en`?, `scientific_name`?, `description`?, `reference_id`? | `201`: created `Disease` | Mock (`AdminDiseasesPage`) | Align form fields with `DiseaseWrite`. |
| `/admin/diseases/{disease}` | `PATCH` / `DELETE` | `sanctumBearer` (`admin`) | `DiseaseWrite` on `PATCH` | `200`: updated `Disease` / delete confirmation | Mock delete only (`AdminDiseasesPage`) | Add edit modal + wire `PATCH`/`DELETE`. |
| `/admin/treatments` | `GET` / `POST` | `sanctumBearer` (`admin`) | `treatment_name` (req), `treatment_type` (req: `chemical`\|`organic`\|`biological`\|`preventive`\|`cultural`), `reference_id`?, `disease_ids`? (`int[]`) | `200`/`201`: `Treatment` with `reference` & `diseases[]` | Mock (`AdminTreatmentsPage`) | Map Arabic labels to enum values; support multi-select `disease_ids`. |
| `/admin/treatments/{treatment}` | `PATCH` / `DELETE` | `sanctumBearer` (`admin`) | `TreatmentWrite` on `PATCH` | `200`: updated `Treatment` / delete confirmation | Mock delete only | Add edit modal + wire `PATCH`/`DELETE`. |
| `/admin/references` | `GET` / `POST` | `sanctumBearer` (`admin`) | `title` (req), `reference_type` (req: `disease`\|`treatment`\|`general`), `publisher`?, `source_url`?, `publication_year`?, `notes`?, `is_active`? | `200`/`201`: `AgriculturalReference` | Mock (`AdminContentPage`) | Align `AdminContentPage` form with `ReferenceWrite` schema. |
| `/admin/references/{reference}` | `PATCH` / `DELETE` | `sanctumBearer` (`admin`) | `ReferenceWrite` on `PATCH` | `200`: updated `AgriculturalReference` / delete confirmation | Mock toggle/delete only | Wire `PATCH` (including `is_active` toggle) and `DELETE`. |

---

### 3.8 Products, Product Images & Exchange Rate

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/farmer/products` | `GET` | `sanctumBearer` (`farmer`) | None | `200`: `Product[]` (`product_id`, `farm_id`, `product_name`, `description`, `price` [×100], `currency`, `available_quantity` [×1000], `unit_of_measure`, `processing_method`, `agricultural_region`, `publication_status`, `published_at`, `moderation_note`, `farm`, `images[]`, `display_prices`) | Mock (`MyProductsPage`, `HomePage`) | Fetch farmer's products (all statuses); decode `price / 100` and `available_quantity / 1000`; display dual USD/YER `display_prices`. |
| `/products` | `GET` | Public (`security: []`) | None | `200`: Approved public products only + `display_prices` | Not used in Flutter | Public AgriMarket catalog (cannot be used to list `pending`/`rejected` products for Admin!). |
| `/products` | `POST` | `sanctumBearer` (`farmer`) | `farm_id` (req), `product_name` (req), `description`?, `price` (req, int ×100), `currency` (req: `USD`\|`YER`), `available_quantity` (req, int ×1000), `unit_of_measure` (req: `kg`\|`g`\|`liter`\|`box`\|`unit`), `processing_method`?, `agricultural_region`? | `201`: created `Product` (always `publication_status: 'pending'`) | Mock (`MyProductsPage`) | Enforce `farm_id` selection; convert price (`×100`) & quantity (`×1000`); align currency/unit enums; remove farmer self-publish/draft toggle since backend enforces `pending`. |
| `/products/{product}` | `GET` | Public (`security: []`) | Path: `product` | `200`: Approved product detail (`404` if not approved) | Not used | Public detail endpoint. |
| `/products/{product}` | `PATCH` | `sanctumBearer` (`farmer` owner) | Partial `ProductWrite` (substantive edit resets `approved` → `pending`) | `200`: updated `Product` + `display_prices` | Mock (`MyProductsPage`) | Wire farmer product edit modal with scaling & status reset messaging. |
| `/products/{product}` | `DELETE` | `sanctumBearer` (owner / `admin`) | Path: `product` | `200`: `{ success, message }` | Mock (`AdminProductDetailsPage`) | Wire Admin delete button (and optional Farmer delete). |
| `/products/{product}/images` | `POST` | `sanctumBearer` (`farmer` owner) | `image_url` (req, string), `is_primary`? (bool) | `201`: `ProductImage` (`image_id`, `product_id`, `image_url`, `is_primary`) | Not implemented (static box in `MyProductsPage`) | Implement image selection + resolve remote image hosting/upload strategy (no multipart upload endpoint exists in v2.0.0). |
| `/products/{product}/images/{image}` | `DELETE` | `sanctumBearer` (`farmer` owner) | Path: `product`, `image` | `200`: `{ success, message }` | Not implemented | Add gallery image removal on product edit. |
| `/admin/products/{product}/moderation` | `PATCH` | `sanctumBearer` (`admin`) | `publication_status` (req: `approved`\|`rejected`\|`suspended`), `moderation_note`? | `200`: updated `Product` + `display_prices` | Mock (`AdminProductsPage`, `AdminProductDetailsPage`) | Wire Approve / Reject / Suspend actions + optional `moderation_note` input. **Blocker:** No `GET /admin/products` listing endpoint exists in v2.0.0! |
| `/settings/exchange-rate` | `GET` | Public (`security: []`) | None | `200`: `{ exchange_rate_usd_to_yer, scale: 10000, effective_at }` | Not implemented | Fetch & cache rate for display-only USD/YER conversion. |
| `/admin/settings/exchange-rate` | `PUT` | `sanctumBearer` (`admin`) | `exchange_rate_usd_to_yer` (req, int ≥ 1, ×10,000) | `200`: `{ setting_key, exchange_rate_usd_to_yer, scale, updated_by, effective_at }` | Not implemented | Add exchange rate update control in Admin settings. |

---

### 3.9 Reservation Orders (Where Applicable to Flutter)

> **Scope Clarification from `AgriTech_API_v2.0.0.yaml`:** Buyer cart (`/cart*`), order creation (`/reservation-orders/from-cart`), and buyer reviews (`POST /products/{product}/reviews`) belong to the **AgriMarket React Web app**. Within Flutter, **Farmers** manage incoming reservation order items for their products, and **Admins** can inspect all reservation orders.

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/farmer/order-details` | `GET` | `sanctumBearer` (`farmer`) | None | `200`: `OrderDetail[]` (`order_detail_id`, `reservation_order_id`, `product_id`, `requested_quantity` [×1000], `unit_price` [×100], `item_status`, `description`, nested `reservation_order.buyer`, `product.farm`) | Mock (`HomePage`, `MyProductsPage` reservations sheet) | Replace mock `ProductModel.reservations` with live incoming `OrderDetail[]` grouped by `product_id`; decode scaled quantity & price. |
| `/order-details/{orderDetail}/status` | `PATCH` | `sanctumBearer` (`farmer` item owner / `buyer` / `admin`) | `item_status` (req: `pending`\|`confirmed`\|`completed`\|`cancelled`\|`expired`) | `200`: updated `OrderDetail` (with transactional stock & order header recomputation) | Not implemented (reservations modal is read-only) | Add status transition controls (Confirm / Complete / Cancel) in Farmer's reservations bottom sheet. |
| `/reservation-orders` & `/reservation-orders/{order}` | `GET` | `sanctumBearer` (`buyer` own / `admin` all) | Path: `order` | `200`: `ReservationOrder` + `details.product.farm.farmer` + `display_totals` | Not implemented | Optional Admin oversight view if surfaced in Admin dashboard/reports. |
| `/products/{product}/reviews` | `GET` / `DELETE` | `GET` Public; `DELETE` owner/`admin` | Path: `product`, `review` | `200`: `ProductReview[]` | Not implemented | Optional read/moderation view. |

---

### 3.10 Support Tickets

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/support-tickets` | `GET` | `sanctumBearer` (Any auth) | None | `200`: `SupportTicket[]` (`ticket_id`, `user_id`, `issue_type`, `issue_details`, `ticket_status`, `created_at`, `updated_at`) | Not implemented | Display user's submitted tickets & status history if needed. |
| `/support-tickets` | `POST` | `sanctumBearer` (Any auth) | `issue_type` (req: `technical`\|`account`\|`sensor`\|`farm_management`\|`marketplace`\|`product`\|`reservation_order`\|`other`), `issue_details` (req) | `201`: created `SupportTicket` (`ticket_status: 'open'`) | Mock (`showAgriTechSupportSheet` in `agritech_modals.dart`) | Map UI dropdown values to valid `issue_type` enum; combine title/details/contact into `issue_details`; POST to API (or queue offline). |
| `/support-tickets/{ticket}` | `GET` | `sanctumBearer` (owner / `admin`) | Path: `ticket` | `200`: `SupportTicket` | Not implemented | Ticket detail lookup. |
| `/admin/support-tickets` | `GET` | `sanctumBearer` (`admin`) | None | `200`: `SupportTicket[]` with nested `user` | Not implemented | Build/wire Admin support ticket listing view. |
| `/admin/support-tickets/{ticket}/status` | `PATCH` | `sanctumBearer` (`admin`) | `ticket_status` (req: `open`\|`in_progress`\|`resolved`\|`closed`) | `200`: updated `SupportTicket` | Not implemented | Wire Admin ticket status transition action. |

---

### 3.11 Notifications

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/notifications` | `GET` | `sanctumBearer` (Any auth) | Query: `page` (50/page) | `200`: `data: Notification[]` (`notification_id`, `user_id`, `reservation_order_id`, `title`, `message`, `notification_type`, `read_status`, `notification_timestamp`, `reference_id`) + `meta` | Not implemented | Fetch paginated notifications; surface unread count & notification list (currently `HomePage` hardcodes `'1'` alert). |
| `/notifications/{notification}/read` | `PATCH` | `sanctumBearer` (owner only) | Path: `notification` (`notification_id`) | `200`: updated `Notification` (`read_status: 'read'`) | Not implemented | Mark notification as read when opened/dismissed. |

---

### 3.12 FCM Device Tokens

| Endpoint | Method | Auth / Role | Request Fields | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/device-tokens` | `POST` | `sanctumBearer` (Any auth) | `fcm_token` (req, max 512), `platform` (req: `android`\|`ios`\|`web`), `device_name`? | `200`: `UserDeviceToken` (`device_token_id`, `user_id`, `fcm_token`, `platform`, `device_name`, `is_active`, `last_used_at`) | Not implemented | Configure Firebase Messaging in Flutter; call `POST /device-tokens` after login and on `onTokenRefresh`. |
| `/device-tokens` | `DELETE` | `sanctumBearer` (Any auth) | `fcm_token` (req, in request body — verified in `DeactivateDeviceTokenRequest.php`) | `200`: `{ success: true, deactivated: bool }` | Not implemented | Call `DELETE /device-tokens` with `{ "fcm_token": currentToken }` **before** calling `POST /auth/logout` so the Bearer token is still valid. |

---

### 3.13 Admin Management, Directory, Reports & Settings

| Endpoint | Method | Auth / Role | Request Fields / Query Params | Response Fields (`data`) | Flutter Status | Missing Integration Work |
| :--- | :---: | :--- | :--- | :--- | :--- | :--- |
| `/admin/dashboard/summary` | `GET` | `sanctumBearer` (`admin`) | None | `200`: `{ users_total, farmers_count, buyers_count, farms_count, fields_count, esp32_devices_active, sensors_active, products_pending, products_approved, orders_pending, orders_confirmed, orders_completed, open_support_tickets }` | Mock (`AdminDashboardPage`) | Replace hardcoded `'52'`, `'116'`, `'29'`, `'236'` with live KPIs (combine with `/admin/reports/diagnoses` or `/admin/reports/overview` for diagnosis count). |
| `/admin/users` & `/admin/users/{user}` | `GET` | `sanctumBearer` (`admin`) | Query: `role`, `account_status`, `search`, `per_page` | `200`: paginated `User[]` + `meta` / single `User` with `farmer` & `buyer` | Not implemented | Available for full user directory; note **no status mutation endpoint** exists. |
| `/admin/farmers` & `/admin/farmers/{farmer}` | `GET` | `sanctumBearer` (`admin`) | Query: `search`, `governorate`, `per_page` | `200`: paginated `Farmer[]` (with `user`, `farms`) + `meta` / single `Farmer` with `user` & `farms.fields` | Mock (`AdminFarmersPage`) | Wire search/governorate filter & pagination; inspect farmer details modal via `GET /admin/farmers/{farmer}`. |
| `/admin/reports/overview` | `GET` | `sanctumBearer` (`admin`) | Query: `from_date`, `to_date` | `200`: `{ farmers_count, active_farms_count, products_pending, products_approved, orders_count, diagnoses_count, connected_sensors, disconnected_sensors, readings_count, avg_temperature, avg_air_humidity, avg_soil_humidity }` | Mock (`AdminReportsPage`) | Map `7`/`30`/`90`-day period selector to `from_date` & `to_date`. |
| `/admin/reports/products` | `GET` | `sanctumBearer` (`admin`) | Query: `from_date`, `to_date`, `currency` | `200`: `{ total_products, by_status: { pending, approved, rejected, suspended }, by_currency }` | Mock (`AdminReportsPage`, `AdminProductsPage` summary) | Hydrate product moderation breakdown & currency stats. |
| `/admin/reports/diagnoses` | `GET` | `sanctumBearer` (`admin`) | Query: `from_date`, `to_date`, `farm_id` | `200`: `{ total_diagnoses, healthy_count, avg_confidence_score, by_disease[] }` | Mock (`AdminReportsPage`) | Hydrate diagnosis analytics & per-disease breakdown. |
| `/admin/reports/devices` | `GET` | `sanctumBearer` (`admin`) | Query: `from_date`, `to_date` | `200`: `{ esp32_devices_total, esp32_devices_by_status, sensors_total, sensors_by_status, device_keys_active, device_keys_revoked, readings_in_period }` | Mock (`AdminReportsPage`, `AdminDevicesPage` summary) | Hydrate IoT fleet & telemetry summary. |
| `/admin/settings` | `GET` / `PUT` | `sanctumBearer` (`admin`) | `PUT`: `{ settings: [{ setting_key, setting_value?, value_type?, description?, is_public? }] }` | `200`: `Setting[]` | Mock (`AdminSystemSettingsPage`) | Map Admin system settings keys to `PUT /admin/settings`; keep `usd_to_yer_exchange_rate` positive integer `×10,000`. |

---

## 4. Missing Integrations Summary

1. **Networking & API Client Layer (`0%`):** No HTTP client (`dio`/`http`), base URL environment configuration, JSON interceptors, Bearer token injection, `401`/`403` global session handler, or error mapping (`422` validation errors → localized Arabic/English UI messages).
2. **Authentication & Secure Session Lifecycle (`0%`):** No Sanctum login/register/logout/me integration, no `flutter_secure_storage`, no startup token restoration/validation, and `DemoAuthService` is still hardcoded active even in release builds.
3. **Domain Models & Serialization (`0%`):** No DTOs or `fromJson`/`toJson` across `agritech_models.dart` and `admin_models.dart`; no unified numeric converters for `price ×100`, `quantity ×1000`, `exchange_rate ×10,000`, or `confidence_score 0..1`.
4. **Local SQLite & Offline Sync Engine (`0%`):** No SQLite schema, local DAOs, sync queue, UUID `client_event_id` generation, connectivity watcher, or background/manual sync orchestrator.
5. **Media & Image Integration (`~25%`):** Android diagnosis capture/crop exists (`MainActivity.kt`), but product image picking, network image rendering/caching, durable file storage outside `cacheDir`, and remote image upload integration are missing.
6. **Push Notifications & FCM (`0%`):** No Firebase initialization, FCM token registration/deactivation (`POST`/`DELETE /device-tokens`), Android `POST_NOTIFICATIONS` permission, or notifications inbox integration.
7. **On-Device AI Model Inference (`0%`):** No TFLite runtime/model bundled to produce `disease_id`, `confidence_score`, `predicted_label`, and `model_version` for `POST /diagnoses`.
8. **Android Platform Permissions:** `android/app/src/main/AndroidManifest.xml` lacks `INTERNET`, `ACCESS_NETWORK_STATE`, and `POST_NOTIFICATIONS`.

---

## 5. Offline Synchronization Assessment

> Audited strictly against the existing codebase (no new synchronization architecture invented or implemented in this phase).

| Offline-First Requirement | Current State | Verified Evidence |
| :--- | :--- | :--- |
| **Local SQLite structure** | **Not Implemented** | `lib/services/database/` is empty; `pubspec.yaml` has no `sqflite`/`drift`/`isar`/`hive` package. |
| **Sync queue** | **Not Implemented** | No outbox/pending operations table or in-memory queue exists. `AppState.triggerManualSync()` (line 133) only mutates `_lastSyncText = 'الآن (محدّث)'`. |
| **Unique client event IDs** | **Not Implemented** | No `uuid` package or ID generator exists. Current local IDs use `'farm_${DateTime.now().millisecondsSinceEpoch}'` and `'prod_...'`, which are not UUIDs and are not sent to backend. (Backend already supports `client_event_id` deduplication on `POST /diagnoses`.) |
| **Retry and backoff** | **Not Implemented** | No HTTP client, retry policy, exponential backoff, or failure counter exists. |
| **Duplicate submission prevention** | **Not Implemented** | Forms do not disable submit buttons during async operations and do not attach idempotency keys (`client_event_id`). |
| **Conflict handling** | **Not Implemented** | No `updated_at` tracking, ETag/version checks, or server-wins/merge conflict resolution exists. |
| **Pending data preservation** | **Not Implemented (High Data-Loss Risk)** | All created/edited farms, products, profile changes, and support requests live in volatile RAM (`AppState`) and vanish on process death. Captured diagnosis JPEGs in `MainActivity.kt` (lines 439, 449) are written to Android `cacheDir`, which the OS can evict at any time under low storage. |
| **Server synchronization strategy** | **Not Implemented** | No connectivity monitoring (`connectivity_plus`). `SettingsPage` hardcodes `'متصل بالخادم'` (`Connected to Server`) even in airplane mode. |

---

## 6. Technical Risks and Inconsistencies

### 6.1 Critical Blockers (Must Be Resolved Before or During Integration)

1. **Missing `GET /admin/products` Endpoint in Laravel Contract:**
   - `GET /api/v1/products` (`ProductController::indexPublic`) returns **only `publication_status = 'approved'`**.
   - `GET /api/v1/farmer/products` (`ProductController::indexFarmer`) enforces `Gate::authorize('farmer')` (returns `403` for Admin).
   - **Impact:** `AdminProductsPage` and `AdminProductDetailsPage` cannot list `pending`, `rejected`, or `suspended` products to moderate via `PATCH /admin/products/{product}/moderation` unless a backend admin listing endpoint is added or confirmed.
2. **No Image File Upload Endpoint in `AgriTech_API_v2.0.0.yaml`:**
   - Both `POST /diagnoses` (`image_url`) and `POST /products/{product}/images` (`image_url`) accept only URL strings, not `multipart/form-data` binary uploads.
   - **Impact:** Flutter cannot upload captured coffee leaf photos or product photos to the Laravel backend until an upload endpoint or external object storage upload flow is defined.
3. **Integer Scaling Mismatch (`×100`, `×1000`, `×10,000`):**
   - Laravel requires `price` in minor units (`×100`), `available_quantity` & `requested_quantity` in milli-units (`×1000`), and `exchange_rate_usd_to_yer` scaled `×10,000`.
   - Flutter currently stores raw `double` (`50.0`, `80.0`) and formats via `.toInt()`. Missing conversion would corrupt marketplace prices by 100× and inventory by 1,000×.
4. **Missing `INTERNET` Permission in `AndroidManifest.xml`:**
   - Android debug builds may silently inject internet permission via Flutter's debug manifest overlay, masking the bug until **release APK/AAB** builds fail every network call.
5. **`DemoAuthService.isDemoAuthEnabled = !kReleaseMode || true` Security Defect:**
   - Line 62 of `lib/core/auth/demo_auth_service.dart` evaluates to `true` in all build modes (including release), leaving hardcoded admin credentials (`admin@agritech.test` / `Admin@12345`) active if not removed/replaced.

### 6.2 High-Severity Contract vs. UI Mismatches

| Area | Flutter Current UI / Model | Laravel API v2.0.0 Contract | Risk / Resolution Needed |
| :--- | :--- | :--- | :--- |
| **Registration (`RegisterPage`)** | Single `fullName`, `email`, `password`, `confirmPassword` | Requires `username`, `first_name`, `last_name`, `email`, `password`, `phone`, `role` | Request will fail `422` unless missing inputs are captured or mapped cleanly. |
| **Forgot Password & Social Login** | `ForgotPasswordPage` + Google/Facebook buttons | No password reset or OAuth endpoints in v2.0.0 | Must either disable/hide non-supported actions with clear notice or add backend endpoints. |
| **Farms vs. Fields** | `FarmModel` holds single `location`, `areaHectares`, `notes`, `registeredSensors` | `Farm` holds `governorate`, `district`, `address`, `crop_type`; `Field` holds `area_value`, `area_unit`, `notes`, and owns `Sensor[]` | Mapping `MyFarmsPage` requires splitting `governorate`/`district` and handling default/multiple `Field` records. |
| **Product Statuses & Business Rules** | Farmer can pick `'نشر المنتج مباشرة'` (`منشور`) or `'مسودة'` (`draft`) | Creation always sets `publication_status = 'pending'`; statuses are `pending`, `approved`, `rejected`, `suspended` (no `draft`); substantive farmer edits reset `approved` → `pending` | Flutter UI contradicts approved moderation business rules and must reflect `pending` review workflow. |
| **Product Units & Currencies** | Units: `كجم`, `طن`, `كيس 60 كجم`, `صندوق`, `قطعة`; Currencies: `$`, `ر.ي` | `UnitOfMeasure`: `kg`, `g`, `liter`, `box`, `unit`; `Currency`: `USD`, `YER` | Non-enum units (`طن`, `كيس 60 كجم`) will fail `422` validation unless mapped or restricted. |
| **Support Ticket Schema** | `type` (`sensors`, `recommendations`, `privacy`...), `title`, `description`, `contactMethod` | `issue_type` (`technical`, `account`, `sensor`, `farm_management`, `marketplace`, `product`, `reservation_order`, `other`) + `issue_details` | `sensors` vs `sensor` mismatch will trigger `422`; `title` & `contactMethod` must be formatted into `issue_details` or mapped. |
| **Diagnosis Confidence** | `int` `0–100` (`94`) | `number` `0.0–1.0` (`0.94`) | Sending `94` fails `max: 1` validation (`422`). |
| **Admin Actions Without Backend Endpoints** | Activate/Suspend Farmer (`AdminFarmersPage`), Full Edit Product (`AdminProductDetailsPage`), Delete Rule (`AdminRulesPage`), Verify/Annotate Diagnosis (`AdminDiagnosisHistoryPage`), Update ESP32 Device Status (`AdminDevicesPage`), Create Custom Report (`AdminReportsPage`), Mark Recommendation Complete (`RecommendationsPage`) | **No corresponding endpoints exist** in `AgriTech_API_v2.0.0.yaml` | Either confirm read-only/supported subset in Flutter or coordinate backend endpoint additions before wiring these buttons. |
| **Admin Metadata Schema Gaps** | `AdminDiseaseModel` (`category`, `severity`, `incubationPeriod`), `AdminTreatmentModel` (`dosage`, `applicationMethod`, `safetyInterval`), `AdminRuleModel` (`sensorCategory`, `priority`, `recommendationText`, `isActive`) | Backend schemas are leaner (`DiseaseWrite`, `TreatmentWrite`, `AgriculturalRuleWrite`, `ReferenceWrite`) | Extra Flutter-only fields cannot be persisted in Laravel unless packed into `description`/`notes` or aligned with backend schema. |

### 6.3 Medium-Severity Application Risks

- **Hardcoded UI Metrics:** `HomePage` (`18`, `1`), `MonitoringPage` (`18`, `16`, `2`, static reading cards), `MyAccountPage` (`12.5 هكتار`), `DiagnosisHistoryPage` (`12`, `75%`), `RecommendationsPage` (`3`, `2`, `5`, palm/wheat text), `AdminDashboardPage` (`52`, `116`, `29`, `236`), and `AdminProductsPage` (`111 + len`, etc.) will display stale fake numbers even after API data loads unless systematically replaced.
- **Unauthenticated Route Access:** `RoleGuard` only checks `activeRole`, and `/settings` + `/general-settings` have no auth guard at all.
- **Role Mismatch Risk for `buyer`:** Laravel allows `buyer` accounts to authenticate via `POST /auth/login`. Flutter `UserRole` enum only defines `{ farmer, admin }`. Logging in as a `buyer` in Flutter must be explicitly blocked with a clear message directing buyers to the AgriMarket Web platform.
- **Ephemeral Image Cache:** `MainActivity.kt` writes captured photos to `cacheDir` instead of `filesDir` (app documents directory), risking deletion of unsynced offline diagnosis photos.
- **Legacy Test/Dead Code:** `MyHomePage` in `lib/main.dart` and `Phase1VerificationPage` in `lib/shared/widgets/` remain in production `lib/` and `test/widget_test.dart`.

---

## 7. Required Files to Modify (and Create) in Future Phases

> Listed for future planning only — **none** of these files were modified during this audit.

### 7.1 Configuration & Platform Files to Modify
- `pubspec.yaml` — Add networking (`dio`), secure storage (`flutter_secure_storage`), local preferences (`shared_preferences`), SQLite (`sqflite`, `path`), connectivity (`connectivity_plus`), UUID (`uuid`), and push (`firebase_core`, `firebase_messaging`, `flutter_local_notifications`).
- `android/app/src/main/AndroidManifest.xml` — Add `INTERNET`, `ACCESS_NETWORK_STATE`, and `POST_NOTIFICATIONS` permissions.
- `android/app/src/main/kotlin/com/agritech/agritech/MainActivity.kt` — Persist confirmed diagnosis images in `filesDir` (not `cacheDir`) so offline queued photos survive cache cleanup; optionally expose gallery picker reuse for product images.

### 7.2 New Core & Service Modules to Create (Populating Existing Empty Directories)
- `lib/core/constants/api_constants.dart` — Environment base URL (`/api/v1`), endpoint paths, timeouts, scaling constants (`100`, `1000`, `10000`).
- `lib/core/errors/api_exception.dart` — Typed error mapping (`401`, `403`, `404`, `422` field errors, offline/timeout).
- `lib/core/utils/scaling_utils.dart` — Deterministic integer scaling/formatting helpers for price, quantity, exchange rate, and confidence score.
- `lib/services/storage/secure_token_storage.dart` & `preferences_storage.dart` — Sanctum token, cached user session, language/theme/notification persistence.
- `lib/services/network/api_client.dart` — Dio client with Sanctum Bearer interceptor, `Accept: application/json`, and `401`/`403` session invalidation handler.
- `lib/services/database/app_database.dart` & DAOs — Local SQLite cache tables + offline sync queue (for diagnoses/offline-eligible writes).
- `lib/services/notifications/fcm_service.dart` — Firebase Messaging setup and `/device-tokens` register/refresh/deactivate hooks.
- Feature repositories under existing `lib/features/*/data/` (`auth`, `farms`, `monitoring`, `diagnosis`, `products`, `orders`, `support`, `notifications`, `admin`).

### 7.3 Existing Flutter Files to Modify in Future Integration Phases
- **Bootstrap & Routing:** `lib/main.dart`, `lib/routes/app_routes.dart`, `lib/routes/app_pages.dart`, `lib/core/auth/role_guard.dart`, `lib/core/auth/demo_auth_service.dart` (replace/disable in production).
- **State & Models:** `lib/core/config/app_state.dart` (refactor or bridge into feature repositories with async loading/error states), `lib/core/config/admin_demo_repository.dart` (remove from production paths), `lib/models/agritech_models.dart`, `lib/models/admin_models.dart` (add JSON DTOs/mappers and integer IDs).
- **Auth & Profile Screens:** `login_page.dart`, `register_page.dart`, `forgot_password_page.dart`, `my_account_page.dart`, `settings_page.dart`, `general_settings_page.dart`, `lib/shared/dialogs/agritech_modals.dart`, `lib/core/localization/app_strings.dart`.
- **Farmer Screens:** `home_page.dart`, `my_farms_page.dart`, `my_products_page.dart`, `monitoring_page.dart`, `sensor_details_page.dart`, `recommendations_page.dart`, `diagnosis_page.dart`, `diagnosis_result_page.dart`, `diagnosis_history_page.dart`.
- **Admin Screens:** All 13 files in `lib/features/admin/presentation/pages/`.
- **Tests:** `test/widget_test.dart` (update with mocked API/repository providers + add unit/integration tests for serialization, scaling, auth guards, and offline queue).

---

## 8. Recommended Implementation Sequence

To integrate cleanly without breaking the approved UI/navigation or introducing regressions, execute in strict incremental phases:

1. **Phase 1 — Foundation, Networking, Auth & Session Security (START HERE)**
   - Add core dependencies (`dio`, `flutter_secure_storage`, `shared_preferences`, `connectivity_plus`) and Android `INTERNET` / `ACCESS_NETWORK_STATE` permissions.
   - Build `ApiClient` (base URL config, Bearer token interceptor, Laravel envelope/422/401/403 error handler) and `SecureTokenStorage`.
   - Integrate `/auth/login`, `/auth/register`, `/auth/me`, `/auth/logout`, `/users/me`, `/farmers/me`.
   - Disable `DemoAuthService` in production, reject `buyer` accounts in Flutter mobile, upgrade `RoleGuard` to enforce authenticated sessions, and persist language/theme preferences locally.
2. **Phase 2 — Contract Gap Alignment & Media Strategy Confirmation**
   - Resolve the backend/contract decisions identified in Section 6 before wiring dependent screens: (a) Admin product listing endpoint (`GET /admin/products`), (b) image upload mechanism for `DiagnosisWrite.image_url` and `ProductImageWrite.image_url`, and (c) handling of UI buttons lacking v2.0.0 endpoints (farmer suspend, forgot password, social auth, admin rule delete, diagnosis verify).
3. **Phase 3 — Local SQLite Cache & Offline-First Core**
   - Implement SQLite schema (`sqflite`) for read-through caching (farms, fields, sensors, latest readings, rules, recommendations, diseases, diagnoses, products) and an outbox sync queue with UUID `client_event_id`, retry/backoff, and durable image storage (`filesDir`).
   - Wire real connectivity status and manual/auto sync to `SettingsPage`.
4. **Phase 4 — Farmer Core Workflows (Farms, Fields, IoT Monitoring & Recommendations)**
   - Integrate `/farms*`, `/farms/{farm}/fields`, `/fields/{field}*`, `/fields/{field}/sensors`, `/farms/{farm}/readings/latest`, `/sensors/{sensor}/readings`, `/agricultural-rules`, and `/farms/{farm}/recommendations`.
   - Replace all hardcoded metrics and cards on `HomePage`, `MonitoringPage`, `SensorDetailsPage`, `RecommendationsPage`, and `MyFarmsPage`.
5. **Phase 5 — Farmer Marketplace, Products & Incoming Reservations**
   - Integrate `/farmer/products`, `/products` (`POST`/`PATCH`/`DELETE`), `/products/{product}/images*`, `/settings/exchange-rate`, `/farmer/order-details`, and `PATCH /order-details/{orderDetail}/status` with strict integer scaling (`×100`, `×1000`, `×10,000`).
6. **Phase 6 — Plant Disease Catalog, AI Diagnosis & Offline Diagnosis Sync**
   - Integrate `/diseases`, `/diseases/{disease}`, `/diagnoses` (`GET`/`POST`/`DELETE`), and `client_event_id` offline deduplication; connect on-device AI inference output and route arguments to `DiagnosisResultPage`.
7. **Phase 7 — Shared Support Tickets, Notifications & FCM Push**
   - Integrate `/support-tickets` in `agritech_modals.dart`, `/notifications*`, and `/device-tokens` (`POST` on login/refresh, `DELETE` before logout); wire Firebase Messaging.
8. **Phase 8 — Admin Panel Integration & End-to-End Verification**
   - Integrate all 13 Admin screens against `/admin/dashboard/summary`, `/admin/farmers*`, `/admin/diseases*`, `/admin/treatments*`, `/admin/agricultural-rules*`, `/admin/references*`, `/admin/products/{product}/moderation`, `/admin/devices*` (including board key issuance/revocation), `/admin/reports/*`, `/admin/settings*`, and `/admin/support-tickets*`.
   - Run full `flutter analyze`, unit/widget tests, and end-to-end verification against the live Laravel backend.
