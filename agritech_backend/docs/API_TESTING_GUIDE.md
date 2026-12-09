# AgriTech REST API Testing & Local Setup Guide

## 1. Local Startup Instructions (Windows PowerShell)

1. Start the Laravel API server from the project root (`c:\Users\PC\StudioProjects\agritech_backend`):
   ```powershell
   php artisan serve --host=127.0.0.1 --port=8000
   ```
2. Run the Laravel scheduler (triggers `orders:expire` every 5 minutes) in a second terminal:
   ```powershell
   php artisan schedule:work
   ```
   To trigger reservation expiration manually at any time:
   ```powershell
   php artisan orders:expire
   ```
3. Run the queue worker (for queued FCM push dispatch jobs) in a third terminal:
   ```powershell
   php artisan queue:work
   ```

## 2. Postman Setup

1. Import `docs/postman/AgriTech_API_v2.0.0.postman_collection.json`.
2. Import `docs/postman/AgriTech_Local.postman_environment.json` and select **AgriTech Local**.
3. Log in via **1. Authentication → Login by Email & Password** (`POST /api/v1/auth/login` accepts `email` and `password` only; emails are normalized lowercase) for Admin, Farmer, and Buyer accounts and paste the returned Sanctum bearer tokens into `admin_token`, `farmer_token`, and `buyer_token`.
4. For Buyer Social Sign-In (Google or Facebook via Firebase Auth), call **1. Authentication → Social Sign-In** (`POST /api/v1/auth/social`) with `{ "provider": "google" | "facebook", "id_token": "<firebase-id-token>" }` (or the legacy Google alias `POST /api/v1/auth/google` with `{ "id_token": "<firebase-google-id-token>" }`). Requires `FIREBASE_PROJECT_ID` configured in `.env`. Both providers verify the token server-side (`google.com` / `facebook.com`), require a verified email, and are restricted to `buyer` accounts. New social buyers are created with `phone = NULL` and `password_hash = NULL`; when they check out via `POST /api/v1/reservation-orders`, a valid unique `phone` must be provided and is saved atomically to `users.phone`.
5. For IoT testing, run **3. IoT → Admin Register ESP32 Board** and **Admin Issue Board Key**, then save the returned `plain_key` into `device_key`.

## 3. Scaling Conventions
- **Quantities** (`available_quantity`, `quantity`, `requested_quantity`): `INTEGER` scaled ×1,000 (e.g., `1.500 kg` = `1500`).
- **Monetary amounts** (`price`, `unit_price`, `total_price`): `INTEGER` minor units ×100 (e.g., `$15.00 USD` = `1500`; `2,500.00 YER` = `250000`).
- **Exchange rate** (`usd_to_yer_exchange_rate`): `INTEGER` scaled ×10,000 (e.g., `250.0000 YER/USD` = `2500000`).
- **Currencies**: Strictly `USD` and `YER` only. Display conversion is automatic; mixed original currencies in the same cart are rejected (`422`).

## 4. Server-Side Firebase Configuration (Production / Staging)

Firebase credentials live **strictly on the Laravel server** — never ship the service-account JSON to Flutter or React.

1. Download your Firebase service-account JSON key from Firebase Console → Project Settings → Service Accounts and store it outside the public web root (e.g., `storage/app/private/firebase-service-account.json`, gitignored).
2. Configure `.env`:
   ```dotenv
   FIREBASE_PROJECT_ID=your-firebase-project-id
   FIREBASE_CREDENTIALS=C:\Users\PC\StudioProjects\agritech_backend\storage\app\private\firebase-service-account.json
   FIREBASE_STORAGE_BUCKET=your-firebase-project-id.appspot.com
   FIREBASE_DATABASE_URL=https://your-firebase-project-id-default-rtdb.firebaseio.com
   FIREBASE_TIMEOUT_SECONDS=10
   FIREBASE_RETRY_TIMES=3
   FIREBASE_RETRY_SLEEP_MS=200
   ```
3. **Architecture Boundaries**:
   - **Firebase Storage**: Public product images (`products/{product_id}/{filename}`) and private diagnosis images (`diagnoses/{farm_id}/{filename}`).
   - **Firebase Realtime Database**: Live latest sensor readings (`devices/{device_id}/sensors/{sensor_id}/latest`) and ESP32 online/offline presence (`devices/{device_id}/status`) only — SQLite `sensor_readings` remains the sole source of truth for historical telemetry.
   - **Firebase Cloud Messaging (FCM)**: Push notification delivery across `android`, `ios`, and `web` via `user_device_tokens` — SQLite `notifications` remains the authoritative inbox. Permanently invalid FCM tokens are automatically deleted on failure.
   - When `FIREBASE_CREDENTIALS` is unset, live adapters throw `FirebaseNotConfiguredException` (never fabricating success) and `SendFcmNotificationJob` logs a warning cleanly while preserving the SQLite notification record.
