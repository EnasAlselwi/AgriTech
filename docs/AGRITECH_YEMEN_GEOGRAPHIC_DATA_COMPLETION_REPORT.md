# AgriTech — Yemen Geographic Reference Data Completion Report

**Date:** 2026-12-15
**Scope:** Complete and reconcile Yemen's first-level and second-level administrative reference data (**21 Governorates + 1 Amanat Al-Asimah = 22 Admin-1 units, 333 official Admin-2 districts**) in SQLite, Laravel (`agritech_backend/`), and Flutter (`AgriTech/`).
**Crop Tables Constraint:** `crop_categories` (5), `crops` (1), and `crop_varieties` (7) were **NOT modified**.
**Pre-Change Verified Backup:** `agritech_backend/database/database.sqlite.backup_yemen_geo_20261215`
- Bytes: `618,496` (exact match)
- SHA-256: `B0F167F54CAA816AE69C2586B851B28582A52ABD42006ACEDE1A2AD1C21A53E9`

---

## 1. Authoritative Sources & Retrieval Date

| Source | URL | Retrieval Date | Role & Verification Summary |
|---|---|---|---|
| **PCGN Yemen Toponymic Factfile** (Updated September 2026) | `https://assets.publishing.service.gov.uk/media/6ab67f40734e2435f202f0e3/Yemen_Toponymic_Factfile.pdf` | 2026-12-15 | Downloaded (`1,139,610` bytes) and audited across all 26 pages (pages 6–12 & Appendix pages 16–26). Authoritatively confirms **21 Governorates** (`muḥāfaẓah`), **1 Capital Municipality — Amanat Al-Asimah (`YE-SA`)**, official ISO 3166-2 codes (`YE-AB` .. `YE-TA`, `YE-SA`), Arabic orthography, and **exact per-unit district totals summing to 333**. |
| **Open Admin Data — Yemen Administrative Divisions** (`CC-BY-4.0`) | `https://github.com/open-admin-data/yemen-administrative-divisions` (`data/all-governorate.json`, `data/all-district.json`) | 2026-12-15 | Downloaded and audited record-by-record. Provides stable UN OCHA / CSO Admin-1 P-codes (`YE11`–`YE32`) and Admin-2 P-codes (`YE1101`–`YE3202`) plus bilingual labels. Every single one of the **21 Governorates matches PCGN's exact district count (323 districts)**; **Amanat Al-Asimah (`YE13`)** contains 12 entries (the 10 official PCGN districts `YE1301`–`YE1310` plus 2 non-official humanitarian outskirts polygons `YE1319` & `YE1324` — see Section 6). |

---

## 2. Final Geographic Counts & Completeness Verification

Validated directly against the active SQLite database (`agritech_backend/database/database.sqlite`) with `PRAGMA foreign_keys = ON`:

| Metric | Before | After | Target | Status |
|---|---:|---:|---:|---|
| **Governorates (`admin_type = 'governorate'`)** | 6 | **21** | 21 | **PASS** |
| **Amanat Al-Asimah (`admin_type = 'capital_municipality'`)** | 0 | **1** | 1 | **PASS** |
| **Total First-Level Administrative Units** | 6 | **22** | 22 | **PASS** |
| **Official Active Districts (`is_official = 1 AND is_active = 1`)** | 112 | **333** | 333 | **PASS** |
| **Preserved Inactive Legacy Rows (`is_official = 0`, `haraz`)** | 1 | **1** | Non-destructive | **PRESERVED** |
| **Orphan Districts** | 0 | **0** | 0 | **PASS** |
| **Duplicate Codes / P-codes / ISO Codes** | 0 | **0** | 0 | **PASS** |
| **`PRAGMA integrity_check`** | `ok` | **`ok`** | `ok` | **PASS** |
| **`PRAGMA foreign_key_check` Violations** | 0 | **0** | 0 | **PASS** |

### Per-Unit Breakdown (All 22 First-Level Units — Sum = 333 Official Districts)

| ID | Code | `admin_type` | ISO 3166-2 | P-Code | English Name | Arabic Name | Official Active Districts | Status |
|---:|---|---|---|---|---|---|---:|---|
| 1 | `sanaa` | `governorate` | `YE-SN` | `YE23` | Sana'a | صنعاء | 16 | Reused ID (+1 inactive legacy `haraz`) |
| 2 | `ibb` | `governorate` | `YE-IB` | `YE11` | Ibb | إب | 20 | Reused ID |
| 3 | `dhamar` | `governorate` | `YE-DH` | `YE20` | Dhamar | ذمار | 12 | Reused ID |
| 4 | `taiz` | `governorate` | `YE-TA` | `YE15` | Taiz | تعز | 23 | Reused ID |
| 5 | `hodeidah` | `governorate` | `YE-HU` | `YE18` | Al Hudaydah | الحديدة | 26 | Reused ID |
| 6 | `lahj` | `governorate` | `YE-LA` | `YE25` | Lahj | لحج | 15 | Reused ID |
| 7 | `amanat_al_asimah` | `capital_municipality` | `YE-SA` | `YE13` | Amanat Al-Asimah | أمانة العاصمة | 10 | Added (separate Admin-1) |
| 8 | `aden` | `governorate` | `YE-AD` | `YE24` | Aden | عدن | 8 | Added |
| 9 | `abyan` | `governorate` | `YE-AB` | `YE12` | Abyan | أبين | 11 | Added |
| 10 | `ad_dali` | `governorate` | `YE-DA` | `YE30` | Ad Dali' | الضالع | 9 | Added |
| 11 | `al_bayda` | `governorate` | `YE-BA` | `YE14` | Al Bayda' | البيضاء | 20 | Added |
| 12 | `al_jawf` | `governorate` | `YE-JA` | `YE16` | Al Jawf | الجوف | 12 | Added |
| 13 | `al_mahrah` | `governorate` | `YE-MR` | `YE28` | Al Mahrah | المهرة | 9 | Added |
| 14 | `al_mahwit` | `governorate` | `YE-MW` | `YE27` | Al Mahwit | المحويت | 9 | Added |
| 15 | `amran` | `governorate` | `YE-AM` | `YE29` | Amran | عمران | 20 | Added |
| 16 | `hadramawt` | `governorate` | `YE-HD` | `YE19` | Hadramawt | حضرموت | 28 | Added |
| 17 | `hajjah` | `governorate` | `YE-HJ` | `YE17` | Hajjah | حجة | 31 | Added |
| 18 | `marib` | `governorate` | `YE-MA` | `YE26` | Ma'rib | مأرب | 14 | Added |
| 19 | `raymah` | `governorate` | `YE-RA` | `YE31` | Raymah | ريمة | 6 | Added |
| 20 | `sadah` | `governorate` | `YE-SD` | `YE22` | Sa'dah | صعدة | 15 | Added |
| 21 | `shabwah` | `governorate` | `YE-SH` | `YE21` | Shabwah | شبوة | 17 | Added |
| 22 | `socotra` | `governorate` | `YE-SU` | `YE32` | Socotra Archipelago | أرخبيل سقطرى | 2 | Added |
| | | **21 Govs + 1 Capital** | **22 ISO** | **22 P-Codes** | | **Total** | **333** | |

---

## 3. Records Added, Reused & Duplicates Resolved

- **First-Level Units (`governorates` table):**
  - **Reused (6):** Existing IDs `1–6` (`sanaa`, `ibb`, `dhamar`, `taiz`, `hodeidah`, `lahj`) were reused in place and enriched with `admin_type = 'governorate'`, `iso_code`, and `pcode`.
  - **Added (16):** `amanat_al_asimah` (`admin_type = 'capital_municipality'`, `YE-SA`, `YE13`, ID `7`) plus the 15 missing governorates (`aden`, `abyan`, `ad_dali`, `al_bayda`, `al_jawf`, `al_mahrah`, `al_mahwit`, `amran`, `hadramawt`, `hajjah`, `marib`, `raymah`, `sadah`, `shabwah`, `socotra`).
- **Second-Level Districts (`districts` table):**
  - **Reused (112):** All 112 existing official districts across the initial 6 governorates were matched 1-to-1 and reused in place with their original `district_id` primary keys preserved, adding their official `pcode` (`YE1101`–`YE2515`).
  - **Spelling Variant Reconciled (1):** Existing `district_id = 111` (`al_madaribah_wa_al_arah`, `مديرية المضاربة والعارة` / `Al Madaribah Wa Al Arah District`) was explicitly mapped to `YE2513` (`المضاربة و العاره` / `Al Madaribah Wa Al Aarah`) instead of creating a duplicate.
  - **Added (221):** All remaining official districts across Amanat Al-Asimah (10) and the 15 newly added governorates (211).
  - **Duplicates Created:** `0` (verified across two consecutive runs of `YemenGeographicDataSeeder`).

---

## 4. Existing Farm References Preserved

- Active database `farms` count prior to import: `0`.
- On a disposable copy (`scratch/yemen_geo_audit/disposable_yemen_geo.sqlite`), we inserted 2 pre-existing farms (`Manakhah Farm` referencing `governorate_id = 1, district_id = 1` and `Legacy Haraz Farm` referencing `governorate_id = 1, district_id = 2`) prior to running the migration and double-seeding `YemenGeographicDataSeeder`:
  - Both farms retained their exact `farm_id`, `governorate_id`, and `district_id` with **zero FK violations** and **zero silent district reassignments**.
  - Rollback (`php artisan migrate:rollback --step=1 --force`) completed cleanly (`130.57ms DONE`, `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0`, both farms intact).

---

## 5. Schema, Seeder, API & Flutter Changes

- **Migration:** `agritech_backend/database/migrations/2026_12_15_000002_add_official_geo_metadata_to_governorates_and_districts.php` (adds `admin_type`, `iso_code`, `pcode` on `governorates` and `pcode`, `is_official` on `districts` with unique/lookup indexes; cleanly reversible).
- **Verified Canonical Dataset:** `agritech_backend/database/data/yemen_admin_divisions.json` (source-cited, 22 Admin-1 + 333 Admin-2 records).
- **Idempotent Importer:** `agritech_backend/database/seeders/YemenGeographicDataSeeder.php` (also called by `ReferenceDataSeeder.php`; crop tables left untouched).
- **Laravel Models & API:** Updated `Governorate.php`, `District.php`, and `ReferenceDataController.php` to serialize `admin_type`, `iso_code`, `pcode`, `is_official` and support `GET /api/v1/governorates?admin_type=governorate|capital_municipality`. Updated and mirrored `AgriTech_API_v2.0.0.yaml`.
- **Flutter:** Updated `GovernorateRef` & `DistrictRef` in `AgriTech/lib/models/reference_data_models.dart` to parse/cache `adminType`, `isoCode`, `pcode` (`isCapitalMunicipality` getter), keeping existing selectors (`MyFarmsPage`, `MyAccountPage`) and SQLite `reference_cache` strictly parent-scoped and duplicate-free.

---

## 6. Reconciled & Unresolved Discrepancies (Transparent Disclosure)

1. **`open-admin-data` 335 vs. PCGN 333 Districts (Reconciled — 2 Non-Official Outskirts Polygons Excluded):**
   - `open-admin-data/yemen-administrative-divisions` (`data/all-district.json`) contains **335** entries because UN OCHA COD-AB includes **2 peri-urban statistical outskirts polygons** under `YE13` (Sana'a City):
     - `YE1319`: `Sana'a City Outskirts - Hamdan` (`ضواحي الامانة همدان`)
     - `YE1324`: `Sana'a City Outskirts -Sanhan wa Bani Bahlul` (`ضواحي الامانة سنحان وبني بهلول`)
   - PCGN Yemen Toponymic Factfile (pages 12 & 26) confirms Amanat Al-Asimah has **10 official administrative districts** (`YE1301`–`YE1310`), while Hamdan (`YE2301`) and Sanhan wa Bani Bahlul (`YE2304`) are districts of Sana'a Governorate (`YE23`). Excluding `YE1319` and `YE1324` reconciles both sources to **exactly 333 official districts**.
2. **PCGN Page 10 Summary Text vs. Appendix Table for Hadramawt (Reconciled):**
   - PCGN page 10 states `"Consists of 30 districts"` for Hadramawt (a pre-2013 carry-over prior to Socotra's 2 districts splitting into Socotra Archipelago Governorate `YE-SU`), whereas PCGN Appendix pages 20–21 list the exact **28 districts** of Hadramawt + **2 districts** of Socotra = 30, matching `open-admin-data` (`YE19` = 28, `YE32` = 2) 100%.
3. **Preserved Pre-Existing Legacy Row `district_id = 2` (`haraz`, `مديرية حراز`) in Active DB (Flagged for Manual Review if Ever Referenced):**
   - Pre-existing AgriTech row `district_id = 2` (`code = 'haraz'`) under Sana'a is a coffee-growing mountain region (geographically centered in Manakhah `YE2316` & Sa'fan `YE2315`), NOT an official CSO/PCGN Admin-2 district.
   - To respect *"Do not delete existing records"* and *"Do not silently reassign a farm"*, `district_id = 2` was **preserved in the table** with `is_official = 0, is_active = 0, pcode = NULL`. Public endpoints (`/reference-data`, `/governorates/{id}/districts`) filter `is_active = 1` and therefore return **exactly 333 official districts**, while any legacy farm referencing `district_id = 2` remains valid without FK errors.
4. **Arabic Orthography Variants in `open-admin-data`:**
   - Several newly added districts imported from `open-admin-data` retain UN OCHA's Arabic spelling conventions (such as terminal `ه` instead of `ة` Ta Marbutah, e.g. `المغلاف`/`الخوخه`), noted in PCGN pages 4 & 15 as common across Yemeni geographic datasets. All 22 Admin-1 units and all 10 Amanat Al-Asimah districts were normalized to full PCGN Arabic orthography.

---

## 7. Automated Test & Verification Results

| Check | Command | Result | Details |
|---|---|---|---|
| **Active SQLite Completeness Audit** | `validate_active_db.php` | **PASS** | `21` governorates, `1` Amanat Al-Asimah (`22` Admin-1), `333` active official districts, `0` orphans, `0` duplicates, `PRAGMA integrity_check = ok`, `PRAGMA foreign_key_check = 0` |
| **Laravel Migration Status** | `php artisan migrate:status` | **PASS** | All **37/37 migrations `[Ran]`** (Batch 6: `2026_12_15_000002_add_official_geo_metadata_to_governorates_and_districts`) |
| **Laravel PHPUnit Suite** | `php artisan test` | **PASS** | **64 passed, 0 failed (801 assertions, 8.04s)** — verifies 21 governorates + 1 Amanat Al-Asimah (`YE-SA`/`YE13`) + 333 exact districts across all 22 units, idempotency, `?admin_type=` filtering, and Amanat Al-Asimah vs. Sana'a cross-unit isolation |
| **Flutter Static Analysis** | `flutter analyze` | **PASS** | **0 issues found (2.5s)** |
| **Flutter Unit & Widget Tests** | `flutter test --reporter compact` | **PASS** | **37 passed, 0 failed** — verifies `GovernorateRef.isCapitalMunicipality`, `isoCode`/`pcode` parsing, parent-scoped district filtering, and duplicate-free offline reference-cache refresh |
