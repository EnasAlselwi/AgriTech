# AgriTech — Post-Implementation Verification and Gap Analysis

**Verification Date:** 2026-12-14
**Mode:** Independent Read-Only QA & Architecture Verification (Zero application source files modified)
**Verified Against:**
- Flutter app: `c:\Users\PC\StudioProjects\agritech\AgriTech`
- Laravel backend & live SQLite DB: `c:\Users\PC\StudioProjects\agritech\agritech_backend`
- React AgriMarket web app: `c:\Users\PC\StudioProjects\agritech\agritech-coffee-web`
- Prior reports: `docs/AGRITECH_FULL_PROJECT_AUDIT.md`, `docs/AGRITECH_IMPLEMENTATION_CHANGELOG.md`, `docs/AGRITECH_REMAINING_TASKS.md`, `docs/AGRITECH_TEST_RESULTS.md`

---

## Executive Summary & Report Accuracy Corrections

Independent inspection of the actual source code, SQLite database, registered Laravel routes, and automated test suites confirms that **P0 build/migration unblockers succeeded**, **Laravel's 58 tests and Flutter's 28 tests pass**, and **local storage + reference-data tables exist**. However, several areas described optimistically in prior summaries are **incomplete or broken in real end-to-end flows**:

1. **Flutter localization is NOT complete:** While RTL/LTR directionality switching works globally and headers/navigation/Settings/Auth-Login/BuyerHome translate, **22 of 29 screens** (including `register_page.dart`, 10 Farmer screens, and 12 Admin screens) still do not import `app_strings.dart` and keep their body content, forms, filters, dialogs, and tables in hardcoded Arabic.
2. **Offline synchronization is NOT implemented beyond reference-data caching:** `AppDatabase` (`sync_queue` and `cached_entities`) is an unused skeleton; `enqueueSyncOperation`, `fetchPendingSyncItems`, `markSyncItemSynced`, and `markSyncItemFailed` are never called anywhere in the app.
3. **Critical cross-stack API mismatches exist:**
   - Flutter sends/reads product `available_quantity` unscaled (`10`), while Laravel stores/validates it scaled ×1000 (`10000`) and React divides by `1000`.
   - React checkout (`POST /api/v1/reservation-orders`) sends `{ items, notes }` without syncing the server cart or sending required `reservation_expires_at`, and `formatApiOrder` reads `order_details`/`total_amount` instead of Laravel's actual `details`/`display_totals`.
   - React category filtering (`StorePage.jsx`) cannot match live Laravel products because Laravel's `products` table has no `category` column or `crop_category_id` FK.
4. **Prior report inaccuracy corrected:** `docs/AGRITECH_REMAINING_TASKS.md` (Section 2.3) stated that `ProductController::update()` does not revert `approved` products to `pending`. Direct inspection of `agritech_backend/app/Models/Product.php:75-83` proves **`Product::booted()` ALREADY enforces `approved → pending` and clears `published_at`** whenever any substantive field is edited outside moderation.

---

## 1. Verified Completed Work

The following items were independently inspected in source code, SQLite, and test output and are confirmed working as claimed:

1. **Flutter Build & Dependency Unblockers (`AgriTech/pubspec.yaml`, `AgriTech/lib/services/storage/secure_token_storage.dart`)**
   - `secure_token_storage.dart` exists and stores only the Laravel Sanctum Bearer token via `FlutterSecureStorage` (with `InMemoryTokenStorage` for tests).
   - `flutter analyze` passes with **0 issues**; `flutter test` passes **28/28 tests**.
2. **Laravel Migrations, SQLite Integrity & Public Storage Symlink (`agritech_backend/`)**
   - All **35/35 migrations** are `[Ran]` (0 pending), including the 3 Dec 11 migrations and `2026_12_14_000001_create_reference_data_tables`.
   - `PRAGMA integrity_check` = `ok`; `PRAGMA foreign_key_check` = `0` violations; existing 3 user accounts intact; backup exists at `database/database.sqlite.backup_20261214_204552`.
   - `public/storage` symlink is linked to `storage/app/public`.
   - **58/58 PHPUnit tests (597 assertions)** pass cleanly.
3. **Laravel Backend Farm & Field CRUD + Farm Image Upload (`FarmController.php`, `FieldController.php`, `FarmImageService.php`)**
   - Multi-farm per farmer, multi-field per farm, ownership enforcement via `FarmPolicy` / `FieldPolicy`, multipart farm image compression into `storage/app/public/farms/`, and image cleanup on farm update/deletion (`FarmController.php:72-95`) are all verified in code and tests.
4. **Laravel Approved-Product Re-Moderation Guard (`agritech_backend/app/Models/Product.php:75-83`)**
   - Editing any field in `Product::SUBSTANTIVE_FIELDS` on an `approved` product automatically resets `publication_status = 'pending'` and `published_at = null`.
5. **Laravel Backend Bilingual Reference Tables & Public/Admin APIs (`ReferenceDataController.php`, `ReferenceDataSeeder.php`)**
   - Tables `governorates` (6 rows), `districts` (6 rows), `crop_categories` (5 rows), `crops` (1 row), `crop_varieties` (7 rows) exist with valid FKs (`CASCADE` delete) and unique `code` columns.
   - Public `GET /api/v1/reference-data` and granular endpoints return active bilingual records; `/api/v1/admin/reference-data/*` enforces `Gate::authorize('admin')`.
6. **Laravel Backend Product Multipart Upload & Private Diagnosis Image Storage (`ProductImageController.php`, `DiagnosisController.php`, `LocalImageStorageService.php`)**
   - `POST /api/v1/products/{product}/images` accepts multipart `image` (`mimes:jpeg,jpg,png,webp|max:5120`) into `storage/app/public/products/` and deletes the file on `DELETE /products/{product}/images/{image}`.
   - `POST /api/v1/diagnoses` stores multipart `image` strictly in `storage/app/private/diagnoses/` (`private:diagnoses/<uuid>.<ext>`), streams only to owning farmer or admin via `GET /api/v1/diagnoses/{caseLog}/image`, and deletes the file on `DELETE /diagnoses/{caseLog}`.
7. **Flutter Global Directionality & Language Persistence (`AgriTech/lib/main.dart`, `AgriTech/lib/core/config/app_state.dart`)**
   - Hardcoded `TextDirection.rtl` overrides were removed from 26 feature/shared files; `MaterialApp.builder` wraps the app in `Directionality(textDirection: _appState.textDirection)`.
   - `languageCode` and `themeMode` persist via `SharedPreferences` (`loadSavedPreferences()` / `_persistLanguageCode()`).

---

## 2. Partially Completed Work

| Area | What Works | What Remains Incomplete |
|---|---|---|
| **Flutter Localization** | Live RTL↔LTR switching; `SharedPreferences` persistence; Settings, General Settings, Modals, Headers (most), Bottom Navs, `RoleGuard`, `LoginPage`, `ForgotPasswordPage`, `BuyerHomePage`, top sections of `HomePage` & `AdminDashboardPage`. | **22 of 29 screens** (`register_page.dart`, 10 Farmer screens, 12 Admin screens), `AppState`, `AgriTechApiService`, models, and auth/network error strings remain hardcoded Arabic. `LoginPage`/`RegisterPage` still display `e.userMessageAr` instead of `e.localizedMessage(isAr)`. |
| **Database-Driven Reference Data** | Laravel tables, public + admin CRUD APIs, and SQLite reference cache exist; Flutter `MyFarmsPage`, `FarmFieldsPage`, `MyAccountPage` and React `StorePage` read from `/reference-data`. | 3 of 6 governorates (`dhamar`, `taiz`, `hodeidah`) have **0 districts**; `farms`/`fields` store free-text localized strings instead of FK IDs; `crop_categories` conflates marketplace coffee categories with agricultural crop categories; React `OriginsPage.jsx` & `App.jsx` still hardcode origins/initial categories; Flutter `MyProductsPage` & `AdminProductDetailsPage` still use hardcoded categories/locations. |
| **Local Image Storage** | Laravel backend handles local public farm/product images and private diagnosis images with MIME/size validation. | Flutter **never calls** `POST /products/{id}/images` or multipart `POST /diagnoses` (renders static `Image.asset` placeholders); `ProductController::destroy` leaves orphan image files on disk; legacy `FirebaseStorageInterface` is still bound in `AppServiceProvider.php`. |
| **React AgriMarket API Integration** | Auth paths (`/auth/login`, `/auth/register`, `/auth/social`), email login, Facebook provider, `/reference-data`, and `/storage/...` URL resolution are wired in `api.js` / `AuthContext.jsx` / `AuthModal.jsx`. | Checkout (`POST /reservation-orders`) is incompatible with Laravel's cart-first `CreateReservationOrderRequest`; `formatApiOrder` reads wrong keys (`order_details`/`total_amount` vs `details`/`display_totals`); `USE_MOCK_API` defaults to `true`; hardcoded `* 250` YER rate in 3 components; `Hero.jsx` and `BuyerDashboard.jsx` still reference `mockProducts`; `npm ci` / `lint` / `build` could not complete due to registry `ECONNRESET`. |
| **OpenAPI Specification (`AgriTech_API_v2.0.0.yaml`)** | Mirror copy in `AgriTech/docs/backend-contract/` is byte-identical; new `/reference-data` and `/diagnoses/{caseLog}/image` paths were added. | **5 active Laravel admin routes** are missing from YAML, and multipart `image` upload schemas are undocumented on `/farms`, `/products/{product}/images`, and `/diagnoses`. |

---

## 3. Missing Functionality

1. **Flutter Offline Sync Engine Execution (Critical):**
   - No connectivity monitoring, no write-queue producer (`enqueueSyncOperation` has 0 callers), no background/reconnect sync worker, no `cached_entities` read/write methods, no conflict resolution, and no real sync/offline UI indicator (`pendingSyncCount` is never displayed).
2. **Flutter Product & Diagnosis Image Upload + Display (High):**
   - No `uploadProductImage()` or `createDiagnosis()` method exists in `AgriTech/lib/services/api/agritech_api_service.dart`.
   - `my_products_page.dart`, `admin_products_page.dart`, `admin_product_details_page.dart`, `diagnosis_page.dart`, and `diagnosis_history_page.dart` display static asset images instead of Laravel `/storage/products/...` or authorized `/api/v1/diagnoses/{caseLog}/image` streams.
3. **On-Device TFLite Leaf Disease Inference Integration (High):**
   - `AgriTech_Team/coffee_classifier_service.dart`, `coffee_model_adapted_v5.tflite`, and `gatekeeper_leaf_filter.tflite` are not yet wired into `AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_page.dart`.
4. **React Server-Synced Cart, Reservation Checkout & Order-Detail Reviews UI (Critical):**
   - `CartContext.jsx` only persists to `localStorage` and never syncs `cartApi` (`/cart`, `/cart/items`).
   - `BuyerDashboard.jsx` has no UI to submit product reviews via `POST /api/v1/products/{id}/reviews` using `order_detail_id`.
5. **Live Provider Authentication Verification & Meta Console Config (High — External Dependency):**
   - Real Meta App ID / Client Token in `AgriTech/android/app/src/main/res/values/strings.xml` and `AutoInitEnabled=true` in `AndroidManifest.xml`, plus real Web `VITE_FIREBASE_*` keys in `agritech-coffee-web/.env`.
6. **ESP32 Firmware & v1.6 Agricultural Rules Alignment (Blocked — Files Inaccessible):**
   - ESP32 firmware source and v1.6 handoff docs are absent from the workspace; `SensorReadingService.php` still evaluates single raw readings (`$value >= min && $value <= max`) without window aggregation, `is_active`/`is_approved` flags, or YL-69 calibration checks.

---

## 4. Bugs and Integration Inconsistencies

### BUG-01 — Product `available_quantity` Scaling Mismatch (×1000) Between Flutter, Laravel, and React
- **Priority:** **Critical**
- **Exact file path:** `AgriTech/lib/services/api/agritech_api_service.dart` (lines `507`, `750`, `838`)
- **Description:** Laravel (`Product::QUANTITY_SCALE = 1000`) stores `available_quantity` scaled ×1000 (e.g., `10 kg` = `10000`) and React (`api.js:239`) divides by `1000`. Flutter sends `product.quantity.round()` (unscaled) on create/update and reads `_toDouble(json['available_quantity'])` without dividing by `1000.0` (and `_mapAdminProduct` displays the raw scaled integer directly).
- **Expected behavior:** Flutter must multiply by `1000` when writing `available_quantity` to Laravel and divide by `1000.0` when reading/displaying it, matching Laravel's `Product::QUANTITY_SCALE` and React.
- **Recommended correction:** Update `_productPayload` to `(product.quantity * 1000).round()`, `_mapFarmerProduct` to `_toDouble(json['available_quantity']) / 1000.0`, and `_mapAdminProduct` to format `(_toDouble(json['available_quantity']) / 1000.0)`.
- **Dependencies or risks:** Existing Flutter unit/widget tests or seeded products should be verified against the ×1000 scale.

### BUG-02 — React Checkout Payload & Endpoint Incompatibility With Laravel `ReservationOrderController`
- **Priority:** **Critical**
- **Exact file paths:** `agritech-coffee-web/src/services/api.js` (lines `39`, `416–435`), `agritech-coffee-web/src/components/modals/CartDrawer.jsx` (lines `105–140`), `agritech-coffee-web/src/App.jsx` (lines `161–186`), `agritech-coffee-web/src/context/CartContext.jsx`
- **Description:**
  1. Laravel's `POST /api/v1/reservation-orders` (`ReservationOrderController::createFromCart` + `CreateReservationOrderRequest`) reads items from the buyer's server-side Laravel `cart_items`, requires `reservation_expires_at` (`date|after:now`), accepts optional `description` (max 500), and requires `phone` if the buyer has no saved phone.
  2. React `ordersApi.create()` sends `{ items: [...], notes: "..." }` without syncing items to `POST /api/v1/cart/items`, without `reservation_expires_at`, and using `notes` instead of `description` — guaranteed **422 failure** in live mode.
  3. `ENDPOINTS.cart.checkout` in `api.js:39` points to `/cart/checkout`, which does **not** exist in Laravel `routes/api.php` (Laravel uses `POST /reservation-orders` or `POST /reservation-orders/from-cart`).
- **Expected behavior:** In live mode, authenticated cart changes sync to `/api/v1/cart/items` (or checkout syncs items to `/api/v1/cart/items` first), then calls `POST /api/v1/reservation-orders` with `{ reservation_expires_at, description, phone? }`.
- **Recommended correction:** Align `cartApi` / `ordersApi.create` and `CartDrawer.jsx` with `CreateReservationOrderRequest`, prompt buyer for phone when `user.phone` is empty, and remove the nonexistent `/cart/checkout` path.
- **Dependencies or risks:** Must handle multi-farmer order splitting returned by `ReservationOrderService` and display 422 stock/phone errors clearly.

### BUG-03 — React `formatApiOrder` Reads Wrong Laravel Response Keys (`order_details` / `total_amount` vs `details` / `display_totals`)
- **Priority:** **Critical**
- **Exact file paths:** `agritech-coffee-web/src/services/api.js` (lines `274–309`), `agritech-coffee-web/src/components/modals/CartDrawer.jsx` (line `139`), `agritech-coffee-web/src/pages/BuyerDashboard.jsx` (lines `124–144`)
- **Description:** Laravel `ReservationOrderController::index`/`show`/`createFromCart` returns line items under `details` (from `->with(['details.product.farm.farmer'])`) and totals under `display_totals`. React `formatApiOrder` looks for `o.order_details` / `o.items` and `o.total_amount` / `o.total_price`, causing live orders to render with empty item lists and `$0.00` total.
- **Expected behavior:** `formatApiOrder` reads `o.details ?? o.order_details ?? o.items` and extracts `o.display_totals` (USD/YER) accurately.
- **Recommended correction:** Update `formatApiOrder` and `CartDrawer.jsx` to parse `details` and `display_totals` from Laravel's actual JSON payload.
- **Dependencies or risks:** Preserve mock-mode compatibility when `USE_MOCK_API === true`.

### BUG-04 — React Category Filtering Breaks Against Live Laravel Products
- **Priority:** **High**
- **Exact file paths:** `agritech-coffee-web/src/services/api.js` (lines `212–217`), `agritech-coffee-web/src/pages/StorePage.jsx` (lines `44–46`), `agritech_backend/app/Models/Product.php`
- **Description:** Laravel's `products` table has no `category` column or `crop_category_id` FK. In `formatApiProduct`, `categoryName` always falls back to `'roasted'`. Meanwhile, `App.jsx` populates `CategoryFilters` from `/reference-data` (`roasted`, `green`, `blends`, `haraz`, `matari`). Selecting any category other than `'all'` or `'roasted'` against live Laravel data always yields **0 products**.
- **Expected behavior:** Approved products should carry a normalized category/variety link or match server-side/client-side filter criteria consistently.
- **Recommended correction:** Add nullable `crop_category_id` / `variety_id` FKs to `products` (safe additive migration) and eager-load them in `ProductController`, or map filter logic explicitly against `processing_method` / `agricultural_region` until FK migration lands.
- **Dependencies or risks:** Coordinate across Flutter `MyProductsPage`, Laravel `StoreProductRequest`, and React `StorePage.jsx`.

### BUG-05 — Orphan Product Image Files Left on Disk When a Product Is Deleted
- **Priority:** **High**
- **Exact file path:** `agritech_backend/app/Http/Controllers/Api/ProductController.php` (lines `144–154`)
- **Description:** `ProductController::destroy` calls `$product->delete()`, relying on SQLite `ON DELETE CASCADE` to remove `product_images` rows, without calling `LocalImageStorageService::deletePublicByUrl()` for each image file in `storage/app/public/products/`. (By contrast, `FarmController::destroy` properly cleans up its file.)
- **Expected behavior:** Deleting a product removes all associated local image files from `storage/app/public/products/`.
- **Recommended correction:** Capture `$product->images()->pluck('image_url')` before deletion and delete each local `/storage/` file after the DB transaction commits.
- **Dependencies or risks:** Low risk; add PHPUnit assertion to `ReferenceDataAndLocalImageStorageTest`.

### BUG-06 — Bilingual String Fragmentation in `farms` & `fields` Reference Columns
- **Priority:** **High**
- **Exact file paths:** `AgriTech/lib/features/home/presentation/pages/my_farms_page.dart` (lines `290–365`), `AgriTech/lib/features/home/presentation/pages/farm_fields_page.dart` (lines `140–175`), `agritech_backend/app/Http/Requests/Farm/StoreFarmRequest.php`, `StoreFieldRequest.php`
- **Description:** `farms.governorate`, `farms.district`, and `fields.crop_type` are plain `TEXT` columns with no FKs to `governorates`, `districts`, or `crop_varieties`. When Flutter is switched to English, selecting a chip submits `"Sana'a"` / `"Manakhah District"` / `"Udaini"`, whereas Arabic submits `"صنعاء"` / `"مديرية مناخة"` / `"عديني"`. This breaks grouping, analytics, and bilingual display on other screens.
- **Expected behavior:** Store canonical foreign keys (`governorate_id`, `district_id`, `crop_id`, `variety_id`) alongside (or deriving) text labels so records render cleanly in both Arabic and English regardless of the language active during creation.
- **Recommended correction:** Add nullable FK columns (`governorate_id`, `district_id` on `farms`; `crop_id`, `variety_id` on `fields`) in an additive migration, accept optional IDs in Laravel requests/responses, and display localized names from the reference catalog.
- **Dependencies or risks:** Maintain backwards compatibility with existing `governorate`/`district`/`crop_type` string fields for existing clients/tests.

### BUG-07 — React Hardcoded Exchange Rate (`* 250`) & Mismatched Public Settings Parsing
- **Priority:** **High**
- **Exact file paths:** `agritech-coffee-web/src/components/home/ProductCard.jsx` (line `93`), `agritech-coffee-web/src/components/modals/ProductModal.jsx` (line `111`), `agritech-coffee-web/src/components/modals/CartDrawer.jsx` (lines `239`, `332`), `agritech-coffee-web/src/context/SettingsContext.jsx` (lines `50–70`)
- **Description:** Three React components hardcode `250 YER/USD` instead of reading `product.display_prices.yer` or the live exchange rate from `GET /api/v1/settings/exchange-rate`. Meanwhile, `SettingsContext.jsx` calls `settingsApi.getPublic()` (now routed to `/settings/exchange-rate`) and attempts to read `platform_name`/`theme`/`primary_color` instead of `rate`/`rate_scaled`.
- **Expected behavior:** Use `display_prices.yer` from Laravel product responses and store the live exchange rate from `GET /api/v1/settings/exchange-rate` in `SettingsContext` for cart totals.
- **Recommended correction:** Parse `rate` / `rate_scaled` in `SettingsContext.jsx` and replace all `* 250` literals with the live exchange rate (falling back only when unavailable in mock mode).
- **Dependencies or risks:** None.

### BUG-08 — Legacy `FirebaseStorageInterface` Still Bound in Laravel `AppServiceProvider`
- **Priority:** **Medium**
- **Exact file paths:** `agritech_backend/app/Providers/AppServiceProvider.php` (lines `8`, `27`, `36`), `agritech_backend/config/firebase.php` (line `16`), `agritech_backend/app/Services/Firebase/HttpFirebaseStorageService.php`
- **Description:** Although local Laravel storage (`FarmImageService` + `LocalImageStorageService`) is the approved production image storage and no controller injects `FirebaseStorageInterface`, the container binding and `HttpFirebaseStorageService` still exist in `AppServiceProvider`.
- **Expected behavior:** No production code path should use Firebase Storage; confirm whether `FirebaseIntegrationTest.php` still tests the legacy binding before deprecating/removing it.
- **Recommended correction:** Audit `tests/Feature/FirebaseIntegrationTest.php` and cleanly retire/remove `FirebaseStorageInterface` once approved, ensuring zero controllers ever resolve it.
- **Dependencies or risks:** Removing the binding immediately will break `FirebaseIntegrationTest.php` if that test asserts against `FakeFirebaseStorage`.

### BUG-09 — Flutter Auth Screens Still Display Hardcoded Arabic `e.userMessageAr` in English Mode
- **Priority:** **Medium**
- **Exact file paths:** `AgriTech/lib/features/auth/presentation/pages/login_page.dart` (lines `39`, `106`, `109`, `135`, `137`, `141`), `AgriTech/lib/features/auth/presentation/pages/register_page.dart` (lines `115`, `121`, `125`, `152`, `158`), `AgriTech/lib/core/config/app_state.dart` (lines `353`, `439`, `454`)
- **Description:** `ApiException.localizedMessage(bool isArabic)` was added to `api_exception.dart`, but no screen calls it yet — `LoginPage`, `RegisterPage`, and `AppState` still read `e.userMessageAr` and hardcoded Arabic snackbars even when the UI is in English.
- **Expected behavior:** All snackbars and form/API errors render in English when `languageCode == 'en'` and Arabic when `languageCode == 'ar'`.
- **Recommended correction:** Replace `e.userMessageAr` with `e.localizedMessage(strings.isAr)` across auth & domain screens.
- **Dependencies or risks:** Keep existing Arabic error text assertions in `auth_integration_test.dart` intact (Arabic is default).

---

## 5. Remaining Hardcoded Data

| Priority | File Path | Hardcoded Data Found | Recommended Correction |
|---|---|---|---|
| **High** | `agritech-coffee-web/src/components/home/Hero.jsx` (lines `16`, `107`) | Imports `mockProducts` directly (`const miniCrops = mockProducts.slice(0, 4)`) even when `USE_MOCK_API === false`. | Pass live `products` prop from `HomePage.jsx` to `Hero.jsx` and render empty/loading state when empty. |
| **High** | `agritech-coffee-web/src/pages/OriginsPage.jsx` (lines `17–69`) | Hardcoded `YEMENI_ORIGINS` array (Haraz, Yafa, Bani Matar) with static descriptions and category links. | Hydrate origins/regions from `/api/v1/governorates` (with districts) and/or a dedicated CMS/reference table, keeping editorial copy localized cleanly. |
| **High** | `agritech-coffee-web/src/pages/BuyerDashboard.jsx` (lines `21`, `116`, `487`) | Falls back to `mockProducts[0]` for order item thumbnail in live mode (`line 487`). | Use actual `item.product.images` / `resolveMediaUrl` from Laravel order details with a generic placeholder fallback. |
| **High** | `agritech-coffee-web/src/components/modals/CartDrawer.jsx` (lines `19`, `142`, `194`, `326`) | Imports `mockProducts` & `mockOrders` and looks up `mockProducts.find(...)` inside live checkout. | Use live cart item fields directly; isolate mock fallback strictly inside `if (USE_MOCK_API)`. |
| **High** | `agritech-coffee-web/src/App.jsx` (lines `30`, `111`) | Initializes `categories` state with hardcoded `CATEGORIES` from `mockData.js` even when `USE_MOCK_API === false`. | Start with `[{ id: 'all', name: 'الكل', name_en: 'All' }]` in live mode and show loading/retry state until `/reference-data` responds. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_product_details_page.dart` (lines `41–43`) | Hardcoded product categories (`'بن يمني'`, `'شتلات زراعية'`, `'أسمدة عضوية'`). | Load categories from `appState.referenceCatalog.cropCategories`. |
| **High** | `AgriTech/lib/features/home/presentation/pages/my_products_page.dart` (lines `105`, `882`, `1223–1228`) | Hardcoded default location `'مناخة، صنعاء، اليمن'`, hardcoded categories, and static asset gallery paths (`product_thumb_harazi.png`, `product_thumb_yafei.png`). | Populate regions/categories from `referenceCatalog` and upload/display real product images from Laravel `/storage/products/...`. |
| **Medium** | `AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_history_page.dart` (lines `24–26`) | Hardcoded filter chips (`'الكل (12)'`, `'مزرعة البن الرئيسية'`, `'صدأ الأوراق'`). | Derive filter options dynamically from `appState.farms` and `appState.diagnosisHistory`. |
| **Medium** | `AgriTech/lib/features/admin/presentation/pages/admin_devices_page.dart` (lines `44–50`) | Hardcoded default farm `'مزرعة الجبل الأخضر'` and device type labels. | Load farms from backend admin directory / farms API. |
| **Medium** | `AgriTech/lib/core/config/app_state.dart` (lines `77–78`, `464–469`) & `AgriTech/lib/core/config/admin_demo_repository.dart` | Pre-login fallback strings (`'صنعاء'`, `'مديرية بني حشيش'`) and 193 lines of admin demo records still instantiated on `AppState` construction (cleared on login, but visible if unauthenticated tests/views open). | Keep demo data strictly behind a test/preview flag rather than default production `AppState` initialization. |

---

## 6. Localization Gaps (Exact File-by-File Inventory)

### 6.1 Flutter Screens & Widgets Still Untranslated (High Priority)

Directionality (`RTL`/`LTR`) switches globally across all screens, and `AppStrings.of(context)` is wired into Settings, General Settings, Shared Modals, Bottom Navs, `RoleGuard`, `SocialAuthButtons`, `LoginPage`, `ForgotPasswordPage`, `BuyerHomePage`, and headers. **However, the following files remain untranslated or only header-translated:**

| Priority | Exact File Path | `app_strings.dart` Imported? | Untranslated Arabic Lines (Est.) | Examples of Remaining Hardcoded Arabic |
|---|---|---|---|---|
| **High** | `AgriTech/lib/features/auth/presentation/pages/register_page.dart` | **No** | 29 | Full registration form labels, role selector (`مزارع`/`مشتري`), validation errors, snackbars (`تم إنشاء حسابك بنجاح!`). |
| **High** | `AgriTech/lib/features/home/presentation/pages/my_products_page.dart` | **No** | 90 | Status filter tabs (`الكل`, `منشور`, `بانتظار المراجعة`, `مسودة`), add/edit product form, product details modal, empty states. |
| **High** | `AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_page.dart` | **No** | 72 | Camera/gallery buttons, guidance card, confirmation snackbars, error messages (`تعذر فتح معرض الصور`). |
| **High** | `AgriTech/lib/features/home/presentation/pages/my_farms_page.dart` | **No** | 64 | Sort sheet (`المساحة`, `الموقع`, `عدد الحساسات`), farm cards, image upload buttons, delete dialogs. |
| **High** | `AgriTech/lib/features/home/presentation/pages/farm_fields_page.dart` | **No** | 38 | Area units (`هكتار`, `م²`, `فدان`), field form labels/hints/validators, empty states, delete dialogs. |
| **High** | `AgriTech/lib/features/monitoring/presentation/pages/sensor_details_page.dart` | **No** | 36 | Sensor selector sheet, range indicators, readings history table, chart labels. |
| **High** | `AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_result_page.dart` | **No** | 31 | Sample details, confidence labels, treatment steps, zoom hint. |
| **High** | `AgriTech/lib/features/monitoring/presentation/pages/recommendations_page.dart` | **No** | 28 | Priority filters (`عاجلة`, `متوسطة`, `منخفضة`), action buttons (`تم التنفيذ`), empty states. |
| **High** | `AgriTech/lib/features/profile/presentation/pages/my_account_page.dart` | **No** | 27 | Edit profile sheet title/labels (`الاسم الكامل`, `البريد الإلكتروني`, `رقم الهاتف`), account cards. |
| **High** | `AgriTech/lib/features/monitoring/presentation/pages/monitoring_page.dart` | **No** | 24 | Farm selector modal (`اختر المزرعة للمراقبة`), sensor summary cards, empty states. |
| **High** | `AgriTech/lib/features/diagnosis/presentation/pages/diagnosis_history_page.dart` | **No** | 20 | History summary KPIs, filter chips, empty state. |
| **High** | `AgriTech/lib/features/home/presentation/pages/home_page.dart` | Yes (partial) | 28 | Lower sections (quick actions, products summary, reservations card, status comparisons `p.status == 'منشور'`). |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_product_details_page.dart` | **No** | 59 | Moderation buttons (Approve/Reject/Suspend), product specs, edit sheet, confirmation dialogs. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_reports_page.dart` | **No** | 55 | Date filters (`آخر 7 أيام`), report cards, custom report modal. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_devices_page.dart` | **No** | 52 | Device registration modal, status filters, farm selector, maintenance actions. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_dashboard_page.dart` | Yes (partial) | 43 | Urgent moderation banner (`مهام المراجعة والمتابعة الفورية`), module subtitles & badge counts (`منتج`, `مزارع`, `أجهزة`). |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_diseases_page.dart` | **No** | 32 | Add/edit disease modal, severity/category dropdowns, incubation field. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_treatments_page.dart` | **No** | 31 | Treatment form, treatment type chips (`عضوي / حيوي`), safety interval labels. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_rules_page.dart` | **No** | 29 | Rule creation form, sensor category/parameter/priority dropdowns. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_farmers_page.dart` | **No** | 24 | Farmer detail rows (`رقم المزارع:`, `رقم الهاتف:`, `المحافظة والمديرية:`), suspend/activate actions. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_account_page.dart` | **No** | 23 | Admin profile edit sheet (`تعديل بيانات مسؤول النظام`), account info rows. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_content_page.dart` | **No** | 23 | Add/edit agricultural reference modal, category selector. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_diagnosis_history_page.dart` | **No** | 22 | Verification modal (`مراجعة التشخيص`), confidence/farmer metadata rows. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_products_page.dart` | **No** | 18 | Subtitle `'مراجعة وإدارة المنتجات المنشورة من المزارعين في المنصة.'` (missing from `AppStrings._arToEn`!), summary card, filter tabs. |
| **High** | `AgriTech/lib/features/admin/presentation/pages/admin_system_settings_page.dart` | **No** | 16 | AI model settings card, sync toggles, save buttons. |
| **High** | `AgriTech/lib/services/api/agritech_api_service.dart` | **No** | 85 | Maps Laravel responses directly into Arabic UI strings (`متصل ومستقر`, `منشور`, `بانتظار المراجعة`, `حساس درجة الحرارة`) — breaks English UI AND status filter comparisons! |
| **Medium** | `AgriTech/lib/models/agritech_models.dart`, `admin_models.dart`, `auth_user.dart` | **No** | 84 | Model display getters return Arabic-only labels (`areaUnitLabel`, `statusLabelAr`, `labelAr`). |
| **Medium** | `AgriTech/lib/services/network/api_client.dart`, `social_auth_provider_client.dart`, `auth_service.dart` | **No** | 32 | Network/social/auth `ApiException` constructors pass Arabic-only `userMessageAr` with no English counterpart. |
| **Low** | `AgriTech/lib/features/auth/presentation/pages/forgot_password_page.dart` (line `65`) | Yes | 1 | Header subtitle `'أدخل بريدك الإلكتروني المسجل لإعادة تعيين كلمة المرور.'` does not match the slightly different key in `AppStrings._arToEn`, so it stays Arabic in EN mode. |

### 6.2 React Localization Gaps (Medium Priority)
React's `SettingsContext.jsx` + `translations.js` + `dir="rtl"/"ltr"` + `localStorage` persistence work cleanly across pages, with a few remaining hardcoded Arabic gaps:
- `agritech-coffee-web/src/services/api.js` (lines `163–183`): All HTTP/network error fallback messages are Arabic-only (not localized when `language === 'en'`).
- `agritech-coffee-web/src/context/AuthContext.jsx` (lines `44`, `75`, `168`, `178`, `210`): Fallback display names (`عميل AgriMarket`, `مالك المنصة`) and error messages are Arabic-only.
- `agritech-coffee-web/src/components/modals/CartDrawer.jsx` (lines `115–119`), `src/pages/FarmersPage.jsx` (lines `40–48`), `src/pages/ContactPage.jsx` (lines `48–54`), `src/components/modals/FarmersModal.jsx` (lines `64–72`), `src/services/whatsapp.js` (line `49`): WhatsApp message bodies and `aria-label` attributes (`Navbar.jsx`, `AuthModal.jsx`, `FloatingActions.jsx`, `AppDownloadBanner.jsx`) are Arabic-only.
- `agritech-coffee-web/src/components/home/Hero.jsx` (line `363`: `• حي`), `Product3DShowcase.jsx` (lines `61`, `111`, `126`), `TrustAndFaqSection.jsx` (lines `20`, `27`, `34` Arabic initials).

---

## 7. Authentication Status Matrix

| Capability | Laravel Backend | Flutter App | React AgriMarket | Status Classification |
|---|---|---|---|---|
| **Email/password login & normalization** | `POST /api/v1/auth/login` (`LoginRequest`, case-insensitive lowercase, active-status check, Sanctum token) | Wired (`LoginPage` → `AuthRepository` → `AuthService`), tested | Wired (`AuthModal` → `AuthContext` → `authApi.login`), syntax checked | **Implemented and Verified** (Laravel/Flutter automated); React unbuilt |
| **Buyer & Farmer email registration** | `POST /api/v1/auth/register` (`RegisterRequest`, optional `phone`, blocks `admin`) | Wired (`RegisterPage`), blocks `admin`, tested | Wired (`AuthModal`, sends `role: 'buyer'`, optional `phone`) | **Implemented and Verified** (Laravel/Flutter automated) |
| **Admin registration protection** | Enforced server-side (`Rule::in(['farmer', 'buyer'])`) | Blocked in UI + `AuthService` + `RoleGuard` | Blocked (`role: 'buyer'` hardcoded in `authApi.register`) | **Implemented and Verified** |
| **Google social auth (Buyer-only)** | `POST /api/v1/auth/social` & `/auth/google` (`SocialAuthService` verifies Firebase ID token, requires verified email, links existing buyer, blocks farmer/admin with 403, handles 409 conflict) | Wired (`FirebaseSocialIdentityClient` → `/auth/social`), stores Sanctum token only | Wired (`signInWithPopup(googleProvider)` → `getIdToken(true)` → `/auth/social`), stores Sanctum token only | **Tested Only With Mocks** (Laravel & Flutter); **Live Android/Web sign-in not tested** |
| **Facebook social auth (Buyer-only)** | `POST /api/v1/auth/social` (`provider: 'facebook'`, verified email required, buyer-only, safe account linking) | Code wired (`flutter_facebook_auth` → Firebase → `/auth/social`) | Code wired (`FacebookAuthProvider` with `email` & `public_profile` → `/auth/social`) | **Tested Only With Mocks** + **Requires External Configuration** (Meta App ID/Client Token placeholders in `strings.xml`, `AutoInitEnabled=false`; Firebase Console Facebook provider + Web `.env` keys needed) |
| **Sanctum token storage & never storing Firebase ID token** | Issues Sanctum PAT only | `FlutterSecureTokenStorage` (`encryptedSharedPreferences`) stores Sanctum token only | `localStorage` (`agritech_auth_token`) stores Sanctum token only | **Implemented and Verified** (Laravel/Flutter automated) |
| **Session restoration, profile (`GET /auth/me`), logout, 401 expiry** | `GET /auth/me`, `POST /auth/logout`, Sanctum middleware | Verified in `auth_integration_test.dart` (restoration, 401 interceptor, offline token preservation, logout) | Wired in `AuthContext.jsx` + `api.js` (`agritech:unauthorized` event) | **Implemented and Verified** (Laravel/Flutter); React untested in browser |
| **Forgot Password flow** | **No password-reset endpoint** in `routes/api.php` | `forgot_password_page.dart` shows a **mock local SnackBar** (`_handleSendResetLink`), does NOT call any API | `AuthModal.jsx:349` "Forgot password" button has **no `onClick` handler** | **Not Implemented** |

---

## 8. Database and API Issues

### 8.1 SQLite Database Findings (`agritech_backend/database/database.sqlite`)
1. **Integrity:** `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0`, `35/35` migrations `[Ran]`.
2. **Incomplete District Coverage (Medium):** `governorates` has 6 rows (`sanaa`, `ibb`, `dhamar`, `taiz`, `hodeidah`, `lahj`), but `districts` only has rows for `sanaa` (4), `ibb` (1), and `lahj` (1). **`dhamar`, `taiz`, and `hodeidah` have 0 districts**, causing empty district selectors in Flutter when those governorates are chosen. (Do not fabricate; supply verified official Yemeni district data via Admin API or approved dataset.)
3. **Semantic Conflation in `crop_categories` (Medium):** `crop_categories` contains marketplace coffee roast/origin filters (`roasted`, `green`, `blends`, `haraz`, `matari`) and links `crops` (`yemeni_coffee`) to `green` ("Raw Green Coffee"). Agricultural crop categories (e.g., Coffee, Grains, Fruits) should be cleanly separated from marketplace product/processing categories.
4. **Missing Normalized FKs on `farms`, `fields`, and `products` (High):** `farms` (`governorate`, `district`), `fields` (`crop_type`), and `products` (no category FK) still use plain text instead of referencing the new reference tables.
5. **Empty Live Domain Tables (Low — Operational Note):** `farms`, `fields`, `products`, `product_images`, and `disease_case_logs` currently have `0` rows in `database/database.sqlite` (`users` has `3` rows; `ReferenceDataSeeder` rows are present). Run `BaselineDemoDataSeeder` only if demo data is explicitly desired.

### 8.2 OpenAPI & API Consistency Issues
1. **5 Active Laravel Endpoints Missing From `AgriTech_API_v2.0.0.yaml` (Medium):**
   - `GET /api/v1/admin/products`
   - `PATCH /api/v1/admin/users/{user}/status`
   - `PATCH /api/v1/admin/devices/{device}`
   - `DELETE /api/v1/admin/agricultural-rules/{rule}`
   - `PATCH /api/v1/admin/diagnoses/{caseLog}/verify`
2. **Undocumented `multipart/form-data` Upload Contracts in OpenAPI (Medium):**
   - `POST /api/v1/farms`, `PATCH /api/v1/farms/{farm}`, `POST /api/v1/products/{product}/images`, and `POST /api/v1/diagnoses` accept `multipart/form-data` with an `image` file, but `AgriTech_API_v2.0.0.yaml` still lists `application/json` only.
3. **Agricultural Rules Engine Raw-Reading Evaluation (High — Architectural Debt):**
   - `agritech_backend/app/Services/SensorReadingService.php` evaluates every single raw reading (`$value >= min && $value <= max`), lacks `is_active`/`is_approved`/window-aggregation/calibration checks, and remains misaligned with the v1.6/v6 scientific rules model (which cannot be verified further because ESP32 firmware & v1.6 docs are not in the workspace).

---

## 9. Offline Synchronization Status (Flutter)

Inspection of `AgriTech/lib/services/database/app_database.dart` and all callers across `AgriTech/lib/` shows that **`AppDatabase` is currently only a reference-data cache plus unused schema/helper methods**, NOT a working offline-first synchronization system:

| Offline Capability | Classification | Exact Verification Evidence |
|---|---|---|
| **1. Reference-data caching** | **Partial** | `AppState.loadReferenceData()` reads/writes `reference_cache` in `AppDatabase` (`app_state.dart:256,268`). No TTL/version check, and unit tests don't test real SQLite I/O because sqflite falls back silently in non-native tests. |
| **2. Real local data persistence (farms, fields, products, diagnoses, readings)** | **Missing** | `cached_entities` table is created in `app_database.dart:99`, but has **0 read/write methods** and **0 callers**. Domain lists in `AppState` are memory-only and cleared on logout/restart. |
| **3. Pending operation persistence (`sync_queue`)** | **Missing** | `sync_queue` schema and `enqueueSyncOperation()` exist in `app_database.dart`, but **`enqueueSyncOperation()` has 0 callers** across the entire codebase. Offline writes fail immediately with a Dio network error. |
| **4. Unique client event IDs** | **Partial** | `AppDatabase.generateClientEventId()` generates valid UUIDv4 strings (verified by unit test), but is **never attached** to any farm, field, product, or diagnosis API request. |
| **5. Retry and exponential backoff** | **Partial** | `markSyncItemFailed()` computes capped backoff (`30s * 2^n`, max 30m) in `app_database.dart:231-260`, but is **never called** because no sync worker executes queued items. |
| **6. Upload after connectivity returns** | **Missing** | No connectivity package (`connectivity_plus`) or reconnect trigger exists; `fetchPendingSyncItems()` and `markSyncItemSynced()` have **0 callers**. |
| **7. Conflict handling** | **Missing** | No server-version/timestamp comparison, 409 conflict handling, or merge/resolution UI exists. |
| **8. Preservation of pending operations** | **Missing** | Because offline mutations are not persisted locally, mutations attempted offline are lost on failure/restart. (Only Sanctum token preservation on transient network error during `restoreSession()` works.) |
| **9. Correct synchronization status in the UI** | **Missing** | `AppState.pendingSyncCount` is never displayed in any widget; `settings_page.dart` statically displays "Connected to Server" (`strings.connectedToServer`) regardless of actual network status. |

---

## 10. Failed or Unavailable Tests

| Component | Command / Test | Result | Exact Cause & Notes |
|---|---|---|---|
| **Laravel (`agritech_backend`)** | `php vendor/phpunit/phpunit/phpunit --no-progress` | **PASS** (`58 tests, 597 assertions, 26.17s`) | Re-verified cleanly during this audit with zero regressions. |
| **Flutter (`AgriTech`)** | `flutter analyze` & `flutter test --reporter compact` | **PASS** (`0 issues`, `28/28 passed`) | Re-verified cleanly during this audit with zero regressions. |
| **React (`agritech-coffee-web`)** | `npm.cmd ci --no-audit --no-fund` | **FAILED** (`exit 1` after 13m43s) | Network failures (`ECONNRESET` on `https://registry.npmjs.org/@opentelemetry/*` and `@protobufjs/*`). Partial `node_modules` folder exists without `.bin/vite.cmd` or `.bin/oxlint`. |
| **React (`agritech-coffee-web`)** | `npm.cmd run lint` (`oxlint`) & `npm.cmd run build` (`vite build`) | **UNAVAILABLE / BLOCKED** | Blocked by failed `npm.cmd ci`; full JSX/Vite compilation and lint remain unverified (only `node --check` on `api.js` and `firebase.js` passed). |
| **Google & Facebook Live Auth** | Real Android device & Web browser login | **UNAVAILABLE / NOT RUN** | Requires real Meta Developer Console credentials in `strings.xml`, `AutoInitEnabled=true`, Firebase Console Facebook provider activation, and Web `.env` keys. |
| **ESP32 Hardware & TFLite On-Device Inference** | Real device sensor ingestion & leaf camera inference | **UNAVAILABLE / NOT RUN** | ESP32 firmware source not in workspace; TFLite not yet wired into Flutter `diagnosis_page.dart`. |

---

## 11. Recommended Implementation Order (Prioritized Execution Plan)

Fix the remaining issues in **5 logical, verifiable batches** in strict priority order:

### Group 1 — Critical Cross-Stack API & Data Integrity Bugs (Immediate)
1. **Fix Flutter `available_quantity` ×1000 scaling** in `AgriTech/lib/services/api/agritech_api_service.dart` (lines `507`, `750`, `838`) and add unit tests.
2. **Fix React live checkout, order parsing, and category filtering:**
   - Wire `CartContext.jsx` / `CartDrawer.jsx` / `App.jsx` to sync `/api/v1/cart/items` and submit `POST /api/v1/reservation-orders` with `{ reservation_expires_at, description, phone? }`.
   - Fix `formatApiOrder` (`api.js`) to parse Laravel's `details` and `display_totals`; remove dead `/cart/checkout` path.
   - Replace hardcoded `* 250` YER calculations (`ProductCard.jsx`, `ProductModal.jsx`, `CartDrawer.jsx`) with live `display_prices` + `/api/v1/settings/exchange-rate` in `SettingsContext.jsx`.
   - Remove `mockProducts` leakage in live mode from `Hero.jsx`, `BuyerDashboard.jsx`, `CartDrawer.jsx`, and `App.jsx`.
   - Re-run `npm.cmd ci` (when registry connectivity is stable), `npm.cmd run lint`, and `npm.cmd run build`.
3. **Fix orphan product image cleanup** in `agritech_backend/app/Http/Controllers/Api/ProductController.php::destroy` and add a PHPUnit assertion.

### Group 2 — Reference Data Normalization & Product/Diagnosis Image Wiring
1. **Normalize reference-data links & fill verified districts:**
   - Add additive nullable FKs (`governorate_id`, `district_id` on `farms`; `crop_id`, `variety_id` on `fields`; `crop_category_id` / `variety_id` on `products`) to eliminate bilingual text fragmentation and make React `StorePage.jsx` category filters work on live Laravel products.
   - Separate agricultural crop categories from marketplace roast/origin categories and seed verified districts for Dhamar, Taiz, and Al Hudaydah once the team approves the official Yemeni list.
2. **Wire Flutter product & diagnosis multipart image uploads and display:**
   - Add `uploadProductImage()` (`POST /products/{id}/images`) and `createDiagnosis()` (multipart `POST /diagnoses` with `client_event_id`) to `AgriTechApiService`.
   - Update `my_products_page.dart`, `admin_product_details_page.dart`, and `diagnosis_page.dart` to upload real images and display Laravel `/storage/products/...` and authenticated `/diagnoses/{caseLog}/image` images.
3. **Update OpenAPI (`AgriTech_API_v2.0.0.yaml`) & mirror** with the 5 missing admin endpoints and `multipart/form-data` request schemas; evaluate retiring legacy `FirebaseStorageInterface` binding in `AppServiceProvider.php`.

### Group 3 — Complete Arabic & English Localization (Flutter + React)
1. **Refactor Flutter domain/API status keys** (`agritech_api_service.dart`, `agritech_models.dart`, `admin_models.dart`) to store canonical English enum codes (`approved`, `pending`, `draft`, `urgent`, `active`) internally and localize labels strictly in the UI layer via `AppStrings`.
2. **Localize remaining 22 Flutter screens** in three sub-passes (verified with widget tests in EN/LTR mode for overflow & translation coverage):
   - Pass 3A: `register_page.dart`, `login_page.dart` / `app_state.dart` (`e.localizedMessage(isAr)`), `forgot_password_page.dart` subtitle.
   - Pass 3B: All 10 remaining Farmer screens (`home_page`, `my_farms_page`, `farm_fields_page`, `my_products_page`, `monitoring_page`, `sensor_details_page`, `recommendations_page`, `diagnosis_page`, `diagnosis_result_page`, `diagnosis_history_page`, `my_account_page`).
   - Pass 3C: All 12 remaining Admin screens + `admin_dashboard_page.dart` remaining strings.
3. **Finish remaining React i18n gaps** in `api.js`, `AuthContext.jsx`, `whatsapp.js`, `FarmersPage.jsx`, `ContactPage.jsx`, `Hero.jsx`, and `aria-label` attributes.

### Group 4 — Real Flutter Offline-First Persistence & Sync Worker
1. Implement `cached_entities` read/write methods in `AppDatabase` so `AppState` hydrates farms, fields, products, diagnoses, and recommendations from SQLite on startup when offline.
2. Wire `enqueueSyncOperation()` with UUIDv4 `client_event_id` for offline mutations (diagnosis logs, farm/field/product edits).
3. Add a connectivity observer (`connectivity_plus`) and a `SyncEngine` worker that replays `sync_queue` with backoff, marks items `synced` only after server acknowledgement, handles 409 conflicts, and displays real online/offline + `pendingSyncCount` status in `settings_page.dart`.

### Group 5 — AI TFLite, Live Social Auth, Reviews & Rules Alignment (External / Hardware Dependent)
1. Wire `AgriTech_Team/coffee_classifier_service.dart` into `diagnosis_page.dart` and test on-device inference + private image upload.
2. Configure real Meta Developer Console credentials (`strings.xml`, `AutoInitEnabled=true`), Firebase Console Facebook provider, and React `.env`, then run end-to-end live Google & Facebook authentication tests on a real Android device and browser.
3. Add React order-detail review submission UI (`POST /products/{id}/reviews`) in `BuyerDashboard.jsx`.
4. Align `SensorReadingService.php` with the v1.6/v6 agricultural rules specification once the ESP32 firmware and v1.6 handoff docs are added to the workspace.
