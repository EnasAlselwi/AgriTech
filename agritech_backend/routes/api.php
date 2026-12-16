<?php

use App\Http\Controllers\Api\AdminDirectoryController;
use App\Http\Controllers\Api\AdminReportController;
use App\Http\Controllers\Api\AgriculturalReferenceController;
use App\Http\Controllers\Api\AgriculturalRuleController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CartController;
use App\Http\Controllers\Api\DeviceTokenController;
use App\Http\Controllers\Api\DiagnosisController;
use App\Http\Controllers\Api\DiseaseController;
use App\Http\Controllers\Api\Esp32DeviceController;
use App\Http\Controllers\Api\ExchangeRateController;
use App\Http\Controllers\Api\FarmController;
use App\Http\Controllers\Api\FieldController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\ProductController;
use App\Http\Controllers\Api\ProductImageController;
use App\Http\Controllers\Api\ProductReviewController;
use App\Http\Controllers\Api\ProfileController;
use App\Http\Controllers\Api\RecommendationController;
use App\Http\Controllers\Api\ReferenceDataController;
use App\Http\Controllers\Api\ReservationOrderController;
use App\Http\Controllers\Api\SensorController;
use App\Http\Controllers\Api\SensorReadingController;
use App\Http\Controllers\Api\SettingController;
use App\Http\Controllers\Api\SupportTicketController;
use App\Http\Controllers\Api\TreatmentController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

Route::get('/user', function (Request $request) {
    return $request->user();
})->middleware('auth:sanctum');

Route::prefix('v1')->group(function (): void {
    // Public Authentication
    Route::post('/auth/register', [AuthController::class, 'register']);
    Route::post('/auth/login', [AuthController::class, 'login']);
    Route::post('/auth/social', [AuthController::class, 'social']);
    Route::post('/auth/google', [AuthController::class, 'google']);

    // Public Catalog, Reference Data, Rules, Diseases & Exchange Rate Display
    Route::get('/reference-data', [ReferenceDataController::class, 'index']);
    Route::get('/governorates', [ReferenceDataController::class, 'governorates']);
    Route::get('/governorates/{governorate}', [ReferenceDataController::class, 'showGovernorate']);
    Route::get('/governorates/{governorate}/districts', [ReferenceDataController::class, 'districtsByGovernorate']);
    Route::get('/districts/{district}', [ReferenceDataController::class, 'showDistrict']);
    Route::get('/crop-categories', [ReferenceDataController::class, 'cropCategories']);
    Route::get('/crop-categories/{category}', [ReferenceDataController::class, 'showCropCategory']);
    Route::get('/crop-categories/{category}/crops', [ReferenceDataController::class, 'cropsByCategory']);
    Route::get('/crops', [ReferenceDataController::class, 'crops']);
    Route::get('/crops/{crop}', [ReferenceDataController::class, 'showCrop']);
    Route::get('/crops/{crop}/varieties', [ReferenceDataController::class, 'varietiesByCrop']);
    Route::get('/crop-varieties/{variety}', [ReferenceDataController::class, 'showCropVariety']);
    Route::get('/sensor-types', [SensorController::class, 'sensorTypes']);
    Route::get('/settings/exchange-rate', [ExchangeRateController::class, 'show']);
    Route::get('/agricultural-rules', [AgriculturalRuleController::class, 'index']);
    Route::get('/diseases', [DiseaseController::class, 'index']);
    Route::get('/diseases/{disease}', [DiseaseController::class, 'show']);
    Route::get('/products', [ProductController::class, 'indexPublic']);
    Route::get('/products/{product}', [ProductController::class, 'showPublic']);
    Route::get('/products/{product}/reviews', [ProductReviewController::class, 'index']);

    // ESP32 Board-Authenticated IoT Ingestion (X-Device-Key)
    Route::post('/device/readings', [SensorReadingController::class, 'ingest']);
    Route::post('/sensor-readings/batch', [SensorReadingController::class, 'batch']);

    // Sanctum-Authenticated Routes
    Route::middleware('auth:sanctum')->group(function (): void {
        // 1. Auth & User Profile
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/auth/me', [AuthController::class, 'me']);
        Route::patch('/users/me', [AuthController::class, 'updateMe']);

        // 2. Farmer / Buyer Profiles, Farms & Fields
        Route::get('/farmers/me', [ProfileController::class, 'showFarmer']);
        Route::patch('/farmers/me', [ProfileController::class, 'updateFarmer']);
        Route::get('/buyers/me', [ProfileController::class, 'showBuyer']);
        Route::patch('/buyers/me', [ProfileController::class, 'updateBuyer']);

        Route::get('/farms', [FarmController::class, 'index']);
        Route::post('/farms', [FarmController::class, 'store']);
        Route::get('/farms/{farm}', [FarmController::class, 'show']);
        Route::patch('/farms/{farm}', [FarmController::class, 'update']);
        Route::delete('/farms/{farm}', [FarmController::class, 'destroy']);

        Route::get('/farms/{farm}/fields', [FieldController::class, 'index']);
        Route::post('/farms/{farm}/fields', [FieldController::class, 'store']);
        Route::get('/fields/{field}', [FieldController::class, 'show']);
        Route::patch('/fields/{field}', [FieldController::class, 'update']);
        Route::delete('/fields/{field}', [FieldController::class, 'destroy']);

        // 3. IoT ESP32 Devices, Sensors & Readings History
        Route::get('/devices', [Esp32DeviceController::class, 'indexOwned']);
        Route::post('/devices', [Esp32DeviceController::class, 'storeOwned']);
        Route::get('/devices/{device}', [Esp32DeviceController::class, 'showOwned']);
        Route::patch('/devices/{device}', [Esp32DeviceController::class, 'updateOwned']);
        Route::get('/devices/{device}/status', [Esp32DeviceController::class, 'status']);

        Route::get('/sensors', [SensorController::class, 'indexAll']);
        Route::get('/fields/{field}/sensors', [SensorController::class, 'index']);
        Route::post('/fields/{field}/sensors', [SensorController::class, 'store']);
        Route::get('/sensors/{sensor}', [SensorController::class, 'show']);
        Route::patch('/sensors/{sensor}', [SensorController::class, 'update']);
        Route::delete('/sensors/{sensor}', [SensorController::class, 'destroy']);
        Route::get('/sensors/{sensor}/readings', [SensorReadingController::class, 'index']);
        Route::get('/sensors/{sensor}/readings/latest', [SensorReadingController::class, 'latestBySensor']);
        Route::get('/fields/{field}/readings/latest', [SensorReadingController::class, 'latestByField']);
        Route::get('/farms/{farm}/readings/latest', [SensorReadingController::class, 'latestByFarm']);

        // 4. Agricultural Intelligence (Recommendations & Diagnosis History)
        Route::get('/farms/{farm}/recommendations', [RecommendationController::class, 'indexByFarm']);
        Route::get('/diagnoses', [DiagnosisController::class, 'index']);
        Route::post('/diagnoses', [DiagnosisController::class, 'store']);
        Route::get('/diagnoses/{caseLog}', [DiagnosisController::class, 'show']);
        Route::get('/diagnoses/{caseLog}/image', [DiagnosisController::class, 'image']);
        Route::delete('/diagnoses/{caseLog}', [DiagnosisController::class, 'destroy']);

        // 5. AgriMarket Farmer Products & Images
        Route::get('/farmer/products', [ProductController::class, 'indexFarmer']);
        Route::post('/products', [ProductController::class, 'store']);
        Route::patch('/products/{product}', [ProductController::class, 'update']);
        Route::delete('/products/{product}', [ProductController::class, 'destroy']);
        Route::post('/products/{product}/images', [ProductImageController::class, 'store']);
        Route::delete('/products/{product}/images/{image}', [ProductImageController::class, 'destroy']);

        // 6. Buyer Cart, Reservation Orders, Item Status & Reviews
        Route::get('/cart', [CartController::class, 'show']);
        Route::post('/cart/items', [CartController::class, 'addItem']);
        Route::patch('/cart/items/{cartItem}', [CartController::class, 'updateItem']);
        Route::delete('/cart/items/{cartItem}', [CartController::class, 'removeItem']);
        Route::delete('/cart/items', [CartController::class, 'clear']);

        Route::get('/reservation-orders', [ReservationOrderController::class, 'index']);
        Route::post('/reservation-orders', [ReservationOrderController::class, 'createFromCart']);
        Route::get('/reservation-orders/{order}', [ReservationOrderController::class, 'show']);
        Route::post('/reservation-orders/from-cart', [ReservationOrderController::class, 'createFromCart']);
        Route::get('/farmer/order-details', [ReservationOrderController::class, 'farmerOrderDetails']);
        Route::patch('/order-details/{orderDetail}/status', [ReservationOrderController::class, 'transitionItemStatus']);

        Route::post('/products/{product}/reviews', [ProductReviewController::class, 'store']);
        Route::delete('/products/{product}/reviews/{review}', [ProductReviewController::class, 'destroy']);

        // 7. Shared Features (Support Tickets, Notifications, FCM Tokens)
        Route::get('/support-tickets', [SupportTicketController::class, 'index']);
        Route::post('/support-tickets', [SupportTicketController::class, 'store']);
        Route::get('/support-tickets/{ticket}', [SupportTicketController::class, 'show']);

        Route::get('/notifications', [NotificationController::class, 'index']);
        Route::patch('/notifications/{notification}/read', [NotificationController::class, 'markRead']);

        Route::post('/device-tokens', [DeviceTokenController::class, 'store']);
        Route::delete('/device-tokens', [DeviceTokenController::class, 'deactivate']);

        // Admin Routes (server-side Gate::authorize('admin') enforced in controllers)
        Route::prefix('admin')->group(function (): void {
            Route::get('/dashboard/summary', [AdminReportController::class, 'dashboardSummary']);
            Route::get('/users', [AdminDirectoryController::class, 'users']);
            Route::get('/users/{user}', [AdminDirectoryController::class, 'showUser']);
            Route::patch('/users/{user}/status', [AdminDirectoryController::class, 'updateUserStatus']);
            Route::get('/farmers', [AdminDirectoryController::class, 'farmers']);
            Route::get('/farmers/{farmer}', [AdminDirectoryController::class, 'showFarmer']);

            Route::get('/reports/overview', [AdminReportController::class, 'overview']);
            Route::get('/reports/products', [AdminReportController::class, 'products']);
            Route::get('/reports/diagnoses', [AdminReportController::class, 'diagnoses']);
            Route::get('/reports/devices', [AdminReportController::class, 'devices']);

            Route::get('/devices', [Esp32DeviceController::class, 'index']);
            Route::post('/devices', [Esp32DeviceController::class, 'store']);
            Route::patch('/devices/{device}', [Esp32DeviceController::class, 'update']);
            Route::post('/devices/{device}/keys', [Esp32DeviceController::class, 'issueKey']);
            Route::post('/devices/{device}/keys/rotate', [Esp32DeviceController::class, 'rotateKey']);
            Route::delete('/device-keys/{deviceKey}', [Esp32DeviceController::class, 'revokeKey']);

            Route::post('/agricultural-rules', [AgriculturalRuleController::class, 'store']);
            Route::patch('/agricultural-rules/{rule}', [AgriculturalRuleController::class, 'update']);
            Route::delete('/agricultural-rules/{rule}', [AgriculturalRuleController::class, 'destroy']);

            Route::get('/references', [AgriculturalReferenceController::class, 'index']);
            Route::post('/references', [AgriculturalReferenceController::class, 'store']);
            Route::patch('/references/{reference}', [AgriculturalReferenceController::class, 'update']);
            Route::delete('/references/{reference}', [AgriculturalReferenceController::class, 'destroy']);

            Route::post('/diseases', [DiseaseController::class, 'store']);
            Route::patch('/diseases/{disease}', [DiseaseController::class, 'update']);
            Route::delete('/diseases/{disease}', [DiseaseController::class, 'destroy']);

            Route::get('/treatments', [TreatmentController::class, 'index']);
            Route::post('/treatments', [TreatmentController::class, 'store']);
            Route::patch('/treatments/{treatment}', [TreatmentController::class, 'update']);
            Route::delete('/treatments/{treatment}', [TreatmentController::class, 'destroy']);

            Route::get('/products', [ProductController::class, 'indexAdmin']);
            Route::patch('/products/{product}/moderation', [ProductController::class, 'moderate']);
            Route::patch('/diagnoses/{caseLog}/verify', [DiagnosisController::class, 'verify']);

            Route::get('/support-tickets', [SupportTicketController::class, 'adminIndex']);
            Route::patch('/support-tickets/{ticket}/status', [SupportTicketController::class, 'updateStatus']);

            Route::get('/settings', [SettingController::class, 'index']);
            Route::put('/settings', [SettingController::class, 'update']);
            Route::put('/settings/exchange-rate', [ExchangeRateController::class, 'update']);

            // Bilingual Reference Data Admin Management
            Route::prefix('reference-data')->group(function (): void {
                Route::post('/governorates', [ReferenceDataController::class, 'storeGovernorate']);
                Route::patch('/governorates/{governorate}', [ReferenceDataController::class, 'updateGovernorate']);
                Route::delete('/governorates/{governorate}', [ReferenceDataController::class, 'destroyGovernorate']);

                Route::post('/districts', [ReferenceDataController::class, 'storeDistrict']);
                Route::patch('/districts/{district}', [ReferenceDataController::class, 'updateDistrict']);
                Route::delete('/districts/{district}', [ReferenceDataController::class, 'destroyDistrict']);

                Route::post('/crop-categories', [ReferenceDataController::class, 'storeCropCategory']);
                Route::patch('/crop-categories/{category}', [ReferenceDataController::class, 'updateCropCategory']);
                Route::delete('/crop-categories/{category}', [ReferenceDataController::class, 'destroyCropCategory']);

                Route::post('/crops', [ReferenceDataController::class, 'storeCrop']);
                Route::patch('/crops/{crop}', [ReferenceDataController::class, 'updateCrop']);
                Route::delete('/crops/{crop}', [ReferenceDataController::class, 'destroyCrop']);

                Route::post('/crop-varieties', [ReferenceDataController::class, 'storeCropVariety']);
                Route::patch('/crop-varieties/{variety}', [ReferenceDataController::class, 'updateCropVariety']);
                Route::delete('/crop-varieties/{variety}', [ReferenceDataController::class, 'destroyCropVariety']);
            });
        });
    });
});
