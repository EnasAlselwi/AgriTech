<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Profile\UpdateBuyerProfileRequest;
use App\Http\Requests\Profile\UpdateFarmerProfileRequest;
use App\Services\AvatarImageService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ProfileController extends Controller
{
    public function __construct(
        private readonly AvatarImageService $avatarImages,
    ) {}
    public function showFarmer(Request $request): JsonResponse
    {
        $user = $request->user();

        if (! $user?->isFarmer()) {
            throw new AuthorizationException('Farmer role required.');
        }

        return response()->json([
            'success' => true,
            'data' => $user->farmer()->firstOrFail(),
        ]);
    }

    public function updateFarmer(UpdateFarmerProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $farmer = $user->farmer()->firstOrFail();
        $validated = $request->validated();
        unset($validated['avatar']);

        $oldAvatarUrl = $farmer->avatar_url ?? $user->avatar_url;
        $newAvatarUrl = null;
        if ($request->hasFile('avatar')) {
            $newAvatarUrl = $this->avatarImages->storeCompressed($request->file('avatar'));
            $validated['avatar_url'] = $newAvatarUrl;
        }

        $farmer->fill($validated);
        $farmer->save();

        if ($newAvatarUrl !== null) {
            $user->avatar_url = $newAvatarUrl;
            $user->save();
            if ($oldAvatarUrl !== null && $oldAvatarUrl !== $newAvatarUrl) {
                $this->avatarImages->deleteByUrl($oldAvatarUrl);
            }
        }

        return response()->json([
            'success' => true,
            'data' => $farmer->refresh(),
        ]);
    }

    public function showBuyer(Request $request): JsonResponse
    {
        $user = $request->user();

        if (! $user?->isBuyer()) {
            throw new AuthorizationException('Buyer role required.');
        }

        return response()->json([
            'success' => true,
            'data' => $user->buyer()->firstOrFail(),
        ]);
    }

    public function updateBuyer(UpdateBuyerProfileRequest $request): JsonResponse
    {
        $buyer = $request->user()->buyer()->firstOrFail();
        $buyer->fill($request->validated());
        $buyer->save();

        return response()->json([
            'success' => true,
            'data' => $buyer->refresh(),
        ]);
    }
}
