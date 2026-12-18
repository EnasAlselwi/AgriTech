# AgriTech — Group 3 Implementation Report: Reference Data, Geographic Hierarchy, Crops, Varieties & Entity Relationships

**Date:** 2026-12-15
**Scope:** Group 3 ONLY — Reference Data, Geographic Hierarchy, Crop/Variety Hierarchy, and Farmer → Farms → Fields Relationships across SQLite, Laravel (`agritech_backend/`), and Flutter (`AgriTech/`).
**Verified Database Backup:** `agritech_backend/database/database.sqlite.backup_group3_20261215`
- Size: `552,960` bytes (exact match)
- SHA-256: `94D909F18ADE991A4D51AA16E9A5B62FED4F302CB58B88D02E8AC08D55325E4C` (exact match)
- Backup SQLite checks: `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0`

---

## 1. Initial Database Audit (Before Group 3)

Inspected `agritech_backend/database/database.sqlite` directly via PDO with `PRAGMA foreign_keys = ON`:

| Table | Primary Key | Key Columns & Constraints | Foreign Keys (Before) | Initial Rows | Findings |
|---|---|---|---|---:|---|
| `governorates` | `governorate_id` | `code` (UNIQUE), `name_ar`, `name_en`, `is_active` (IDX), `sort_order` | None | **6** | Seeded: `sanaa`, `ibb`, `dhamar`, `taiz`, `hodeidah`, `lahj`. |
| `districts` | `district_id` | `governorate_id`, `code` (UNIQUE), `name_ar`, `name_en`, `is_active` (IDX), `sort_order` | `governorate_id -> governorates(governorate_id)` ON DELETE CASCADE | **6** | **Incomplete:** `sanaa` (4), `ibb` (1), `lahj` (1); **`dhamar`, `taiz`, `hodeidah` had 0 districts**. Lacked `governorate_id` index. |
| `crop_categories` | `category_id` | `code` (UNIQUE), `name_ar`, `name_en`, `is_active` (IDX), `sort_order` | None | **5** | Seeded: `roasted`, `green`, `blends`, `haraz`, `matari`. Preserved untouched for React/test compatibility. |
| `crops` | `crop_id` | `category_id`, `code` (UNIQUE), `name_ar`, `name_en`, `is_active` (IDX), `sort_order` | `category_id -> crop_categories(category_id)` ON DELETE CASCADE | **1** | Seeded: `yemeni_coffee` (`category_id = 2`). Lacked `category_id` index. |
| `crop_varieties` | `variety_id` | `crop_id`, `code` (UNIQUE), `name_ar`, `name_en`, `is_active` (IDX), `sort_order` | `crop_id -> crops(crop_id)` ON DELETE CASCADE | **7** | Seeded under `yemeni_coffee`: `harazi_heirloom`, `udaini`, `dawairi`, `matari`, `tuffahi`, `burai`, `yafai_cherry`. Lacked `crop_id` index. |
| `farmers` | `farmer_id` | `user_id` (UNIQUE), `full_name` | `user_id -> users(user_id)` ON DELETE RESTRICT | **1** | `farmer_id = 1` (`user_id = 2`, `Demo Farmer`). |
| `farms` | `farm_id` | `farmer_id`, `farm_name`, `governorate` (TEXT NOT NULL), `district` (TEXT NOT NULL), `address`, `image_url` | `farmer_id -> farmers(farmer_id)` ON DELETE RESTRICT | **0** | **Gap:** Free-text `governorate`/`district` only; no `governorate_id` or `district_id` FKs; no cross-column hierarchy constraint. |
| `fields` | `field_id` | `farm_id`, `field_name`, `area_value` (CHECK > 0), `area_unit` (CHECK IN `m2`,`hectare`,`acre`), `crop_type` (TEXT), `notes`, UNIQUE(`farm_id`, `field_name`) | `farm_id -> farms(farm_id)` ON DELETE RESTRICT | **0** | **Gap:** Free-text `crop_type` only; no `crop_id` or `variety_id` FKs; no cross-crop variety constraint. |
| `users` | `user_id` | `username`, `email` (NOCASE UNIQUE), `phone` (UNIQUE), `role` (`admin`/`farmer`/`buyer`), `account_status` | None | **3** | Admin, Demo Farmer, Demo Buyer accounts intact. |

---

## 2. Reference-Data Counts (Before vs. After)

| Table | Before Group 3 | After Group 3 | Delta |
|---|---:|---:|---:|
| `governorates` | 6 | **6** | 0 (existing IDs `1–6` preserved) |
| `districts` | 6 | **113** | **+107** (existing IDs `1–6` preserved) |
| `crop_categories` | 5 | **5** | 0 (existing IDs `1–5` preserved) |
| `crops` | 1 | **1** | 0 (existing ID `1` preserved) |
| `crop_varieties` | 7 | **7** | 0 (existing IDs `1–7` preserved) |

### District Breakdown by Governorate (Before vs. After)

| Governorate (`governorate_id`, `code`) | Before | After | Coverage Status |
|---|---:|---:|---|
| Sana'a (`1`, `sanaa`) | 4 | **17** | All 16 official CSO/OCHA districts + preserved legacy coffee-region row `haraz` (`district_id = 2`) |
| Ibb (`2`, `ibb`) | 1 | **20** | All 20 official CSO/OCHA districts |
| Dhamar (`3`, `dhamar`) | 0 | **12** | All 12 official CSO/OCHA districts |
| Taiz (`4`, `taiz`) | 0 | **23** | All 23 official CSO/OCHA districts |
| Al Hudaydah (`5`, `hodeidah`) | 0 | **26** | All 26 official CSO/OCHA districts |
| Lahj (`6`, `lahj`) | 1 | **15** | All 15 official CSO/OCHA districts (preserves existing `yafa` `district_id = 6` mapped to `YE2502 Yafi'`) |
| **Total** | **6** | **113** | **Zero duplicates; zero fabricated districts** |

---

## 3. Authoritative Data Sources and Citations

| Dataset | Source Name | Reference / Document | Retrieval Date | Language | Coverage & Limitations |
|---|---|---|---|---|---|
| **Yemen Admin-2 Districts (Sana'a, Ibb, Dhamar, Taiz, Al Hudaydah, Lahj)** | Yemen Central Statistical Organization (CSO) & UN OCHA Common Operational Datasets (COD-AB, Yemen Administrative Level 2) | Humanitarian Data Exchange (HDX) / OCHA Yemen COD-AB & Yemen CSO administrative district listings (cross-verified across HDX, Humanitarian Atlas, FSCluster P-codes `YE25xx`, Yemen Local Governance `yemenlg.org`, and Wikipedia Yemen Governorate district tables citing CSO) | 2026-12-15 | Bilingual Arabic (`name_ar`) & English (`name_en`) | Complete Admin-2 district coverage for the **6 governorates currently seeded in AgriTech**. Yemen's remaining 16 governorates (e.g., Amanat Al-Asemah, Raymah, Al Mahwit, Hajjah, Sa'adah, Amran, Aden, Abyan, Shabwah, Hadramaut, Al Mahrah, Marib, Al Jawf, Al Bayda, Al Dhale'e, Socotra) are **not yet imported** and remain addable via Admin API or a future approved seeder. |
| **Legacy Coffee Origin Entry (`haraz`, `district_id = 2`)** | Existing AgriTech `ReferenceDataSeeder` | `agritech_backend/database/seeders/ReferenceDataSeeder.php` (pre-existing row) | Pre-existing (preserved 2026-12-15) | Arabic & English | Preserved with its existing ID (`2`) for backwards compatibility; geographically Haraz is a coffee-growing mountain massif centered in Manakhah and Sa'fan districts of Sana'a Governorate rather than a separate CSO Admin-2 district. |
| **Yemeni Coffee Crop & Varieties (`yemeni_coffee`, 7 varieties)** | Existing AgriTech verified seed data | `agritech_backend/database/seeders/ReferenceDataSeeder.php` | Pre-existing (preserved 2026-12-15) | Arabic & English | Preserved untouched (`harazi_heirloom`, `udaini`, `dawairi`, `matari`, `tuffahi`, `burai`, `yafai_cherry`). No unverified crops or varieties were invented. |

---

## 4. Data Imported and Unresolved Records

- **Imported:** 107 official bilingual Yemeni Admin-2 districts across all 6 governorates via idempotent `ReferenceDataSeeder` (`updateOrCreate` keyed by stable unique `code` slugs). All existing IDs (`governorate_id` 1–6, `district_id` 1–6, `category_id` 1–5, `crop_id` 1, `variety_id` 1–7) were preserved without modification or duplication.
- **Unresolved Pre-Existing `farms` / `fields` Records in Active Database:** `0` (`farms` had 0 rows and `fields` had 0 rows in the active SQLite database).
- **Backfill Verification on Disposable Copy:** Tested with 2 sample farms (1 exact Arabic match `"صنعاء"` / `"مديرية مناخة"` → backfilled to `governorate_id = 1, district_id = 1`; 1 unmatched `"CustomGov"` / `"CustomDist"` → safely preserved with `governorate_id = NULL, district_id = NULL` and original text untouched) and 2 sample fields (1 exact variety match `"عديني"` → backfilled to `crop_id = 1, variety_id = 2`; 1 unmatched `"LegacyCropXYZ"` → safely preserved with `crop_id = NULL, variety_id = NULL` and original text untouched).

---

## 5. Schema Changes

**Migration:** `agritech_backend/database/migrations/2026_12_15_000001_add_reference_fks_to_farms_and_fields.php`

1. **Reference-Table Indexes:**
   - `districts`: `idx_districts_governorate_id(governorate_id)`, `uq_districts_gov_district(governorate_id, district_id)` (UNIQUE)
   - `crops`: `idx_crops_category_id(category_id)`
   - `crop_varieties`: `idx_crop_varieties_crop_id(crop_id)`, `uq_crop_varieties_crop_variety(crop_id, variety_id)` (UNIQUE)
2. **`farms` Table (Non-Destructive `ALTER TABLE ADD COLUMN` on SQLite):**
   - Added nullable `governorate_id` (`REFERENCES governorates(governorate_id) ON DELETE RESTRICT ON UPDATE CASCADE`)
   - Added nullable `district_id` (`REFERENCES districts(district_id) ON DELETE RESTRICT ON UPDATE CASCADE`)
   - Added indexes: `idx_farms_governorate_id`, `idx_farms_district_id`, `idx_farms_gov_dist(governorate_id, district_id)`
   - Preserved original `governorate` and `district` TEXT columns.
3. **`fields` Table (Non-Destructive `ALTER TABLE ADD COLUMN` on SQLite):**
   - Added nullable `crop_id` (`REFERENCES crops(crop_id) ON DELETE RESTRICT ON UPDATE CASCADE`)
   - Added nullable `variety_id` (`REFERENCES crop_varieties(variety_id) ON DELETE RESTRICT ON UPDATE CASCADE`)
   - Added indexes: `idx_fields_crop_id`, `idx_fields_variety_id`, `idx_fields_crop_variety(crop_id, variety_id)`
   - Preserved original `crop_type` TEXT column.
4. **Database-Level Cross-Column Hierarchy Protection (6 SQLite Triggers):**
   - `trg_farms_geo_hierarchy_insert` / `trg_farms_geo_hierarchy_update`: Aborts any insert/update where `farms.district_id` is non-null and does not belong to `farms.governorate_id`.
   - `trg_districts_gov_consistency_update`: Prevents moving a `district` to a different `governorate_id` while referenced by `farms`.
   - `trg_fields_crop_hierarchy_insert` / `trg_fields_crop_hierarchy_update`: Aborts any insert/update where `fields.variety_id` is non-null and does not belong to `fields.crop_id`.
   - `trg_crop_varieties_crop_consistency_update`: Prevents moving a `crop_variety` to a different `crop_id` while referenced by `fields`.

---

## 6. Migration and Rollback Verification

Executed full pre-production validation on a disposable copy (`scratch/disposable_group3_test.sqlite`) copied from the verified backup before touching the active database:

1. `php artisan migrate --pretend` → Verified pure `ALTER TABLE ... ADD COLUMN ... REFERENCES ...` (no destructive table drops on `up()`).
2. `php artisan migrate --force` (disposable copy with sample matched & unresolved rows) → `172.99ms DONE`, `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0`, exact backfill verified, SQLite geo & crop triggers verified to raise `SQLSTATE[23000]` on cross-parent inserts.
3. `php artisan migrate:rollback --step=1 --force` (disposable copy) → `199.37ms DONE`, `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0`, all 2 farms and 2 fields preserved intact.
4. Re-migrated and seeded `ReferenceDataSeeder` on disposable copy → `governorates = 6`, `districts = 113`, `FINAL_INTEGRITY = ok`, `FINAL_FK = 0`.
5. Applied to active `database/database.sqlite` → All **36/36 migrations `[Ran]`**, `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0`.

---

## 7. Final Entity Relationships

- **Geography:** `governorates (1) ─── (N) districts`
- **Agriculture:** `crop_categories (1) ─── (N) crops (1) ─── (N) crop_varieties`
- **Ownership & Domain Links:**
  - `users (1) ─── (0..1) farmers (1) ─── (N) farms (1) ─── (N) fields`
  - `farms.governorate_id ──▶ governorates.governorate_id` (nullable FK, `ON DELETE RESTRICT`)
  - `farms.district_id ──▶ districts.district_id` (nullable FK, `ON DELETE RESTRICT`, enforced to belong to `farms.governorate_id` at both Laravel FormRequest and SQLite trigger levels)
  - `fields.crop_id ──▶ crops.crop_id` (nullable FK, `ON DELETE RESTRICT`)
  - `fields.variety_id ──▶ crop_varieties.variety_id` (nullable FK, `ON DELETE RESTRICT`, optional when crop has 0 varieties, enforced to belong to `fields.crop_id` at both Laravel FormRequest and SQLite trigger levels)

---

## 8. Laravel Endpoints Added / Enhanced & OpenAPI Sync

### Public Read Endpoints (`routes/api.php` & `ReferenceDataController.php`)
- Existing preserved: `GET /api/v1/reference-data`, `GET /api/v1/governorates`, `GET /api/v1/governorates/{governorate}/districts`, `GET /api/v1/crop-categories`, `GET /api/v1/crops` (now validates `?category_id=` with `422` on invalid ID), `GET /api/v1/crops/{crop}/varieties`.
- Added read-by-ID & parent-filtered endpoints:
  - `GET /api/v1/governorates/{governorate}`
  - `GET /api/v1/districts/{district}`
  - `GET /api/v1/crop-categories/{category}`
  - `GET /api/v1/crop-categories/{category}/crops`
  - `GET /api/v1/crops/{crop}`
  - `GET /api/v1/crop-varieties/{variety}`
  *(All return `404` for nonexistent IDs or inactive records requested by non-admins.)*

### Farm, Field & Admin Enhancements
- `POST /api/v1/farms` & `PATCH /api/v1/farms/{farm}`: Accept `governorate_id` & `district_id` (while preserving legacy `governorate`/`district` text compatibility), validate parent-child consistency, sync text snapshots from reference records, ignore any client-supplied `farmer_id`, and return eager-loaded `governorate_ref`, `district_ref`, `fields.crop`, and `fields.variety`.
- `POST /api/v1/farms/{farm}/fields` & `PATCH /api/v1/fields/{field}`: Accept `crop_id` & optional `variety_id`, validate variety belongs to crop, sync `crop_type` snapshot, and return eager-loaded `crop` and `variety`.
- `DELETE /api/v1/admin/reference-data/*` & parent-reassignment `PATCH`: Return `409 Conflict` when referenced by existing farms/fields so admins deactivate (`is_active = false`) instead of corrupting historical records.
- `GET /api/v1/admin/farmers`: Supports `?governorate_id=` filter in addition to `?governorate=` and includes `governorate_id`/`district_id` on farms.
- **OpenAPI Contract Updated & Mirrored:** `agritech_backend/docs/AgriTech_API_v2.0.0.yaml` and `AgriTech/docs/backend-contract/AgriTech_API_v2.0.0.yaml`.

---

## 9. Flutter Models, Services & Screens Updated

- **`AgriTech/lib/models/reference_data_models.dart`**: Added strict ID-based lookup & filtering helpers (`findGovernorateById`, `findDistrictById`, `districtsForGovernorateId`, `findCropById`, `findVarietyById`, `varietiesForCropId`, plus name/code resolvers). Fixed `districtsForGovernorate()` so unknown governorates return `[]` rather than leaking districts from all governorates.
- **`AgriTech/lib/models/agritech_models.dart`**: Added `governorateId`, `districtId`, `governorateName`, `districtName`, `governorateRef`, `districtRef`, and `localizedLocation()` on `FarmModel`; added `cropId`, `varietyId`, `cropRef`, `varietyRef`, and `localizedCropLabel()` on `FieldModel`.
- **`AgriTech/lib/services/api/agritech_api_service.dart`**: Added granular fetch methods (`fetchGovernorates`, `fetchDistrictsByGovernorate`, `fetchCrops`, `fetchVarietiesByCrop`); updated `createFarm`/`updateFarm` (JSON + Multipart) to send `governorate_id`/`district_id`; updated `createField`/`updateField` to send `crop_id`/`variety_id`; updated `_mapFarm`/`_mapField` to hydrate nested reference relations.
- **`AgriTech/lib/core/config/app_state.dart`**: Threaded `governorateId`/`districtId` through `addFarm`/`updateFarm` and `cropId`/`varietyId` through `addFieldToFarm`/`updateFieldInFarm`.
- **`AgriTech/lib/features/home/presentation/pages/my_farms_page.dart`**: Replaced free-text governorate/district text fields with `DropdownButtonFormField<int>` reference selectors; changing governorate clears incompatible district; fixed pre-existing header `RenderFlex` overflow by wrapping title column in `Expanded`.
- **`AgriTech/lib/features/home/presentation/pages/farm_fields_page.dart`**: Added parent Farm selector (when farmer owns >1 farm), Crop selector (`DropdownButtonFormField<int?>`), and optional Variety selector (`DropdownButtonFormField<int?>`) scoped strictly to selected crop; changing crop clears incompatible variety; crops with 0 varieties save cleanly with `variety_id = null`; field cards display bilingual `localizedCropLabel()`.
- **`AgriTech/lib/features/profile/presentation/pages/my_account_page.dart`**: Switched profile location selector to strict ID-based `districtsForGovernorateId()` and cleared incompatible district on governorate change.

---

## 10. Authorization Verification

- `FarmPolicy` & `FieldPolicy` verified unchanged and strictly enforced:
  - Farmers can create multiple farms (ownership always derived from `$request->user()->farmer()->firstOrFail()`; client-supplied `farmer_id` is stripped/ignored).
  - Farmers can read, update, delete, and manage fields ONLY on their own farms (`403 Forbidden` on any cross-farmer farm/field ID).
  - Buyers receive `403 Forbidden` on `/farms`.
  - Admins retain read/moderation visibility per existing policies, cannot create farms (`403`), and exclusively hold `Gate::authorize('admin')` access to `/api/v1/admin/reference-data/*`.

---

## 11. Offline Reference-Cache Behavior

- `AgriTech/lib/services/database/app_database.dart` (`reference_cache` table) stores the full bilingual `ReferenceCatalog` JSON payload keyed by `reference_catalog_v1` using `ConflictAlgorithm.replace` (with an in-memory fallback for non-native unit test environments).
- **Online refresh:** Replaces cached catalog atomically without duplicating rows, preserving exact server primary keys and parent IDs.
- **Offline read:** `AppState.loadReferenceData()` loads from `reference_cache` first and retains the cached catalog without clearing it if the network refresh fails.
- **Inactive/deleted reference resilience:** Existing `FarmModel` / `FieldModel` records retain their embedded reference snapshot + text fallback (`governorateName`/`districtName`/`cropType`), and Flutter dropdowns validate `value` against active items so archived IDs never throw dropdown assertion errors or corrupt existing farm/field records.
- *Scope note:* This covers **reference-data caching only**; full offline write-queue synchronization for farms/fields remains out of scope for Group 3.

---

## 12. Tests Executed and Verified Results

| Suite / Check | Command Executed | Result | Details |
|---|---|---|---|
| **Laravel PHPUnit** | `php artisan test` (in `agritech_backend/`) | **PASS** | **64 passed, 0 failed (762 assertions, 9.26s)** — includes 4 new comprehensive feature tests in `tests/Feature/Group3ReferenceDataAndRelationshipsTest.php` covering geographic hierarchy, SQLite triggers, 409 deletion protection, crop/variety optionality, ownership isolation, and admin policies. |
| **SQLite Integrity & FK Check** | `PRAGMA integrity_check` & `PRAGMA foreign_key_check` | **PASS** | `integrity_check: ok`, `fk_violations: 0`. |
| **Laravel Migration Status** | `php artisan migrate:status` | **PASS** | All **36/36 migrations `[Ran]`** (including Batch 5: `2026_12_15_000001_add_reference_fks_to_farms_and_fields`). |
| **Flutter Static Analysis** | `flutter analyze` (in `AgriTech/`) | **PASS** | `No issues found! (ran in 3.3s)` (`ANALYZE_EXIT=0`). |
| **Flutter Unit & Widget Tests** | `flutter test --reporter compact` (in `AgriTech/`) | **PASS** | **37 passed, 0 failed** (`TEST_EXIT=0`) — includes 5 new tests in `test/group3_reference_selectors_test.dart` covering parent-scoped filtering, mocked HTTP ID round-trips, offline cache preservation without duplication, and `MyFarmsPage` / `FarmFieldsPage` dropdown clearing widgets. |

---

## 13. Remaining Limitations (Out of Scope for Group 3)

1. **Geographic Coverage Beyond the 6 Seeded Governorates:** Only the 6 Yemeni governorates currently configured in AgriTech (`sanaa`, `ibb`, `dhamar`, `taiz`, `hodeidah`, `lahj`) have their full official CSO/OCHA district lists (113 rows). The remaining 16 Yemeni governorates can be added later via `/api/v1/admin/reference-data/*` or an approved future expansion seeder.
2. **Agricultural Crop Categories vs. Marketplace Categories:** Existing `crop_categories` rows (`roasted`, `green`, `blends`, `haraz`, `matari`) were preserved intact to avoid breaking existing tests and React marketplace consumers. Separating coffee marketplace categories from general agricultural crop categories can be addressed if approved in a future phase.
3. **Nullable Reference Columns on `farms` / `fields`:** `governorate_id`, `district_id`, `crop_id`, and `variety_id` remain nullable by design so legacy text-only API callers and any unmapped historical records are never rejected or overwritten; strict `NOT NULL` enforcement should only be introduced after all API clients migrate to IDs.
4. **Full Offline Write Synchronization:** Only reference-data caching is active in Flutter; queuing offline farm/field mutations belongs to a dedicated Offline Sync phase.
