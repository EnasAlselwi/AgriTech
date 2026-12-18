# AgriTech — Group 1 Implementation Report: Critical Integration Fixes

**Date:** 2026-12-15
**Scope:** Group 1 ONLY — Critical Integration Fixes across Flutter (`AgriTech/`), Laravel (`agritech_backend/`), and React AgriMarket (`agritech-coffee-web/`).
**Primary Reference:** `docs/AGRITECH_POST_IMPLEMENTATION_VERIFICATION.md`
**Pre-Modification Backup Directory:** `C:\Users\PC\.gemini\antigravity\brain\8d28a10b-04bc-4d5f-8fe5-8226536f6130\scratch\group1_backup_20261214_235510` (all 13 modified source files backed up prior to editing).

---

## 1. Files Inspected

### 1.1 Verification & Contract Documentation
- `docs/AGRITECH_POST_IMPLEMENTATION_VERIFICATION.md`
- `docs/AGRITECH_IMPLEMENTATION_CHANGELOG.md`
- `agritech_backend/docs/AgriTech_API_v2.0.0.yaml`

### 1.2 Laravel Backend (`agritech_backend/`) — Inspected (Zero Production Files Modified)
- `routes/api.php`
- `app/Models/Product.php` (`QUANTITY_SCALE = 1000`, `MONEY_SCALE = 100`, fillable/columns verification)
- `app/Models/CartItem.php`
- `app/Models/ReservationOrder.php`
- `app/Models/OrderDetail.php`
- `app/Services/ExchangeRateService.php` (`RATE_SCALE = 10000`, `displayPrices()` keys: `original_currency`, `original_amount_minor`, `usd_minor`, `yer_minor`, `exchange_rate_usd_to_yer`)
- `app/Services/CartService.php`
- `app/Services/ReservationOrderService.php`
- `app/Http/Controllers/Api/ProductController.php`
- `app/Http/Controllers/Api/CartController.php`
- `app/Http/Controllers/Api/ReservationOrderController.php`
- `app/Http/Controllers/Api/ExchangeRateController.php`
- `app/Http/Requests/StoreProductRequest.php` & `app/Http/Requests/UpdateProductRequest.php`
- `app/Http/Requests/AddCartItemRequest.php` & `app/Http/Requests/UpdateCartItemRequest.php`
- `app/Http/Requests/CreateReservationOrderRequest.php`
- `app/Http/Resources/ProductResource.php`, `CartItemResource.php`, `ReservationOrderResource.php`, `OrderDetailResource.php`
- `database/migrations/` (verified `products` table has `processing_method` and `agricultural_region`, with NO `category` column or `crop_category_id` FK)

### 1.3 Flutter Mobile Application (`AgriTech/`)
- `lib/services/api/agritech_api_service.dart`
- `lib/features/home/presentation/pages/my_products_page.dart`
- `lib/models/agritech_models.dart`
- `test/auth_integration_test.dart`, `test/localization_and_reference_data_test.dart`, `test/widget_test.dart`

### 1.4 React AgriMarket (`agritech-coffee-web/`)
- `src/services/api.js`
- `src/context/SettingsContext.jsx`
- `src/context/CartContext.jsx`
- `src/components/modals/CartDrawer.jsx`
- `src/components/home/ProductCard.jsx`
- `src/components/modals/ProductModal.jsx`
- `src/components/home/Hero.jsx`
- `src/App.jsx`
- `src/pages/HomePage.jsx`
- `src/pages/StorePage.jsx`
- `src/pages/BuyerDashboard.jsx`
- `src/data/mockData.js`
- `package.json`

---

## 2. Root Cause of Each Bug

### Task A — Flutter Product Quantity Scaling Mismatch
- **Root Cause:** Laravel stores and validates `products.available_quantity` as a scaled integer using `Product::QUANTITY_SCALE = 1000` (e.g., `2.5 kg` → `2500`, `0.125 kg` → `125`), and React already divided/multiplied by `1000`. However:
  1. `AgriTech/lib/services/api/agritech_api_service.dart` sent `product.quantity.round()` directly as `available_quantity` without multiplying by `1000`, and read `available_quantity` directly back as a `double` without dividing by `1000`.
  2. `AgriTech/lib/features/home/presentation/pages/my_products_page.dart` truncated quantities with `.toInt()` in 3 display/edit places and configured the quantity `TextField` as `TextInputType.number` (integer-only keyboard), breaking fractional quantities like `2.5` or `0.125`.

### Task B — React Reservation Checkout & Cart Contract Mismatch
- **Root Cause:** React's API client, cart context, and `CartDrawer` did not align with Laravel's real cart-first reservation workflow:
  1. `ENDPOINTS.cart.checkout` pointed to a nonexistent `/cart/checkout` route.
  2. `cartApi` sent `requested_quantity` instead of the validated `quantity` field required by `AddCartItemRequest` and `UpdateCartItemRequest`.
  3. `CartContext.jsx` maintained a local-only cart without synchronizing authenticated live buyers with Laravel `GET/POST/PATCH/DELETE /api/v1/cart*`.
  4. `CartDrawer.jsx` and `App.jsx` posted `{ items, notes }` directly to `POST /api/v1/reservation-orders` without first syncing server cart items and without sending `reservation_expires_at` (`required|date|after:now` in `CreateReservationOrderRequest`) or `phone` when missing on the buyer profile.
  5. `formatApiOrder()` read nonexistent `order_details` and `total_amount` keys instead of Laravel's actual `reservation_order_id`, `details`, `display_totals`, `total_price`, `unit_price`, and `requested_quantity`.
  6. `CartDrawer.jsx` lacked a synchronous double-submit lock to prevent duplicate checkout requests.

### Task C — React Product Category Filtering vs. Actual Laravel Schema
- **Root Cause:** `products` in Laravel has NO `category` column and NO `crop_category_id` foreign key; it stores `processing_method` (e.g., `Natural`, `Washed`, `Honey`) and `agricultural_region`. Previously, `formatApiProduct()` defaulted missing categories to an invented `'roasted'` value, and live store filtering queried `crop_categories` reference IDs that do not exist on `Product` records, causing misleading filter results.

### Task D — Hardcoded `* 250` Exchange Rate & Incorrect `display_prices` Parsing
- **Root Cause:**
  1. `ProductCard.jsx`, `ProductModal.jsx`, and `CartDrawer.jsx` hardcoded `* 250` for USD-to-YER display instead of reading the live exchange rate from `GET /api/v1/settings/exchange-rate`.
  2. `formatApiProduct()` looked for `display_prices.usd` / `display_prices.yer` floats, whereas Laravel's `ExchangeRateService::displayPrices()` returns minor-unit integer fields `usd_minor` and `yer_minor` (scaled ×100) alongside `exchange_rate_usd_to_yer` (scaled ×10,000).
  3. `SettingsContext.jsx` did not fetch or cache the live exchange rate.

### Task E — Mock Data Leakage in Live Mode (`USE_MOCK_API === false`)
- **Root Cause:**
  1. `Hero.jsx` unconditionally rendered `mockProducts.slice(0, 4)` even when `USE_MOCK_API === false`.
  2. `CartDrawer.jsx` and `BuyerDashboard.jsx` performed fallback lookups against `mockProducts` in live mode.
  3. `HomePage.jsx`, `Hero.jsx`, and `StorePage.jsx` lacked clear loading, error, retry, and empty states for live approved product fetches.

---

## 3. Files Modified & Created

### 3.1 Modified Production Source Files (13 Files — All Backed Up Before Editing)
- **Flutter (`AgriTech/`):**
  1. `AgriTech/lib/services/api/agritech_api_service.dart`
  2. `AgriTech/lib/features/home/presentation/pages/my_products_page.dart`
- **React AgriMarket (`agritech-coffee-web/`):**
  3. `agritech-coffee-web/src/services/api.js`
  4. `agritech-coffee-web/src/context/SettingsContext.jsx`
  5. `agritech-coffee-web/src/context/CartContext.jsx`
  6. `agritech-coffee-web/src/components/modals/CartDrawer.jsx`
  7. `agritech-coffee-web/src/components/home/ProductCard.jsx`
  8. `agritech-coffee-web/src/components/modals/ProductModal.jsx`
  9. `agritech-coffee-web/src/components/home/Hero.jsx`
  10. `agritech-coffee-web/src/App.jsx`
  11. `agritech-coffee-web/src/pages/HomePage.jsx`
  12. `agritech-coffee-web/src/pages/StorePage.jsx`
  13. `agritech-coffee-web/src/pages/BuyerDashboard.jsx`
- **Laravel (`agritech_backend/`):** Zero production source files, migrations, or database records modified.

### 3.2 Created Test Files (3 Files)
1. `AgriTech/test/product_quantity_scaling_test.dart`
2. `agritech-coffee-web/tests/group1-api-contract.test.mjs`
3. `agritech_backend/tests/Feature/Group1IntegrationScenariosTest.php`

### 3.3 Documentation Updated/Created
1. `docs/AGRITECH_GROUP_1_IMPLEMENTATION_REPORT.md` (this report)
2. `docs/AGRITECH_IMPLEMENTATION_CHANGELOG.md` (Group 1 section appended)

---

## 4. Exact Changes Implemented

### 4.1 Task A — Flutter Quantity Scaling (`AgriTech/`)
- **`agritech_api_service.dart`:**
  - Added `static const int quantityScale = 1000`.
  - Added `toScaledQuantity(double? quantity)` (clamps `null`, `NaN`, `Infinity`, and negative values safely to `0`, rounds `(quantity * 1000)` to integer).
  - Added `fromScaledQuantity(dynamic raw)` (parses `num`/`String`, guards `null`/invalid/negative, divides by `1000.0`).
  - Added `formatQuantity(double? quantity)` (strips trailing zeros cleanly: `1.0` → `"1"`, `2.5` → `"2.5"`, `0.125` → `"0.125"`, `0.0` → `"0"`).
  - Updated `_productPayload` to send `'available_quantity': toScaledQuantity(product.quantity)`.
  - Updated `_mapFarmerProduct` to decode `quantity: fromScaledQuantity(json['available_quantity'])`.
  - Updated `_mapAdminProduct` to display `'${formatQuantity(fromScaledQuantity(json['available_quantity']))} $unit'`.
- **`my_products_page.dart`:**
  - Replaced all 3 `.toInt()` quantity truncations with `AgriTechApiService.formatQuantity(...)`.
  - Updated quantity `TextField` keyboard type to `const TextInputType.numberWithOptions(decimal: true)` and added safe non-negative numeric parsing/validation.

### 4.2 Task B — React Cart Sync & Reservation Checkout (`agritech-coffee-web/`)
- **`src/services/api.js`:**
  - Removed nonexistent `ENDPOINTS.cart.checkout` (`/cart/checkout`).
  - Added `ENDPOINTS.cart.clear` (`/cart/items`), `ENDPOINTS.orders.createFromCart` (`/reservation-orders`), and `ENDPOINTS.settings.exchangeRate` (`/settings/exchange-rate`).
  - Fixed `cartApi.addItem` and `cartApi.updateItem` to send `{ product_id, quantity: toScaledQuantity(qty) }` and `{ quantity: toScaledQuantity(qty) }` matching `AddCartItemRequest` and `UpdateCartItemRequest`.
  - Added `formatApiCartItem()` to map Laravel `CartItemResource` (`cart_item_id`, `quantity / 1000`, `line_total_minor / 100`, `display_line_totals`).
  - Fixed `ordersApi.createFromCart()` to submit `{ reservation_expires_at, description?, phone? }` to `POST /api/v1/reservation-orders`.
  - Fixed `formatApiOrder()` to map `reservation_order_id`, `order_status`, `details` (`unit_price / 100`, `requested_quantity / 1000`), `display_totals` (`usd_minor / 100`, `yer_minor / 100`), and snapshotted `exchange_rate_usd_to_yer / 10000`.
- **`src/context/CartContext.jsx`:**
  - In live mode (`!USE_MOCK_API`) for authenticated buyers, loads server cart via `GET /api/v1/cart`, persists add/update/remove/clear mutations directly against Laravel `/cart/items*`, restores server cart across page reloads, and merges guest draft items into the server cart upon sign-in.
  - Computes `totalPriceUsd` and `totalPriceYer` using server `display_line_totals` or live `SettingsContext` exchange rate (never `* 250`).
- **`src/components/modals/CartDrawer.jsx` & `src/App.jsx`:**
  - Added `checkoutLockRef` synchronous guard to block duplicate clicks/submissions while checkout is in flight.
  - Refreshes latest server-side cart (`refreshCart()`) before calling `ordersApi.createFromCart(...)`.
  - Prompts for buyer `phone` if missing on `user.phone`, displays backend validation errors cleanly, and renders the confirmed server reservation summary (`ORD-<id>`, status, items, USD/YER totals).
  - Updated single-item reservation handler in `App.jsx` to go through `cartApi.addItem` + `ordersApi.createFromCart` rather than posting `{ items }` directly.

### 4.3 Task C — Honest Product Classification Filtering (`agritech-coffee-web/`)
- **`src/services/api.js`:**
  - Added `normalizeClassificationKey()` and stopped inventing `'roasted'` in `formatApiProduct()`. Products now expose their real backend `processing_method` (or `null`/uncategorized if absent) and `agricultural_region`.
- **`src/App.jsx` & `src/pages/StorePage.jsx`:**
  - In live mode, store filter tabs are derived exclusively from the distinct `processing_method` values actually present on approved products returned by Laravel (`GET /api/v1/products`), plus `"All"`.
  - If an unsupported `?category=...` query parameter is requested in live mode, `StorePage.jsx` displays an explicit unsupported-category empty state explaining the current backend classification scope rather than silently returning unrelated items.

### 4.4 Task D — Dynamic Exchange Rate & `display_prices` (`agritech-coffee-web/`)
- **`src/services/api.js`:**
  - Added `MONEY_SCALE = 100`, `EXCHANGE_RATE_SCALE = 10000`, `parseDisplayPrices()`, and `settingsApi.getExchangeRate()`.
  - `parseDisplayPrices()` decodes Laravel's `usd_minor / 100`, `yer_minor / 100`, `original_amount_minor / 100`, and `exchange_rate_usd_to_yer / 10000`.
- **`src/context/SettingsContext.jsx`:**
  - Fetches `GET /api/v1/settings/exchange-rate` once on startup in live mode (`exchangeRateStatus`: `'loading' | 'ready' | 'unavailable'`), exposing `exchangeRate`, `exchangeRateEffectiveAt`, `refreshExchangeRate`, `convertUsdToYer`, and `convertYerToUsd`. Never falls back to hardcoded `250`.
- **`src/components/home/ProductCard.jsx`, `src/components/modals/ProductModal.jsx`, `src/components/modals/CartDrawer.jsx`:**
  - Removed every `* 250` calculation.
  - Displays original product currency (`USD` or `YER`) and secondary currency using server `display_prices` first, falling back to live `SettingsContext` conversion, and gracefully showing a loading/unavailable indicator if the rate is temporarily unavailable.

### 4.5 Task E — Live Mode Mock Isolation (`agritech-coffee-web/`)
- **`src/components/home/Hero.jsx`:** In live mode (`!USE_MOCK_API`), renders strictly from the `products` prop (zero `mockProducts` usage) with loading skeleton, error/retry, and empty states. Retains `mockProducts` only when `USE_MOCK_API === true`.
- **`src/App.jsx`, `src/pages/HomePage.jsx`, `src/pages/StorePage.jsx`, `src/pages/BuyerDashboard.jsx`, `src/components/modals/CartDrawer.jsx`:**
  - Added `productsLoading`, `productsError`, and `loadLiveProducts` retry support.
  - Guarded all remaining `mockProducts` lookups strictly behind `USE_MOCK_API` so zero mock products can render or leak in live mode.
  - Updated `BuyerDashboard.jsx` order price formatting to honor actual `USD`/`YER` currency and `display_totals` instead of hardcoding `$`.

---

## 5. API Endpoints Used

| Feature | Method | Endpoint | Auth | Notes |
|---|---|---|---|---|
| Public approved products | `GET` | `/api/v1/products` | Public | Returns approved products with scaled `available_quantity` (×1000), `price` (×100), `display_prices`, `processing_method` |
| Farmer create product | `POST` | `/api/v1/farms/{farm}/products` | Sanctum (`farmer`) | Sends `available_quantity` scaled ×1000 |
| Farmer update product | `PATCH` | `/api/v1/products/{product}` | Sanctum (`farmer`) | Sends `available_quantity` scaled ×1000 |
| Admin list products | `GET` | `/api/v1/admin/products` | Sanctum (`admin`) | Decodes `available_quantity` ÷1000 for display |
| Live exchange rate | `GET` | `/api/v1/settings/exchange-rate` | Public | Returns `exchange_rate_usd_to_yer` (scale `10000`) and `effective_at` |
| Load buyer cart | `GET` | `/api/v1/cart` | Sanctum (`buyer`) | Returns server cart items + `display_line_totals` |
| Add cart item | `POST` | `/api/v1/cart/items` | Sanctum (`buyer`) | Sends `{ product_id, quantity }` (scaled ×1000) |
| Update cart item | `PATCH` | `/api/v1/cart/items/{cartItem}` | Sanctum (`buyer`) | Sends `{ quantity }` (scaled ×1000) |
| Remove cart item | `DELETE` | `/api/v1/cart/items/{cartItem}` | Sanctum (`buyer`) | Removes single server cart item |
| Clear buyer cart | `DELETE` | `/api/v1/cart/items` | Sanctum (`buyer`) | Clears all server cart items |
| Create reservation from cart | `POST` | `/api/v1/reservation-orders` | Sanctum (`buyer`) | Consumes server `cart_items`, clears cart transactionally |
| List buyer reservations | `GET` | `/api/v1/reservation-orders` | Sanctum (`buyer`) | Returns `reservation_order_id`, `details`, `display_totals` |

*(Removed nonexistent endpoint: `POST /api/v1/cart/checkout`.)*

---

## 6. Verified Request & Response Structures

### 6.1 Product Create / Update (`POST /api/v1/farms/{farm}/products`, `PATCH /api/v1/products/{product}`)
- **Request:**
  ```json
  {
    "name": "Harazi Specialty Coffee",
    "price": 2200,
    "currency": "USD",
    "available_quantity": 2500,
    "unit_of_measure": "kg",
    "processing_method": "Natural",
    "description": "..."
  }
  ```
- **Response (`data`):**
  ```json
  {
    "product_id": 42,
    "name": "Harazi Specialty Coffee",
    "price": 2200,
    "currency": "USD",
    "available_quantity": 2500,
    "unit_of_measure": "kg",
    "processing_method": "Natural",
    "display_prices": {
      "original_currency": "USD",
      "original_amount_minor": 2200,
      "usd_minor": 2200,
      "yer_minor": 1166000,
      "exchange_rate_usd_to_yer": 5300000
    }
  }
  ```

### 6.2 Exchange Rate (`GET /api/v1/settings/exchange-rate`)
- **Response:**
  ```json
  {
    "success": true,
    "data": {
      "exchange_rate_usd_to_yer": 5300000,
      "scale": 10000,
      "effective_at": "2026-12-15T00:00:00+00:00"
    }
  }
  ```
  *(Client rate = `exchange_rate_usd_to_yer / scale` = `530.0` YER per 1 USD.)*

### 6.3 Cart Item Add / Update (`POST /api/v1/cart/items`, `PATCH /api/v1/cart/items/{id}`)
- **Request (`POST`):** `{ "product_id": 42, "quantity": 2500 }`
- **Request (`PATCH`):** `{ "quantity": 1500 }`
- **Response (`GET /api/v1/cart` → `data.items[]`):**
  ```json
  {
    "cart_item_id": 10,
    "product_id": 42,
    "quantity": 1500,
    "line_total_minor": 3300,
    "display_line_totals": {
      "original_currency": "USD",
      "original_amount_minor": 3300,
      "usd_minor": 3300,
      "yer_minor": 1749000,
      "exchange_rate_usd_to_yer": 5300000
    },
    "product": { "...": "..." }
  }
  ```

### 6.4 Reservation Order Checkout (`POST /api/v1/reservation-orders`)
- **Request:**
  ```json
  {
    "reservation_expires_at": "2026-12-18T12:00:00.000Z",
    "description": "Optional buyer note",
    "phone": "+967771234567"
  }
  ```
  *(`phone` is required by Laravel only when the authenticated buyer has no phone number saved on their user profile.)*
- **Response (`201 Created` → `data`):**
  ```json
  {
    "reservation_order_id": 15,
    "order_status": "Pending",
    "total_price": 3300,
    "currency": "USD",
    "exchange_rate_usd_to_yer": 5300000,
    "reservation_expires_at": "2026-12-18T12:00:00+00:00",
    "display_totals": {
      "original_currency": "USD",
      "original_amount_minor": 3300,
      "usd_minor": 3300,
      "yer_minor": 1749000,
      "exchange_rate_usd_to_yer": 5300000
    },
    "details": [
      {
        "order_detail_id": 21,
        "product_id": 42,
        "requested_quantity": 1500,
        "unit_price": 2200,
        "currency": "USD"
      }
    ]
  }
  ```
- **Immediate Duplicate Checkout Response:** `422 Unprocessable Entity` (`Cart is empty.`), because Laravel clears `cart_items` inside the checkout DB transaction.

---

## 7. Tests Executed and Verified Results

| Suite / Check | Command Executed | Result | Details |
|---|---|---|---|
| **Laravel PHPUnit** | `php artisan test` (in `agritech_backend/`) | **PASS** | **60 passed, 0 failed (656 assertions, 32.2s)** — includes all 4 cross-app integration scenarios in `tests/Feature/Group1IntegrationScenariosTest.php` (`2.5 -> 2500` quantity scaling, dynamic exchange rate `6000000`, approved catalog `processing_method`, full cart sync + reservation checkout + duplicate `422` prevention). |
| **SQLite Database Integrity** | `PRAGMA integrity_check` & `PRAGMA foreign_key_check` | **PASS** | `INTEGRITY=ok`, `FK_VIOLATIONS=0`. Database untouched by destructive migrations. |
| **Flutter Static Analysis** | `flutter analyze` (in `AgriTech/`) | **PASS** | `No issues found! (ran in 2.6s)` (`ANALYZE_EXIT=0`). |
| **Flutter Unit & Widget Tests** | `flutter test --reporter compact` (in `AgriTech/`) | **PASS** | **32 passed, 0 failed** (`TEST_EXIT=0`) — includes `test/product_quantity_scaling_test.dart` (`1 <-> 1000`, `2.5 <-> 2500`, `0.125 <-> 125`, null/zero/negative/NaN/Infinity guards, `formatQuantity`, and mocked HTTP round-trips for create/update/admin list). |
| **React Node Contract Tests** | `node --test tests/group1-api-contract.test.mjs` (in `agritech-coffee-web/`) | **PASS** | **5 passed, 0 failed (128.8ms)** — verifies `QUANTITY_SCALE = 1000`, dead `/cart/checkout` removal, `formatApiCartItem`, `formatApiOrder` (`details` & `display_totals`), `formatApiProduct` (`display_prices` `usd_minor`/`yer_minor` & no invented `'roasted'`), and source assertions for zero `* 250` and zero live `mockProducts` in `Hero.jsx`. |
| **React JS Syntax Check** | `node --check src/services/api.js` | **PASS** | Exit code `0`. |
| **React Static Pattern Scan** | PowerShell `Select-String` across `agritech-coffee-web/src` | **PASS** | Zero `* 250` / `250 *` matches; zero `/cart/checkout` matches; every `mockProducts` reference strictly gated behind `USE_MOCK_API`. |
| **React ESLint/Oxlint** | `npm.cmd run lint` (in `agritech-coffee-web/`) | **UNVERIFIED / BLOCKED** | Exited with code `1` (`'oxlint' is not recognized`) because `npm.cmd ci --no-audit --no-fund` failed after 13m43s with `ECONNRESET` against `https://registry.npmjs.org`, leaving `node_modules/.bin` incomplete. |
| **React Production Build** | `npm.cmd run build` (in `agritech-coffee-web/`) | **UNVERIFIED / BLOCKED** | Exited with code `1` (`'vite' is not recognized`) for the same `npm.cmd ci` `ECONNRESET` network failure. `package-lock.json` was preserved untouched. |

---

## 8. Remaining Limitations

1. **React `lint` and `build` Unverified Locally:** `agritech-coffee-web` requires a clean `npm ci` against a stable connection to `https://registry.npmjs.org` (or an offline npm cache) before `npm run lint` and `npm run build` can be executed and verified.
2. **Backend Product Category Schema:** Laravel's `products` table currently has no `crop_category_id` foreign key or `category` column. Live React filtering therefore reflects `processing_method` values honestly rather than `crop_categories` IDs.
3. **React Mock Mode Default Flag:** `src/services/api.js` keeps `USE_MOCK_API = import.meta.env.VITE_USE_MOCK_API !== 'false'` to preserve existing local preview behavior; deploying or running against live Laravel requires setting `VITE_USE_MOCK_API=false` in `agritech-coffee-web/.env`.
4. **Live Browser E2E Verification:** Full browser click-through against a running Vite + Laravel instance was not executed because `vite` could not be installed during the `ECONNRESET` registry failure; all Laravel backend flows were verified via PHPUnit HTTP feature tests and React contract parsing via Node tests.

---

## 9. Issues Requiring Separate Implementation Phases (Out of Scope for Group 1)

The following items from `docs/AGRITECH_POST_IMPLEMENTATION_VERIFICATION.md` were intentionally NOT touched in Group 1 and belong to subsequent groups:
- **Group 2 — Remaining Localization & RTL/LTR Polish:** Completing translation of remaining hardcoded strings across secondary Flutter screens and React pages.
- **Group 3 — Flutter Offline SQLite Integration:** Wiring `AppDatabase` (`cached_entities`, `sync_queue`, retry/backoff) into active farmer workflows (farms, fields, products, diagnoses).
- **Group 4 — Optional Product Category Schema Evolution (if approved):** Adding an explicit `crop_category_id` FK migration on `products` if business requirements later mandate filtering products by `crop_categories` rather than `processing_method`.
- **Group 5 — External Provider Setup & Live Device Auth Verification:** Completing Meta Developer Console credentials (`facebook_app_id`, `facebook_client_token`), enabling Facebook SDK auto-init, and running live Google/Facebook sign-in tests on a physical Android device.
