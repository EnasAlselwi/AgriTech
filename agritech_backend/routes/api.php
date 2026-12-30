<?php

use App\Http\Controllers\Api\AdminDirectoryController;
use App\Http\Controllers\Api\AdminReportController;
use App\Http\Controllers\Api\AgriculturalReferenceController;
use App\Http\Controllers\Api\AgriculturalReferenceDataController;
use App\Http\Controllers\Api\AgriculturalRuleController;
use App\Http\Controllers\Api\SoilCalibrationController;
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
use App\Http\Controllers\Api\ReservationOrderController;
use App\Http\Controllers\Api\SensorController;
use App\Http\Controllers\Api\SensorReadingController;
use App\Http\Controllers\Api\SettingController;
use App\Http\Controllers\Api\SupportTicketController;
use App\Http\Controllers\Api\TreatmentController;
use App\Http\Middleware\EnsureAccountIsActive;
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
    Route::post('/auth/forgot-password', [AuthController::class, 'forgotPassword']);
    Route::post('/auth/reset-password', [AuthController::class, 'resetPassword']);
    Route::get('/auth/email/verify-link/{user}/{hash}', [AuthController::class, 'verifyEmailLink'])
        ->middleware('signed')
        ->name('auth.email.verify-link');

    // Public Catalog, Rules, Diseases & Exchange Rate Display
    Route::get('/sensor-types', [SensorController::class, 'sensorTypes']);
    Route::get('/settings/exchange-rate', [ExchangeRateController::class, 'show']);
    Route::get('/agricultural-rules', [AgriculturalRuleController::class, 'index']);
    Route::get('/agricultural-reference-data', [AgriculturalReferenceDataController::class, 'index']);
    Route::get('/diseases', [DiseaseController::class, 'index']);
    Route::get('/diseases/{disease}', [DiseaseController::class, 'show']);
    Route::get('/products', [ProductController::class, 'indexPublic']);
    Route::get('/products/{product}', [ProductController::class, 'showPublic']);
    Route::get('/products/{product}/reviews', [ProductReviewController::class, 'index']);

    // ESP32 Board-Authenticated IoT Ingestion (X-Device-Key)
    Route::get('/device/config', [SensorReadingController::class, 'deviceConfig']);
    Route::post('/device/heartbeat', [SensorReadingController::class, 'heartbeat']);
    Route::post('/device/readings', [SensorReadingController::class, 'ingest']);
    Route::post('/sensor-readings/batch', [SensorReadingController::class, 'batch']);

    // Sanctum-Authenticated Routes
    Route::middleware('auth:sanctum')->group(function (): void {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::post('/auth/logout-all', [AuthController::class, 'logoutAll']);
        Route::post('/auth/email/verification-notification', [AuthController::class, 'sendVerificationCode']);
        Route::post('/auth/email/verify', [AuthController::class, 'verifyEmailCode']);

        Route::middleware(EnsureAccountIsActive::class)->group(function (): void {
            // 1. Auth & User Profile
            Route::get('/auth/me', [AuthController::class, 'me']);
            Route::match(['patch', 'post'], '/users/me', [AuthController::class, 'updateMe']);
            Route::patch('/users/me/password', [AuthController::class, 'changePassword']);
            Route::patch('/users/me/preferences', [AuthController::class, 'updatePreferences']);
            Route::delete('/users/me', [AuthController::class, 'deleteMe']);

        // 2. Farmer / Buyer Profiles, Farms & Fields
        Route::get('/farmers/me', [ProfileController::class, 'showFarmer']);
        Route::match(['patch', 'post'], '/farmers/me', [ProfileController::class, 'updateFarmer']);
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
        Route::get('/devices', [Esp32DeviceController::class, 'farmerIndex']);
        Route::post('/devices', [Esp32DeviceController::class, 'storeOwned']);
        Route::get('/devices/{device}', [Esp32DeviceController::class, 'showOwned']);
        Route::patch('/devices/{device}', [Esp32DeviceController::class, 'updateOwned']);
        Route::get('/devices/{device}/status', [Esp32DeviceController::class, 'status']);
        Route::post('/devices/{device}/provision-key', [Esp32DeviceController::class, 'provisionKey']);

        Route::get('/sensors', [SensorController::class, 'indexAll']);
        Route::get('/sensors/readings/export', [SensorReadingController::class, 'exportCsv']);
        Route::get('/fields/{field}/sensors', [SensorController::class, 'index']);
        Route::post('/fields/{field}/sensors', [SensorController::class, 'store']);
        Route::get('/sensors/{sensor}', [SensorController::class, 'show']);
        Route::patch('/sensors/{sensor}', [SensorController::class, 'update']);
        Route::delete('/sensors/{sensor}', [SensorController::class, 'destroy']);
        Route::get('/sensors/{sensor}/readings', [SensorReadingController::class, 'index']);
        Route::get('/sensors/{sensor}/readings/latest', [SensorReadingController::class, 'latestBySensor']);
        Route::get('/sensors/{sensor}/readings/summary', [SensorReadingController::class, 'summary']);
        Route::get('/fields/{field}/readings/latest', [SensorReadingController::class, 'latestByField']);
        Route::get('/farms/{farm}/readings/latest', [SensorReadingController::class, 'latestByFarm']);

        // 4. Agricultural Intelligence (Recommendations, Soil Profiles, Calibrations & Diagnosis History)
        Route::get('/farms/{farm}/soil-profiles', [SoilCalibrationController::class, 'soilProfiles']);
        Route::get('/sensors/{sensor}/calibrations', [SoilCalibrationController::class, 'sensorCalibrations']);
        Route::get('/sensor-readings/{reading}/recommendations', [RecommendationController::class, 'indexByReading']);
        Route::get('/farms/{farm}/recommendations', [RecommendationController::class, 'indexByFarm']);
        Route::patch('/recommendations/{recommendation}/complete', [RecommendationController::class, 'complete']);
        Route::get('/diagnoses', [DiagnosisController::class, 'index']);
        Route::post('/diagnoses', [DiagnosisController::class, 'store']);
        Route::get('/diagnoses/{caseLog}', [DiagnosisController::class, 'show']);
        Route::delete('/diagnoses/{caseLog}', [DiagnosisController::class, 'destroy']);

        // 5. AgriMarket Farmer Products & Images
        Route::get('/farmer/products', [ProductController::class, 'indexFarmer']);
        Route::post('/products', [ProductController::class, 'store']);
        Route::patch('/products/{product}', [ProductController::class, 'update']);
        Route::delete('/products/{product}', [ProductController::class, 'destroy']);
        Route::post('/products/{product}/images', [ProductImageController::class, 'store']);
        Route::patch('/products/{product}/images/{image}', [ProductImageController::class, 'setPrimary']);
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
        Route::post('/reservation-orders/{order}/cancel', [ReservationOrderController::class, 'cancelOrder']);
        Route::post('/reservation-orders/from-cart', [ReservationOrderController::class, 'createFromCart']);
        Route::get('/farmer/order-details', [ReservationOrderController::class, 'farmerOrderDetails']);
        Route::patch('/order-details/{orderDetail}/status', [ReservationOrderController::class, 'transitionItemStatus']);

        Route::post('/products/{product}/reviews', [ProductReviewController::class, 'store']);
        Route::delete('/products/{product}/reviews/{review}', [ProductReviewController::class, 'destroy']);

        // 7. Shared Features (Support Tickets, Notifications, FCM Tokens)
        Route::get('/support-tickets', [SupportTicketController::class, 'index']);
        Route::post('/support-tickets', [SupportTicketController::class, 'store']);
        Route::get('/support-tickets/{ticket}', [SupportTicketController::class, 'show']);
        Route::post('/support-tickets/{ticket}/replies', [SupportTicketController::class, 'storeReply']);
        Route::post('/support-tickets/{ticket}/attachments', [SupportTicketController::class, 'storeAttachment']);
        Route::get('/support-tickets/{ticket}/attachments/{attachment}', [SupportTicketController::class, 'downloadAttachment']);

        Route::get('/support/tickets', [SupportTicketController::class, 'index']);
        Route::post('/support/tickets', [SupportTicketController::class, 'store']);
        Route::get('/support/tickets/{ticket}', [SupportTicketController::class, 'show']);
        Route::post('/support/tickets/{ticket}/replies', [SupportTicketController::class, 'storeReply']);
        Route::post('/support/tickets/{ticket}/attachments', [SupportTicketController::class, 'storeAttachment']);
        Route::get('/support/tickets/{ticket}/attachments/{attachment}', [SupportTicketController::class, 'downloadAttachment']);

        Route::get('/notifications', [NotificationController::class, 'index']);
        Route::get('/notifications/unread-count', [NotificationController::class, 'unreadCount']);
        Route::patch('/notifications/read-all', [NotificationController::class, 'markAllRead']);
        Route::patch('/notifications/{notification}/read', [NotificationController::class, 'markRead']);
        Route::delete('/notifications/{notification}', [NotificationController::class, 'destroy']);

        Route::post('/device-tokens', [DeviceTokenController::class, 'store']);
        Route::delete('/device-tokens', [DeviceTokenController::class, 'deactivate']);

        // Admin Routes (server-side Gate::authorize('admin') + route middleware)
        Route::prefix('admin')->middleware('can:admin')->group(function (): void {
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

            Route::post('/farms/{farm}/soil-profiles', [SoilCalibrationController::class, 'storeSoilProfile']);
            Route::patch('/soil-profiles/{soilProfile}/review', [SoilCalibrationController::class, 'reviewSoilProfile']);
            Route::post('/sensors/{sensor}/calibrations', [SoilCalibrationController::class, 'storeCalibration']);
            Route::patch('/calibrations/{calibration}/review', [SoilCalibrationController::class, 'reviewCalibration']);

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
            Route::get('/support-tickets/{ticket}', [SupportTicketController::class, 'adminShow']);
            Route::post('/support-tickets/{ticket}/replies', [SupportTicketController::class, 'storeReply']);
            Route::patch('/support-tickets/{ticket}/status', [SupportTicketController::class, 'updateStatus']);
            Route::patch('/support-tickets/{ticket}/assign', [SupportTicketController::class, 'assign']);

            Route::get('/support/staff', [SupportTicketController::class, 'adminStaff']);
            Route::get('/support/tickets', [SupportTicketController::class, 'adminIndex']);
            Route::get('/support/tickets/{ticket}', [SupportTicketController::class, 'adminShow']);
            Route::post('/support/tickets/{ticket}/replies', [SupportTicketController::class, 'storeReply']);
            Route::patch('/support/tickets/{ticket}/status', [SupportTicketController::class, 'updateStatus']);
            Route::patch('/support/tickets/{ticket}/assign', [SupportTicketController::class, 'assign']);

            Route::get('/settings', [SettingController::class, 'index']);
            Route::put('/settings', [SettingController::class, 'update']);
            Route::put('/settings/exchange-rate', [ExchangeRateController::class, 'update']);
        });
        });
    });
});
