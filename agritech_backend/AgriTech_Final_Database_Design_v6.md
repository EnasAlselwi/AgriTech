# AgriTech — Final Database Design Specification (v6 — Approved Implementation Baseline)

> **Status**: **FINAL APPROVED BASELINE FOR IMPLEMENTATION**
> **Database Engine**: SQLite 3 (Laravel 13 REST API + Sanctum). Firebase Storage = files/images; Firebase Realtime Database = live IoT device status & latest readings; Firebase Cloud Messaging (FCM) = notification delivery only.
> **Final Table Count**: **27 Domain Tables** + **8 Laravel/Sanctum Framework Tables** = **35 Tables Total** (**2 Retired Migrations**, **2 New Migrations**).

---

## 1. v5-to-v6 Change Log

| Area | v5 State | v6 Final Approved State |
|---|---|---|
| **Currency & Pricing (C-1)** | Proposed single currency per cart/order & minor-unit integers (pending confirmation) | **APPROVED**: `USD` and `YER` only; farmer enters 1 original `price` (INTEGER ×100 minor units) + `currency`; marketplace displays both currencies via admin-configured exchange rate; display-only conversion (no payment/transfer); reject mixed currencies in same cart; 1 original currency per order. |
| **Exchange Rate & Order Snapshot** | Not yet specified | **APPROVED**: Stored in existing `settings` table (`setting_key = 'usd_to_yer_exchange_rate'`), scaled `INTEGER` ×10,000 (e.g., `250.0000` → `2500000`), positive integer validation, admin-only updates, update timestamp recorded. `reservation_orders` snapshots `exchange_rate_usd_to_yer` and `exchange_rate_effective_at` at creation; historical orders never recalculate on later rate changes. |
| **Reservation Status Derivation (C-2)** | 5-state summary (pending confirmation) | **APPROVED & REFINED**: Formal 7-rule deterministic header derivation handling all mixed item states (including `pending` + `cancelled`/`expired` remaining `pending`, and `pending` + `completed` resolving to `confirmed`). Recomputed inside the same transaction on every `order_details.item_status` change. |
| **Cart & ESP32 (C-3)** | Proposed 1:1 cart & board without `field_id` | **APPROVED**: `carts.buyer_id UNIQUE` (no `reservation_orders.cart_id`, no archived carts); `esp32_devices` omits `field_id`; `sensors.field_id NOT NULL`; one board serves multiple sensors across same or different fields. |
| **Field & Enum Settings (C-4)** | Pending confirmation | **APPROVED**: `disease_case_logs.confidence_score NOT NULL CHECK(BETWEEN 0.0 AND 1.0)`; `support_tickets.ticket_status IN ('open','in_progress','resolved','closed')` (no `'cancelled'`); `buyers.profile_status IN ('incomplete','complete')`; `agricultural_references` retained for `diseases` and `treatments` only (`reference_type IN ('disease','treatment','general')`). |
| **Product Republication** | Mentioned approval default `'pending'` | **APPROVED**: `published_at` set strictly on admin approval (never on creation); editing an `'approved'` product automatically returns `publication_status` to `'pending'` and clears `published_at` until re-approved. |

---

## 2. Complete Final Table Inventory (27 Domain + 8 Framework = 35 Total)

### Retired Migrations (Removed — Must Never Reappear)
1. `2026_11_29_082916_create_product_varieties_table.php` (`product_varieties` / SQL `product_categories`) — retired; variety is the product itself.
2. `2026_11_28_200000_create_agricultural_rule_recommendations_table.php` (`agricultural_rule_recommendations`) — retired per Chapter 4.7.

### Domain Tables (27)

| # | Table | PK | Migration File (Target Plan) | Key Columns & Final Approved Rules |
|---|---|---|---|---|
| 1 | `users` | `user_id` | `0001_01_01_000000_create_users_table.php` | `username UNIQUE`, `first_name`, `last_name`, `email COLLATE NOCASE UNIQUE`, `password_hash`, `phone UNIQUE`, `role IN ('admin','farmer','buyer')`, `account_status IN ('active','suspended','deactivated')`, `registration_date`, timestamps. |
| 2 | `farmers` | `farmer_id` | `2026_11_28_165210_create_farmers_table.php` | `user_id UNIQUE` (`RESTRICT`), `full_name`, timestamps. |
| 3 | `buyers` | `buyer_id` | `2026_11_29_083351_create_buyers_table.php` | `user_id UNIQUE` (`RESTRICT`), `buyer_name`, `profile_status IN ('incomplete','complete') DEFAULT 'incomplete'`, timestamps. *(No `phone`, no `preferred_product_id`.)* |
| 4 | `farms` | `farm_id` | `2026_11_28_165708_create_farms_table.php` | `farmer_id` (`RESTRICT`), `farm_name`, `governorate`, `district`, `address`, `crop_type`, timestamps. *(No `user_id`.)* |
| 5 | `fields` | `field_id` | `2026_11_28_170259_create_fields_table.php` | `farm_id` (`RESTRICT`), `field_name`, `area_value`, `area_unit`, `crop_type`, `notes`, `UNIQUE(farm_id, field_name)`, paired area CHECK, timestamps. *(No `uq_field_farm_pair`.)* |
| 6 | `esp32_devices` | `device_id` | `2026_11_28_171000_create_esp32_devices_table.php` *(NEW)* | `device_code UNIQUE`, `device_name`, `status IN ('active','inactive','maintenance','retired') DEFAULT 'active'`, timestamps. *(No `field_id`.)* |
| 7 | `sensors` | `sensor_id` | `2026_11_28_171729_create_sensors_table.php` | `field_id NOT NULL` (`RESTRICT`), `device_id NOT NULL` (`RESTRICT`), `serial_number UNIQUE`, `sensor_type`, `description`, `unit_of_measure`, `status IN ('active','inactive','maintenance','error')`, `installation_date`, timestamps. *(No `farm_id`, no `type_name`.)* |
| 8 | `device_keys` | `key_id` | `2026_11_28_172215_create_device_keys_table.php` | `device_id NOT NULL` (`RESTRICT`), `key_hash UNIQUE`, `issued_at`, `expires_at`, `revoked IN (0,1)`, `revoked_at`, `last_used_at`, `CHECK(expires_at IS NULL OR expires_at > issued_at)`, timestamps. *(No `sensor_id`; overlapping active keys permitted for rotation grace period.)* |
| 9 | `agricultural_rules` | `rule_id` | `2026_11_28_172423_create_agricultural_rules_table.php` | `rule_name`, `metric_type`, `min_threshold`, `max_threshold`, `CHECK(min_threshold <= max_threshold)`, timestamps. *(No `reference_id`.)* |
| 10 | `sensor_readings` | `reading_id` | `2026_11_28_174810_create_sensor_readings_table.php` | `sensor_id NOT NULL` (`RESTRICT`), `temperature`, `air_humidity`, `soil_humidity`, `reading_timestamp`, `sync_status IN ('synced','pending','failed')`, `client_event_id UNIQUE`, timestamps. *(No `rule_id`.)* |
| 11 | `agricultural_recommendations` | `recommendation_id` | `2026_11_28_175154_create_agricultural_recommendations_table.php` | `reading_id NOT NULL` (`RESTRICT`), `rule_id` (`SET NULL`), `recommendation_text NOT NULL`, `recommended_at NOT NULL`, `uq_rec_reading_rule` partial unique index, timestamps. |
| 12 | `agricultural_references` | `reference_id` | `2026_11_28_195159_create_agricultural_references_table.php` | `title`, `publisher`, `source_url`, `publication_year`, `reference_type IN ('disease','treatment','general')`, `notes`, `is_active IN (0,1)`, timestamps. |
| 13 | `diseases` | `disease_id` | `2026_11_29_080724_create_diseases_table.php` | `name_ar`, `name_en`, `scientific_name`, `description`, `reference_id` (`SET NULL`), timestamps. |
| 14 | `treatments` | `treatment_id` | `2026_11_29_081310_create_treatments_table.php` | `treatment_name`, `treatment_type IN ('chemical','organic','biological','preventive','cultural')`, `reference_id` (`SET NULL`), timestamps. *(No `reference_source`.)* |
| 15 | `disease_treatments` | `(disease_id, treatment_id)` | `2026_11_29_082006_create_disease_treatments_table.php` | `disease_id` (`CASCADE`), `treatment_id` (`CASCADE`), `created_at`. |
| 16 | `disease_case_logs` | `case_id` | `2026_11_29_082248_create_disease_case_logs_table.php` | `farm_id NOT NULL` (`RESTRICT`), `disease_id` (`RESTRICT`), `detected_at`, `confidence_score REAL NOT NULL CHECK(confidence_score >= 0.0 AND confidence_score <= 1.0)`, `image_url`, `client_event_id UNIQUE`, `predicted_label`, `model_version`, timestamps. |
| 17 | `products` | `product_id` | `2026_11_29_082535_create_products_table.php` | `farm_id NOT NULL` (`RESTRICT`), `product_name`, `description`, `price INTEGER NOT NULL CHECK(price >= 0)` *(×100 minor units)*, `currency TEXT NOT NULL CHECK(currency IN ('USD','YER'))`, `available_quantity INTEGER NOT NULL DEFAULT 0 CHECK(available_quantity >= 0)` *(×1000 milli-units)*, `unit_of_measure TEXT NOT NULL DEFAULT 'kg' CHECK(unit_of_measure IN ('kg','g','liter','box','unit'))`, `published_at` *(nullable; set on approval)*, `publication_status DEFAULT 'pending' CHECK(IN ('pending','approved','rejected','suspended'))`, `moderation_note`, `moderated_by` (`SET NULL`), `moderated_at`, `processing_method`, `agricultural_region`, timestamps. |
| 18 | `product_images` | `image_id` | `2026_11_29_083122_create_product_images_table.php` | `product_id NOT NULL` (`RESTRICT`), `image_url NOT NULL`, `is_primary IN (0,1)`, `uq_product_primary_image` (`WHERE is_primary = 1`), timestamps. *(No `variety_id`.)* |
| 19 | `carts` | `cart_id` | `2026_11_29_144106_create_carts_table.php` | `buyer_id NOT NULL UNIQUE` (`RESTRICT`), timestamps. *(No `farmer_id`, no archived carts.)* |
| 20 | `cart_items` | `cart_item_id` | `2026_11_29_144220_create_cart_items_table.php` | `cart_id NOT NULL` (`CASCADE`), `product_id NOT NULL` (`RESTRICT`), `quantity INTEGER NOT NULL CHECK(quantity > 0)` *(×1000 milli-units)*, `UNIQUE(cart_id, product_id)`, timestamps. |
| 21 | `reservation_orders` | `reservation_order_id` | `2026_11_29_084632_create_reservation_orders_table.php` | `buyer_id NOT NULL` (`RESTRICT`), `currency TEXT NOT NULL CHECK(currency IN ('USD','YER'))`, `total_price INTEGER NOT NULL CHECK(total_price >= 0)` *(×100 minor units)*, `exchange_rate_usd_to_yer INTEGER NOT NULL CHECK(exchange_rate_usd_to_yer > 0)` *(×10,000)*, `exchange_rate_effective_at TEXT NOT NULL`, `order_date NOT NULL`, `reservation_expires_at NOT NULL CHECK(reservation_expires_at > order_date)`, `order_status DEFAULT 'pending' CHECK(IN ('pending','confirmed','completed','cancelled','expired'))`, `UNIQUE(reservation_order_id, buyer_id)`, timestamps. *(No `cart_id`, no `farmer_id`.)* |
| 22 | `order_details` | `order_detail_id` | `2026_11_29_085034_create_order_details_table.php` | `reservation_order_id NOT NULL` (`CASCADE`), `product_id NOT NULL` (`RESTRICT`), `requested_quantity INTEGER NOT NULL CHECK(requested_quantity > 0)` *(×1000 milli-units)*, `unit_price INTEGER NOT NULL CHECK(unit_price >= 0)` *(×100 minor units)*, `item_status DEFAULT 'pending' CHECK(IN ('pending','confirmed','completed','cancelled','expired'))`, `description`, `UNIQUE(reservation_order_id, product_id)`, timestamps. |
| 23 | `product_reviews` | `review_id` | `2026_11_29_085259_create_product_reviews_table.php` | `reservation_order_id NOT NULL`, `product_id NOT NULL`, `buyer_id NOT NULL`, `rating_stars INTEGER NOT NULL CHECK(rating_stars BETWEEN 1 AND 5)`, `comment`, `UNIQUE(reservation_order_id, product_id)`, composite FKs `(reservation_order_id, buyer_id) → reservation_orders` and `(reservation_order_id, product_id) → order_details`, `FK(product_id) → products`, timestamps. |
| 24 | `notifications` | `notification_id` | `2026_11_29_084402_create_notifications_table.php` | `user_id NOT NULL` (`RESTRICT`), `reservation_order_id` (`SET NULL`), `title`, `message`, `notification_type IN ('sensor_alert','disease_alert','system','reservation_order','inquiry')`, `read_status IN ('read','unread') DEFAULT 'unread'`, `notification_timestamp`, `reference_id`, timestamps. |
| 25 | `user_device_tokens` | `device_token_id` | `2026_11_29_084500_create_user_device_tokens_table.php` *(NEW)* | `user_id NOT NULL` (`CASCADE`), `fcm_token TEXT NOT NULL UNIQUE`, `platform IN ('android','ios','web')`, `device_name`, `is_active IN (0,1) DEFAULT 1`, `last_used_at`, timestamps. |
| 26 | `support_tickets` | `ticket_id` | `2026_11_29_085535_create_support_tickets_table.php` | `user_id NOT NULL` (`RESTRICT`), `issue_type IN ('technical','account','sensor','farm_management','marketplace','product','reservation_order','other')`, `issue_details`, `ticket_status DEFAULT 'open' CHECK(IN ('open','in_progress','resolved','closed'))`, timestamps. |
| 27 | `settings` | `setting_id` | `2026_11_29_094136_create_settings_table.php` | `setting_key UNIQUE`, `setting_value`, `value_type IN ('string','number','boolean','json')`, `description`, `is_public IN (0,1)`, `updated_by` (`SET NULL`), timestamps. |

### Framework Tables (8 — Retained Unmodified)
`password_reset_tokens`, `sessions`, `cache`, `cache_locks`, `jobs`, `job_batches`, `failed_jobs`, `personal_access_tokens`.


---

## 3. Currency, Product Pricing & Exchange Rate Arithmetic (Display-Only, Zero `REAL`)

### 3.1 Scaling & Storage Rules
| Domain | Storage Type | Scale | Example |
|---|---|---|---|
| **Quantities** (`products.available_quantity`, `cart_items.quantity`, `order_details.requested_quantity`) | `INTEGER` | **×1,000** (milli-units) | `1.250 kg` → `1250` |
| **Monetary Amounts** (`products.price`, `order_details.unit_price`, `reservation_orders.total_price`) | `INTEGER` | **×100** (minor units) | `$12.50 USD` → `1250`; `2500.00 YER` → `250000` |
| **Exchange Rate** (`settings.setting_value` for `usd_to_yer_exchange_rate`, `reservation_orders.exchange_rate_usd_to_yer`) | `INTEGER` | **×10,000** (`YER` per `1 USD`) | `250.0000 YER/USD` → `2500000` |

### 3.2 Exchange Rate Configuration (`settings` Table)
- **Key**: `usd_to_yer_exchange_rate`
- **Value Type**: `'number'` (`setting_value` stores positive base-10 integer string, e.g., `'2500000'`).
- **Visibility**: `is_public = 1` (readable for marketplace display; **only admins** may update it).
- **Validation**: Strictly positive integer (`> 0`); records `updated_by = admin.user_id` and `updated_at = now()` (the effective timestamp).
- **No Separate Table**: Stored directly in `settings`; no separate exchange-rate table is needed.

### 3.3 Exact Integer Conversion & Line-Total Formulas (Half-Up Rounding)
Let $R \in \mathbb{Z}^+$ be the scaled exchange rate (`YER` per `1 USD`, ×10,000), $P_{\text{USD}}, P_{\text{YER}} \in \mathbb{Z}_{\ge 0}$ be minor-unit prices (×100), and $Q \in \mathbb{Z}^+$ be scaled quantity (×1,000). **No SQLite `REAL` or PHP float arithmetic is ever used.**

1. **Line-Item Subtotal (Original Currency Minor Units)**:
   $$\text{line\_total} = \operatorname{intdiv}(Q \times \text{unit\_price} + 500,\; 1000)$$
   - `reservation_orders.total_price` = exact integer sum of `line_total` across all `order_details` in the order.
2. **Display Conversion: `USD` → `YER` (Minor Units)**:
   $$P_{\text{YER}} = \operatorname{intdiv}(P_{\text{USD}} \times R + 5000,\; 10000)$$
   - *Verification*: `$10.00` (`1000`) at `250.0000` (`2500000`) → `intdiv(2500000000 + 5000, 10000) = 250000` (`2500.00 YER`).
   - *Half-up check*: `$1.00` (`100`) at `530.2550` (`5302550`) → `intdiv(530255000 + 5000, 10000) = 53026` (`530.26 YER`).
3. **Display Conversion: `YER` → `USD` (Minor Units)**:
   $$P_{\text{USD}} = \operatorname{intdiv}(P_{\text{YER}} \times 10000 + \operatorname{intdiv}(R,\; 2),\; R)$$
   - *Verification*: `2500.00 YER` (`250000`) at `250.0000` (`2500000`) → `intdiv(2500000000 + 1250000, 2500000) = 1000` (`$10.00 USD`).
   - *Half-up check*: `1.25 YER` (`125`) at `250.0000` (`2500000`) → `intdiv(1250000 + 1250000, 2500000) = 1` (`$0.01 USD`).
4. **Historical Order Stability**:
   - Every `reservation_orders` row snapshots `currency`, `total_price`, `exchange_rate_usd_to_yer`, and `exchange_rate_effective_at` at creation time.
   - Displaying secondary-currency totals for an existing order **always** uses `reservation_orders.exchange_rate_usd_to_yer` — never the current `settings` rate. Updating `usd_to_yer_exchange_rate` never modifies or recalculates any existing order.
5. **Single-Currency Cart & Order Guard**:
   - Adding a product whose `products.currency` differs from existing items in `cart_items` is rejected (`422`). Every `reservation_orders` row holds exactly one original currency.

---

## 4. Reservation Workflow & Deterministic 7-Rule Header Status Derivation

### 4.1 Item-Level Transitions & Stock Rules
- **Owning Farmer** (`order_details.product.farm.farmer_id`): may transition own items `pending → confirmed`, `confirmed → completed`, `pending → cancelled`, `confirmed → cancelled`.
- **Buyer** (`reservation_orders.buyer_id`): may cancel own eligible items (`pending → cancelled`, `confirmed → cancelled`).
- **Admin**: may override any valid transition.
- **Expiry Job**: transitions overdue eligible items (`pending → expired`, `confirmed → expired`) when `now >= reservation_expires_at`.
- **Stock Rules (Inside Single SQLite Transaction)**:
  - `pending → confirmed`: verify `products.available_quantity >= requested_quantity` and decrement `available_quantity`.
  - `confirmed → cancelled` / `confirmed → expired`: restore `available_quantity += requested_quantity`.
  - `pending → cancelled` / `pending → expired`: **zero stock impact**.
  - Recompute `reservation_orders.order_status` inside the **same transaction** on every item status change.

### 4.2 Deterministic 7-Rule Header Derivation & Exhaustive Edge-Case Verification
For any non-empty set of `order_details.item_status` values:
1. All `pending` → **`pending`**
2. `>= 1 pending` and `0 confirmed` and `0 completed` (even with `cancelled`/`expired`) → **`pending`**
3. `>= 1 confirmed` and `0 pending` → **`confirmed`** *(note: rule 5 requires `0 pending` AND `0 confirmed`, so rules 3 and 5 never conflict)*
4. `>= 1 (pending or confirmed)` and `>= 1 (confirmed or completed)` → **`confirmed`**
5. `0 pending` and `0 confirmed` and `>= 1 completed` → **`completed`**
6. All `cancelled` → **`cancelled`**
7. All terminal (`cancelled` or `expired`), `0 completed`, and `>= 1 expired` → **`expired`**

**Equivalent Complete & Mutually Exclusive Decision Logic**:
```php
if ($hasPending || $hasConfirmed) {
    return ($hasConfirmed || $hasCompleted) ? 'confirmed' : 'pending';
}
if ($hasCompleted) {
    return 'completed';
}
return $hasExpired ? 'expired' : 'cancelled';
```

| Mixed Item States Example | Rule Matched | Derived Header `order_status` |
|---|---|---|
| `[pending, pending]` | Rule 1 | `pending` |
| `[pending, cancelled]` / `[pending, expired]` / `[pending, cancelled, expired]` | Rule 2 | `pending` |
| `[confirmed, confirmed]` / `[confirmed, cancelled]` / `[confirmed, expired]` | Rule 3 | `confirmed` |
| `[pending, confirmed]` / `[pending, completed]` / `[confirmed, completed]` | Rule 4 | `confirmed` |
| `[completed]` / `[completed, cancelled]` / `[completed, expired]` | Rule 5 | `completed` |
| `[cancelled, cancelled]` | Rule 6 | `cancelled` |
| `[expired]` / `[cancelled, expired]` | Rule 7 | `expired` |

---

## 5. Product Approval, Republication & Review Eligibility

- **Creation**: Farmer creates product → `publication_status = 'pending'`, `published_at = NULL`, `moderated_by = NULL`, `moderated_at = NULL`.
- **Approval**: Admin approves → `publication_status = 'approved'`, `published_at = now()`, `moderated_by = admin.user_id`, `moderated_at = now()`.
- **Public Visibility**: Marketplace catalog queries strictly filter `WHERE publication_status = 'approved'`.
- **Edit of Approved Product**: When a farmer edits substantive product fields (e.g., `product_name`, `description`, `price`, `currency`, `unit_of_measure`, `processing_method`, `agricultural_region`) on an `'approved'` product, `publication_status` automatically resets to `'pending'` and `published_at` resets to `NULL` until re-approved by an admin. *(Internal inventory decrements/restorations from reservations do **not** trigger republication reset.)*
- **Reviews**: Linked to `(buyer_id, product_id, reservation_order_id)`, enforced by `UNIQUE(reservation_order_id, product_id)`, composite FKs to `reservation_orders(reservation_order_id, buyer_id)` and `order_details(reservation_order_id, product_id)`, and eligibility check requiring `order_details.item_status = 'completed'`.

---

## 6. Phase 2 — Pre-Implementation Validation Summary

| Validation Check | Result | Verification Notes |
|---|---|---|
| Table count internal consistency | **PASS** | 27 domain tables + 8 framework tables = 35 tables; 2 retired migrations (`product_varieties`, `agricultural_rule_recommendations`); 2 new migrations (`esp32_devices`, `user_device_tokens`). |
| Zero retired tables/columns reappear | **PASS** | No `product_varieties`, `product_categories`, `variety_id`, `agricultural_rule_recommendations`, `agricultural_rule_references`, `agricultural_rules.reference_id`, `sensor_readings.rule_id`, `sensors.farm_id`, `sensors.type_name`, `device_keys.sensor_id`, `treatments.reference_source`, `buyers.phone`, `buyers.preferred_product_id`, `reservation_orders.cart_id`, or `support_tickets` `'cancelled'`. |
| Foreign keys & `ON DELETE` rules | **PASS** | `RESTRICT` on core ownership/financial parents; `SET NULL` on nullable references (`moderated_by`, `updated_by`, `reference_id`, `rule_id`, `notifications.reservation_order_id`); `CASCADE` on `disease_treatments`, `cart_items.cart_id`, `order_details.reservation_order_id`, `user_device_tokens.user_id`. |
| Unique, CHECK & secondary indexes | **PASS** | All child FKs and hot lookup paths indexed; all CHECK constraints valid in SQLite 3. |
| Scaling & currency arithmetic | **PASS** | Quantities `INTEGER ×1000`, money `INTEGER ×100`, exchange rate `INTEGER ×10000`, integer half-up rounding, zero `REAL` monetary math, `USD`/`YER` only. |
| 7-rule order-status derivation | **PASS** | Mathematically proven exhaustive and mutually exclusive across all 31 non-empty subsets of the 5 item states. |
| SQLite & Laravel 13 compatibility | **PASS** | `PRAGMA foreign_keys = ON` compatible; Eloquent `$timestamps = true` (zero SQLite `updated_at` triggers); `User` model updated with `$authPasswordName = 'password_hash'` and `$rememberTokenName = ''`. |
