<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Shared\DeactivateDeviceTokenRequest;
use App\Http\Requests\Shared\StoreDeviceTokenRequest;
use App\Models\UserDeviceToken;
use Illuminate\Http\JsonResponse;

class DeviceTokenController extends Controller
{
    public function store(StoreDeviceTokenRequest $request): JsonResponse
    {
        $data = $request->validated();

        // Upsert by fcm_token so shared devices cleanly reassign ownership to the active logged-in user
        $token = UserDeviceToken::query()->updateOrCreate(
            ['fcm_token' => $data['fcm_token']],
            [
                'user_id' => $request->user()->user_id,
                'platform' => $data['platform'],
                'device_name' => $data['device_name'] ?? null,
                'is_active' => true,
                'last_used_at' => now(),
            ],
        );

        return response()->json([
            'success' => true,
            'data' => $token,
        ]);
    }

    public function deactivate(DeactivateDeviceTokenRequest $request): JsonResponse
    {
        $updated = UserDeviceToken::query()
            ->where('user_id', $request->user()->user_id)
            ->where('fcm_token', $request->validated('fcm_token'))
            ->update([
                'is_active' => false,
                'updated_at' => now(),
            ]);

        return response()->json([
            'success' => true,
            'deactivated' => $updated > 0,
        ]);
    }
}
