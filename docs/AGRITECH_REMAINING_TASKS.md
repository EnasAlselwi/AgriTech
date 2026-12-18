# AgriTech — Remaining Tasks & External Configuration Requirements

**Date:** 2026-12-14

---

## 1. External Console Credentials & Live Device Verification (Blocked on Owner Input)

1. **Meta Developer Console (Facebook Authentication):**
   - `AgriTech/android/app/src/main/res/values/strings.xml` currently holds placeholder values (`facebook_app_id`, `fb_login_protocol_scheme`, `facebook_client_token`) and `AndroidManifest.xml` keeps `com.facebook.sdk.AutoInitEnabled=false`.
   - **Action required:** Create/configure the Meta app, register Android key hashes and package `com.agritech.agritech`, enable Facebook Sign-In in Firebase Console (`agritech-yemen`), populate real Meta values in `strings.xml`, and flip `AutoInitEnabled` to `true`.
   - **Web (`agritech-coffee-web/.env`):** Provide real `VITE_FIREBASE_*` keys and set `VITE_USE_MOCK_API=false` with `VITE_API_BASE_URL=http://127.0.0.1:8000/api/v1` (or staging URL).
   - **Verification status:** Automated mocked tests for Google and Facebook pass on both Laravel and Flutter; **live real-account sign-in on an Android device and browser has NOT been tested yet** and must be verified once credentials are configured.

2. **React Web Dependencies (`agritech-coffee-web`):**
   - `agritech-coffee-web/node_modules` is not currently installed (`npm run lint` and `npm run build` cannot execute until dependencies are installed).
   - **Action required:** Run `npm.cmd ci` (or `npm.cmd install`), then run `npm.cmd run lint` and `npm.cmd run build` to verify full JSX/Vite compilation.

---

## 2. Backend & Architectural Follow-Ups (Next Phases)

1. **Full Yemeni Geographic & Crop Catalog Expansion:**
   - `ReferenceDataSeeder` intentionally seeded ONLY verified records already present in the project (6 governorates, 6 districts, 5 categories, 1 crop, 7 coffee varieties) without fabricating missing entries.
   - **Action required:** Populate remaining official Yemeni governorates, districts, and crop varieties via the new Admin endpoints (`POST /api/v1/admin/reference-data/*`) or an approved verified dataset.

2. **Agricultural Rules & Sensor Engine Alignment (v1.6 vs v6):**
   - No ESP32 firmware source files (`.ino` / ESP-IDF) or v1.6 handoff docs exist in this workspace.
   - `SensorReadingService::evaluateRulesForReading()` currently evaluates raw individual readings (`$value >= min && $value <= max`) to preserve backward compatibility with existing passing tests (`ApiIotAndAgricultureEndpointsTest`, `Esp32AndDatabaseIntegrityTest`).
   - **Action required:** Once the v1.6/v6 sensor specification and ESP32 firmware are integrated, add `is_active` / `is_approved` / `aggregation_window` / `min_samples` / calibration-gated soil-moisture evaluation and update the corresponding IoT tests together.

3. **Approved Product Edit Moderation Policy:**
   - Currently `ProductController::update()` saves farmer edits without automatically resetting an `approved` product back to `pending`. Confirm with the team whether Laravel should enforce `approved -> pending` on farmer edits and update `ProductModerationAndReviewTest` accordingly.

4. **Laravel CORS & Production Rate Limiting:**
   - Verify `config/cors.php` allows the deployed React AgriMarket origin and apply named API rate limiters (`throttle:...`) to auth and ESP32 ingestion routes before production deployment.

---

## 3. Flutter & React Secondary Enhancements

1. **Complete Body-Level English Strings in Deep Flutter Screens:**
   - All 29 Flutter screens now switch dynamically between **RTL (Arabic)** and **LTR (English)**, persist the selected language, and localize all headers, bottom nav bars, Auth screens, Buyer Home, Settings, General Settings, Modals, RoleGuard, Farmer Home summary, and Admin Dashboard modules.
   - Deep sub-content body paragraphs/dialogs inside secondary Farmer/Admin screens (`my_products_page.dart`, `diagnosis_page.dart`, `monitoring_page.dart`, `admin_*_page.dart`) can continue migrating remaining inline Arabic strings into `AppStrings.tr(...)` incrementally.

2. **Full Offline-First Write Queue Execution & Conflict UI (Flutter):**
   - `AppDatabase` (`lib/services/database/app_database.dart`) provides the local SQLite schema (`reference_cache`, `cached_entities`, `sync_queue`), UUIDv4 `client_event_id`, and exponential backoff retry metadata.
   - Next phase: connect connectivity listener + background flush worker to replay queued offline farm/field/product/diagnosis mutations against Laravel using `client_event_id` deduplication.

3. **On-Device TFLite Leaf Disease Inference Integration (Flutter):**
   - AI model artifacts exist in `AgriTech_Team/` (`coffee_model_adapted_v5.tflite`, `gatekeeper_leaf_filter.tflite`, `labels.txt`, `coffee_classifier_service.dart` — left untouched per constraints).
   - Next phase: bundle the TFLite assets and wire `coffee_classifier_service.dart` into `diagnosis_page.dart`, uploading the captured leaf image via multipart `POST /api/v1/diagnoses` (stored privately in `storage/app/private/diagnoses`).

4. **React Cart & Order Reviews Live Sync:**
   - `CartContext.jsx` still stores cart items in `localStorage`; next phase should optionally hydrate/sync authenticated buyer carts using the newly added `cartApi` and add review submission UI calling `productsApi.submitReview(productId, { order_detail_id, rating, comment })` on completed orders in `BuyerDashboard.jsx`.
