<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Server-Side Firebase Configuration (NEVER expose to Flutter or React)
    |--------------------------------------------------------------------------
    | FIREBASE_PROJECT_ID is required for server-side Firebase Authentication
    | ID token verification across supported social providers (google.com,
    | facebook.com).
    */
    'project_id' => env('FIREBASE_PROJECT_ID'),

    'credentials_path' => env('FIREBASE_CREDENTIALS'),

    'storage_bucket' => env('FIREBASE_STORAGE_BUCKET'),

    'database_url' => env('FIREBASE_DATABASE_URL'),

    'http' => [
        'timeout_seconds' => (int) env('FIREBASE_TIMEOUT_SECONDS', 10),
        'retry_times' => (int) env('FIREBASE_RETRY_TIMES', 3),
        'retry_sleep_ms' => (int) env('FIREBASE_RETRY_SLEEP_MS', 200),
    ],

    // Cooldown in minutes to prevent duplicate sensor alert push notifications for the same sensor.
    'sensor_alert_cooldown_minutes' => (int) env('SENSOR_ALERT_COOLDOWN_MINUTES', 30),
];
