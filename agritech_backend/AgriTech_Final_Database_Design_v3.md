# AgriTech — Final Database Design Audit (v3)

> [!IMPORTANT]
> **DESIGN & AUDIT ONLY** — No project source files, migrations, SQLite databases, or ERD diagrams were modified, created, deleted, renamed, or executed.
> **Scope Revision Applied**: The previous exclusion of `carts` and `cart_items` has been **REVOKED**. Both tables are **APPROVED and REQUIRED** in AgriMarket. No checkout, online payment, or payment gateway functionality is included.
> **Authoritative Separation Rule**: Throughout this document, **Approved Business/Architecture Decisions** are explicitly distinguished from **Technical Recommendations** and **Unresolved Questions** (notably Q1–Q7 from [AgriTech_Final_Database_Audit_v2.md](file:///C:/Users/PC/.gemini/antigravity/brain/b5637873-d814-4ba3-bcab-fd05bbf475fc/AgriTech_Final_Database_Audit_v2.md), whose explicit user answers were not provided in this session and therefore remain documented as technical recommendations / open confirmations rather than assumed approvals).

---

## 1. Final List of Database Tables & Classifications

**Target Architecture Total**: **28 Domain Tables** + **8 Laravel/Sanctum Framework Tables** (**36 tables total**), with **1 table retired** (`product_varieties`).

> Per-table classification legend:
> - **APPROVED**: Table is approved in scope and its current migration DDL requires no structural change.
> - **REQUIRES TECHNICAL CORRECTION**: Table is approved in scope, but its current migration DDL needs defined technical fixes (e.g., missing indexes, FK/CHECK fixes, empty stub implementation, or redesign per approved decisions).
> - **NEEDS USER CONFIRMATION**: Table is approved in scope, but one or more exact column/constraint/workflow choices still require explicit user confirmation before finalizing DDL.

| # | Table Name | Domain | Current Migration File | Classification |
|---|---|---|---|---|
| 1 | `users` | Identity & Access | [0001_01_01_000000_create_users_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/0001_01_01_000000_create_users_table.php) | **NEEDS USER CONFIRMATION** *(unmigrated in SQLite; confirm `account_status` & Laravel 13 `User` auth fixes)* |
| 2 | `farmers` | Identity & Access | [2026_11_28_165210_create_farmers_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_165210_create_farmers_table.php) | **REQUIRES TECHNICAL CORRECTION** *(`ON DELETE CASCADE` → `RESTRICT`; DDL style unification)* |
| 3 | `buyers` | Identity & Access | [2026_11_29_083351_create_buyers_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_083351_create_buyers_table.php) | **NEEDS USER CONFIRMATION** *(confirm `preferred_product_id`, `phone`, `profile_status` vs. `account_status`)* |
| 4 | `farms` | Farms & IoT | [2026_11_28_165708_create_farms_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_165708_create_farms_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add `farms(farmer_id)` index; DDL style unification)* |
| 5 | `fields` | Farms & IoT | [2026_11_28_170259_create_fields_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_170259_create_fields_table.php) | **REQUIRES TECHNICAL CORRECTION** *(drop obsolete `uq_field_farm_pair`; add area value/unit pairing CHECK)* |
| 6 | `esp32_devices` | Farms & IoT | *New migration required* | **NEEDS USER CONFIRMATION** *(required for board-level auth; confirm single-field vs. multi-field board scope)* |
| 7 | `device_keys` | Farms & IoT | [2026_11_28_172215_create_device_keys_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_172215_create_device_keys_table.php) | **REQUIRES TECHNICAL CORRECTION** *(replace `sensor_id` with `device_id → esp32_devices`; expiry CHECK; index; confirm rotation overlap)* |
| 8 | `sensors` | Farms & IoT | [2026_11_28_171729_create_sensors_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_171729_create_sensors_table.php) | **NEEDS USER CONFIRMATION** *(remove `farm_id`; add `device_id`; confirm `field_id` `NOT NULL` vs. nullable & `type_name`)* |
| 9 | `sensor_readings` | Telemetry & Rules | [2026_11_28_174810_create_sensor_readings_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_174810_create_sensor_readings_table.php) | **REQUIRES TECHNICAL CORRECTION** *(remove scalar `rule_id`; add `(sensor_id, reading_timestamp)` index)* |
| 10 | `agricultural_rules` | Telemetry & Rules | [2026_11_28_172423_create_agricultural_rules_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_172423_create_agricultural_rules_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add nullable `reference_id → agricultural_references`; add indexes)* |
| 11 | `agricultural_rule_recommendations` | Telemetry & Rules | [2026_11_28_200000_create_agricultural_rule_recommendations_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_200000_create_agricultural_rule_recommendations_table.php) | **NEEDS USER CONFIRMATION** *(rename PK to `rule_recommendation_id`; add index; confirm 1 vs. N templates per rule)* |
| 12 | `agricultural_recommendations` | Telemetry & Rules | [2026_11_28_175154_create_agricultural_recommendations_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_175154_create_agricultural_recommendations_table.php) | **NEEDS USER CONFIRMATION** *(add optional `rule_recommendation_id` FK, dedup unique index per 1 vs. N template rule, & indexes)* |
| 13 | `agricultural_references` | Knowledge & AI | [2026_11_28_195159_create_agricultural_references_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_195159_create_agricultural_references_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add `(reference_type, is_active)` index)* |
| 14 | `diseases` | Knowledge & AI | [2026_11_29_080724_create_diseases_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_080724_create_diseases_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add `(reference_id)` index)* |
| 15 | `treatments` | Knowledge & AI | [2026_11_29_081310_create_treatments_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_081310_create_treatments_table.php) | **NEEDS USER CONFIRMATION** *(add `(reference_id)` index; confirm omitting legacy `reference_source` text column)* |
| 16 | `disease_treatments` | Knowledge & AI | [2026_11_29_082006_create_disease_treatments_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_082006_create_disease_treatments_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add reverse `(treatment_id)` index)* |
| 17 | `disease_case_logs` | Knowledge & AI | [2026_11_29_082248_create_disease_case_logs_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_082248_create_disease_case_logs_table.php) | **NEEDS USER CONFIRMATION** *(add indexes; confirm `confidence_score` `NOT NULL` vs. nullable)* |
| 18 | `products` | AgriMarket | [2026_11_29_082535_create_products_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_082535_create_products_table.php) | **NEEDS USER CONFIRMATION** *(add moderation/catalog indexes; confirm `available_quantity` `REAL` vs. `INTEGER`)* |
| 19 | `product_images` | AgriMarket | [2026_11_29_083122_create_product_images_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_083122_create_product_images_table.php) | **REQUIRES TECHNICAL CORRECTION** *(remove `variety_id` & composite FK; add `(product_id)` index)* |
| 20 | `carts` | AgriMarket | [2026_11_29_144106_create_carts_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_144106_create_carts_table.php) | **APPROVED** *(1:1 per buyer, no `farmer_id`, supports multi-farmer items; DDL is sound)* |
| 21 | `cart_items` | AgriMarket | [2026_11_29_144220_create_cart_items_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_144220_create_cart_items_table.php) | **REQUIRES TECHNICAL CORRECTION** *(approved in scope; add missing `(product_id)` index; align `quantity` numeric type with `products`/`order_details`)* |
| 22 | `reservation_orders` | AgriMarket | [2026_11_29_084632_create_reservation_orders_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_084632_create_reservation_orders_table.php) *(empty)* | **NEEDS USER CONFIRMATION** *(implement full DDL with 5 statuses + expiry; confirm multi-farmer status authority & stock timing)* |
| 23 | `order_details` | AgriMarket | [2026_11_29_085034_create_order_details_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_085034_create_order_details_table.php) *(empty)* | **NEEDS USER CONFIRMATION** *(implement full DDL with `UNIQUE(reservation_order_id, product_id)`; confirm `item_status` & quantity type)* |
| 24 | `product_reviews` | AgriMarket | [2026_11_29_085259_create_product_reviews_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_085259_create_product_reviews_table.php) | **REQUIRES TECHNICAL CORRECTION** *(drop `UNIQUE(product_id, buyer_id)`, add `reservation_order_id`, `UNIQUE(reservation_order_id, product_id)`, composite FKs, indexes)* |
| 25 | `notifications` | Notifications & Support | [2026_11_29_084402_create_notifications_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_084402_create_notifications_table.php) | **REQUIRES TECHNICAL CORRECTION** *(add nullable `reservation_order_id` `SET NULL`, expand `notification_type` `CHECK`, add indexes)* |
| 26 | `user_device_tokens` | Notifications & Support | *New migration required* | **NEEDS USER CONFIRMATION** *(required for multi-device FCM; confirm `'ios'` platform & soft-deactivate vs. hard-delete)* |
| 27 | `support_tickets` | Notifications & Support | [2026_11_29_085535_create_support_tickets_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_085535_create_support_tickets_table.php) | **REQUIRES TECHNICAL CORRECTION** *(expand `issue_type` `CHECK` for AgriMarket; add indexes; confirm `'cancelled'` status)* |
| 28 | `settings` | System Config | [2026_11_29_094136_create_settings_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_094136_create_settings_table.php) | **REQUIRES TECHNICAL CORRECTION** *(change `updated_by` `RESTRICT` → `SET NULL`; add `(updated_by)` index)* |
| — | `product_varieties` *(RETIRED)* | *Retired* | [2026_11_29_082916_create_product_varieties_table.php](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_082916_create_product_varieties_table.php) | **REQUIRES TECHNICAL CORRECTION** *(remove migration per approved decision: variety is the product)* |
| 29–36 | `password_reset_tokens`, `sessions`, `cache`, `cache_locks`, `jobs`, `job_batches`, `failed_jobs`, `personal_access_tokens` | Laravel / Sanctum | `0001_01_01_*`, [2026_11_28_150155](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_28_150155_create_personal_access_tokens_table.php) | **APPROVED** *(standard framework plumbing; `personal_access_tokens` pending migration run)* |

---

## 2. Purpose of Every Table

| Table | Business & Architectural Purpose |
|---|---|
| `users` | Central authentication and identity record for all platform roles (`admin`, `farmer`, `buyer`) across Flutter and AgriMarket. |
| `farmers` | Farmer-specific profile linked `1:1` to a `users` account; owns one or more `farms`. |
| `buyers` | Buyer-specific profile on AgriMarket linked `1:1` to a `users` account; owns one persistent `carts` record, `reservation_orders`, and `product_reviews`. |
| `farms` | Physical agricultural farm owned by a single `farmers` profile, containing geographic metadata (`governorate`, `district`, `address`) and `crop_type`. |
| `fields` | Sub-division/plot within a `farms` record (`farm_id`), storing area measurements, crop type, and hosting installed `sensors`. |
| `esp32_devices` | Physical ESP32 microcontroller board registry; owns board-level authentication keys (`device_keys`) and transmits readings for one or more attached `sensors`. |
| `device_keys` | Cryptographically hashed (`key_hash`) credentials belonging to `esp32_devices` for `X-Device-Key` authentication, revocation, expiration, and rotation. |
| `sensors` | Individual physical measurement sensor (`serial_number`, `sensor_type`, `unit_of_measure`) installed in a `fields` plot and wired to an `esp32_devices` board. |
| `sensor_readings` | Historical IoT telemetry log (`temperature`, `air_humidity`, `soil_humidity`, `reading_timestamp`, `sync_status`, `client_event_id`) persisted in SQLite alongside Firebase RTDB live state. |
| `agricultural_rules` | Admin-managed threshold rules (`metric_type`, `min_threshold`, `max_threshold`) with optional scientific citation (`reference_id`) evaluated against incoming readings. |
| `agricultural_rule_recommendations` | Reusable admin-authored recommendation templates linked to `agricultural_rules` (decoupled from historical farmer alert logs). |
| `agricultural_recommendations` | Immutable historical log of recommendations triggered for specific `sensor_readings` rows across all applicable rules, preserving original text and timestamp. |
| `agricultural_references` | Scientific/institutional source registry (`title`, `publisher`, `source_url`, `publication_year`, `reference_type`) providing traceability for diseases, treatments, and rules. |
| `diseases` | Agricultural crop disease and pest catalog (`name_ar`, `name_en`, `scientific_name`, `description`) with optional `reference_id`. |
| `treatments` | Approved treatment/control methods (`treatment_name`, `treatment_type`) with optional `reference_id`. |
| `disease_treatments` | M:N junction table associating `diseases` with applicable `treatments`. |
| `disease_case_logs` | Farmer plant-disease diagnosis history (`farm_id`, nullable `disease_id` for healthy plants, `confidence_score`, Firebase Storage `image_url`, offline `client_event_id`, AI `predicted_label` & `model_version`). |
| `products` | AgriMarket product listing (the variety *is* the product) belonging to a `farms` record, including pricing, stock, processing/region metadata, and admin approval/moderation workflow. |
| `product_images` | Unified image gallery referencing `products` directly (`image_url` on Firebase Storage, `is_primary` flag enforcing one primary image per product). |
| `carts` | Persistent AgriMarket shopping cart owned `1:1` by a `buyers` profile; acts as a farmer-agnostic container for selecting products before creating a reservation order. |
| `cart_items` | Individual product lines inside a buyer's `carts` record (`product_id`, `quantity`), allowing products from different farmers in the same cart. |
| `reservation_orders` | Header record for an AgriMarket reservation request (`buyer_id`, `total_price`, `order_date`, `reservation_expires_at`, `order_status`); supports items from multiple farmers. |
| `order_details` | Immutable line items of a `reservation_orders` record (`product_id`, `requested_quantity`, historical `unit_price`, `description`); links each line item to its farmer through `products → farms`. |
| `product_reviews` | Buyer ratings (`1–5`) and comments tied strictly to `(buyer_id, product_id, reservation_order_id)` for completed orders, permitting re-reviews across distinct completed orders. |
| `notifications` | Authoritative persistent in-app notification inbox for Flutter and AgriMarket users (`sensor_alert`, `disease_alert`, `system`, `reservation_order`, `inquiry`) with optional `reservation_order_id`. |
| `user_device_tokens` | Multi-device FCM registration token store (`users 1:N user_device_tokens`) supporting Flutter and React push delivery without overwriting concurrent devices. |
| `support_tickets` | Dual-platform (Flutter + AgriMarket) user support requests linked directly to `users`, categorized across farm/IoT and marketplace issues. |
| `settings` | Admin-managed key-value system configuration (`setting_key`, `setting_value`, `value_type`, `is_public`, `updated_by`). |
| *Framework Tables (8)* | Laravel session, cache, queue (`jobs`/`job_batches`/`failed_jobs`), password reset, and Sanctum bearer token (`personal_access_tokens`) infrastructure. |

---

## 3. Primary Keys & Foreign Keys

| Table | Primary Key | Foreign Key(s) | Referenced Table(s) | `ON DELETE` | `ON UPDATE` |
|---|---|---|---|---|---|
| `users` | `user_id` | — | — | — | — |
| `farmers` | `farmer_id` | `user_id` | `users(user_id)` | `RESTRICT` | `CASCADE` |
| `buyers` | `buyer_id` | `user_id` | `users(user_id)` | `RESTRICT` | `CASCADE` |
| `farms` | `farm_id` | `farmer_id` | `farmers(farmer_id)` | `RESTRICT` | `CASCADE` |
| `fields` | `field_id` | `farm_id` | `farms(farm_id)` | `RESTRICT` | `CASCADE` |
| `esp32_devices` | `device_id` | *(none — field kept on `sensors`)* | — | — | — |
| `device_keys` | `key_id` | `device_id` | `esp32_devices(device_id)` | `RESTRICT` | `CASCADE` |
| `sensors` | `sensor_id` | `field_id`, `device_id` | `fields(field_id)`, `esp32_devices(device_id)` | `RESTRICT`, `RESTRICT` | `CASCADE`, `CASCADE` |
| `sensor_readings` | `reading_id` | `sensor_id` | `sensors(sensor_id)` | `RESTRICT` | `CASCADE` |
| `agricultural_rules` | `rule_id` | `reference_id` *(nullable)* | `agricultural_references(reference_id)` | `SET NULL` | `CASCADE` |
| `agricultural_rule_recommendations` | `rule_recommendation_id` | `rule_id` | `agricultural_rules(rule_id)` | `RESTRICT` | `CASCADE` |
| `agricultural_recommendations` | `recommendation_id` | `reading_id`, `rule_id` *(nullable)*, `rule_recommendation_id` *(nullable)* | `sensor_readings(reading_id)`, `agricultural_rules(rule_id)`, `agricultural_rule_recommendations(rule_recommendation_id)` | `RESTRICT`, `SET NULL`, `SET NULL` | `CASCADE` |
| `agricultural_references` | `reference_id` | — | — | — | — |
| `diseases` | `disease_id` | `reference_id` *(nullable)* | `agricultural_references(reference_id)` | `SET NULL` | `CASCADE` |
| `treatments` | `treatment_id` | `reference_id` *(nullable)* | `agricultural_references(reference_id)` | `SET NULL` | `CASCADE` |
| `disease_treatments` | `(disease_id, treatment_id)` | `disease_id`, `treatment_id` | `diseases(disease_id)`, `treatments(treatment_id)` | `CASCADE`, `CASCADE` | `CASCADE`, `CASCADE` |
| `disease_case_logs` | `case_id` | `farm_id`, `disease_id` *(nullable)* | `farms(farm_id)`, `diseases(disease_id)` | `RESTRICT`, `RESTRICT` | `CASCADE`, `CASCADE` |
| `products` | `product_id` | `farm_id`, `moderated_by` *(nullable)* | `farms(farm_id)`, `users(user_id)` | `RESTRICT`, `SET NULL` | `CASCADE`, `CASCADE` |
| `product_images` | `image_id` | `product_id` | `products(product_id)` | `RESTRICT` | `CASCADE` |
| `carts` | `cart_id` | `buyer_id` | `buyers(buyer_id)` | `RESTRICT` | `CASCADE` |
| `cart_items` | `cart_item_id` | `cart_id`, `product_id` | `carts(cart_id)`, `products(product_id)` | `CASCADE`, `RESTRICT` | `CASCADE`, `CASCADE` |
| `reservation_orders` | `reservation_order_id` | `buyer_id` | `buyers(buyer_id)` | `RESTRICT` | `CASCADE` |
| `order_details` | `order_detail_id` | `reservation_order_id`, `product_id` | `reservation_orders(reservation_order_id)`, `products(product_id)` | `CASCADE`, `RESTRICT` | `CASCADE`, `CASCADE` |
| `product_reviews` | `review_id` | `(reservation_order_id, buyer_id)`, `(reservation_order_id, product_id)`, `product_id` | `reservation_orders(reservation_order_id, buyer_id)`, `order_details(reservation_order_id, product_id)`, `products(product_id)` | `RESTRICT`, `RESTRICT`, `RESTRICT` | `CASCADE` |
| `notifications` | `notification_id` | `user_id`, `reservation_order_id` *(nullable)* | `users(user_id)`, `reservation_orders(reservation_order_id)` | `RESTRICT`, `SET NULL` | `CASCADE`, `CASCADE` |
| `user_device_tokens` | `device_token_id` | `user_id` | `users(user_id)` | `CASCADE` | `CASCADE` |
| `support_tickets` | `ticket_id` | `user_id` | `users(user_id)` | `RESTRICT` | `CASCADE` |
| `settings` | `setting_id` | `updated_by` *(nullable)* | `users(user_id)` | `SET NULL` | `CASCADE` |

*(Note: `buyers.preferred_product_id` is omitted from the clean target table above pending confirmation in Section 13; if retained, it adds nullable `FK (preferred_product_id) REFERENCES products(product_id) ON DELETE SET NULL ON UPDATE CASCADE`.)*

---

## 4. Relationships & Cardinalities

| Parent Entity | Cardinality | Child Entity | Relationship Semantics |
|---|---|---|---|
| `users` | `1 : 0..1` | `farmers` | A farmer user has one farmer profile (`farmers.user_id UNIQUE`). |
| `users` | `1 : 0..1` | `buyers` | A buyer user has one buyer profile (`buyers.user_id UNIQUE`). |
| `users` | `1 : N` | `notifications` | A user receives many notifications. |
| `users` | `1 : N` | `user_device_tokens` | A user registers multiple FCM device tokens (Flutter/React). |
| `users` | `1 : N` | `support_tickets` | Any user (farmer, buyer, admin) submits support tickets. |
| `users` | `1 : N` | `products` *(via `moderated_by`)* | An admin moderates many products. |
| `users` | `1 : N` | `settings` *(via `updated_by`)* | An admin updates system settings. |
| `farmers` | `1 : N` | `farms` | One farmer owns multiple farms. |
| `farms` | `1 : N` | `fields` | One farm contains multiple fields. |
| `farms` | `1 : N` | `disease_case_logs` | One farm accumulates many plant diagnosis logs. |
| `farms` | `1 : N` | `products` | One farm produces many AgriMarket products. |
| `fields` | `1 : N` | `sensors` | One field hosts multiple sensors (sensors never link directly to `farms`). |
| `esp32_devices` | `1 : N` | `device_keys` | One physical ESP32 board owns credential keys (supporting rotation/revocation history). |
| `esp32_devices` | `1 : N` | `sensors` | One ESP32 board transmits readings for multiple attached sensors. |
| `sensors` | `1 : N` | `sensor_readings` | One sensor records many time-series readings. |
| `sensor_readings` | `1 : N` | `agricultural_recommendations` | One reading can trigger multiple historical recommendations (across multiple matching rules). |
| `agricultural_rules` | `1 : N` | `agricultural_rule_recommendations` | One rule owns reusable recommendation template(s). |
| `agricultural_rules` | `1 : N` | `agricultural_recommendations` | One rule can be referenced by many generated historical recommendations. |
| `agricultural_rule_recommendations` | `1 : N` | `agricultural_recommendations` | One template can generate many historical recommendation snapshots (optional lineage FK). |
| `agricultural_references` | `1 : N` | `diseases`, `treatments`, `agricultural_rules` | One scientific reference can cite multiple diseases, treatments, and rules. |
| `diseases` | `M : N` | `treatments` *(via `disease_treatments`)* | Diseases and treatments have a many-to-many relationship. |
| `diseases` | `1 : N` | `disease_case_logs` | One disease can appear in many diagnosis logs (nullable for healthy plants). |
| `products` | `1 : N` | `product_images` | One product has many images (at most one primary image). |
| `buyers` | `1 : 0..1` | `carts` | Each buyer has one persistent AgriMarket cart (`carts.buyer_id UNIQUE`). |
| `carts` | `1 : N` | `cart_items` | One cart holds multiple distinct product lines (from one or many farmers). |
| `products` | `1 : N` | `cart_items` | One product can be present in many buyers' carts. |
| `buyers` | `1 : N` | `reservation_orders` | One buyer submits many reservation orders. |
| `reservation_orders` | `1 : N` | `order_details` | One reservation order contains multiple product line items (across one or many farmers). |
| `products` | `1 : N` | `order_details` | One product can appear in many reservation orders. |
| `reservation_orders` | `1 : N` | `notifications` | One reservation order triggers notifications to the buyer and each represented farmer. |
| `reservation_orders` + `buyers` + `products` | `1 : 0..1` per `(order, product)` | `product_reviews` | One review per product per completed reservation order; same buyer may re-review the same product on another completed order. |


---

## 5. Unique Constraints & Check Constraints

### 5.1 Unique Constraints & Partial Unique Indexes
| Table | Constraint / Index Definition | Purpose |
|---|---|---|
| `users` | `UNIQUE(username)`, `UNIQUE(email COLLATE NOCASE)`, `UNIQUE(phone)` | Enforces unique login identity and contact phone across all roles. |
| `farmers` | `UNIQUE(user_id)` | Enforces `1:1` link between `users` and `farmers`. |
| `buyers` | `UNIQUE(user_id)` | Enforces `1:1` link between `users` and `buyers`. |
| `fields` | `CONSTRAINT uq_field_name_per_farm UNIQUE(farm_id, field_name)` | Prevents duplicate field names within the same farm. |
| `esp32_devices` | `UNIQUE(device_code)` | Uniquely identifies each physical ESP32 board. |
| `device_keys` | `UNIQUE(key_hash)` | Ensures every issued board credential hash is globally unique. |
| `sensors` | `UNIQUE(serial_number)` | Uniquely identifies each physical sensor across the platform. |
| `sensor_readings` | `UNIQUE(client_event_id)` | Idempotency key preventing duplicate offline/ESP32 sync writes (`NULL` allowed multiple times in SQLite). |
| `disease_case_logs` | `UNIQUE(client_event_id)` | Idempotency key preventing duplicate offline Flutter diagnosis uploads. |
| `agricultural_recommendations` | `CREATE UNIQUE INDEX uq_rec_reading_rule ON agricultural_recommendations(reading_id, rule_id) WHERE rule_id IS NOT NULL` *(or `(reading_id, rule_recommendation_id) WHERE rule_recommendation_id IS NOT NULL` if multiple templates per rule are confirmed)* | Prevents duplicate recommendation generation when a sensor reading is reprocessed. |
| `product_images` | `CREATE UNIQUE INDEX uq_product_primary_image ON product_images(product_id) WHERE is_primary = 1` | Guarantees at most one primary display image per product. |
| `carts` | `UNIQUE(buyer_id)` | Enforces one persistent active cart per buyer (`1:1`). |
| `cart_items` | `CONSTRAINT uq_cart_product UNIQUE(cart_id, product_id)` | Prevents duplicate rows for the same product in a buyer's cart (updates quantity instead). |
| `reservation_orders` | `CONSTRAINT uq_order_buyer UNIQUE(reservation_order_id, buyer_id)` | Enables DB-level composite FK verification of buyer ownership from `product_reviews`. |
| `order_details` | `CONSTRAINT uq_order_product UNIQUE(reservation_order_id, product_id)` | Prevents duplicate product rows in the same order and enables DB-level composite FK verification from `product_reviews`. |
| `product_reviews` | `CONSTRAINT uq_review_order_product UNIQUE(reservation_order_id, product_id)` | Enforces at most one review per product per completed reservation order while permitting repeat reviews across different completed orders (**replaces prohibited `UNIQUE(product_id, buyer_id)`**). |
| `user_device_tokens` | `UNIQUE(fcm_token)` | Prevents duplicate push delivery and enables clean token reassignment on shared devices. |
| `settings` | `UNIQUE(setting_key)` | Guarantees unique configuration keys. |

### 5.2 Check Constraints
| Table | Check Constraints |
|---|---|
| `users` | `role IN ('admin', 'farmer', 'buyer')`; `account_status IN ('active', 'suspended', 'deactivated')` *(if confirmed)* |
| `buyers` | `profile_status IN ('pending', 'active', 'suspended')` *(align name/default per Section 13)* |
| `fields` | `area_value IS NULL OR area_value > 0`; `area_unit IS NULL OR area_unit IN ('m2', 'hectare', 'acre')`; recommended pairing check `(area_value IS NULL AND area_unit IS NULL) OR (area_value IS NOT NULL AND area_unit IS NOT NULL)` |
| `esp32_devices` | `status IN ('active', 'inactive', 'maintenance', 'retired')` |
| `device_keys` | `revoked IN (0, 1)`; `expires_at IS NULL OR expires_at > issued_at` |
| `sensors` | `status IN ('active', 'inactive', 'maintenance', 'error')` |
| `sensor_readings` | `sync_status IN ('synced', 'pending', 'failed')` |
| `agricultural_rules` | `min_threshold <= max_threshold` |
| `agricultural_references` | `publication_year IS NULL OR publication_year BETWEEN 1900 AND 2200`; `reference_type IN ('disease', 'treatment', 'rule', 'general')`; `is_active IN (0, 1)` |
| `treatments` | `treatment_type IN ('chemical', 'organic', 'biological', 'preventive', 'cultural')` |
| `disease_case_logs` | `confidence_score BETWEEN 0 AND 1` *(or `IS NULL OR confidence_score BETWEEN 0 AND 1` pending Q7)* |
| `products` | `price >= 0`; `available_quantity >= 0`; `publication_status IN ('pending', 'approved', 'rejected', 'suspended')` |
| `product_images` | `is_primary IN (0, 1)` |
| `cart_items` | `quantity > 0` |
| `reservation_orders` | `total_price >= 0`; `reservation_expires_at > order_date`; `order_status IN ('pending', 'confirmed', 'completed', 'cancelled', 'expired')` |
| `order_details` | `requested_quantity > 0`; `unit_price >= 0` |
| `product_reviews` | `rating_stars BETWEEN 1 AND 5` |
| `notifications` | `notification_type IN ('sensor_alert', 'disease_alert', 'system', 'reservation_order', 'inquiry')`; `read_status IN ('read', 'unread')` |
| `user_device_tokens` | `platform IN ('android', 'web')` *(or `('android', 'ios', 'web')` pending Q5)*; `is_active IN (0, 1)` |
| `support_tickets` | `issue_type IN ('technical', 'account', 'sensor', 'farm_management', 'marketplace', 'product', 'reservation_order', 'other')`; `ticket_status IN ('open', 'in_progress', 'resolved', 'closed', 'cancelled')` |
| `settings` | `value_type IN ('string', 'number', 'boolean', 'json')`; `is_public IN (0, 1)` |

---

## 6. Required Indexes (SQLite Performance & FK Protection)

Because SQLite does **not** auto-index child foreign keys, the following explicit secondary indexes are required in addition to PK/UNIQUE autoindexes:

| Table | Required Index(es) | Primary Query / Integrity Purpose |
|---|---|---|
| `farms` | `idx_farms_farmer_id (farmer_id)` | Farmer farm listings & `ON DELETE RESTRICT` checks. |
| `sensors` | `idx_sensors_field_id (field_id)`, `idx_sensors_device_id (device_id)` | Field sensor listings & ESP32 board-to-sensor authorization lookup. |
| `device_keys` | `idx_device_keys_device_revoked (device_id, revoked)` | Active key management, rotation, and revocation per board (`key_hash` already autoindexed by `UNIQUE`). |
| `sensor_readings` | `idx_sensor_readings_sensor_ts (sensor_id, reading_timestamp)` | Latest readings & paginated time-series queries per sensor/farm. |
| `agricultural_rules` | `idx_agri_rules_metric_type (metric_type)`, `idx_agri_rules_reference_id (reference_id)` | Rule evaluation by metric type & reference joins. |
| `agricultural_rule_recommendations` | `idx_rule_recs_rule_id (rule_id)` | Loading recommendation template(s) when a rule triggers. |
| `agricultural_recommendations` | `idx_agri_recs_reading_id (reading_id)`, `idx_agri_recs_rule_id (rule_id)`, `idx_agri_recs_template_id (rule_recommendation_id)`, `idx_agri_recs_recommended_at (recommended_at)` | Farmer recommendation feeds, rule analytics, and template lineage. |
| `agricultural_references` | `idx_agri_refs_type_active (reference_type, is_active)` | Filtered reference pickers for diseases, treatments, and rules. |
| `diseases` | `idx_diseases_reference_id (reference_id)` | Reference joins & `ON DELETE SET NULL` scans. |
| `treatments` | `idx_treatments_reference_id (reference_id)` | Reference joins & `ON DELETE SET NULL` scans. |
| `disease_treatments` | `idx_disease_treatments_treatment_id (treatment_id)` | Reverse lookup from treatment → diseases (PK covers `disease_id`). |
| `disease_case_logs` | `idx_case_logs_farm_detected (farm_id, detected_at)`, `idx_case_logs_disease_id (disease_id)` | Diagnosis history timeline per farm & disease analytics. |
| `products` | `idx_products_farm_id (farm_id)`, `idx_products_status_published (publication_status, published_at)`, `idx_products_moderated_by (moderated_by)` | Public AgriMarket catalog (`WHERE publication_status = 'approved'`), farmer listings, and moderation queue. |
| `product_images` | `idx_product_images_product_id (product_id)` | Full gallery fetch per product (partial unique index only covers `is_primary = 1`). |
| `cart_items` | `idx_cart_items_product_id (product_id)` | Product deletion/suspension checks (`UNIQUE(cart_id, product_id)` only covers `cart_id`). |
| `reservation_orders` | `idx_orders_buyer_status_date (buyer_id, order_status, order_date)`, `idx_orders_status_expires (order_status, reservation_expires_at)` | Buyer order history & scheduled reservation expiration sweep. |
| `order_details` | `idx_order_details_order_id (reservation_order_id)`, `idx_order_details_product_id (product_id)` | Order detail hydration & farmer incoming-order lookups via `products → farms`. |
| `product_reviews` | `idx_reviews_product_created (product_id, created_at)`, `idx_reviews_buyer_id (buyer_id)` | Product review listings & buyer review history. |
| `notifications` | `idx_notifications_user_read_ts (user_id, read_status, notification_timestamp)`, `idx_notifications_order_id (reservation_order_id)` | Unread count badge, inbox pagination, and order-linked notifications. |
| `user_device_tokens` | `idx_device_tokens_user_active (user_id, is_active)` | Fast multi-device FCM token fan-out per user. |
| `support_tickets` | `idx_tickets_user_created (user_id, created_at)`, `idx_tickets_status_created (ticket_status, created_at)` | User ticket history & admin triage queue. |
| `settings` | `idx_settings_updated_by (updated_by)` | Admin user FK scan on `ON DELETE SET NULL`. |

---

## 7. Cart-to-Reservation-Order Workflow (No Checkout / No Payment Gateway)

AgriMarket uses `carts` and `cart_items` strictly as a **pre-reservation staging container** that converts directly into a `reservation_orders` + `order_details` reservation request. **No online payment, billing, shipping, or checkout gateway tables or workflows exist in scope.**

```mermaid
flowchart LR
    B["Buyer (AgriMarket)"] -->|"1. Add / Update / Remove"| CI["cart_items (cart_id, product_id, quantity)"]
    CI -->|"belongs to 1:1"| C["carts (buyer_id UNIQUE)"]
    CI -->|"2. Convert Cart (Atomic Transaction)"| VAL["Validate: cart non-empty, all products approved, stock sufficient"]
    VAL -->|"3. Create Header"| RO["reservation_orders (order_status='pending', total_price, expires_at)"]
    VAL -->|"4. Snapshot Items & Live Prices"| OD["order_details (product_id, requested_quantity, unit_price=products.price)"]
    VAL -->|"5. Clear Converted Items"| CI
    OD -->|"6. Notify Buyer + Each Distinct Farmer"| N["notifications (type='reservation_order', reservation_order_id)"]
    N -->|"7. Async Push"| FCM["user_device_tokens -> FCM (Flutter & React)"]
```

### Step-by-Step Database & Integrity Rules
1. **Cart Provisioning (`carts`)**: Each buyer has at most one persistent `carts` row (`carts.buyer_id UNIQUE`), created lazily on first item addition or upon buyer registration.
2. **Adding / Updating / Removing Items (`cart_items`)**:
   - **Add**: Validate target product has `products.publication_status = 'approved'` and `quantity > 0`. Upsert on `UNIQUE(cart_id, product_id)` (incrementing or setting `quantity`).
   - **Update**: Validate `quantity > 0` and `quantity <= products.available_quantity`.
   - **Remove**: Delete the specific `cart_items` row (or clear all rows in `cart_items WHERE cart_id = ?`).
   - **No price snapshot in cart**: `cart_items` intentionally stores **no `unit_price`**; UI reads live `products.price` and `products.available_quantity` so stale cart items never show outdated prices.
3. **Converting Cart to Reservation Order (Single SQLite `BEGIN IMMEDIATE` Transaction)**:
   - Re-verify cart is non-empty, every item's product is still `publication_status = 'approved'`, and `cart_items.quantity <= products.available_quantity`.
   - Compute authoritative `unit_price = products.price` per line and `total_price = SUM(cart_items.quantity * products.price)` **server-side**.
   - Insert 1 row into `reservation_orders` (`buyer_id`, `total_price`, `order_date`, `reservation_expires_at`, `order_status = 'pending'`).
   - Copy each `cart_items` row into `order_details` (`reservation_order_id`, `product_id`, `requested_quantity = cart_items.quantity`, `unit_price = products.price`, `description`).
   - Apply approved inventory reservation rule *(decrement stock on `'pending'` vs. `'confirmed'` — see Section 13 Q4)*.
   - Delete converted `cart_items` rows while retaining the buyer's reusable `carts` row.
   - Do **not** add `cart_id` to `reservation_orders` (redundant with `buyer_id`, violating the no-redundant-FK rule).
4. **Post-Conversion Notifications**:
   - Persist `notifications` rows (`notification_type = 'reservation_order'`, `reservation_order_id`) for the buyer and for **each distinct farmer** owning products in `order_details`, then queue FCM delivery via `user_device_tokens`.
5. **Post-Completion Reviews**:
   - Only after `reservation_orders.order_status = 'completed'` may the buyer submit a `product_reviews` row referencing `(buyer_id, product_id, reservation_order_id)` for each ordered product.

---

## 8. Multi-Farmer Cart & Order Relationships

Neither `carts`, `cart_items`, nor `reservation_orders` stores a `farmer_id` or `farm_id`. Product ownership is resolved canonically through a single non-redundant chain:

- **Cart ownership resolution**: `carts (buyer_id)` → `cart_items (product_id)` → `products (farm_id)` → `farms (farmer_id)` → `farmers (user_id)` → `users`.
- **Order ownership resolution**: `reservation_orders (buyer_id)` → `order_details (product_id)` → `products (farm_id)` → `farms (farmer_id)` → `farmers (user_id)` → `users`.

### Key Architectural Guarantees & Implications
1. **Multi-Farmer Carts**: A buyer can place Coffee A (Farmer 1) and Honey B (Farmer 2) in the same `carts` record; AgriMarket UI can group cart lines by farm/farmer via SQL joins without duplicating `farmer_id` in `cart_items`.
2. **Multi-Farmer Reservation Orders**: Converting that cart produces **1 `reservation_orders` header** and **2 `order_details` rows** (one referencing Farmer 1's product, one referencing Farmer 2's product).
3. **Farmer Data Isolation**: When Farmer 1 opens incoming reservations in Flutter, the backend filters strictly on `order_details JOIN products ON ... JOIN farms ON ... WHERE farms.farmer_id = :current_farmer_id`, exposing only Farmer 1's line items and subtotals — never Farmer 2's items.
4. **Notification Fan-Out**: `notifications.reservation_order_id` (`1:N` from `reservation_orders`) cleanly allows sending separate notifications to the buyer, Farmer 1, and Farmer 2 for the same reservation order.
5. **Open Partial-Fulfillment Governance (Flagged in Section 13)**: Because `reservation_orders` carries one header `order_status` across items from multiple farmers, governance for partial confirmation/cancellation across farmers (header-only managed by admin/system vs. per-line `order_details.item_status`) still requires explicit user confirmation before implementation.


---

## 9. ESP32 Board Authentication Structure

### Approved Architecture
- Credentials belong to the **physical ESP32 board** (`esp32_devices`), **not** to an individual sensor (`device_keys.sensor_id` is removed).
- One ESP32 board transmits readings for **multiple sensors** (`esp32_devices 1:N sensors`), while each sensor keeps its own `sensor_id` and `serial_number` and attaches strictly to a field via `sensors.field_id` (no `sensors.farm_id`).

```mermaid
flowchart LR
    DEV["esp32_devices (device_id PK, device_code UNIQUE, status)"] -->|"1:N owns keys"| DK["device_keys (key_id PK, device_id FK, key_hash UNIQUE, issued_at, expires_at, revoked)"]
    DEV -->|"1:N hosts sensors"| SEN["sensors (sensor_id PK, field_id FK, device_id FK, serial_number UNIQUE)"]
    FLD["fields (field_id PK, farm_id FK)"] -->|"1:N contains"| SEN
    SEN -->|"1:N records"| SR["sensor_readings (reading_id PK, sensor_id FK, client_event_id UNIQUE)"]
```

### Runtime Authentication & Credential Lifecycle
1. **Issuance**: Admin creates a credential for `esp32_devices(device_id)`. Laravel generates ≥256-bit random raw token, returns it **once** in the admin response, and persists only its cryptographic hash (`SHA-256` / HMAC-SHA256) in `device_keys.key_hash UNIQUE`.
2. **Ingestion Validation (`POST /device/readings`)**:
   - Hash incoming `X-Device-Key` header → look up `device_keys.key_hash`.
   - Verify `revoked = 0`, `(expires_at IS NULL OR expires_at > datetime('now'))`, and parent `esp32_devices.status = 'active'`.
   - Resolve `device_id`, then verify the payload's sensor (`serial_number` or `sensor_id`) satisfies `sensors.device_id = device_id` and `sensors.status = 'active'`. Reject spoofed or cross-board readings with `401`/`403`.
3. **Revocation**: Set `revoked = 1` (and optional `revoked_at = datetime('now')`); takes effect immediately on the next request.
4. **Expiration & Rotation**: Enforce `CHECK(expires_at IS NULL OR expires_at > issued_at)`. Zero-downtime rotation issues a second active key for the same `device_id`, flashes the board, and revokes the old key once confirmed (or revokes immediately if single-active-key mode is chosen — see Section 13 Q2).
5. **Firebase RTDB Boundary**: Firebase Realtime Database handles live device online status and latest readings; SQLite (`esp32_devices`, `device_keys`, `sensors`, `sensor_readings`) is the authoritative store for board credentials, sensor topology, and historical readings.

---

## 10. Agricultural Recommendation Structure

### Approved Two-Table Separation (Multi-Rule + Immutable History)
Because each `sensor_readings` row carries `temperature`, `air_humidity`, and `soil_humidity` simultaneously (and multiple threshold rules may overlap on the same metric), **one reading can trigger multiple `agricultural_rules` rows**.

- **`agricultural_rules`**: Defines thresholds (`rule_id`, `rule_name`, `metric_type`, `min_threshold <= max_threshold`) and optional scientific traceability (`reference_id → agricultural_references(reference_id) ON DELETE SET NULL`).
- **`agricultural_rule_recommendations` (Reusable Templates)**: Stores admin-authored template wording (`rule_recommendation_id` PK [renamed from `recommendation_id`], `rule_id NOT NULL` `ON DELETE RESTRICT`, `recommendation_text NOT NULL`, timestamps).
- **`agricultural_recommendations` (Immutable Per-Reading History)**: Stores every triggered recommendation instance (`recommendation_id` PK, `reading_id NOT NULL` `ON DELETE RESTRICT`, `rule_id` `ON DELETE SET NULL`, optional nullable `rule_recommendation_id` `ON DELETE SET NULL`, immutable snapshot `recommendation_text NOT NULL`, `recommended_at NOT NULL`, timestamps).
- **Technical Recommendation on `sensor_readings.rule_id`**: **Remove `sensor_readings.rule_id`** because a single scalar FK cannot represent multi-rule triggers and duplicates `agricultural_recommendations.rule_id`.
- **Reprocessing Idempotency**: Prevent duplicate recommendation creation when a reading is re-evaluated or re-synced using a partial unique index:
  - If 1 active template per rule: `UNIQUE(reading_id, rule_id) WHERE rule_id IS NOT NULL`.
  - If multiple active templates per rule: `UNIQUE(reading_id, rule_recommendation_id) WHERE rule_recommendation_id IS NOT NULL` *(pending Section 13 Q3)*.
- **History Preservation**: Editing or deleting a template in `agricultural_rule_recommendations` (or deleting an obsolete rule) sets the reference FK to `NULL` while preserving the original `recommendation_text` and `recommended_at` in `agricultural_recommendations`.

---

## 11. FCM Token Management (`user_device_tokens`)

- **Architectural Principle**: SQLite `notifications` is the **authoritative source of truth** for in-app notifications; FCM is strictly an asynchronous **delivery channel** across Flutter and React AgriMarket.
- **No Single Column on `users`**: A `users.fcm_token` column cannot support concurrent sessions (e.g., an admin signed into both Flutter and React Web, or a farmer on two devices).
- **Proposed `user_device_tokens` Table**:
  - `device_token_id INTEGER PRIMARY KEY AUTOINCREMENT`
  - `user_id INTEGER NOT NULL REFERENCES users(user_id) ON DELETE CASCADE ON UPDATE CASCADE`
  - `fcm_token TEXT NOT NULL UNIQUE`
  - `platform TEXT NOT NULL CHECK(platform IN ('android', 'web'))` *(or `('android', 'ios', 'web')` if iOS is confirmed in Section 13 Q5)*
  - `device_name TEXT` *(nullable label)*
  - `is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))`
  - `last_used_at TEXT`
  - `created_at TEXT NOT NULL DEFAULT (datetime('now'))`, `updated_at TEXT NOT NULL DEFAULT (datetime('now'))`
  - Index: `idx_device_tokens_user_active (user_id, is_active)`
- **Token Lifecycle**:
  1. **Register / Upsert**: On login, upsert by `UNIQUE(fcm_token)`; if the token belonged to another user on a shared device, reassign `user_id` to the newly authenticated user, set `is_active = 1`, and touch `last_used_at`.
  2. **Refresh**: On client `onTokenRefresh`, register the new token and deactivate/delete the superseded token.
  3. **Logout**: Deactivate (`is_active = 0`) or delete only the current device's token without affecting the user's other logged-in devices.
  4. **Invalid Token Cleanup**: When FCM returns `UNREGISTERED` / `INVALID_ARGUMENT`, mark `is_active = 0` (or delete) in the queue worker.
  5. **Dispatch Flow**: Persist `notifications` row first → dispatch queued Laravel job (`jobs`) → fan out FCM payload to all `is_active = 1` tokens for `notifications.user_id`.

---

## 12. Differences Between Approved ERD (Oct 28), SQL v1.4.0, Laravel Migrations & OpenAPI v1.4.0

| Domain / Table | Approved ERD (Oct 28) | SQL Package v1.4.0 | Current Laravel Migrations | OpenAPI v1.4.0 Contract | Required Alignment Action |
|---|---|---|---|---|---|
| **`carts` & `cart_items`** | *Not in ERD* | *Not in SQL v1.4.0* | Present ([144106](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_144106_create_carts_table.php), [144220](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_144220_create_cart_items_table.php)) | *Not in API v1.4.0* | **APPROVED & KEPT**: Keep both migrations; add `idx_cart_items_product_id`; add AgriMarket cart + cart-to-reservation endpoints in next API spec (no payment/checkout). |
| **`reservation_orders` & `order_details`** | Present (`طلب_حجز` has circular `notification_id`, `reservation_expires_at`, no status; `تفاصيل الطلب` has redundant `user_id` & `description`) | Present (`order_id`, 4 statuses [no `'expired'`], no `reservation_expires_at`; `order_details` has `INTEGER` qty, no `description`) | **EMPTY STUBS** ([084632](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_084632_create_reservation_orders_table.php), [085034](file:///c:/Users/PC/StudioProjects/agritech_backend/database/migrations/2026_11_29_085034_create_order_details_table.php)) | `/reservation-orders` (`OrderFull` omits `reservation_expires_at` & `'expired'`) | Implement both migrations with 5 statuses, `reservation_expires_at`, `UNIQUE(reservation_order_id, buyer_id)`, `UNIQUE(reservation_order_id, product_id)`, `description`, and no `user_id`; update API contract. |
| **`product_reviews`** | `تقييم المنتج` (`user_id` attr vs `المشتري` diamond; no `order_id`) | `UNIQUE(product_id, buyer_id)` + redundant `user_id`; no `order_id` | `UNIQUE(product_id, buyer_id)`; no `reservation_order_id` | `ReviewWrite` omits `reservation_order_id`; 1 per buyer/product | Drop `UNIQUE(product_id, buyer_id)`; add `reservation_order_id`, `UNIQUE(reservation_order_id, product_id)`, composite FKs; update API `ReviewWrite`. |
| **`product_varieties` & `product_images`** | `صنف` (`price`) + `صور المنتج` (`variety_id`) + `المنتج.image_url` | `product_categories` (no `price`) + `product_images.variety_id` | `product_varieties` (no `price`) + `product_images(variety_id, product_id)` | `/products/{id}/varieties` + `ProductImageResponse.variety_id` | **Retire** `product_varieties` migration, drop `product_images.variety_id`, and retire `/varieties` endpoints in API spec. |
| **`sensors`, `fields`, `esp32_devices`, `device_keys`** | `المستشعر.farm_id` + `type_name`; no `fields`, `esp32_devices`, `device_keys` | `fields` + `sensors(farm_id, field_id NULL)` + `device_keys(sensor_id)` | `fields` + `sensors(farm_id, field_id NULL)` + `device_keys(sensor_id)` | `POST /farms/{farm_id}/sensors`; `/admin/sensors/{sensor_id}/device-key` | Add `esp32_devices`, switch `device_keys` to `device_id`, drop `sensors.farm_id`, link `sensors.field_id` & `sensors.device_id`, update API endpoints. |
| **`agricultural_rules`, `sensor_readings`, recommendations** | `sensor_readings.rule_id`; 1 recommendation entity; no `rules.reference_id` | `sensor_readings.rule_id`; 1 recommendation table; no `rules.reference_id` | `sensor_readings.rule_id`; **2 unlinked** recommendation tables with duplicate PK `recommendation_id`; no `rules.reference_id` | `/farms/{farm_id}/recommendations`; no template CRUD | Add `agricultural_rules.reference_id`, rename template PK to `rule_recommendation_id`, link history optionally + dedup index, drop `sensor_readings.rule_id`. |
| **`notifications` & `user_device_tokens`** | `الاشعار` (`inquiry`, `reservation_order`, `reservation_order_id`); no FCM table | 5 types; no `reservation_order_id`; no FCM table | **Only 3 types** (blocks `inquiry`/`reservation_order`); no `reservation_order_id`; no FCM table | `Notification` omits `reservation_order_id`; no FCM endpoints | Expand `notification_type` `CHECK`, add nullable `reservation_order_id` (`SET NULL`), add `user_device_tokens` table + FCM API endpoints. |
| **`support_tickets`** | 5 columns (`حالة_التذكرة` duplicated visually) | `issue_type` has `'billing'`; 4 statuses | `issue_type` has `'account'`; 5 statuses (`+cancelled`) | `/support-tickets`, `/admin/support-tickets` | Expand `issue_type` `CHECK` to include `'marketplace'`, `'product'`, `'reservation_order'`. |
| **`users`, `farmers`, `farms`, `buyers`, `treatments`, `settings`** | `farms.user_id`; `buyers.phone (U)`/`account_status`/`product_id`; `treatments.reference_source`; no `settings` | `users` has no `account_status`; `farms` has both `user_id` & `farmer_id`; `buyers` has `phone`/`account_status`/`farmer_id`/`preferred_product_id`; `treatments` has both `reference_source` & `reference_id`; `settings.updated_by` `SET NULL`; 23 triggers | `users` adds `account_status` (**unmigrated in SQLite**); `farms` has `farmer_id` only; `farmers.user_id` `CASCADE`; `buyers` has `profile_status` + `preferred_product_id` (no `phone`/`farmer_id`); `treatments` has `reference_id` only; `settings.updated_by` `RESTRICT`; 0 triggers | Matches SQL v1.4.0 (`User` has no `account_status`; `BuyerProfile` expects `phone`/`account_status`/`farmer_id`/`preferred_product_id`; `Treatment` expects `reference_source`) | Reconcile remaining column discrepancies (Section 13), standardize `ON DELETE` (`farmers.user_id` `RESTRICT`, `settings.updated_by` `SET NULL`), fix Laravel 13 [`User`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Models/User.php) + [`UserFactory`](file:///c:/Users/PC/StudioProjects/agritech_backend/database/factories/UserFactory.php) + [`DatabaseSeeder`](file:///c:/Users/PC/StudioProjects/agritech_backend/database/seeders/DatabaseSeeder.php), and rebuild `database.sqlite`. |

---

## 13. Remaining Unresolved Issues & Explicit Separation of Technical Recommendations

> [!NOTE]
> **Transparency Note on Q1–Q7**: The explicit user responses to questions Q1–Q7 from `AgriTech_Final_Database_Audit_v2.md` were not included in the conversation text. To avoid fabricating approvals, the technical defaults are documented above as **Technical Recommendations**, while the underlying business/schema choices remain listed below for explicit confirmation before writing migrations.

| ID | Unresolved Issue | Affected Table(s) | Recommended Technical Default (Not Yet Approved) |
|---|---|---|---|
| **R1** *(was Q1)* | **`sensors.field_id` nullability** | `sensors` | Make `field_id NOT NULL` so no sensor can ever be orphaned once `sensors.farm_id` is removed (unless unassigned admin pre-provisioning is required). |
| **R2** *(was Q2)* | **ESP32 board multi-field scope & key rotation policy** | `esp32_devices`, `device_keys` | Omit `field_id` from `esp32_devices` (keep `field_id` solely on `sensors` — avoids redundant FKs and supports both single-field and multi-field boards); allow overlapping active keys during rotation grace window. |
| **R3** *(was Q3)* | **Active templates per agricultural rule** | `agricultural_rule_recommendations`, `agricultural_recommendations` | Confirm **1 active template per rule** (dedup on `(reading_id, rule_id)`) vs. **multiple active templates per rule** (dedup on `(reading_id, rule_recommendation_id)`). |
| **R4** *(was Q4 + Cart)* | **Multi-farmer order governance, partial fulfillment, stock timing & quantity type** | `products`, `cart_items`, `reservation_orders`, `order_details` | Confirm: (a) who transitions header `order_status` across multiple farmers & whether per-line `order_details.item_status` is needed; (b) stock decrement timing (`pending` vs. `confirmed`) & restoration on `expired`/`cancelled`; (c) unified quantity type across `products.available_quantity`, `cart_items.quantity`, and `order_details.requested_quantity` (`REAL` vs. `INTEGER`); (d) whether `cart_items.product_id` stays `ON DELETE RESTRICT` or `CASCADE` if a product is deleted. |
| **R5** *(was Q5)* | **FCM iOS support & token cleanup retention** | `user_device_tokens` | Confirm `platform IN ('android', 'web')` vs. `('android', 'ios', 'web')`, and soft-deactivate (`is_active = 0`) vs. hard-delete on logout/invalid token. |
| **R6** *(was Q6)* | **`users` & `buyers` column alignment** | `users`, `buyers` | Confirm: keep `users.account_status` (for admin suspension); drop `buyers.preferred_product_id` and omit `buyers.phone` (use `users.phone`); standardize `buyers.account_status` vs. `profile_status` (and default `'active'` vs. `'pending'`). |
| **R7** *(was Q7)* | **Minor column & trigger alignment** | `treatments`, `sensors`, `disease_case_logs`, `support_tickets`, all tables | Confirm: omit `treatments.reference_source` (use `reference_id` only); omit ERD `sensors.type_name`; `disease_case_logs.confidence_score` `NOT NULL` vs. nullable; keep `'cancelled'` in `support_tickets.ticket_status`; manage `updated_at` via Eloquent `$timestamps` vs. SQLite `AFTER UPDATE` triggers. |

### Non-Blocking Implementation Prerequisites Already Identified
- Rebuild [database/database.sqlite](file:///c:/Users/PC/StudioProjects/agritech_backend/database/database.sqlite) cleanly (`migrate:fresh`) once migrations are updated (current DB only holds 3 old stock Laravel tables).
- Fix Laravel 13 authentication in [`User`](file:///c:/Users/PC/StudioProjects/agritech_backend/app/Models/User.php) (`protected $authPasswordName = 'password_hash';`, `protected $rememberTokenName = '';`, remove nonexistent `remember_token` from `$hidden`, add relationships), update [`UserFactory`](file:///c:/Users/PC/StudioProjects/agritech_backend/database/factories/UserFactory.php) & [`DatabaseSeeder`](file:///c:/Users/PC/StudioProjects/agritech_backend/database/seeders/DatabaseSeeder.php), and create all missing domain Eloquent models.
- Update `AgriTech_API_v1.4.0.yaml` to align with the finalized v3 schema (adding cart & cart-to-reservation endpoints, board-level device-key endpoints, `reservation_order_id` on reviews, FCM token endpoints, and removing retired `/varieties` routes).
