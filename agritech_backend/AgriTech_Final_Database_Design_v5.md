# AgriTech — Final Database Design Specification (v5)

> **Document Type**: Final Implementation-Ready Database Design (Documentation Only).
> **Strict Compliance Notice**: No source code, Laravel migrations, SQLite database files, approved ERD (`ERD3المعدل.drawio`), or prior v3/v4 reports were modified or executed.
> **Key Revision in v5**: Incorporates the approved **Chapter 4.7** agricultural rules and recommendations workflow (no `agricultural_rule_references`, no `agricultural_rules → agricultural_references` link, no separate `agricultural_rule_recommendations` template table, and removal of `sensor_readings.rule_id`), locks in integer-scaled quantities and completed-order-detail review linking, and trims the final schema to **27 domain tables + 8 Laravel/Sanctum framework tables (35 total)**.

---

## 1. Final Approved Decisions (Locked — Do Not Reopen)

| Domain | Approved Decisions |
|---|---|
| **Farms, Fields & Sensors** | `farmers 1:N farms` (no `farms.user_id` or `farmers.farm_id`). `sensors.field_id` is **`NOT NULL`**; sensors belong exclusively to fields (**no `sensors.farm_id`**). Remove redundant `sensors.type_name`. |
| **ESP32 Authentication** | Each physical ESP32 board has its own security key (`esp32_devices` + `device_keys.device_id`; **no `device_keys.sensor_id`**). One board can serve multiple sensors; each sensor retains its own identifier. Controlled key-rotation grace period with overlapping active keys is supported. |
| **Agricultural Rules & Recommendations (Chapter 4.7)** | **No `agricultural_rule_references`** table; **no relationship** between `agricultural_rules` and `agricultural_references`. **No separate `agricultural_rule_recommendations` template table** (`recommendation_text` stays directly in `agricultural_recommendations`). Generated recommendations keep `reading_id`, `rule_id`, `recommendation_text`, and `recommended_at`. One reading may match multiple rules and generate multiple recommendation records. **Remove `sensor_readings.rule_id`**. |
| **Diseases, Treatments & Diagnosis** | Keep `diseases`, `treatments`, `disease_treatments` (M:N), `disease_case_logs`. Remove redundant `treatments.reference_source` (`reference_id` covers source traceability). Preserve offline `client_event_id` and AI audit fields (`predicted_label`, `model_version`). |
| **Products & Images** | Variety **is** the product — **no `product_varieties` or `product_categories`** table. `product_images` references `products(product_id)` directly (no `variety_id`). Admin approval required before public display (`publication_status DEFAULT 'pending'`, only `'approved'` visible publicly). Preserve product moderation fields. |
| **Quantities & Currencies** | Use **INTEGER-based scaled quantities** with a defined `unit_of_measure` consistently across `products.available_quantity`, `cart_items.quantity`, and `order_details.requested_quantity`. Support **`USD` and `YER` only** (no other currencies, no FX conversion). |
| **Shopping Cart & Multi-Farmer Orders** | `carts` and `cart_items` are **REQUIRED**. Carts and reservation orders support products from **multiple farmers** (farmer derived via `product_id → products.farm_id → farms.farmer_id`; no `farmer_id` on `carts`, `cart_items`, or `reservation_orders`). Each `order_details` row has its own `item_status`; header `reservation_orders.order_status` reflects overall status. Stock decrements when a reservation is **confirmed** and restores on **cancellation/expiration** where applicable. Preserve historical `unit_price`. **No online payment, checkout service, or payment gateway.** |
| **Product Reviews** | Linked to `buyer_id`, `product_id`, and **completed `order_details`** (`reservation_order_id`, `product_id`). One review per product per completed order via **`UNIQUE(reservation_order_id, product_id)`** (drop `UNIQUE(product_id, buyer_id)`). Repeat review allowed via another completed order. |
| **Users, Buyers & Support** | Keep `users.account_status` and `users.phone` (single authoritative phone; no `buyers.phone`). Remove `buyers.preferred_product_id`. Keep `buyers.profile_status` separate from account activation status. Support tickets included in Flutter and AgriMarket via `users(user_id)` with AgriMarket categories and **no admin-response fields**. |
| **Notifications, FCM & Timestamps** | Dedicated `user_device_tokens` table supporting **`android`, `ios`, and `web`**. Deactivate (`is_active = 0`) on logout; permanently delete on permanent FCM invalidation. SQLite `notifications` is the source of truth; FCM is delivery only. Use **Laravel Eloquent timestamps** (no SQLite `updated_at` triggers). Avoid redundant foreign keys everywhere. |

---

## 2. Corrected Agricultural Rules, Recommendations & `agricultural_references` Design

### 2.1 Chapter 4.7 Rules & Recommendations Structure
The schema eliminates both `sensor_readings.rule_id` and the unused `agricultural_rule_recommendations` table, keeping a clean **3-table telemetry-to-recommendation flow**:

```mermaid
flowchart LR
    SEN["sensors (sensor_id PK)"] -->|"1:N"| SR["sensor_readings (reading_id PK, sensor_id FK, temp, air_hum, soil_hum, client_event_id UNIQUE)"]
    SR -->|"1:N (multi-rule)"| REC["agricultural_recommendations (recommendation_id PK, reading_id FK, rule_id FK, recommendation_text, recommended_at)"]
    AR["agricultural_rules (rule_id PK, rule_name, metric_type, min_threshold, max_threshold)"] -->|"1:N"| REC
```

- **`sensor_readings`**: Stores `reading_id`, `sensor_id NOT NULL` (`RESTRICT`), `temperature`, `air_humidity`, `soil_humidity`, `reading_timestamp`, `sync_status`, `client_event_id UNIQUE`, Eloquent `created_at`/`updated_at`. **`rule_id` is removed.**
- **`agricultural_rules`**: Stores `rule_id`, `rule_name NOT NULL`, `metric_type NOT NULL`, `min_threshold REAL NOT NULL`, `max_threshold REAL NOT NULL`, `CHECK(min_threshold <= max_threshold)`, Eloquent timestamps. **No `reference_id` and no `agricultural_rule_references` table.**
- **`agricultural_recommendations`**: Stores `recommendation_id`, `reading_id INTEGER NOT NULL` (`FK → sensor_readings ON DELETE RESTRICT`), `rule_id INTEGER` (`FK → agricultural_rules ON DELETE SET NULL`, preserving historical records if a rule is ever deleted), `recommendation_text TEXT NOT NULL`, `recommended_at TEXT NOT NULL`, Eloquent timestamps.
- **Multi-rule & reprocessing deduplication**: One `sensor_readings` row can match multiple `agricultural_rules` (across temperature, air humidity, soil humidity, or overlapping thresholds) and produce one `agricultural_recommendations` row per matched rule. Duplicate generation on reading reprocessing/re-sync is prevented by:
  `CREATE UNIQUE INDEX uq_rec_reading_rule ON agricultural_recommendations(reading_id, rule_id) WHERE rule_id IS NOT NULL;`
- **Retired migration**: Remove `2026_11_28_200000_create_agricultural_rule_recommendations_table.php` during implementation.

### 2.2 Independent Evidence-Based Review of `agricultural_references`
- **Actual Purpose**: Stores normalized scientific/institutional citations (`title`, `publisher`, `source_url`, `publication_year`, `reference_type`, `notes`, `is_active`).
- **Existing Relationships**:
  - `diseases.reference_id` → `agricultural_references(reference_id)` (`ON DELETE SET NULL`)
  - `treatments.reference_id` → `agricultural_references(reference_id)` (`ON DELETE SET NULL`)
  - **No relationship to `agricultural_rules`** (per Chapter 4.7 correction).
- **Evidence Across Sources**:
  - Oct 28 ERD: Has `العلاج.المصدر المرجعي` (single text attribute on treatments); no separate entity.
  - SQL v1.4.0, OpenAPI v1.4.0 (`/admin/references` CRUD), and current migrations: Actively use `agricultural_references` for `diseases` and `treatments`, and `treatments.reference_source` was removed in favor of `treatments.reference_id`.
- **Recommendation**: **RETAIN `agricultural_references` exclusively for `diseases` and `treatments`** (already backed by existing migrations and admin API endpoints), **remove `'rule'`** from its `reference_type` `CHECK` constraint so only `('disease', 'treatment', 'general')` remain, and do **not** link `agricultural_rules` to it.

---

## 3. Final Table Inventory (27 Domain Tables + 8 Framework Tables = 35 Total)

**Retired Migrations (2)**:
- `product_varieties` (`2026_11_29_082916_create_product_varieties_table.php`) — variety *is* the product (SQL v1.4.0's `product_categories` was the same variety table and is also excluded).
- `agricultural_rule_recommendations` (`2026_11_28_200000_create_agricultural_rule_recommendations_table.php`) — retired per Chapter 4.7.

| # | Table | PK | Purpose | Implementation Action |
|---|---|---|---|---|
| 1 | `users` | `user_id` | Central accounts (`admin`, `farmer`, `buyer`), `phone`, `account_status` | Rebuild into `database.sqlite`; fix Laravel 13 `User` auth model & factory/seeder |
| 2 | `farmers` | `farmer_id` | Farmer profile (`1:1` `users`) owning farms | Change `user_id` `CASCADE` → `RESTRICT`; unify DDL style |
| 3 | `buyers` | `buyer_id` | AgriMarket buyer profile (`1:1` `users`) | Remove `preferred_product_id`; refactor `profile_status` to profile-only states |
| 4 | `farms` | `farm_id` | Farmer-owned farms (`1:N` from `farmers`) | Add `idx_farms_farmer_id`; unify DDL style |
| 5 | `fields` | `field_id` | Farm plots hosting sensors (`1:N` from `farms`) | Drop obsolete `uq_field_farm_pair`; add area value/unit pairing CHECK |
| 6 | `esp32_devices` *(NEW)* | `device_id` | Physical ESP32 board registry (`device_code UNIQUE`, `status`) | Create new migration (no `field_id` — kept on `sensors`) |
| 7 | `device_keys` | `key_id` | Board-level hashed `X-Device-Key` credentials with rotation overlap | Replace `sensor_id` with `device_id → esp32_devices`; expiry CHECK; index |
| 8 | `sensors` | `sensor_id` | Field-installed sensors attached to an ESP32 board | Remove `farm_id` & composite FK; make `field_id NOT NULL`; add `device_id`; indexes |
| 9 | `sensor_readings` | `reading_id` | Historical telemetry with `client_event_id` idempotency | **Remove `rule_id`**; add `(sensor_id, reading_timestamp)` index |
| 10 | `agricultural_rules` | `rule_id` | Threshold rules (`metric_type`, `min_threshold <= max_threshold`) | Add `(metric_type)` index (**no `reference_id`**) |
| 11 | `agricultural_recommendations` | `recommendation_id` | Multi-rule per-reading recommendation history (`recommendation_text`, `recommended_at`) | Add `uq_rec_reading_rule` partial unique index & `(reading_id)`, `(rule_id)`, `(recommended_at)` indexes |
| 12 | `agricultural_references` | `reference_id` | Scientific source catalog for `diseases` and `treatments` only | Remove `'rule'` from `reference_type` `CHECK`; add `(reference_type, is_active)` index |
| 13 | `diseases` | `disease_id` | Crop disease catalog (`name_ar`, `name_en`, `scientific_name`, `reference_id`) | Add `(reference_id)` index |
| 14 | `treatments` | `treatment_id` | Approved treatments (`treatment_name`, `treatment_type`, `reference_id`) | Add `(reference_id)` index (keep `reference_source` omitted) |
| 15 | `disease_treatments` | `(disease_id, treatment_id)` | M:N junction linking diseases and treatments | Add reverse `(treatment_id)` index |
| 16 | `disease_case_logs` | `case_id` | Plant diagnosis logs (`farm_id`, `disease_id`, AI audit & `client_event_id`) | Add `(farm_id, detected_at)` & `(disease_id)` indexes; finalize `confidence_score` nullability |
| 17 | `products` | `product_id` | AgriMarket product listings (variety = product) with moderation | Scaled `INTEGER` `available_quantity` + `unit_of_measure` + `currency IN ('USD','YER')`; indexes |
| 18 | `product_images` | `image_id` | Direct product gallery (Firebase Storage URLs, max 1 primary) | Remove `variety_id` & composite FK; add `(product_id)` index |
| 19 | `carts` | `cart_id` | Persistent AgriMarket buyer cart (`1:1` `buyer_id UNIQUE`) | Keep existing migration structure (multi-farmer, no `farmer_id`) |
| 20 | `cart_items` | `cart_item_id` | Product lines in buyer cart (`UNIQUE(cart_id, product_id)`) | Scaled `INTEGER` `quantity > 0`; add `(product_id)` index |
| 21 | `reservation_orders` | `reservation_order_id` | Multi-farmer reservation header (`order_status`, `reservation_expires_at`, `currency`) | Implement full DDL in empty stub + `UNIQUE(reservation_order_id, buyer_id)` + indexes |
| 22 | `order_details` | `order_detail_id` | Reservation line items (`requested_quantity`, historical `unit_price`, **`item_status`**) | Implement full DDL in empty stub + `UNIQUE(reservation_order_id, product_id)` + indexes |
| 23 | `product_reviews` | `review_id` | Completed-order product reviews (`buyer_id`, `product_id`, `reservation_order_id`) | Drop `UNIQUE(product_id, buyer_id)`; add `reservation_order_id`, `UNIQUE(reservation_order_id, product_id)`, composite FKs, indexes |
| 24 | `notifications` | `notification_id` | Persistent in-app notification inbox (`5` types + nullable `reservation_order_id`) | Expand `notification_type` `CHECK`; add nullable `reservation_order_id` (`SET NULL`); indexes |
| 25 | `user_device_tokens` *(NEW)* | `device_token_id` | Multi-device FCM tokens (`android`, `ios`, `web`) | Create new migration (`user_id` `CASCADE`, `fcm_token UNIQUE`, `is_active`, index) |
| 26 | `support_tickets` | `ticket_id` | Flutter + AgriMarket support tickets (no admin-response fields) | Expand `issue_type` `CHECK` for AgriMarket; finalize `'cancelled'` status; indexes |
| 27 | `settings` | `setting_id` | Admin system key-value settings | Change `updated_by` `RESTRICT` → `SET NULL`; add `(updated_by)` index |
| 28–35 | *Framework (8)* | Various | `password_reset_tokens`, `sessions`, `cache`, `cache_locks`, `jobs`, `job_batches`, `failed_jobs`, `personal_access_tokens` | Standard Laravel/Sanctum plumbing (migrate `personal_access_tokens` on rebuild) |

---

## 4. Relationships, Constraints & Indexes

### 4.1 Foreign Keys & `ON DELETE` / `ON UPDATE` Matrix

| Child Table | Foreign Key(s) | Parent Table(s) | `ON DELETE` | `ON UPDATE` |
|---|---|---|---|---|
| `farmers` | `user_id` | `users(user_id)` | `RESTRICT` | `CASCADE` |
| `buyers` | `user_id` | `users(user_id)` | `RESTRICT` | `CASCADE` |
| `farms` | `farmer_id` | `farmers(farmer_id)` | `RESTRICT` | `CASCADE` |
| `fields` | `farm_id` | `farms(farm_id)` | `RESTRICT` | `CASCADE` |
| `device_keys` | `device_id` | `esp32_devices(device_id)` | `RESTRICT` | `CASCADE` |
| `sensors` | `field_id`, `device_id` | `fields(field_id)`, `esp32_devices(device_id)` | `RESTRICT`, `RESTRICT` | `CASCADE` |
| `sensor_readings` | `sensor_id` | `sensors(sensor_id)` | `RESTRICT` | `CASCADE` |
| `agricultural_recommendations` | `reading_id`, `rule_id` | `sensor_readings(reading_id)`, `agricultural_rules(rule_id)` | `RESTRICT`, `SET NULL` | `CASCADE` |
| `diseases` | `reference_id` | `agricultural_references(reference_id)` | `SET NULL` | `CASCADE` |
| `treatments` | `reference_id` | `agricultural_references(reference_id)` | `SET NULL` | `CASCADE` |
| `disease_treatments` | `disease_id`, `treatment_id` | `diseases(disease_id)`, `treatments(treatment_id)` | `CASCADE`, `CASCADE` | `CASCADE` |
| `disease_case_logs` | `farm_id`, `disease_id` | `farms(farm_id)`, `diseases(disease_id)` | `RESTRICT`, `RESTRICT` | `CASCADE` |
| `products` | `farm_id`, `moderated_by` | `farms(farm_id)`, `users(user_id)` | `RESTRICT`, `SET NULL` | `CASCADE` |
| `product_images` | `product_id` | `products(product_id)` | `RESTRICT` | `CASCADE` |
| `carts` | `buyer_id` | `buyers(buyer_id)` | `RESTRICT` | `CASCADE` |
| `cart_items` | `cart_id`, `product_id` | `carts(cart_id)`, `products(product_id)` | `CASCADE`, `RESTRICT` | `CASCADE` |
| `reservation_orders` | `buyer_id` | `buyers(buyer_id)` | `RESTRICT` | `CASCADE` |
| `order_details` | `reservation_order_id`, `product_id` | `reservation_orders(reservation_order_id)`, `products(product_id)` | `CASCADE`, `RESTRICT` | `CASCADE` |
| `product_reviews` | `(reservation_order_id, buyer_id)`, `(reservation_order_id, product_id)`, `product_id` | `reservation_orders(reservation_order_id, buyer_id)`, `order_details(reservation_order_id, product_id)`, `products(product_id)` | `RESTRICT`, `RESTRICT`, `RESTRICT` | `CASCADE` |
| `notifications` | `user_id`, `reservation_order_id` | `users(user_id)`, `reservation_orders(reservation_order_id)` | `RESTRICT`, `SET NULL` | `CASCADE` |
| `user_device_tokens` | `user_id` | `users(user_id)` | `CASCADE` | `CASCADE` |
| `support_tickets` | `user_id` | `users(user_id)` | `RESTRICT` | `CASCADE` |
| `settings` | `updated_by` | `users(user_id)` | `SET NULL` | `CASCADE` |

### 4.2 Critical Unique Constraints, Check Constraints & Indexes
- **Unique Constraints**:
  - `users(username)`, `users(email COLLATE NOCASE)`, `users(phone)`
  - `farmers(user_id)`, `buyers(user_id)`, `carts(buyer_id)`
  - `fields(farm_id, field_name)`, `esp32_devices(device_code)`, `device_keys(key_hash)`, `sensors(serial_number)`
  - `sensor_readings(client_event_id)`, `disease_case_logs(client_event_id)`
  - `agricultural_recommendations`: `CREATE UNIQUE INDEX uq_rec_reading_rule ON agricultural_recommendations(reading_id, rule_id) WHERE rule_id IS NOT NULL`
  - `product_images`: `CREATE UNIQUE INDEX uq_product_primary_image ON product_images(product_id) WHERE is_primary = 1`
  - `cart_items(cart_id, product_id)`, `reservation_orders(reservation_order_id, buyer_id)`, `order_details(reservation_order_id, product_id)`, **`product_reviews(reservation_order_id, product_id)`**
  - `user_device_tokens(fcm_token)`, `settings(setting_key)`
- **Key Check Constraints**:
  - Quantities (all scaled `INTEGER`, recommended scale ×1000 milli-units): `products.available_quantity >= 0`, `cart_items.quantity > 0`, `order_details.requested_quantity > 0`; `products.unit_of_measure IN ('kg','g','liter','box','unit')`.
  - Currency (**USD & YER only**): `currency IN ('USD', 'YER')` on `products` and `reservation_orders`; `price >= 0`, `unit_price >= 0`, `total_price >= 0`.
  - Statuses: `users.role IN ('admin','farmer','buyer')`; `users.account_status IN ('active','suspended','deactivated')`; `buyers.profile_status IN ('incomplete','complete')`; `esp32_devices.status IN ('active','inactive','maintenance','retired')`; `sensors.status IN ('active','inactive','maintenance','error')`; `sensor_readings.sync_status IN ('synced','pending','failed')`; `products.publication_status IN ('pending','approved','rejected','suspended')`; `reservation_orders.order_status` & `order_details.item_status IN ('pending','confirmed','completed','cancelled','expired')`; `notifications.notification_type IN ('sensor_alert','disease_alert','system','reservation_order','inquiry')`; `notifications.read_status IN ('read','unread')`; `user_device_tokens.platform IN ('android','ios','web')`; `support_tickets.issue_type IN ('technical','account','sensor','farm_management','marketplace','product','reservation_order','other')`; `support_tickets.ticket_status IN ('open','in_progress','resolved','closed')` *(+`'cancelled'` only if confirmed)*.
  - Order/range checks: `agricultural_rules(min_threshold <= max_threshold)`; `device_keys(expires_at IS NULL OR expires_at > issued_at)`; `reservation_orders(reservation_expires_at > order_date)`; `product_reviews(rating_stars BETWEEN 1 AND 5)`; `disease_case_logs(confidence_score BETWEEN 0.0 AND 1.0)`; `agricultural_references(reference_type IN ('disease','treatment','general'))`; `fields` paired area value/unit nullability.
- **Required SQLite Secondary Indexes**:
  - `farms(farmer_id)` | `sensors(field_id)`, `sensors(device_id)` | `device_keys(device_id, revoked)`
  - `sensor_readings(sensor_id, reading_timestamp)` | `agricultural_rules(metric_type)`
  - `agricultural_recommendations(reading_id)`, `(rule_id)`, `(recommended_at)`
  - `agricultural_references(reference_type, is_active)` | `diseases(reference_id)` | `treatments(reference_id)` | `disease_treatments(treatment_id)`
  - `disease_case_logs(farm_id, detected_at)`, `(disease_id)`
  - `products(farm_id)`, `(publication_status, published_at)`, `(moderated_by)` | `product_images(product_id)`
  - `cart_items(product_id)` | `reservation_orders(buyer_id, order_status, order_date)`, `(order_status, reservation_expires_at)`
  - `order_details(reservation_order_id)`, `(product_id)`, `(item_status)`
  - `product_reviews(product_id, created_at)`, `(buyer_id)`
  - `notifications(user_id, read_status, notification_timestamp)`, `(reservation_order_id)`
  - `user_device_tokens(user_id, is_active)` | `support_tickets(user_id, created_at)`, `(ticket_status, created_at)` | `settings(updated_by)`


---

## 5. Cart & Multi-Farmer Reservation Workflow (No Payment / No Checkout)

### 5.1 Cart Lifecycle & Single-Currency Rule (`USD` and `YER` Only)
- **Simple `1:1` Persistent Cart**: Each buyer has one `carts` row (`buyer_id UNIQUE`). No `farmer_id` on `carts` or `cart_items`, no `unit_price` on `cart_items`, and no `cart_id` on `reservation_orders` (avoids redundant FKs and archived-cart complexity).
- **Single Currency per Cart & Order (Recommended — Zero Currency Conversion)**:
  - Every `products` row declares `currency IN ('USD', 'YER')`.
  - When a buyer adds an item to `cart_items`, if the cart already contains items in another currency, reject with a clear validation error (`422`) rather than mixing `USD` and `YER` in the same cart or inventing an exchange-rate engine.
  - Converting the cart into a `reservation_orders` row copies that single `currency` onto `reservation_orders.currency` and sums `total_price` cleanly in that currency.
- **Quantity & Monetary Storage Consistency**:
  - **Quantities** (`products.available_quantity`, `cart_items.quantity`, `order_details.requested_quantity`): `INTEGER` scaled ×1000 (milli-units, e.g., `1.250 kg` stored as `1250`), paired with `products.unit_of_measure`.
  - **Monetary amounts** (`products.price`, `order_details.unit_price`, `reservation_orders.total_price`): Recommended `INTEGER` minor units (×100, e.g., `$12.50` → `1250`) so `SUM(requested_quantity * unit_price)` avoids SQLite `REAL` floating-point drift.

### 5.2 Cart-to-Reservation Conversion (Single SQLite `BEGIN IMMEDIATE` Transaction)
1. Validate cart is non-empty, all products have `publication_status = 'approved'`, all items share the same `currency`, and every `cart_items.quantity <= products.available_quantity`.
2. Insert 1 `reservation_orders` header (`buyer_id`, `currency`, `total_price`, `order_date`, `reservation_expires_at`, `order_status = 'pending'`).
3. Insert N `order_details` rows (`reservation_order_id`, `product_id`, `requested_quantity = cart_items.quantity`, `unit_price = products.price`, `item_status = 'pending'`, `description`).
4. Delete converted rows from `cart_items` (keeping `carts` row reusable).
5. Insert `notifications` (`notification_type = 'reservation_order'`, `reservation_order_id`) for the buyer and each distinct farmer resolved via `order_details.product_id → products.farm_id → farms.farmer_id → farmers.user_id`, then queue FCM push jobs via `user_device_tokens`.
6. **Stock is NOT decremented on `'pending'` creation** — stock decreases upon item confirmation below.

### 5.3 Item-Level Status Transitions & Overall Order Status Derivation

| Transition (`order_details.item_status`) | Recommended Authorized Actor | Stock Impact (`products.available_quantity`) |
|---|---|---|
| `pending` → `confirmed` | Owning Farmer (via `products → farms`), or Admin | **Decrement** (`available_quantity -= requested_quantity` inside `BEGIN IMMEDIATE`, rejecting if insufficient) |
| `pending` → `cancelled` | Buyer (order owner), Owning Farmer, or Admin | None (stock was never decremented) |
| `pending` → `expired` | Scheduled expiry job (`now >= reservation_expires_at`) | None |
| `confirmed` → `completed` | Owning Farmer, or Admin | None (unlocks `product_reviews` for this `(reservation_order_id, product_id)`) |
| `confirmed` → `cancelled` | Buyer, Owning Farmer, or Admin | **Restore** (`available_quantity += requested_quantity`) |
| `confirmed` → `expired` | Scheduled expiry job (`now >= reservation_expires_at`) | **Restore** (`available_quantity += requested_quantity`) |

**Deterministic Header Derivation (`reservation_orders.order_status` — uses only the 5 approved states, no extra workflow states)**:
Whenever any `order_details.item_status` changes, recompute `reservation_orders.order_status` inside the same transaction:
1. All items `pending` → **`pending`**
2. Any item still `pending` or `confirmed` (with at least one `confirmed` or `completed`) → **`confirmed`**
3. No items `pending` or `confirmed`, and at least one item `completed` → **`completed`**
4. All items `cancelled` → **`cancelled`**
5. All items terminal (`cancelled` or `expired`) with zero `completed` and at least one `expired` → **`expired`**

**Review Eligibility Enforcement**: A buyer may submit `product_reviews` for `(reservation_order_id, product_id)` once the matching `order_details` row has `item_status = 'completed'`, backed by `UNIQUE(reservation_order_id, product_id)` and composite FKs `(reservation_order_id, buyer_id) → reservation_orders` and `(reservation_order_id, product_id) → order_details`.

---

## 6. Remaining Decisions Requiring User Confirmation

> All previously confirmed decisions (including Q1–Q7, Chapter 4.7 rules/recommendations, carts, scaled `INTEGER` quantities, and completed-order-detail reviews) are **locked and excluded** from this list. Only **4 concise confirmations** remain before migration implementation:

| # | Item | Simplest Recommended Design (Default) | Confirmation Needed |
|---|---|---|---|
| **C-1** | **Single Currency per Cart/Order & Price Storage** *(U-v4-3)* | Add `currency CHECK(IN ('USD','YER'))` to `products` & `reservation_orders`; enforce **single currency per cart and order** (reject mixing USD & YER; zero currency conversion); store prices in **minor-unit `INTEGER` (×100)**. | Confirm single-currency cart/order enforcement and minor-unit `INTEGER` prices (vs. 2-decimal `REAL`). |
| **C-2** | **Item-Status Actor Permissions & 5-State Header Derivation** *(U-v4-4)* | Adopt the exact actor table and 5-state header derivation in Section 5.3 (owning farmer confirms/completes/cancels their items; buyer can cancel; admin can override; expiry job expires overdue items). | Confirm actor permissions and 5-state header derivation rule. |
| **C-3** | **Source-Cart Simplicity & ESP32 Board Scope** *(U-v4-5, U-v4-6)* | Keep `carts` as `1:1` (`buyer_id UNIQUE`, omit `reservation_orders.cart_id`) and keep `field_id` strictly on `sensors` (omit `field_id` on `esp32_devices`, naturally supporting single- or multi-field boards). | Confirm both simplifications (no archived carts table/column; no `field_id` on `esp32_devices`). |
| **C-4** | **Conditional Q7 Field Checks** *(U-v4-7)* | (a) `disease_case_logs.confidence_score` **`NOT NULL`** (AI-only TFLite diagnoses per Flutter mapping); (b) `support_tickets.ticket_status` 4 states `('open','in_progress','resolved','closed')` (omit `'cancelled'` unless user-cancel UI exists); (c) `buyers.profile_status IN ('incomplete','complete')`; (d) keep `agricultural_references` for `diseases` & `treatments` only (drop `'rule'` type). | Confirm these 4 final column/enum settings. |

---

## 7. Implementation Readiness Checklist

Once **C-1 through C-4** are confirmed, execute implementation in this exact order:

- [ ] **Step 1 — Retire Unused Migrations (2 files)**: Delete `2026_11_29_082916_create_product_varieties_table.php` and `2026_11_28_200000_create_agricultural_rule_recommendations_table.php`.
- [ ] **Step 2 — Add New Migrations (2 files)**: Create `esp32_devices` (ordered before `sensors` & `device_keys`) and `user_device_tokens`.
- [ ] **Step 3 — Implement Empty Order Stubs (2 files)**: Write full DDL for `reservation_orders` and `order_details` (including `item_status`, `currency`, `reservation_expires_at`, composite-FK unique constraints, and indexes).
- [ ] **Step 4 — Update Existing Migrations (~16 files)**:
  - `farmers` (`RESTRICT` + DDL consistency), `buyers` (drop `preferred_product_id`, update `profile_status`), `farms` (index + DDL consistency), `fields` (drop `uq_field_farm_pair`, add area pairing CHECK).
  - `sensors` (drop `farm_id` & composite FK, `field_id NOT NULL`, add `device_id`, indexes), `device_keys` (`device_id` replacing `sensor_id`, expiry CHECK, index).
  - `sensor_readings` (drop `rule_id`, add `(sensor_id, reading_timestamp)` index), `agricultural_rules` (add `(metric_type)` index, no `reference_id`), `agricultural_recommendations` (add `uq_rec_reading_rule` + indexes).
  - `agricultural_references` (drop `'rule'` from `reference_type`, add index), `diseases`/`treatments`/`disease_treatments`/`disease_case_logs` (indexes + `confidence_score` check).
  - `products` (scaled `INTEGER` `available_quantity`, `unit_of_measure`, `currency`, indexes), `product_images` (drop `variety_id` & composite FK, add `(product_id)` index), `cart_items` (scaled `INTEGER` `quantity`, add `(product_id)` index).
  - `product_reviews` (drop `UNIQUE(product_id, buyer_id)`, add `reservation_order_id`, `UNIQUE(reservation_order_id, product_id)`, composite FKs, indexes).
  - `notifications` (5 types, nullable `reservation_order_id`, indexes), `support_tickets` (AgriMarket `issue_type` values, indexes), `settings` (`updated_by` `SET NULL`, index).
- [ ] **Step 5 — Clean SQLite Rebuild & Verification**: Run `php artisan migrate:fresh` against `database/database.sqlite`; verify `PRAGMA foreign_key_check` returns 0 rows and `PRAGMA integrity_check` returns `ok`; remove stale `database_backup_before_rebuild.sqlite`.
- [ ] **Step 6 — Models, Auth, Factories & Seeders**: Fix Laravel 13 auth in `app/Models/User.php` (`$authPasswordName = 'password_hash'`, `$rememberTokenName = ''`, remove nonexistent `remember_token` from `$hidden`, add relationships); fix `UserFactory` & `DatabaseSeeder`; generate all 26 remaining Eloquent models with matching PKs, casts (including quantity scaling), and relationships.
- [ ] **Step 7 — API Contract Alignment**: Update `AgriTech_API_v1.4.0.yaml` (v2.0) to reflect carts, cart-to-reservation conversion, `item_status`, board-level `/admin/devices/{device_id}/keys`, field-based sensor registration, `reservation_order_id` on reviews, `/device-tokens` FCM endpoints, and removal of `/varieties`.
