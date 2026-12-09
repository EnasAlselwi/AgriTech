# AgriTech — Final Database Design Audit (v4)

> **Document Type**: Final Pre-Implementation Database Design & Audit Specification (Design & Documentation Only).
> **Strict Compliance Notice**: No application source code, Laravel migrations, SQLite database files, approved ERD (`ERD3المعدل.drawio`), or previous `AgriTech_Final_Database_Design_v3.md` report were modified or executed.
> **Authoritative Sources Cross-Checked**:
> 1. Approved ERD: `C:/Users/PC/Desktop/AgriTech/المخططات/ERD3المعدل.drawio` (Page-1, October 28, 2026) + `ERD3المعدل.png`.
> 2. Design Package v1.4.0: `reference/AgriTech_Backend_Design_Package_v1.4.0.zip` (`AgriTech_Complete_Database_v1.4.0.sql`, `AgriTech_API_v1.4.0.yaml`, `AgriTech_Alignment_Validation_Report_v1.4.0.md`, `AgriTech_Flutter_API_Mapping_v1.4.0.md`).
> 3. Current Laravel Backend: `database/migrations/*` (30 files), `database/database.sqlite`, `app/Models/User.php`, `database/factories/UserFactory.php`, `database/seeders/DatabaseSeeder.php`, `routes/api.php`, `config/*`.
> 4. Previous Report: `AgriTech_Final_Database_Design_v3.md` (retained unmodified as reference).

---

## 1. Executive Summary

This v4 database design resolves the status-tracking error in v3 (recording **Q1–Q7 as explicitly APPROVED**), consolidates the reinstatement of **`carts` and `cart_items`** into AgriMarket, adds dedicated engineering reviews for **scientific reference cardinality**, **quantity precision vs. monetary precision (USD/YER only)**, **multi-farmer item-level order fulfillment (`order_details.item_status`)**, and **retirement of `product_categories`/`product_varieties`**, and delivers a 5-way consistency audit across the October 28 ERD, SQL v1.4.0, Laravel migrations, OpenAPI v1.4.0, and v3.

### Core Findings Summary
1. **Target Relational Schema**: **28 Domain Tables** + **8 Laravel/Sanctum Framework Tables** (**36 tables total**). Both `product_varieties` (migration) and `product_categories` (SQL v1.4.0 name for the same variety entity) are **retired** because the variety *is* the product itself.
2. **Correction of v3 Decision Status**: Decisions **Q1–Q7** are now formally recorded as **APPROVED** (Section 3) and are no longer reopened as unanswered questions.
3. **Critical Engineering Revisions Introduced in v4**:
   - **Quantity Precision**: Replaces v3's unqualified `REAL` recommendation with an explicit comparison of SQLite `REAL`, scaled `INTEGER` (recommended for exact inventory arithmetic), and fixed-precision `TEXT`, separated cleanly from monetary precision (**USD and YER only**).
   - **Item-Level Fulfillment**: Incorporates `order_details.item_status` alongside header `reservation_orders.order_status`, with stock decremented on confirmation and restored on cancellation/expiration where applicable.
   - **Scientific References Cardinality**: Documents that existing evidence does **not** establish 1:N vs. M:N between `agricultural_rules` and `agricultural_references`, marking cardinality explicitly as requiring confirmation.
   - **Profile vs. Account Status Separation**: Preserves `users.account_status` for account activation/suspension and scopes `buyers.profile_status` strictly to buyer profile completeness/state without duplicating account activation.
   - **No Out-of-Scope Commerce Features**: Strictly excludes online payment, payment gateways, checkout services, and shipping/delivery workflows.
4. **Remaining Implementation Blockers**: Unmigrated/drifted `database/database.sqlite` (only 3 stock Laravel tables), empty `reservation_orders`/`order_details` migration stubs, missing `esp32_devices`/`user_device_tokens` migrations, Laravel 13 auth mismatch in `app/Models/User.php`, outdated `AgriTech_API_v1.4.0.yaml`, and **7 narrow unresolved workflow/precision questions** (Section 15) that cannot be deduced from existing approved requirements.

---

## 2. Approved Project Scope

### In-Scope Functional Domains (All Retained — None Removed)
1. **User, Farmer, Buyer & Admin Management** (`users`, `farmers`, `buyers`, Laravel Sanctum tokens).
2. **Farms, Fields, ESP32 Boards, Sensors & Sensor Readings** (`farms`, `fields`, `esp32_devices`, `device_keys`, `sensors`, `sensor_readings`, paired with Firebase RTDB for live status/latest readings).
3. **Agricultural Rules, Scientific References & Recommendation Templates/History** (`agricultural_rules`, `agricultural_rule_recommendations`, `agricultural_recommendations`, `agricultural_references`).
4. **Plant Diseases, Treatments & AI Diagnosis History** (`diseases`, `treatments`, `disease_treatments`, `disease_case_logs`, with images in Firebase Storage).
5. **AgriMarket Products & Direct Product Images with Admin Moderation** (`products`, `product_images`, with images in Firebase Storage; variety = product).
6. **AgriMarket Shopping Cart, Multi-Farmer Reservation Orders & Order Details** (`carts`, `cart_items`, `reservation_orders`, `order_details`).
7. **Completed-Order Product Reviews** (`product_reviews`).
8. **Dual-Platform Support Tickets** (`support_tickets` in Flutter and AgriMarket).
9. **In-App Notifications, Multi-Device FCM Delivery & System Settings** (`notifications`, `user_device_tokens`, `settings`).

### Explicitly Out-of-Scope Features (Prohibited)
- Separate product-variety / product-category entity (`product_varieties` / `product_categories`).
- Online payment processing, payment gateways, invoices, wallets, or checkout microservices.
- Unapproved delivery, logistics, or shipping carrier workflows.
- Currencies other than **USD** and **YER**.
- Administrator-response tables/columns on `support_tickets` (unless explicitly approved later).

---

## 3. Consolidated Approved Decisions

> Every decision listed below is **EXPLICITLY APPROVED** and authoritative. Technical recommendations and genuinely unresolved questions are separated into Sections 7–15.

| Code | Domain | Approved Decision |
|---|---|---|
| **D1** | Farms | One farmer can own multiple farms (`farmers 1:N farms` via `farms.farmer_id` only; no redundant `farms.user_id` or `farmers.farm_id`). |
| **D2 (Q1)** | Sensors & Fields | `sensors.field_id` is **`NOT NULL`**. Sensors belong exclusively to fields and **must not** associate directly with farms (`sensors.farm_id` removed). |
| **D3 (Q2)** | ESP32 Authentication | Each physical ESP32 board has its own independent security credential (`esp32_devices` + `device_keys.device_id`, **no `device_keys.sensor_id`**). One board transmits readings from multiple sensors; each sensor retains its own ID. Controlled key-rotation grace period with overlapping active keys is allowed. |
| **D4 (Q3)** | Rules & Recommendations | `agricultural_rules` can reference `agricultural_references`. Preserve separation between `agricultural_rule_recommendations` (reusable templates, PK `rule_recommendation_id`) and `agricultural_recommendations` (per-reading history). Allow **only one active template per rule**. One sensor reading may trigger multiple rules; prevent duplicate generation on reprocessing; preserve historical text and timestamps. |
| **D5** | Products & Images | Variety **is** the product — no separate `product_varieties` or `product_categories` entity. `product_images` references `products(product_id)` directly (no `variety_id`). Every new product requires admin approval (`publication_status` defaults to `'pending'`; only `'approved'` appears publicly); preserve moderation fields. |
| **D6 (Q4)** | Carts & Multi-Farmer Orders | `carts` and `cart_items` are **APPROVED and REQUIRED** (add, update quantity, remove, multi-farmer items, convert to reservation order; no payment/checkout). `reservation_orders` and `order_details` support products from multiple farmers (no single-farmer FK on cart or order header; derive farmer via `products → farms`). Include **`order_details.item_status`** alongside overall header `reservation_orders.order_status` (`pending`, `confirmed`, `completed`, `cancelled`, `expired`). Decrease `products.available_quantity` when reservation is **confirmed**; restore stock on **cancellation/expiration** where applicable. Preserve historical `unit_price`. Use consistent quantity representation across `products`, `cart_items`, and `order_details`. Support **USD and YER only**. |
| **D7** | Product Reviews | Linked to `buyer_id`, `product_id`, and `reservation_order_id`. Allowed once per product per **completed** reservation order; repeat review allowed via another completed order. Enforce `UNIQUE(reservation_order_id, product_id)` (**do NOT use `UNIQUE(product_id, buyer_id)`**). Verify product exists in order, order belongs to buyer, and order is completed. |
| **D8** | Support Tickets | Included in both Flutter and AgriMarket via `users(user_id)`. Categorize marketplace, product, and reservation issues without misusing `'other'`. Do not add admin-response fields. Keep `'cancelled'` only if existing workflow supports cancellation. |
| **D9 (Q5)** | Notifications & FCM | Support Flutter and React. Dedicated `user_device_tokens` table for multi-device FCM (no single `users.fcm_token`). Support **`android`, `ios`, and `web`** platforms. **Deactivate** (`is_active = 0`) on logout; **permanently delete** when FCM reports permanent invalidity. SQLite `notifications` is source of truth; FCM is delivery only. |
| **D10 (Q6)** | Users & Buyers | Keep `users.account_status`. Use `users.phone` as the single authoritative phone field (no `buyers.phone`). Remove `buyers.preferred_product_id` (no approved requirement proves it necessary). Keep `buyers.profile_status` strictly for profile completeness/profile-specific state — **do not duplicate account activation status**. |
| **D11 (Q7)** | Field & Timestamp Alignment | Remove redundant `treatments.reference_source` (`reference_id` covers source traceability). Remove redundant `sensors.type_name` (`sensor_type` suffices). Make `disease_case_logs.confidence_score` `NOT NULL` only if every supported diagnosis necessarily produces a score (otherwise document limitation). Use **Laravel Eloquent timestamps** instead of redundant SQLite `updated_at` triggers. |
| **D12** | Core Scope & Hygiene | Keep `fields`, `settings`, `device_keys` (redesigned), `agricultural_references`, `carts`, `cart_items`, `reservation_orders`, `order_details`, `product_reviews`, `support_tickets`. Avoid redundant foreign keys. Preserve offline sync identifiers (`client_event_id`) and AI audit fields (`predicted_label`, `model_version`). |

---

## 4. Complete Final Table Inventory

**Final Target Count**: **28 Domain Tables** + **8 Laravel/Sanctum Framework Tables** (**36 total**); **1 Retired Table (`product_varieties` / SQL `product_categories`)**.

> Classifications:
> - **APPROVED**: Approved in scope and current migration DDL needs no structural change.
> - **REQUIRES TECHNICAL CORRECTION**: Approved in scope; migration DDL requires specific technical corrections defined in this document.
> - **NEEDS USER CONFIRMATION**: Approved in scope; one or more specific column/cardinality/workflow choices still require explicit user confirmation (Section 15).

| # | Table Name | Domain | Current Migration Status | Classification |
|---|---|---|---|---|
| 1 | `users` | Identity | [0001_01_01_000000](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/0001_01_01_000000_create_users_table.php) *(unmigrated in SQLite)* | **REQUIRES TECHNICAL CORRECTION** *(apply via fresh rebuild; fix Laravel 13 `User` auth model & factory/seeder)* |
| 2 | `farmers` | Identity | [2026_11_28_165210](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_165210_create_farmers_table.php) | **REQUIRES TECHNICAL CORRECTION** *(`ON DELETE CASCADE` → `RESTRICT`; unify DDL style)* |
| 3 | `buyers` | Identity | [2026_11_29_083351](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_083351_create_buyers_table.php) | **REQUIRES TECHNICAL CORRECTION** *(remove `preferred_product_id`; refactor `profile_status` CHECK to non-duplicate profile-only states)* |
| 4 | `farms` | Farms & IoT | [2026_11_28_165708](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_165708_create_farms_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add `farms(farmer_id)` index; unify DDL style)* |
| 5 | `fields` | Farms & IoT | [2026_11_28_170259](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_170259_create_fields_table.php) | **REQUIRES TECHNICAL CORRECTION** *(drop obsolete `uq_field_farm_pair`; add area value/unit pairing CHECK)* |
| 6 | `esp32_devices` | Farms & IoT | *New migration required* | **NEEDS USER CONFIRMATION** *(board-level entity approved; confirm whether a single board can span multiple fields)* |
| 7 | `device_keys` | Farms & IoT | [2026_11_28_172215](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_172215_create_device_keys_table.php) | **REQUIRES TECHNICAL CORRECTION** *(replace `sensor_id` with `device_id → esp32_devices`; expiry CHECK; index `(device_id, revoked)`)* |
| 8 | `sensors` | Farms & IoT | [2026_11_28_171729](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_171729_create_sensors_table.php) | **REQUIRES TECHNICAL CORRECTION** *(remove `farm_id` & composite FK; make `field_id NOT NULL`; add `device_id → esp32_devices`; add indexes)* |
| 9 | `sensor_readings` | Telemetry | [2026_11_28_174810](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_174810_create_sensor_readings_table.php) | **REQUIRES TECHNICAL CORRECTION** *(remove redundant scalar `rule_id`; add `(sensor_id, reading_timestamp)` index)* |
| 10 | `agricultural_rules` | Rules & Recs | [2026_11_28_172423](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_172423_create_agricultural_rules_table.php) | **NEEDS USER CONFIRMATION** *(confirm 1:N `reference_id` vs. M:N junction table `agricultural_rule_references`)* |
| 11 | `agricultural_rule_recommendations` | Rules & Recs | [2026_11_28_200000](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_200000_create_agricultural_rule_recommendations_table.php) | **REQUIRES TECHNICAL CORRECTION** *(rename PK to `rule_recommendation_id`; add `is_active` + partial unique `(rule_id) WHERE is_active = 1`; add index)* |
| 12 | `agricultural_recommendations` | Rules & Recs | [2026_11_28_175154](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_175154_create_agricultural_recommendations_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add optional `rule_recommendation_id` `SET NULL`; add dedup `UNIQUE(reading_id, rule_id) WHERE rule_id IS NOT NULL`; add indexes)* |
| 13 | `agricultural_references` | Knowledge | [2026_11_28_195159](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_195159_create_agricultural_references_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add `(reference_type, is_active)` index)* |
| 14 | `diseases` | Knowledge | [2026_11_29_080724](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_080724_create_diseases_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add `(reference_id)` index)* |
| 15 | `treatments` | Knowledge | [2026_11_29_081310](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_081310_create_treatments_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add `(reference_id)` index; keep `reference_source` removed per Q7)* |
| 16 | `disease_treatments` | Knowledge | [2026_11_29_082006](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_082006_create_disease_treatments_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add reverse `(treatment_id)` index)* |
| 17 | `disease_case_logs` | Diagnosis | [2026_11_29_082248](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_082248_create_disease_case_logs_table.php) | **NEEDS USER CONFIRMATION** *(add indexes; confirm whether non-AI manual diagnoses exist → determines `confidence_score` `NOT NULL` vs. nullable)* |
| 18 | `products` | AgriMarket | [2026_11_29_082535](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_082535_create_products_table.php) | **NEEDS USER CONFIRMATION** *(add indexes; confirm quantity representation [scaled `INTEGER` vs `REAL`], `unit_of_measure`, and `currency` USD/YER handling)* |
| 19 | `product_images` | AgriMarket | [2026_11_29_083122](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_083122_create_product_images_table.php) | **REQUIRES TECHNICAL CORRECTION** *(remove `variety_id` & composite FK; add `(product_id)` index)* |
| 20 | `carts` | AgriMarket | [2026_11_29_144106](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_144106_create_carts_table.php) | **APPROVED** *(1:1 persistent cart per `buyer_id UNIQUE`; no `farmer_id`; supports multi-farmer products; see Section 7 on optional cart-history lineage)* |
| 21 | `cart_items` | AgriMarket | [2026_11_29_144220](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_144220_create_cart_items_table.php) | **NEEDS USER CONFIRMATION** *(add missing `(product_id)` index; align `quantity` representation with `products`/`order_details`)* |
| 22 | `reservation_orders` | AgriMarket | [2026_11_29_084632](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_084632_create_reservation_orders_table.php) *(empty)* | **NEEDS USER CONFIRMATION** *(implement full DDL; confirm currency USD/YER handling, header status derivation from `item_status`, and transition authority)* |
| 23 | `order_details` | AgriMarket | [2026_11_29_085034](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_085034_create_order_details_table.php) *(empty)* | **NEEDS USER CONFIRMATION** *(implement full DDL with `item_status`, `UNIQUE(reservation_order_id, product_id)`, historical `unit_price`; confirm quantity representation & `item_status` authority)* |
| 24 | `product_reviews` | AgriMarket | [2026_11_29_085259](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_085259_create_product_reviews_table.php) | **REQUIRES TECHNICAL CORRECTION** *(drop `UNIQUE(product_id, buyer_id)`, add `reservation_order_id`, `UNIQUE(reservation_order_id, product_id)`, composite FKs, indexes)* |
| 25 | `notifications` | Messaging | [2026_11_29_084402](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_084402_create_notifications_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add nullable `reservation_order_id` `SET NULL`, expand `notification_type` `CHECK` to 5 types, add indexes)* |
| 26 | `user_device_tokens` | Messaging | *New migration required* | **REQUIRES TECHNICAL CORRECTION** *(implement new table per Approved Q5: `android`/`ios`/`web`, deactivate on logout, delete on permanent FCM invalidity)* |
| 27 | `support_tickets` | Support | [2026_11_29_085535](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_085535_create_support_tickets_table.php) | **NEEDS USER CONFIRMATION** *(expand `issue_type` `CHECK` for AgriMarket; add indexes; confirm whether user ticket cancellation exists for `'cancelled'` status)* |
| 28 | `settings` | Config | [2026_11_29_094136](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_094136_create_settings_table.php) | **REQUIRES TECHNICAL CORRECTION** *(change `updated_by` `RESTRICT` → `SET NULL`; add `(updated_by)` index)* |
| — | `product_varieties` / SQL `product_categories` | **RETIRED** | [2026_11_29_082916](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_082916_create_product_varieties_table.php) | **NOT JUSTIFIED — RETIRE** *(In SQL v1.4.0, `product_categories` is literally just an alias for `product_varieties` [`variety_id`, `variety_name`], NOT a taxonomy table; ERD has no separate category entity, and the approved model establishes that variety = product.)* |
| 29–36 | `password_reset_tokens`, `sessions`, `cache`, `cache_locks`, `jobs`, `job_batches`, `failed_jobs`, `personal_access_tokens` | Laravel / Sanctum | `0001_01_01_*`, [2026_11_28_150155](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_150155_create_personal_access_tokens_table.php) | **APPROVED** *(standard framework plumbing; `personal_access_tokens` awaits migration run)* |


---

## 5. Table-by-Table Design

> Every table in the review list (including `product_categories`) is documented with: **Purpose**, **PK**, **FKs**, **Cardinality**, **Key Constraints**, **Approved Function Justification**, and **Redundant / Unjustified Fields Removed or Flagged**.

### 5.1 Identity & Access (`users`, `farmers`, `buyers`)

1. **`users`**
   - **Purpose**: Central authentication, role, contact, and account-state record for admins, farmers, and buyers across Flutter and AgriMarket.
   - **PK**: `user_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**: None.
   - **Cardinality**: `1 : 0..1` to `farmers`; `1 : 0..1` to `buyers`; `1 : N` to `notifications`, `user_device_tokens`, `support_tickets`, `products(moderated_by)`, `settings(updated_by)`.
   - **Key Constraints**: `username TEXT NOT NULL UNIQUE`, `email TEXT COLLATE NOCASE NOT NULL UNIQUE`, `phone TEXT NOT NULL UNIQUE` (single authoritative phone per Q6), `role TEXT NOT NULL DEFAULT 'farmer' CHECK(role IN ('admin','farmer','buyer'))`, `account_status TEXT NOT NULL DEFAULT 'active' CHECK(account_status IN ('active','suspended','deactivated'))` (Approved Q6), `password_hash TEXT NOT NULL`, `registration_date`, Eloquent `created_at`/`updated_at`.
   - **Required By**: User, farmer, buyer, and admin management + Sanctum REST API authentication.
   - **Redundant / Unjustified Fields**: Do **not** add `fcm_token` on `users` (replaced by `user_device_tokens`). Remove nonexistent `remember_token` from `User::$hidden` and set `$authPasswordName = 'password_hash'` and `$rememberTokenName = ''` in `app/Models/User.php` (Laravel 13 auth fix).

2. **`farmers`**
   - **Purpose**: Farmer domain profile owning farms.
   - **PK**: `farmer_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**: `user_id INTEGER NOT NULL UNIQUE REFERENCES users(user_id) ON DELETE RESTRICT ON UPDATE CASCADE` *(correct current migration's `CASCADE` → `RESTRICT`)*.
   - **Cardinality**: `1 : 1` with `users`; `1 : N` with `farms`.
   - **Key Constraints**: `UNIQUE(user_id)`, `full_name TEXT NOT NULL`.
   - **Required By**: Farmer account management and farm ownership.
   - **Redundant / Unjustified Fields**: ERD's `المزرعة _ ID` (`farm_id`) on `المزارع` is **inverted/redundant** with `farms.farmer_id` and remains omitted.

3. **`buyers`**
   - **Purpose**: AgriMarket buyer profile owning a persistent cart, reservation orders, and product reviews.
   - **PK**: `buyer_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**: `user_id INTEGER NOT NULL UNIQUE REFERENCES users(user_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
   - **Cardinality**: `1 : 1` with `users`; `1 : 0..1` with `carts`; `1 : N` with `reservation_orders` and `product_reviews`.
   - **Key Constraints**: `UNIQUE(user_id)`, `buyer_name TEXT NOT NULL`, `profile_status TEXT NOT NULL DEFAULT 'incomplete' CHECK(profile_status IN ('incomplete', 'complete'))` *(recommended profile-completeness states — replaces current migration's `('pending','active','suspended')` which duplicated `users.account_status` in violation of Q6)*.
   - **Required By**: AgriMarket buyer management, shopping cart, reservations, and reviews.
   - **Redundant / Unjustified Fields**:
     - **Remove `buyers.preferred_product_id`** (Approved Q6: ERD ellipse `ID_المنتج` has no relationship diamond and no approved feature uses it).
     - **Omit `buyers.phone`** (Approved Q6: `users.phone` is the single authoritative phone field).
     - **Omit SQL v1.4.0's `buyers.farmer_id`** and **ERD's `buyers.ID_التقييم`** (unjustified/inverted).

### 5.2 Farms, Fields & IoT Hardware (`farms`, `fields`, `esp32_devices`, `device_keys`, `sensors`)

4. **`farms`**
   - **Purpose**: Agricultural farm entity owned by a farmer.
   - **PK**: `farm_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**: `farmer_id INTEGER NOT NULL REFERENCES farmers(farmer_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
   - **Cardinality**: `N : 1` to `farmers`; `1 : N` to `fields`, `disease_case_logs`, `products`. *(No longer directly `1 : N` to `sensors` per Q1.)*
   - **Key Constraints**: `farm_name TEXT NOT NULL`, `governorate TEXT NOT NULL`, `district TEXT NOT NULL`, `address TEXT`, `crop_type TEXT`.
   - **Required By**: Farm management, field partitioning, diagnosis tracking, and product sourcing.
   - **Redundant / Unjustified Fields**: Omit ERD & SQL v1.4.0's redundant `farms.user_id` (`farms.farmer_id → farmers.user_id` is canonical).

5. **`fields`**
   - **Purpose**: Named plot/sub-division inside a farm that hosts installed sensors.
   - **PK**: `field_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**: `farm_id INTEGER NOT NULL REFERENCES farms(farm_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
   - **Cardinality**: `N : 1` to `farms`; `1 : N` to `sensors`.
   - **Key Constraints**: `UNIQUE(farm_id, field_name)`, `area_value REAL CHECK(area_value IS NULL OR area_value > 0)`, `area_unit TEXT CHECK(area_unit IS NULL OR area_unit IN ('m2','hectare','acre'))`, plus recommended pairing check `(area_value IS NULL AND area_unit IS NULL) OR (area_value IS NOT NULL AND area_unit IS NOT NULL)`.
   - **Required By**: Approved scope (*"Farms, fields, sensors, and sensor readings"*) and Q1 mandatory `sensors.field_id`.
   - **Redundant / Unjustified Fields**: Drop `CONSTRAINT uq_field_farm_pair UNIQUE(field_id, farm_id)` from the current migration because `sensors.farm_id` and its composite FK are removed per Q1.

6. **`esp32_devices`** *(NEW Table)*
   - **Purpose**: Physical ESP32 microcontroller board registry that owns board-level authentication keys and transmits readings for multiple attached sensors.
   - **PK**: `device_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**: None recommended on `esp32_devices` itself (keeping `field_id` strictly on `sensors` avoids redundant FKs and naturally supports both single-field and multi-field boards — see Section 9 & Q-Unresolved #1).
   - **Cardinality**: `1 : N` to `device_keys`; `1 : N` to `sensors`.
   - **Key Constraints**: `device_code TEXT NOT NULL UNIQUE` (hardware UID / MAC / serial), `device_name TEXT`, `status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive','maintenance','retired'))`.
   - **Required By**: Approved Q2 (ESP32 board-level credentials independent of individual sensors).
   - **Redundant / Unjustified Fields**: Do **not** duplicate `farm_id` or `sensor_id` on `esp32_devices`.

7. **`device_keys`**
   - **Purpose**: Stores hashed credentials (`key_hash`) for ESP32 board authentication (`X-Device-Key`), supporting revocation, expiration, and controlled overlapping key rotation.
   - **PK**: `key_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**: `device_id INTEGER NOT NULL REFERENCES esp32_devices(device_id) ON DELETE RESTRICT ON UPDATE CASCADE` *(replaces prohibited `sensor_id`)*.
   - **Cardinality**: `N : 1` to `esp32_devices` (multiple keys per board allowed for audit trail and controlled rotation grace period).
   - **Key Constraints**: `key_hash TEXT NOT NULL UNIQUE`, `issued_at TEXT NOT NULL`, `expires_at TEXT` (`CHECK(expires_at IS NULL OR expires_at > issued_at)`), `revoked INTEGER NOT NULL DEFAULT 0 CHECK(revoked IN (0, 1))`, optional `revoked_at TEXT`, `last_used_at TEXT`.
   - **Required By**: Approved Q2 IoT ingestion authentication in Laravel.
   - **Redundant / Unjustified Fields**: **Remove `device_keys.sensor_id`** (explicitly prohibited as credential ownership FK by Q2). Never store plaintext keys.

8. **`sensors`**
   - **Purpose**: Individual measurement sensor installed in a field and connected to an ESP32 board.
   - **PK**: `sensor_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**:
     - `field_id INTEGER NOT NULL REFERENCES fields(field_id) ON DELETE RESTRICT ON UPDATE CASCADE` *(Approved Q1: `NOT NULL`)*.
     - `device_id INTEGER NOT NULL REFERENCES esp32_devices(device_id) ON DELETE RESTRICT ON UPDATE CASCADE` *(or nullable only if offline/unwired sensors exist before board pairing)*.
   - **Cardinality**: `N : 1` to `fields`; `N : 1` to `esp32_devices`; `1 : N` to `sensor_readings`.
   - **Key Constraints**: `serial_number TEXT NOT NULL UNIQUE`, `sensor_type TEXT NOT NULL`, `unit_of_measure TEXT NOT NULL`, `status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','inactive','maintenance','error'))`, `installation_date TEXT`, `description TEXT`.
   - **Required By**: Field sensor inventory and measurement source identification in multi-sensor ESP32 payloads.
   - **Redundant / Unjustified Fields**: **Remove `sensors.farm_id`** and its composite FK `(field_id, farm_id)` (Approved Q1). **Keep `sensors.type_name` omitted** (Approved Q7).

### 5.3 Sensor Telemetry, Rules & Recommendations (`sensor_readings`, `agricultural_rules`, `agricultural_rule_recommendations`, `agricultural_recommendations`)

9. **`sensor_readings`**
   - **Purpose**: Historical IoT sensor telemetry persisted in SQLite with offline sync idempotency.
   - **PK**: `reading_id INTEGER PRIMARY KEY AUTOINCREMENT`.
   - **FKs**: `sensor_id INTEGER NOT NULL REFERENCES sensors(sensor_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
   - **Cardinality**: `N : 1` to `sensors`; `1 : N` to `agricultural_recommendations`.
   - **Key Constraints**: `temperature REAL`, `air_humidity REAL`, `soil_humidity REAL`, `reading_timestamp TEXT NOT NULL`, `sync_status TEXT NOT NULL DEFAULT 'synced' CHECK(sync_status IN ('synced','pending','failed'))`, `client_event_id TEXT UNIQUE` (Approved D12).
   - **Required By**: Historical telemetry, offline sync deduplication, and multi-rule agricultural evaluation.
   - **Redundant / Unjustified Fields**: **Remove `sensor_readings.rule_id`** (cannot hold multiple matching rules per reading and duplicates `agricultural_recommendations.rule_id`).

10. **`agricultural_rules`**
    - **Purpose**: Threshold-based agricultural rules evaluated against incoming sensor metrics.
    - **PK**: `rule_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: Scientific reference link — either nullable `reference_id REFERENCES agricultural_references(reference_id) ON DELETE SET NULL` (1:N) **or** M:N junction `agricultural_rule_references` *(cardinality requires user confirmation — Section 11 & Section 15)*.
    - **Cardinality**: `1 : N` to `agricultural_rule_recommendations` (at most 1 active); `1 : N` to `agricultural_recommendations`; `N : 1` or `M : N` to `agricultural_references` *(pending confirmation)*.
    - **Key Constraints**: `rule_name TEXT NOT NULL`, `metric_type TEXT NOT NULL`, `min_threshold REAL NOT NULL`, `max_threshold REAL NOT NULL`, `CHECK(min_threshold <= max_threshold)`.
    - **Required By**: Automated agricultural rule evaluation and scientific traceability.
    - **Redundant / Unjustified Fields**: None.

11. **`agricultural_rule_recommendations`**
    - **Purpose**: Reusable admin-authored recommendation templates associated with `agricultural_rules`, enforcing strictly **one active template per rule** (Approved Q3).
    - **PK**: `rule_recommendation_id INTEGER PRIMARY KEY AUTOINCREMENT` *(renamed from `recommendation_id`)*.
    - **FKs**: `rule_id INTEGER NOT NULL REFERENCES agricultural_rules(rule_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
    - **Cardinality**: `N : 1` to `agricultural_rules` (with at most 1 row where `is_active = 1` per `rule_id`); `1 : N` to `agricultural_recommendations`.
    - **Key Constraints**: `recommendation_text TEXT NOT NULL`, `is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))`, `CREATE UNIQUE INDEX uq_rule_one_active_template ON agricultural_rule_recommendations(rule_id) WHERE is_active = 1`.
    - **Required By**: Decoupling editable rule advice templates from immutable farmer recommendation history (Approved Q3).
    - **Redundant / Unjustified Fields**: Eliminate duplicate PK name `recommendation_id`.

12. **`agricultural_recommendations`**
    - **Purpose**: Immutable generated recommendation history associated with `sensor_readings`, supporting multiple triggered rules per single reading.
    - **PK**: `recommendation_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**:
      - `reading_id INTEGER NOT NULL REFERENCES sensor_readings(reading_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
      - `rule_id INTEGER REFERENCES agricultural_rules(rule_id) ON DELETE SET NULL ON UPDATE CASCADE`.
      - `rule_recommendation_id INTEGER REFERENCES agricultural_rule_recommendations(rule_recommendation_id) ON DELETE SET NULL ON UPDATE CASCADE` *(optional lineage FK preserving history if template is retired)*.
    - **Cardinality**: `N : 1` to `sensor_readings`, `agricultural_rules`, and `agricultural_rule_recommendations`.
    - **Key Constraints**: `recommendation_text TEXT NOT NULL` (immutable snapshot), `recommended_at TEXT NOT NULL`, `CREATE UNIQUE INDEX uq_rec_reading_rule ON agricultural_recommendations(reading_id, rule_id) WHERE rule_id IS NOT NULL` (prevents duplicates on reading reprocessing given 1 active template per rule).
    - **Required By**: Farmer recommendation timeline, multi-rule evaluation, and historical auditability.
    - **Redundant / Unjustified Fields**: None.

### 5.4 Knowledge Base & Plant Disease Diagnosis (`agricultural_references`, `diseases`, `treatments`, `disease_treatments`, `disease_case_logs`)

13. **`agricultural_references`**
    - **Purpose**: Authoritative scientific/institutional source catalog for diseases, treatments, and rules.
    - **PK**: `reference_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: None.
    - **Cardinality**: `1 : N` to `diseases`, `treatments`, and `agricultural_rules` *(or `M : N` to `agricultural_rules` pending confirmation)*.
    - **Key Constraints**: `title TEXT NOT NULL`, `publication_year INTEGER CHECK(publication_year IS NULL OR publication_year BETWEEN 1900 AND 2200)`, `reference_type TEXT NOT NULL CHECK(reference_type IN ('disease','treatment','rule','general'))`, `is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))`.
    - **Required By**: Scientific source traceability (Approved D12).
    - **Redundant / Unjustified Fields**: None.

14. **`diseases`**
    - **Purpose**: Plant disease/pest catalog with Arabic, English, and scientific names.
    - **PK**: `disease_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `reference_id INTEGER REFERENCES agricultural_references(reference_id) ON DELETE SET NULL ON UPDATE CASCADE`.
    - **Cardinality**: `N : 1` to `agricultural_references`; `M : N` to `treatments` via `disease_treatments`; `1 : N` to `disease_case_logs`.
    - **Key Constraints**: `name_ar TEXT NOT NULL`, `name_en TEXT`, `scientific_name TEXT`, `description TEXT`.
    - **Required By**: Disease reference database and AI diagnosis mapping.
    - **Redundant / Unjustified Fields**: None.

15. **`treatments`**
    - **Purpose**: Approved crop disease treatment catalog.
    - **PK**: `treatment_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `reference_id INTEGER REFERENCES agricultural_references(reference_id) ON DELETE SET NULL ON UPDATE CASCADE`.
    - **Cardinality**: `N : 1` to `agricultural_references`; `M : N` to `diseases` via `disease_treatments`.
    - **Key Constraints**: `treatment_name TEXT NOT NULL`, `treatment_type TEXT NOT NULL CHECK(treatment_type IN ('chemical','organic','biological','preventive','cultural'))`.
    - **Required By**: Treatment recommendations after disease diagnosis.
    - **Redundant / Unjustified Fields**: **Remove `treatments.reference_source`** (Approved Q7: `reference_id` covers source traceability; ERD's `المرض _ ID` also remains omitted due to M:N `disease_treatments`).

16. **`disease_treatments`**
    - **Purpose**: M:N junction table linking diseases to applicable treatments.
    - **PK**: Composite `PRIMARY KEY (disease_id, treatment_id)`.
    - **FKs**: `disease_id → diseases(disease_id) ON DELETE CASCADE`, `treatment_id → treatments(treatment_id) ON DELETE CASCADE`.
    - **Cardinality**: Implements `diseases M : N treatments`.
    - **Key Constraints**: Composite PK prevents duplicate pairs.
    - **Required By**: Approved ERD M:N relationship (`المرض n — له — n العلاج`).
    - **Redundant / Unjustified Fields**: None.

17. **`disease_case_logs`**
    - **Purpose**: Farmer plant diagnosis history including AI inference audit metadata and Firebase Storage leaf image URL.
    - **PK**: `case_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `farm_id INTEGER NOT NULL REFERENCES farms(farm_id) ON DELETE RESTRICT`, `disease_id INTEGER REFERENCES diseases(disease_id) ON DELETE RESTRICT` *(nullable for healthy-plant classifications)*.
    - **Cardinality**: `N : 1` to `farms`; `N : 0..1` to `diseases`.
    - **Key Constraints**: `detected_at TEXT NOT NULL`, `confidence_score REAL` (`CHECK` in `[0.0, 1.0]` — **Q7 evaluation**: `NOT NULL` if all diagnoses come from on-device TFLite inference per `AgriTech_Flutter_API_Mapping_v1.4.0.md`; nullable only if non-AI manual diagnoses are supported — flagged in Section 15), `image_url TEXT`, `client_event_id TEXT UNIQUE`, `predicted_label TEXT`, `model_version TEXT`.
    - **Required By**: Diagnosis history, offline sync idempotency, and AI model auditing.
    - **Redundant / Unjustified Fields**: None.

### 5.5 AgriMarket Catalog, Cart, Reservation Orders & Reviews (`products`, `product_images`, `carts`, `cart_items`, `reservation_orders`, `order_details`, `product_reviews`)

18. **`products`**
    - **Purpose**: AgriMarket product listing (the variety *is* the product itself) with admin approval/moderation workflow.
    - **PK**: `product_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `farm_id INTEGER NOT NULL REFERENCES farms(farm_id) ON DELETE RESTRICT`, `moderated_by INTEGER REFERENCES users(user_id) ON DELETE SET NULL`.
    - **Cardinality**: `N : 1` to `farms` and `users(moderated_by)`; `1 : N` to `product_images`, `cart_items`, `order_details`, `product_reviews`.
    - **Key Constraints**: `product_name TEXT NOT NULL`, `description TEXT`, `price` (`>= 0`, monetary precision per Section 8.2), `currency` (`IN ('USD', 'YER')` — recommended per Section 8.2), `available_quantity` (`>= 0`, unified quantity type per Section 8.2), `published_at TEXT` (nullable; set upon admin approval), `publication_status TEXT NOT NULL DEFAULT 'pending' CHECK(publication_status IN ('pending','approved','rejected','suspended'))`, `moderation_note TEXT`, `moderated_at TEXT`, `processing_method TEXT`, `agricultural_region TEXT`.
    - **Required By**: AgriMarket product catalog, farmer listings, and admin product moderation.
    - **Redundant / Unjustified Fields**: Omit ERD `المنتج.رابط الصورة` (`product_images` with `is_primary = 1` is the sole image source).

19. **`product_images`**
    - **Purpose**: Direct product image gallery stored in Firebase Storage.
    - **PK**: `image_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `product_id INTEGER NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
    - **Cardinality**: `N : 1` to `products`.
    - **Key Constraints**: `image_url TEXT NOT NULL`, `is_primary INTEGER NOT NULL DEFAULT 0 CHECK(is_primary IN (0, 1))`, `CREATE UNIQUE INDEX uq_product_primary_image ON product_images(product_id) WHERE is_primary = 1`.
    - **Required By**: Approved D5 (direct product images).
    - **Redundant / Unjustified Fields**: **Remove `product_images.variety_id`** and its composite FK `(variety_id, product_id)` (Approved D5).

- **RETIRED — `product_categories` / `product_varieties`**:
  - **Audit Verdict**: **NOT JUSTIFIED — DO NOT CREATE.** In `AgriTech_Complete_Database_v1.4.0.sql` (line 319), `product_categories` literally defined `variety_id`, `product_id`, `variety_name`, and `variety_description` for ERD entity `صنف` (Product Variety), which Laravel migrations renamed `product_varieties`. Neither the October 28 ERD nor the approved product model defines a separate category taxonomy or product-variety entity because **the variety is the product itself**.

20. **`carts`**
    - **Purpose**: AgriMarket persistent shopping cart container owned by a buyer, holding products across one or multiple farmers before reservation conversion.
    - **PK**: `cart_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `buyer_id INTEGER NOT NULL UNIQUE REFERENCES buyers(buyer_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
    - **Cardinality**: `1 : 1` with `buyers`; `1 : N` with `cart_items`.
    - **Key Constraints**: `UNIQUE(buyer_id)` *(if 1:1 persistent cart; see Section 7 for optional `1:N` converted-cart history trade-off)*.
    - **Required By**: Reinstated AgriMarket shopping cart scope (Section 3 of mandate).
    - **Redundant / Unjustified Fields**: Do **not** add `farmer_id`, `farm_id`, `total_price`, or payment/checkout fields to `carts`.

21. **`cart_items`**
    - **Purpose**: Individual product quantities inside a buyer's cart, resolving farmer ownership strictly through `products → farms → farmers`.
    - **PK**: `cart_item_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `cart_id INTEGER NOT NULL REFERENCES carts(cart_id) ON DELETE CASCADE ON UPDATE CASCADE`, `product_id INTEGER NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
    - **Cardinality**: `N : 1` to `carts`; `N : 1` to `products`.
    - **Key Constraints**: `UNIQUE(cart_id, product_id)`, `quantity` (`> 0`, same representation as `products.available_quantity`).
    - **Required By**: Reinstated AgriMarket shopping cart item management (add, update quantity, remove, multi-farmer grouping, convert to reservation order).
    - **Redundant / Unjustified Fields**: Do **not** store `unit_price`, `farmer_id`, or `buyer_id` on `cart_items` (live price comes from `products.price`; historical price snapshot is recorded only in `order_details` upon conversion).

22. **`reservation_orders`**
    - **Purpose**: Header record of an AgriMarket reservation request that can span products from multiple farmers, tracking overall order status and reservation expiry.
    - **PK**: `reservation_order_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `buyer_id INTEGER NOT NULL REFERENCES buyers(buyer_id) ON DELETE RESTRICT ON UPDATE CASCADE` *(plus optional nullable `source_cart_id` only if `1:N` archived carts are confirmed — see Section 7)*.
    - **Cardinality**: `N : 1` to `buyers`; `1 : N` to `order_details`, `notifications`, `product_reviews`.
    - **Key Constraints**: `total_price >= 0`, `currency IN ('USD','YER')` *(if single-currency per order — Section 8.2)*, `order_date TEXT NOT NULL`, `reservation_expires_at TEXT NOT NULL CHECK(reservation_expires_at > order_date)`, `order_status TEXT NOT NULL DEFAULT 'pending' CHECK(order_status IN ('pending','confirmed','completed','cancelled','expired'))`, `UNIQUE(reservation_order_id, buyer_id)` (supports composite FK from `product_reviews`).
    - **Required By**: AgriMarket reservation requests (Approved D6).
    - **Redundant / Unjustified Fields**: Do **not** add `farmer_id`, `farm_id`, `product_id`, `quantity`, or circular `notification_id` on `reservation_orders`.

23. **`order_details`**
    - **Purpose**: Immutable reservation line item preserving `requested_quantity`, historical `unit_price`, product link (deriving owning farmer), and independent **`item_status`** (Approved Q4).
    - **PK**: `order_detail_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `reservation_order_id INTEGER NOT NULL REFERENCES reservation_orders(reservation_order_id) ON DELETE CASCADE ON UPDATE CASCADE`, `product_id INTEGER NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
    - **Cardinality**: `N : 1` to `reservation_orders`; `N : 1` to `products`; `1 : 0..1` to `product_reviews` via `(reservation_order_id, product_id)`.
    - **Key Constraints**: `UNIQUE(reservation_order_id, product_id)`, `requested_quantity > 0` (same representation as `products.available_quantity`), `unit_price >= 0`, `currency IN ('USD','YER')` *(if mixed-currency orders exist — Section 8.2)*, `item_status TEXT NOT NULL DEFAULT 'pending' CHECK(item_status IN ('pending','confirmed','completed','cancelled','expired'))`, `description TEXT`.
    - **Required By**: Multi-farmer order details, historical pricing, independent item-level fulfillment, and stock confirmation/restoration (Approved D6).
    - **Redundant / Unjustified Fields**: Omit ERD's redundant `order_details.user_id` and never add `farmer_id` or `variety_id`.

24. **`product_reviews`**
    - **Purpose**: Buyer product ratings and comments linked to a specific completed reservation order.
    - **PK**: `review_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**:
      - `FOREIGN KEY (reservation_order_id, buyer_id) REFERENCES reservation_orders(reservation_order_id, buyer_id) ON DELETE RESTRICT ON UPDATE CASCADE`
      - `FOREIGN KEY (reservation_order_id, product_id) REFERENCES order_details(reservation_order_id, product_id) ON DELETE RESTRICT ON UPDATE CASCADE`
      - `FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE RESTRICT ON UPDATE CASCADE`
    - **Cardinality**: `N : 1` to `buyers`, `products`, and `reservation_orders` (at most 1 review per `(reservation_order_id, product_id)`).
    - **Key Constraints**: **`UNIQUE(reservation_order_id, product_id)`** (drop `UNIQUE(product_id, buyer_id)`), `rating_stars INTEGER NOT NULL CHECK(rating_stars BETWEEN 1 AND 5)`, `comment TEXT`.
    - **Required By**: AgriMarket completed-order product reviews (Approved D7).
    - **Redundant / Unjustified Fields**: Omit SQL v1.4.0's redundant `product_reviews.user_id`.

### 5.6 Notifications, FCM, Support & Settings (`notifications`, `user_device_tokens`, `support_tickets`, `settings`)

25. **`notifications`**
    - **Purpose**: Authoritative persistent in-app notification inbox for Flutter and AgriMarket users.
    - **PK**: `notification_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `user_id INTEGER NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT`, `reservation_order_id INTEGER REFERENCES reservation_orders(reservation_order_id) ON DELETE SET NULL`.
    - **Cardinality**: `N : 1` to `users`; `N : 0..1` to `reservation_orders`.
    - **Key Constraints**: `title TEXT NOT NULL`, `message TEXT NOT NULL`, `notification_type TEXT NOT NULL CHECK(notification_type IN ('sensor_alert','disease_alert','system','reservation_order','inquiry'))`, `read_status TEXT NOT NULL DEFAULT 'unread' CHECK(read_status IN ('read','unread'))`, `notification_timestamp TEXT NOT NULL`, `reference_id INTEGER`.
    - **Required By**: Alerts for sensors, diseases, system notices, inquiries, and multi-farmer reservation orders.
    - **Redundant / Unjustified Fields**: None (breaks circular FK by placing `reservation_order_id` here only).

26. **`user_device_tokens`** *(NEW Table)*
    - **Purpose**: Multi-device FCM push registration token store for Flutter (Android/iOS) and React Web.
    - **PK**: `device_token_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `user_id INTEGER NOT NULL REFERENCES users(user_id) ON DELETE CASCADE ON UPDATE CASCADE`.
    - **Cardinality**: `N : 1` to `users`.
    - **Key Constraints**: `fcm_token TEXT NOT NULL UNIQUE`, `platform TEXT NOT NULL CHECK(platform IN ('android','ios','web'))` (Approved Q5), `device_name TEXT`, `is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))`, `last_used_at TEXT`.
    - **Required By**: Multi-device FCM push notifications across Android, iOS, and Web (Approved Q5).
    - **Redundant / Unjustified Fields**: None.

27. **`support_tickets`**
    - **Purpose**: Dual-platform support requests from farmers, buyers, and admins.
    - **PK**: `ticket_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `user_id INTEGER NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT ON UPDATE CASCADE`.
    - **Cardinality**: `N : 1` to `users`.
    - **Key Constraints**: `issue_type TEXT NOT NULL CHECK(issue_type IN ('technical','account','sensor','farm_management','marketplace','product','reservation_order','other'))`, `issue_details TEXT NOT NULL`, `ticket_status TEXT NOT NULL DEFAULT 'open' CHECK(ticket_status IN ('open','in_progress','resolved','closed'))` *(include `'cancelled'` only if user ticket-cancellation workflow is confirmed per Q7 — Section 15)*.
    - **Required By**: Support tickets in Flutter and AgriMarket (Approved D8).
    - **Redundant / Unjustified Fields**: Do **not** add `admin_response`, `resolved_by`, or `resolved_at` (Approved D8).

28. **`settings`**
    - **Purpose**: Admin-managed system configuration key-value store.
    - **PK**: `setting_id INTEGER PRIMARY KEY AUTOINCREMENT`.
    - **FKs**: `updated_by INTEGER REFERENCES users(user_id) ON DELETE SET NULL ON UPDATE CASCADE` *(fix current migration's `RESTRICT` → `SET NULL`)*.
    - **Cardinality**: `N : 0..1` to `users`.
    - **Key Constraints**: `setting_key TEXT NOT NULL UNIQUE`, `setting_value TEXT`, `value_type TEXT NOT NULL DEFAULT 'string' CHECK(value_type IN ('string','number','boolean','json'))`, `is_public INTEGER NOT NULL DEFAULT 0 CHECK(is_public IN (0, 1))`, `description TEXT`.
    - **Required By**: System settings scope (Approved D12).
    - **Redundant / Unjustified Fields**: None.

29–36. **Laravel & Sanctum Framework Tables** (`password_reset_tokens`, `sessions`, `cache`, `cache_locks`, `jobs`, `job_batches`, `failed_jobs`, `personal_access_tokens`): Standard Laravel 13 runtime and Sanctum API authentication infrastructure. Required by `.env` (`SESSION_DRIVER=database`, `CACHE_STORE=database`, `QUEUE_CONNECTION=database`) and `routes/api.php` (`auth:sanctum`).

---

## 6. Relationships & Cardinalities

| Parent Table | Cardinality | Child Table | Foreign Key(s) & Ownership Semantics |
|---|---|---|---|
| `users` | `1 : 0..1` | `farmers` | `farmers.user_id` (UNIQUE) — farmer role profile |
| `users` | `1 : 0..1` | `buyers` | `buyers.user_id` (UNIQUE) — buyer role profile |
| `users` | `1 : N` | `notifications` | `notifications.user_id` — in-app notification recipient |
| `users` | `1 : N` | `user_device_tokens` | `user_device_tokens.user_id` — multi-device FCM tokens |
| `users` | `1 : N` | `support_tickets` | `support_tickets.user_id` — ticket submitter across Flutter & AgriMarket |
| `users` | `1 : N` | `products` | `products.moderated_by` (nullable) — approving/suspending admin |
| `users` | `1 : N` | `settings` | `settings.updated_by` (nullable) — last admin editor |
| `farmers` | `1 : N` | `farms` | `farms.farmer_id` — one farmer owns multiple farms |
| `farms` | `1 : N` | `fields` | `fields.farm_id` — farm plots |
| `farms` | `1 : N` | `disease_case_logs` | `disease_case_logs.farm_id` — farm diagnosis history |
| `farms` | `1 : N` | `products` | `products.farm_id` — farm-produced AgriMarket listings |
| `fields` | `1 : N` | `sensors` | `sensors.field_id` (`NOT NULL`) — sensors belong to fields only |
| `esp32_devices` | `1 : N` | `device_keys` | `device_keys.device_id` — board credentials (with rotation overlap) |
| `esp32_devices` | `1 : N` | `sensors` | `sensors.device_id` — one board transmits readings for multiple sensors |
| `sensors` | `1 : N` | `sensor_readings` | `sensor_readings.sensor_id` — time-series telemetry |
| `sensor_readings` | `1 : N` | `agricultural_recommendations` | `agricultural_recommendations.reading_id` — multi-rule history per reading |
| `agricultural_rules` | `1 : N` *(1 active)* | `agricultural_rule_recommendations` | `agricultural_rule_recommendations.rule_id` (`UNIQUE WHERE is_active = 1`) |
| `agricultural_rules` | `1 : N` | `agricultural_recommendations` | `agricultural_recommendations.rule_id` (`SET NULL`) |
| `agricultural_rule_recommendations` | `1 : N` | `agricultural_recommendations` | `agricultural_recommendations.rule_recommendation_id` (`SET NULL`) |
| `agricultural_references` | `1 : N` | `diseases`, `treatments` | `reference_id` (`SET NULL`) |
| `agricultural_references` | `1 : N` or `M : N` *(TBD)* | `agricultural_rules` | `agricultural_rules.reference_id` OR `agricultural_rule_references` *(Section 11)* |
| `diseases` | `M : N` | `treatments` | Junction `disease_treatments(disease_id, treatment_id)` |
| `diseases` | `1 : N` | `disease_case_logs` | `disease_case_logs.disease_id` (nullable for healthy diagnoses) |
| `products` | `1 : N` | `product_images` | `product_images.product_id` (max 1 primary via partial unique index) |
| `buyers` | `1 : 0..1` | `carts` | `carts.buyer_id` (UNIQUE) — persistent buyer cart |
| `carts` | `1 : N` | `cart_items` | `cart_items.cart_id` — cart product lines |
| `products` | `1 : N` | `cart_items` | `cart_items.product_id` — derives farmer via `products → farms` |
| `buyers` | `1 : N` | `reservation_orders` | `reservation_orders.buyer_id` — buyer reservation requests |
| `reservation_orders` | `1 : N` | `order_details` | `order_details.reservation_order_id` — multi-farmer line items |
| `products` | `1 : N` | `order_details` | `order_details.product_id` — derives farmer via `products → farms` |
| `reservation_orders` | `1 : N` | `notifications` | `notifications.reservation_order_id` (`SET NULL`) — buyer + per-farmer alerts |
| `reservation_orders` + `buyers` + `order_details` | `1 : 0..1` per `(order, product)` | `product_reviews` | Composite FKs `(reservation_order_id, buyer_id)` & `(reservation_order_id, product_id)` |


---

## 7. Cart-to-Reservation Workflow

`carts` and `cart_items` are **APPROVED and REQUIRED** in AgriMarket as a pre-reservation staging container. **No online payment, payment gateway, checkout service, or delivery/shipping workflow is included.**

```mermaid
flowchart LR
    B["Buyer (AgriMarket)"] -->|"Add / Update Qty / Remove"| CI["cart_items (cart_id, product_id, quantity)"]
    CI -->|"N:1"| C["carts (buyer_id UNIQUE)"]
    CI -->|"Convert Cart (BEGIN IMMEDIATE)"| V["Validate: non-empty, all products approved, stock available"]
    V -->|"Insert Header"| RO["reservation_orders (order_status='pending', total_price, expires_at)"]
    V -->|"Copy Lines + Snapshot Live Price"| OD["order_details (product_id, requested_quantity, unit_price, item_status='pending')"]
    V -->|"Clear Converted Items"| CI
    OD -->|"Notify Buyer + Distinct Farmers"| N["notifications (type='reservation_order', reservation_order_id)"]
    N -->|"Queued Push"| FCM["user_device_tokens (android/ios/web) -> FCM"]
```

### Cart Operations & Conversion Rules
1. **Add Product**: Verify `products.publication_status = 'approved'` and `quantity > 0`. Upsert `cart_items` by `UNIQUE(cart_id, product_id)`.
2. **Update Quantity / Remove Product**: Update `cart_items.quantity` (`> 0`, checked against `products.available_quantity`) or delete the `cart_items` row. Live prices are read from `products.price` on fetch (never duplicated into `cart_items`).
3. **Convert Cart to Reservation Order (Atomic SQLite Transaction)**:
   - Re-verify cart is non-empty, all products remain `publication_status = 'approved'`, and `cart_items.quantity <= products.available_quantity`.
   - Snapshot `unit_price = products.price` per item and calculate `total_price` server-side.
   - Insert `reservation_orders` with `order_status = 'pending'` and `order_details` rows with `item_status = 'pending'`.
   - **Stock is NOT decremented yet** on `'pending'` creation; per **Approved Q4**, stock decreases when the reservation is **confirmed** and is restored if a confirmed reservation is **cancelled** or **expires**.
   - Clear converted rows from `cart_items` (retaining the buyer's reusable `carts` row).
   - Persist `notifications` for the buyer and for each distinct farmer owning products in `order_details`.

### Source-Cart to Reservation-Order Relationship Analysis
- **Option A — Keep `carts` `1:1` (`buyer_id UNIQUE`) and omit `reservation_orders.cart_id` (Recommended for minimal non-redundant schema)**: Because each buyer has a single mutable active cart whose items are cleared on conversion, adding `cart_id` to `reservation_orders` adds a transitive dependency with `buyer_id` without preserving historical cart snapshots (since `cart_items` are emptied).
- **Option B — Preserve `reservation_orders.source_cart_id` via `1:N` archived carts**: Only justified if business auditing requires querying which specific cart session produced each reservation order (requires `carts.cart_status IN ('active','converted')`, partial unique index `UNIQUE(buyer_id) WHERE cart_status = 'active'`, keeping `cart_items` frozen on converted carts, and nullable `reservation_orders.source_cart_id` with composite FK `(source_cart_id, buyer_id)`).
- **Status**: Documented as **Technical Recommendation (Option A)**; if Option B audit history is required, confirm in Section 15.

---

## 8. Multi-Farmer Order Integrity, Quantity Precision & Currency Review

### 8.1 Multi-Farmer Ownership & Item-Level Status (`order_details.item_status`)
- **Non-Redundant Ownership Chain**:
  - Cart items: `carts (buyer_id)` → `cart_items (product_id)` → `products (farm_id)` → `farms (farmer_id)` → `farmers (user_id)`.
  - Order items: `reservation_orders (buyer_id)` → `order_details (product_id)` → `products (farm_id)` → `farms (farmer_id)` → `farmers (user_id)`.
- **Independent Item-Level Fulfillment (Approved Q4)**:
  - Each `order_details` row carries **`item_status TEXT NOT NULL DEFAULT 'pending' CHECK(item_status IN ('pending','confirmed','completed','cancelled','expired'))`**.
  - Farmer A only sees and acts on `order_details` rows belonging to Farmer A's farms; Farmer B independently handles Farmer B's rows in the same order.
- **Stock Confirmation & Restoration Rules (Approved Q4)**:
  - `pending` → `confirmed`: Inside a `BEGIN IMMEDIATE` transaction, verify `products.available_quantity >= order_details.requested_quantity` and decrement `products.available_quantity`.
  - `confirmed` → `cancelled` or `confirmed` → `expired`: Atomically restore `products.available_quantity += order_details.requested_quantity`.
  - `pending` → `cancelled` or `pending` → `expired`: No stock adjustment (stock was never deducted while `pending`).
- **Header `reservation_orders.order_status` Derivation**:
  - When all items share the same state, header `order_status` matches (`pending`, `confirmed`, `completed`, `cancelled`, `expired`).
  - **Unresolved workflow rules (flagged in Section 15 — not invented here)**:
    1. When items within one multi-farmer order diverge (e.g., Farmer A's item is `completed` while Farmer B's item is `pending` or `cancelled`), what exact deterministic rule derives header `reservation_orders.order_status` over the 5 approved states (or are partial header states ever wanted)?
    2. Which roles are authorized to trigger each `item_status` transition (`farmer`, `buyer`, `admin`, scheduled expiry job)?
    3. Can a buyer review Farmer A's product as soon as Farmer A's `order_details.item_status = 'completed'`, or only after the entire header `reservation_orders.order_status = 'completed'`?

### 8.2 Quantity Precision Review (Reassessing v3's `REAL` Recommendation)

Agricultural products may be sold by weight (including fractional quantities such as `0.5 kg`, `1.25 kg`, `2.750 kg`). Reassessing SQLite-compatible representations for **`products.available_quantity`**, **`cart_items.quantity`**, and **`order_details.requested_quantity`**:

| Representation | SQLite Type | Exact Base-10 Math? | SQLite `SUM`/`CHECK`/`ORDER` | Pros & Cons |
|---|---|---|---|---|
| **1. SQLite `REAL`** (IEEE-754 64-bit float) | `REAL` | **No** (binary float drift: `10.0 - 0.1 - 0.2 = 9.700000000000001`) | Native numeric, but floating drift can break `CHECK(>= 0)` at boundary (`-1.11e-16`) or leave phantom dust | Simple reads/writes, but risky for repeated confirm/cancel/expire stock arithmetic unless every write uses PHP `bcmath` + rounding. |
| **2. Scaled `INTEGER`** (fixed scale ×1000 = milli-units / grams; e.g., `1.250 kg` → `1250`) | `INTEGER` | **Yes — 100% exact** (up to 3 decimal places) | Exact integer `+`, `-`, `SUM()`, `CHECK(>= 0)`, fast B-tree indexing | Zero floating-point drift on stock decrements/restorations; requires consistent ×1000 conversion in Laravel model casts/accessors and explicit unit clarity on `products`. |
| **3. Fixed-precision `TEXT`** (e.g., `'12.500'`) | `TEXT` | Only in PHP (`bcmath`), **NOT in SQLite SQL** | **Broken in SQL**: SQLite `SUM()` casts `TEXT` to `REAL` (reintroducing float drift), and `<`/`ORDER BY` compares lexicographically (`'9.5' > '10.0'`) | Unsuitable for SQLite inventory comparisons and aggregations. |

- **Technical Recommendation (Quantities)**:
  - Adopt **Option 2: Integer-based scaled quantities (`INTEGER` at scale ×1000, i.e., milli-units supporting 0.001 precision such as 1 gram for kg)** consistently across `products.available_quantity`, `cart_items.quantity`, and `order_details.requested_quantity` (all `INTEGER`, with `CHECK(available_quantity >= 0)`, `CHECK(quantity > 0)`, `CHECK(requested_quantity > 0)`).
  - Pair with an explicit `unit_of_measure` (e.g., `'kg'`, `'g'`, `'liter'`, `'box'`, `'unit'`) on `products` so buyers and farmers never suffer unit ambiguity, and express `cart_items.quantity` and `order_details.requested_quantity` strictly in the product's declared unit (no implicit cross-unit conversion).
  - *Note*: Adopting scaled `INTEGER` and adding `products.unit_of_measure` is a **Technical Recommendation** requiring confirmation in Section 15 (since neither the ERD nor SQL v1.4.0 defines a product unit column or scaled integer API convention).

### 8.3 Monetary Precision & Currency Separation (**USD and YER Only**)
- **Do NOT conflate quantity precision with monetary precision**:
  - Quantities measure physical weight/count (scale ×1000 milli-units).
  - Monetary values (`products.price`, `order_details.unit_price`, `reservation_orders.total_price`) represent currency amounts in **USD and YER only** (`CHECK(currency IN ('USD', 'YER'))` — no other currencies).
- **Monetary Storage Recommendation**: Store monetary amounts in **integer minor units** (×100: USD cents / YER ×100) OR consistent server-side `bcmath` fixed 2-decimal precision, with an explicit **`currency TEXT NOT NULL CHECK(currency IN ('USD', 'YER'))`** column.
- **Critical Multi-Farmer Currency Gap (Flagged in Section 15)**: Neither the Oct 28 ERD, SQL v1.4.0, current migrations, nor API v1.4.0 includes a `currency` column yet. If Farmer 1 lists a product in `USD` and Farmer 2 lists a product in `YER`, both cannot be added into a single scalar `reservation_orders.total_price` without defining how mixed currencies are handled (e.g., restrict each reservation order to a single currency, OR store `currency` per line item and split/group totals by currency without inventing an unapproved FX exchange-rate engine).

---

## 9. ESP32 Authentication and Sensor Relationships

### Approved Topology & Minimum Required Schema
- **Approved (Q1 + Q2)**:
  - `sensors.field_id` is **`NOT NULL`** (`sensors → fields → farms → farmers`); `sensors.farm_id` is **removed**.
  - Dedicated **`esp32_devices`** table (`device_id PK`, `device_code UNIQUE`, `device_name`, `status CHECK('active','inactive','maintenance','retired')`).
  - **`device_keys`** replaces `sensor_id` with **`device_id INTEGER NOT NULL REFERENCES esp32_devices(device_id) ON DELETE RESTRICT ON UPDATE CASCADE`**.
  - **`sensors`** adds **`device_id REFERENCES esp32_devices(device_id) ON DELETE RESTRICT ON UPDATE CASCADE`** so one ESP32 board transmits readings for multiple sensors while each sensor retains its own `sensor_id` and `serial_number`.
- **Single-Field vs. Multi-Field Board Topology**:
  - Keeping `field_id` **only on `sensors`** (and **not** adding `field_id` on `esp32_devices`) avoids redundant foreign keys and cleanly supports **both** single-field and multi-field physical ESP32 boards. Whether business operations permit one ESP32 board to serve sensors across multiple fields is explicitly flagged in Section 15 (not established by the ERD).
- **Credential Validation, Revocation, Expiration & Rotation Grace Period (Approved Q2)**:
  - Raw key (≥256-bit random) returned once on admin issuance; stored solely as cryptographic hash in `device_keys.key_hash UNIQUE`.
  - On `POST /device/readings`: hash `X-Device-Key` → verify `device_keys.revoked = 0` AND `(expires_at IS NULL OR expires_at > datetime('now'))` AND `esp32_devices.status = 'active'` → resolve `device_id` → verify target sensor (`serial_number`/`sensor_id`) belongs to `sensors.device_id = device_id`.
  - **Controlled Rotation Grace Period**: Multiple non-revoked keys per `device_id` are permitted temporarily while flashing a new key onto the board (no `UNIQUE(device_id) WHERE revoked = 0`), enforced with finite `expires_at` on the retiring key and explicit admin revocation (`revoked = 1`, `revoked_at`).

---

## 10. Agricultural Rules and Recommendation History

### Approved Architecture (Q3 + Multi-Rule Evaluation)
1. **Multi-Rule Triggering**: Each `sensor_readings` row captures `temperature`, `air_humidity`, and `soil_humidity` simultaneously and can match multiple `agricultural_rules` rows.
2. **Remove `sensor_readings.rule_id`** *(Technical Recommendation)*: Eliminates a single-rule bottleneck and redundant FK now that `agricultural_recommendations` is the authoritative `1:N` link between `sensor_readings` and matched rules.
3. **One Active Template per Rule (Approved Q3)**:
   - `agricultural_rule_recommendations`: PK renamed to **`rule_recommendation_id`**, `rule_id NOT NULL`, `recommendation_text NOT NULL`, `is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))`, and **`CREATE UNIQUE INDEX uq_rule_one_active_template ON agricultural_rule_recommendations(rule_id) WHERE is_active = 1`**.
   - Updating a rule's recommendation can either update the active row or deactivate the old row (`is_active = 0`) and insert a new active row (`is_active = 1`), preserving template revision lineage.
4. **Immutable Historical Log & Deduplication**:
   - `agricultural_recommendations`: `recommendation_id PK`, `reading_id NOT NULL` (`RESTRICT`), `rule_id` (`SET NULL`), optional `rule_recommendation_id` (`SET NULL`), immutable snapshot `recommendation_text NOT NULL`, `recommended_at NOT NULL`.
   - Because each rule has strictly **1 active template** (Q3), reprocessing/re-syncing a reading is cleanly deduplicated via **`CREATE UNIQUE INDEX uq_rec_reading_rule ON agricultural_recommendations(reading_id, rule_id) WHERE rule_id IS NOT NULL`**.
   - Deleting/editing a template or rule sets its FK to `NULL` while preserving the historical `recommendation_text` and `recommended_at` intact.

---

## 11. Scientific References (`agricultural_references`)

### Evidence Inspection (ERD vs. SQL v1.4.0 vs. Migrations vs. OpenAPI v1.4.0)
- **October 28 ERD**: Contains no `agricultural_references` table and no reference attribute on `قاعدة الزراعية` (only a single text attribute `المصدر المرجعي` on `العلاج`).
- **SQL v1.4.0 & Current Migrations**: Define `agricultural_references` with `reference_type IN ('disease','treatment','rule','general')` and single nullable `reference_id` FKs (`N:1`) on `diseases` and `treatments`, with **no** FK on `agricultural_rules` and **no** junction table.
- **OpenAPI v1.4.0**: `DiseaseWrite` and `TreatmentWrite` use scalar `reference_id` (not an array); rule endpoints have no reference field.

### Cardinality Analysis: 1:N vs. M:N for `agricultural_rules` ↔ `agricultural_references`
| Option | Structure | Pros | Cons |
|---|---|---|---|
| **Option A — One Primary Reference per Rule (`N:1`)** | Nullable `agricultural_rules.reference_id REFERENCES agricultural_references(reference_id) ON DELETE SET NULL` + index | Mirrors `diseases.reference_id` and `treatments.reference_id`; zero extra table; simplest API (`reference_id`) | Cannot cite two scientific sources (e.g., FAO + national agricultural guide) on the same threshold rule. |
| **Option B — Multiple References per Rule (`M:N`)** | Junction table `agricultural_rule_references(rule_id, reference_id)` (`PK (rule_id, reference_id)`, `ON DELETE CASCADE` on both FKs) + reverse index `(reference_id)` | Supports citing multiple guidelines/studies for a single rule without schema refactoring later | Adds a 29th domain table and diverges from the scalar `reference_id` pattern on `diseases` and `treatments`. |

- **Audit Conclusion**: Available evidence **does NOT establish** whether a rule takes one reference or multiple references.
- **Technical Recommendation**: Recommend **Option A (`agricultural_rules.reference_id` nullable `N:1`)** for symmetry with `diseases` and `treatments` unless multi-source citations per rule are explicitly needed (Option B). **Marked explicitly in Section 15 as REQUIRING USER CONFIRMATION** — not assumed approved.

---

## 12. FCM Multi-Device Notifications

### Approved Architecture (Q5)
- **Source of Truth**: SQLite `notifications` table persists every in-app notification (`sensor_alert`, `disease_alert`, `system`, `reservation_order`, `inquiry`, plus nullable `reservation_order_id`). FCM is strictly a delivery mechanism.
- **Dedicated `user_device_tokens` Table**:
  - `device_token_id INTEGER PRIMARY KEY AUTOINCREMENT`
  - `user_id INTEGER NOT NULL REFERENCES users(user_id) ON DELETE CASCADE ON UPDATE CASCADE`
  - `fcm_token TEXT NOT NULL UNIQUE`
  - `platform TEXT NOT NULL CHECK(platform IN ('android', 'ios', 'web'))` *(Approved Q5)*
  - `device_name TEXT` *(nullable)*
  - `is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))`
  - `last_used_at TEXT`
  - Eloquent `created_at`, `updated_at`
  - Index: `idx_device_tokens_user_active (user_id, is_active)`
- **Exact Token Lifecycle (Approved Q5)**:
  1. **Login / Registration**: Upsert on `UNIQUE(fcm_token)`. If token existed for another user on the same physical device, reassign `user_id` to current authenticated user, set `is_active = 1`, update `last_used_at`.
  2. **Token Refresh**: Register new token and deactivate or replace superseded token.
  3. **Logout**: **Deactivate** (`UPDATE user_device_tokens SET is_active = 0 WHERE fcm_token = ? AND user_id = ?`) — preserves other active devices for that user.
  4. **Permanent Invalidity from FCM**: When FCM returns permanent invalid-token errors (`UNREGISTERED` / `INVALID_ARGUMENT`), **permanently delete** (`DELETE FROM user_device_tokens WHERE device_token_id = ?`).
  5. **Delivery Pipeline**: Save `notifications` row → dispatch queued Laravel job (`jobs`) → send FCM messages to all `is_active = 1` tokens for `notifications.user_id`.


---

## 13. Constraints and Indexes

### 13.1 Complete Foreign Key & Delete/Update Matrix (28 Domain Tables)

| Child Table | Foreign Key(s) | Referenced Table & Column(s) | `ON DELETE` | `ON UPDATE` |
|---|---|---|---|---|
| `farmers` | `user_id` | `users(user_id)` | `RESTRICT` | `CASCADE` |
| `buyers` | `user_id` | `users(user_id)` | `RESTRICT` | `CASCADE` |
| `farms` | `farmer_id` | `farmers(farmer_id)` | `RESTRICT` | `CASCADE` |
| `fields` | `farm_id` | `farms(farm_id)` | `RESTRICT` | `CASCADE` |
| `device_keys` | `device_id` | `esp32_devices(device_id)` | `RESTRICT` | `CASCADE` |
| `sensors` | `field_id`, `device_id` | `fields(field_id)`, `esp32_devices(device_id)` | `RESTRICT`, `RESTRICT` | `CASCADE` |
| `sensor_readings` | `sensor_id` | `sensors(sensor_id)` | `RESTRICT` | `CASCADE` |
| `agricultural_rules` | `reference_id` *(if 1:N)* | `agricultural_references(reference_id)` *(or junction if M:N)* | `SET NULL` | `CASCADE` |
| `agricultural_rule_recommendations` | `rule_id` | `agricultural_rules(rule_id)` | `RESTRICT` | `CASCADE` |
| `agricultural_recommendations` | `reading_id`, `rule_id`, `rule_recommendation_id` | `sensor_readings(reading_id)`, `agricultural_rules(rule_id)`, `agricultural_rule_recommendations(rule_recommendation_id)` | `RESTRICT`, `SET NULL`, `SET NULL` | `CASCADE` |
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

### 13.2 Critical Unique Constraints & Partial Unique Indexes
- `users`: `UNIQUE(username)`, `UNIQUE(email COLLATE NOCASE)`, `UNIQUE(phone)`
- `farmers`: `UNIQUE(user_id)` | `buyers`: `UNIQUE(user_id)` | `carts`: `UNIQUE(buyer_id)`
- `fields`: `UNIQUE(farm_id, field_name)` *(drop unused `uq_field_farm_pair`)*
- `esp32_devices`: `UNIQUE(device_code)` | `device_keys`: `UNIQUE(key_hash)` | `sensors`: `UNIQUE(serial_number)`
- `sensor_readings`: `UNIQUE(client_event_id)` | `disease_case_logs`: `UNIQUE(client_event_id)`
- `agricultural_rule_recommendations`: `CREATE UNIQUE INDEX uq_rule_one_active_template ON agricultural_rule_recommendations(rule_id) WHERE is_active = 1` *(Approved Q3)*
- `agricultural_recommendations`: `CREATE UNIQUE INDEX uq_rec_reading_rule ON agricultural_recommendations(reading_id, rule_id) WHERE rule_id IS NOT NULL` *(dedup on reprocessing)*
- `product_images`: `CREATE UNIQUE INDEX uq_product_primary_image ON product_images(product_id) WHERE is_primary = 1`
- `cart_items`: `UNIQUE(cart_id, product_id)`
- `reservation_orders`: `UNIQUE(reservation_order_id, buyer_id)` *(supports composite FK from `product_reviews`)*
- `order_details`: `UNIQUE(reservation_order_id, product_id)` *(supports composite FK from `product_reviews`)*
- `product_reviews`: **`UNIQUE(reservation_order_id, product_id)`** *(replaces prohibited `UNIQUE(product_id, buyer_id)`)*
- `user_device_tokens`: `UNIQUE(fcm_token)` | `settings`: `UNIQUE(setting_key)`

### 13.3 Required SQLite Secondary Indexes
- `farms(farmer_id)`
- `sensors(field_id)`, `sensors(device_id)`
- `device_keys(device_id, revoked)`
- `sensor_readings(sensor_id, reading_timestamp)`
- `agricultural_rules(metric_type)` *(and `(reference_id)` if 1:N, or junction reverse index if M:N)*
- `agricultural_rule_recommendations(rule_id)`
- `agricultural_recommendations(reading_id)`, `(rule_id)`, `(rule_recommendation_id)`, `(recommended_at)`
- `agricultural_references(reference_type, is_active)`
- `diseases(reference_id)`, `treatments(reference_id)`, `disease_treatments(treatment_id)`
- `disease_case_logs(farm_id, detected_at)`, `disease_case_logs(disease_id)`
- `products(farm_id)`, `products(publication_status, published_at)`, `products(moderated_by)`
- `product_images(product_id)`
- `cart_items(product_id)`
- `reservation_orders(buyer_id, order_status, order_date)`, `reservation_orders(order_status, reservation_expires_at)`
- `order_details(reservation_order_id)`, `order_details(product_id)`, `order_details(item_status)`
- `product_reviews(product_id, created_at)`, `product_reviews(buyer_id)`
- `notifications(user_id, read_status, notification_timestamp)`, `notifications(reservation_order_id)`
- `user_device_tokens(user_id, is_active)`
- `support_tickets(user_id, created_at)`, `support_tickets(ticket_status, created_at)`
- `settings(updated_by)`

### 13.4 Check Constraints Summary
- `users`: `role IN ('admin','farmer','buyer')`; `account_status IN ('active','suspended','deactivated')`
- `buyers`: `profile_status IN ('incomplete','complete')` *(profile-only states — no account-activation duplication per Q6)*
- `fields`: `area_value IS NULL OR area_value > 0`; `area_unit IS NULL OR area_unit IN ('m2','hectare','acre')`; paired nullability check
- `esp32_devices`: `status IN ('active','inactive','maintenance','retired')`
- `device_keys`: `revoked IN (0, 1)`; `expires_at IS NULL OR expires_at > issued_at`
- `sensors`: `status IN ('active','inactive','maintenance','error')`
- `sensor_readings`: `sync_status IN ('synced','pending','failed')`
- `agricultural_rules`: `min_threshold <= max_threshold`
- `agricultural_rule_recommendations`: `is_active IN (0, 1)`
- `agricultural_references`: `publication_year IS NULL OR publication_year BETWEEN 1900 AND 2200`; `reference_type IN ('disease','treatment','rule','general')`; `is_active IN (0, 1)`
- `treatments`: `treatment_type IN ('chemical','organic','biological','preventive','cultural')`
- `disease_case_logs`: `confidence_score BETWEEN 0 AND 1` *(NOT NULL vs. nullable per Section 15 U-v4-7)*
- `products`: `price >= 0`; `available_quantity >= 0`; `publication_status IN ('pending','approved','rejected','suspended')`; `currency IN ('USD','YER')` *(per Section 15 U-v4-3)*
- `product_images`: `is_primary IN (0, 1)`
- `cart_items`: `quantity > 0`
- `reservation_orders`: `total_price >= 0`; `reservation_expires_at > order_date`; `order_status IN ('pending','confirmed','completed','cancelled','expired')`
- `order_details`: `requested_quantity > 0`; `unit_price >= 0`; `item_status IN ('pending','confirmed','completed','cancelled','expired')`
- `product_reviews`: `rating_stars BETWEEN 1 AND 5`
- `notifications`: `notification_type IN ('sensor_alert','disease_alert','system','reservation_order','inquiry')`; `read_status IN ('read','unread')`
- `user_device_tokens`: `platform IN ('android','ios','web')`; `is_active IN (0, 1)`
- `support_tickets`: `issue_type IN ('technical','account','sensor','farm_management','marketplace','product','reservation_order','other')`; `ticket_status IN ('open','in_progress','resolved','closed')` *(+`'cancelled'` only if confirmed in U-v4-7)*
- `settings`: `value_type IN ('string','number','boolean','json')`; `is_public IN (0, 1)`

---

## 14. Five-Way Comparison: Approved Oct 28 ERD vs. SQL v1.4.0 vs. Laravel Migrations vs. OpenAPI v1.4.0 vs. v3 Report

| Area | Oct 28 ERD | SQL v1.4.0 | Current Laravel Migrations | OpenAPI v1.4.0 | v3 Report | Final v4 Resolution |
|---|---|---|---|---|---|---|
| **Q1–Q7 Status** | — | — | — | — | Incorrectly listed Q1–Q7 as unconfirmed | **Corrected**: All Q1–Q7 recorded as **APPROVED** (Section 3). |
| **`users` & Auth** | No `account_status`; no `username` separate from `first/last` | No `account_status`; `updated_at` trigger | Has `account_status` (**unmigrated in SQLite**); `User.php` missing `$authPasswordName` & references nonexistent `remember_token` | `User` omits `account_status` | Flagged `account_status` as unresolved | **Keep `users.account_status`** (Q6); use Eloquent timestamps (Q7); fix `User.php` + rebuild `database.sqlite`. |
| **`buyers`** | `phone (U)`, `account_status`, `product_id`, `review_id` | `phone`, `account_status DEFAULT 'active'`, `farmer_id`, `preferred_product_id` | `profile_status IN ('pending','active','suspended')`, `preferred_product_id`, no `phone`/`farmer_id` | Matches SQL v1.4.0 | Flagged `preferred_product_id`/`phone`/`profile_status` | **Remove `preferred_product_id` & `phone`** (Q6); restrict `profile_status` strictly to profile completeness (no duplicate activation state). |
| **`sensors` & `fields`** | `sensors.farm_id` + `type_name`; no `fields` | `fields` + `sensors(farm_id NOT NULL, field_id NULL)` | `fields` + `sensors(farm_id NOT NULL, field_id NULL, composite FK)` | `POST /farms/{farm_id}/sensors` (`field_id` optional) | Left `field_id` nullability unresolved | **`sensors.field_id NOT NULL`**, **remove `sensors.farm_id` & `type_name`** (Q1/Q7), drop `fields.uq_field_farm_pair`; update API registration route. |
| **`esp32_devices` & `device_keys`** | Not in ERD | `device_keys(sensor_id CASCADE)`; no `esp32_devices` | `device_keys(sensor_id RESTRICT)`; no `esp32_devices` | `/admin/sensors/{sensor_id}/device-key` | Left rotation overlap unresolved | Add `esp32_devices`, move `device_keys` to `device_id`, link `sensors.device_id`, **allow rotation grace overlap** (Q2); update API routes. |
| **Rules, Refs & Recs** | `sensor_readings.rule_id`; 1 rec entity; no `rules` ref | `sensor_readings.rule_id`; 1 rec table; no `rules` ref | `sensor_readings.rule_id`; 2 unlinked rec tables (duplicate PK); no `rules` ref | No template endpoints; no `rules` ref | Recommended 1:N `rules.reference_id`; left 1 vs N templates unresolved | **1 active template per rule** (`is_active` + partial unique, Q3); drop `sensor_readings.rule_id`; **flag 1:N vs M:N rule-reference cardinality** (Section 11). |
| **`treatments` & `disease_case_logs`** | `treatments.reference_source`; `confidence_score` | Both `reference_source` & `reference_id`; `confidence_score NOT NULL` | `reference_id` only; `confidence_score` nullable | `Treatment` exposes `reference_source`; `DiagnosisWrite` requires `confidence_score` | Left both unresolved | **Keep `treatments.reference_source` removed** (Q7); `confidence_score` conditional on whether manual non-AI diagnoses exist (U-v4-7). |
| **`products`, `product_varieties`/`product_categories`, `product_images`** | `صنف` (`price`) + `صور المنتج` (`variety_id`) + `المنتج.image_url` | `product_categories` (variety table) + `product_images.variety_id` + `available_quantity INTEGER` | `product_varieties` + `product_images.variety_id` + `available_quantity REAL` | `/products/{id}/varieties` + `variety_id` | Recommended `REAL` for quantities; no `currency` analysis | **Retire both `product_varieties` & `product_categories`**; direct `product_images(product_id)`; reassess `REAL` → recommend scaled `INTEGER` + `currency IN ('USD','YER')`. |
| **`carts` & `cart_items`** | Not in ERD | Not in SQL v1.4.0 | Present (`carts.buyer_id UNIQUE`, `cart_items.quantity REAL`, missing `(product_id)` index) | No cart endpoints | Reinstated in v3; no source-cart analysis | **APPROVED & KEPT**; add `(product_id)` index, align quantity precision, evaluate source-cart lineage, add cart/conversion API endpoints (no payment/checkout). |
| **`reservation_orders` & `order_details`** | `طلب_حجز` (circular `notification_id`, `expires_at`, no status) + `تفاصيل الطلب` (redundant `user_id`, `description`) | 4 header statuses (no `'expired'`), no `expires_at`, no `item_status`, `INTEGER` qty, no `description` | **EMPTY STUBS** | No `'expired'`, no `expires_at`, no `item_status`, buyer/admin header status only | Left `item_status` & stock timing unresolved | Implement both with **5 statuses + `order_details.item_status` + stock decrement on confirm / restore on cancel or expire** (Q4); flag header derivation & transition authority (U-v4-4). |
| **`product_reviews`** | `user_id` attr vs `المشتري` diamond; no `order_id` | `UNIQUE(product_id, buyer_id)` + redundant `user_id`; no `order_id` | `UNIQUE(product_id, buyer_id)`; no `reservation_order_id` | `ReviewWrite` omits `reservation_order_id` | Composite FKs proposed | Drop `UNIQUE(product_id, buyer_id)`; add `reservation_order_id`, `UNIQUE(reservation_order_id, product_id)`, composite FKs; update API `ReviewWrite`. |
| **`notifications` & `user_device_tokens`** | 2 types + `reservation_order_id`; no FCM table | 5 types; no `reservation_order_id`; no FCM table | Only 3 types; no `reservation_order_id`; no FCM table | No `reservation_order_id`; no FCM endpoints | Left `'ios'` & delete policy unresolved | 5 types + nullable `reservation_order_id`; `user_device_tokens` supports **`android`/`ios`/`web`**, **deactivate on logout**, **delete on permanent FCM invalidity** (Q5). |
| **`support_tickets`** | 5 columns | `'billing'`; 4 statuses (no `'cancelled'`) | `'account'`; 5 statuses (`+cancelled`) | Admin-only status patch; no cancel endpoint | Proposed expanded `issue_type`; left `'cancelled'` open | Expand `issue_type` for AgriMarket; omit `'cancelled'` unless user-cancel workflow is confirmed (U-v4-7). |
| **`settings` & Triggers** | Not in ERD | `updated_by SET NULL`; 23 `updated_at` triggers | `updated_by RESTRICT`; 0 triggers | `/admin/settings` | Left triggers unresolved | Fix `settings.updated_by` → `SET NULL`; **use Eloquent timestamps instead of SQLite triggers** (Q7). |

---

## 15. Remaining Questions Requiring User Confirmation

> **Strict Rule Applied**: None of the approved decisions (D1–D12 / Q1–Q7) are reopened below. Every item listed here is a **genuinely unresolved decision** that cannot be safely resolved from existing approved requirements alone.

1. **U-v4-1 — Scientific Reference Cardinality for `agricultural_rules` (`1:N` vs. `M:N`)**
   - *Question*: Should one agricultural rule link to a single primary reference (`agricultural_rules.reference_id`, mirroring `diseases`/`treatments`), or multiple scientific references via a junction table (`agricultural_rule_references`)?
   - *Why it cannot be resolved from existing requirements*: The October 28 ERD has no rule-reference relationship, and SQL/migrations/API v1.4.0 omit rule-reference links entirely; only the capability to reference scientific sources was approved, not its cardinality.
   - *Recommendation*: `agricultural_rules.reference_id` (`N:1`, nullable `SET NULL`) for consistency with `diseases` and `treatments`, unless multi-citation rules are required.

2. **U-v4-2 — Quantity Storage Representation & Product Unit of Measure**
   - *Question*: Confirm adopting **integer-based scaled quantities** (`INTEGER` ×1000 milli-units, supporting 0.001 fractional weight precision without IEEE-754 drift) across `products.available_quantity`, `cart_items.quantity`, and `order_details.requested_quantity`, and confirm adding a `unit_of_measure` column on `products` (e.g., `kg`, `g`, `liter`, `box`, `unit`).
   - *Why it cannot be resolved from existing requirements*: Q4 approved a consistent representation and instructed reassessing `REAL`, while neither the ERD nor SQL/API v1.4.0 specifies a fixed scaling factor or a `products.unit_of_measure` column.
   - *Recommendation*: Scaled `INTEGER` (×1000) + `products.unit_of_measure NOT NULL`.

3. **U-v4-3 — Currency Column Placement & Mixed-Currency Cart/Order Policy (USD & YER Only)**
   - *Question*: (a) Add `currency TEXT NOT NULL CHECK(currency IN ('USD', 'YER'))` to `products` (and `order_details`/`reservation_orders`)? (b) Must all items in a single reservation order share one currency (`USD` **or** `YER`), or can one multi-farmer order contain both USD and YER products (in which case a single scalar `reservation_orders.total_price` cannot sum mixed currencies without separate per-currency totals)? (c) Confirm monetary integer minor units (×100) vs. fixed 2-decimal precision.
   - *Why it cannot be resolved from existing requirements*: USD and YER are the approved currencies, but no existing artifact (ERD, SQL v1.4.0, migrations, API v1.4.0) defines a `currency` column or mixed-currency order aggregation rules, and FX conversion is out of scope.
   - *Recommendation*: Add `currency CHECK(IN ('USD','YER'))` on `products`, `reservation_orders`, and `order_details`, enforce single-currency per reservation order (simplest, no FX engine), and store monetary amounts as integer minor units (×100) or exact `bcmath` 2-decimal values.

4. **U-v4-4 — Multi-Farmer Order Status Transition Authority, Header Derivation & Review Eligibility Gate**
   - *Question*: (a) Which roles (`farmer`, `buyer`, `admin`, expiry job) are permitted to transition `order_details.item_status`? (b) When items from different farmers in the same order have mixed statuses (e.g., one `completed`, one `cancelled` or `pending`), what deterministic rule computes header `reservation_orders.order_status` over the 5 approved states? (c) Is a buyer allowed to review Farmer A's product as soon as Farmer A's `order_details.item_status = 'completed'`, or only once header `reservation_orders.order_status = 'completed'`?
   - *Why it cannot be resolved from existing requirements*: Q4 approved adding `order_details.item_status` alongside header `order_status`, whereas API v1.4.0 only defines buyer/admin header updates and no source specifies mixed-item derivation or per-item vs. whole-order review gating.
   - *Recommendation*: Owning farmer confirms/completes/cancels their own `order_details.item_status` (admin can override; scheduled job expires overdue `pending`/`confirmed` items); derive header `order_status` deterministically on every item update; allow reviewing a product once its corresponding `order_details.item_status = 'completed'`.

5. **U-v4-5 — ESP32 Board Multi-Field Topology**
   - *Question*: Can a single physical ESP32 board serve sensors located across multiple fields, or is every ESP32 board physically constrained to a single field?
   - *Why it cannot be resolved from existing requirements*: Neither the Oct 28 ERD nor design package v1.4.0 includes `esp32_devices`.
   - *Recommendation*: Keep `field_id` strictly on `sensors` (not on `esp32_devices`), which avoids redundant FKs and supports both single-field and multi-field boards cleanly.

6. **U-v4-6 — Source-Cart to Reservation-Order Lineage (`1:1` vs. `1:N` Archived Carts)**
   - *Question*: Keep `carts` as a `1:1` persistent cart per buyer (`buyer_id UNIQUE`, clearing `cart_items` on conversion and omitting `reservation_orders.cart_id`), OR switch to `1:N` archived carts (`cart_status IN ('active','converted')`) linked via `reservation_orders.source_cart_id`?
   - *Why it cannot be resolved from existing requirements*: The existing `carts` migration enforces `1:1` (`buyer_id UNIQUE`), whereas the v4 prompt asks to preserve the source-cart link *"where justified"* without specifying whether converted cart history must be retained.
   - *Recommendation*: Keep `1:1` `carts(buyer_id UNIQUE)` and omit `cart_id` from `reservation_orders` (avoids redundant FKs since `order_details` already preserves the immutable reservation snapshot).

7. **U-v4-7 — Conditional Q7 Boundaries & `buyers.profile_status` Enum**
   - *Question*: (a) Can any diagnosis in `disease_case_logs` be recorded manually without TFLite AI inference? *(Determines `confidence_score NOT NULL` vs. nullable per Q7.)* (b) Does the support ticket workflow include user-initiated cancellation? *(Determines keeping vs. omitting `'cancelled'` in `support_tickets.ticket_status` per Q7.)* (c) Confirm exact profile-only states for `buyers.profile_status` (recommended: `('incomplete', 'complete')` so account activation is not duplicated from `users.account_status`).
   - *Why it cannot be resolved from existing requirements*: Q7 made `confidence_score` and `'cancelled'` explicitly conditional on workflow facts where API v1.4.0 (AI-only diagnoses, no ticket-cancel endpoint) conflicts with current migrations (nullable `confidence_score`, includes `'cancelled'`), and Q6 invalidated the existing `buyers.profile_status` values (`pending`/`active`/`suspended`) without naming replacement profile-only labels.
   - *Recommendation*: `confidence_score NOT NULL` (if AI-only per Flutter API mapping v1.4.0), omit `'cancelled'` from `support_tickets.ticket_status` (matching SQL/API v1.4.0), and use `profile_status IN ('incomplete', 'complete')`.

---

## 16. Implementation Readiness Assessment

| Layer | Readiness | Summary & Required Pre-Implementation Actions |
|---|---|---|
| **Domain Architecture & Scope** | **92% Ready** | All major structural decisions (D1–D12, Q1–Q7, reinstated `carts`/`cart_items`, retired varieties/categories) are locked. Only the 7 targeted questions in Section 15 (**U-v4-1** through **U-v4-7**) remain before DDL freeze. |
| **Laravel Migrations (`database/migrations`)** | **40% Ready** | Requires: (1) adding `esp32_devices` & `user_device_tokens`; (2) implementing empty `reservation_orders` & `order_details`; (3) retiring `product_varieties`; (4) updating `farmers`, `buyers`, `farms`, `fields`, `device_keys`, `sensors`, `sensor_readings`, `agricultural_rules`, `agricultural_rule_recommendations`, `agricultural_recommendations`, `product_images`, `cart_items`, `product_reviews`, `notifications`, `support_tickets`, `settings`; (5) adding ~30 missing SQLite indexes and unifying DDL style. |
| **Live SQLite Database (`database/database.sqlite`)** | **0% Ready (P0 Blocker)** | Still contains only 3 stock Laravel tables (`users.id`/`name`/`password`). Must be cleanly rebuilt via `migrate:fresh` after migrations are finalized and approved. |
| **Eloquent Models, Auth, Factories & Seeders** | **5% Ready (P1 Blocker)** | Only `app/Models/User.php` exists (missing `$authPasswordName = 'password_hash'`, referencing nonexistent `remember_token`, zero relationships); `UserFactory.php` and `DatabaseSeeder.php` reference nonexistent `name`/`password` columns. All ~27 other domain models must be created to match the finalized schema. |
| **API Specification (`AgriTech_API_v1.4.0.yaml`)** | **Outdated (P1 Alignment)** | Needs a v2.0 contract update after DB freeze to remove `/varieties`, add `/cart` + cart-to-reservation endpoints, update `/sensors` to field-based registration, move `/device-key` to board-level `/admin/devices/{device_id}/keys`, add `reservation_order_id` to `ReviewWrite`, add `item_status`/`reservation_expires_at`/`expired` to orders, and add `/device-tokens` FCM endpoints. |
| **Overall Verdict** | **READY FOR FINAL SIGN-OFF** | Once **U-v4-1** through **U-v4-7** are confirmed, the database design is 100% consistent and ready to proceed directly into Phase 1 migration implementation, SQLite rebuild, and Eloquent model generation. |
