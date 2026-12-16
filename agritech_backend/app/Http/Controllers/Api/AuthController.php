<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\GoogleAuthRequest;
use App\Http\Requests\Auth\LoginRequest;
use App\Http\Requests\Auth\RegisterRequest;
use App\Http\Requests\Auth\SocialAuthRequest;
use App\Http\Requests\Auth\UpdateUserProfileRequest;
use App\Models\Buyer;
use App\Models\Farmer;
use App\Models\User;
use App\Services\Firebase\FirebaseNotConfiguredException;
use App\Services\Firebase\InvalidFirebaseIdTokenException;
use App\Services\SocialAuthService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    public function __construct(
        private readonly SocialAuthService $socialAuth,
    ) {}

    public function register(RegisterRequest $request): JsonResponse
    {
        $data = $request->validated();

        $user = DB::transaction(function () use ($data): User {
            // تعيين الدور وحالة الحساب صراحةً لكونهما خارج $fillable حمايةً من التعديل الجماعي
            $user = new User([
                'username' => $data['username'],
                'first_name' => $data['first_name'],
                'last_name' => $data['last_name'],
                'email' => $data['email'],
                'password_hash' => Hash::make($data['password']),
                'phone' => $data['phone'] ?? null,
                'registration_date' => now(),
            ]);
            $user->role = $data['role'];
            $user->account_status = 'active';
            $user->save();

            $fullName = trim($data['first_name'].' '.$data['last_name']);

            if ($user->isFarmer()) {
                Farmer::query()->create([
                    'user_id' => $user->user_id,
                    'full_name' => $fullName,
                ]);
            } elseif ($user->isBuyer()) {
                Buyer::query()->create([
                    'user_id' => $user->user_id,
                    'buyer_name' => $fullName,
                    'profile_status' => 'incomplete',
                ]);
            }

            return $user;
        });

        $token = $user->createToken('api-token')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Account registered successfully.',
            'data' => [
                'token' => $token,
                'token_type' => 'Bearer',
                'user' => $user->load(['farmer', 'buyer']),
            ],
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $data = $request->validated();

        $user = User::query()
            ->whereRaw('LOWER(email) = LOWER(?)', [$data['email']])
            ->first();

        if (! $user || $user->password_hash === null || ! Hash::check($data['password'], $user->getAuthPassword())) {
            return response()->json([
                'success' => false,
                'message' => 'The provided credentials are incorrect.',
            ], 401);
        }

        if ($user->account_status !== 'active') {
            return response()->json([
                'success' => false,
                'message' => "Account is {$user->account_status}.",
            ], 403);
        }

        $token = $user->createToken('api-token')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Logged in successfully.',
            'data' => [
                'token' => $token,
                'token_type' => 'Bearer',
                'user' => $user->load(['farmer', 'buyer']),
            ],
        ]);
    }

    public function social(SocialAuthRequest $request): JsonResponse
    {
        return $this->authenticateSocialProvider(
            (string) $request->validated('id_token'),
            (string) $request->validated('provider'),
        );
    }

    public function google(GoogleAuthRequest $request): JsonResponse
    {
        return $this->authenticateSocialProvider(
            (string) $request->validated('id_token'),
            SocialAuthService::PROVIDER_GOOGLE,
        );
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()?->currentAccessToken()?->delete();

        return response()->json([
            'success' => true,
            'message' => 'Logged out successfully.',
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => $request->user()?->load(['farmer', 'buyer']),
        ]);
    }

    public function updateMe(UpdateUserProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $user->fill($request->validated());
        $user->save();

        return response()->json([
            'success' => true,
            'message' => 'Profile updated successfully.',
            'data' => $user->refresh()->load(['farmer', 'buyer']),
        ]);
    }

    private function authenticateSocialProvider(string $idToken, string $provider): JsonResponse
    {
        try {
            $result = $this->socialAuth->authenticateWithIdToken($idToken, $provider);
        } catch (FirebaseNotConfiguredException) {
            return response()->json([
                'success' => false,
                'message' => 'Social authentication is not configured on the server.',
            ], 503);
        } catch (InvalidFirebaseIdTokenException $e) {
            return response()->json([
                'success' => false,
                'message' => $e->getMessage(),
            ], 401);
        }

        $label = ucfirst($result['provider']);
        $message = $result['created']
            ? "Buyer account created and logged in with {$label} successfully."
            : "Logged in with {$label} successfully.";

        return response()->json([
            'success' => true,
            'message' => $message,
            'data' => [
                'token' => $result['token'],
                'token_type' => 'Bearer',
                'provider' => $result['provider'],
                'user' => $result['user'],
            ],
        ], $result['created'] ? 201 : 200);
    }
}
