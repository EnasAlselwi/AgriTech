<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\AdminFarmerFilterRequest;
use App\Http\Requests\Admin\AdminUserFilterRequest;
use App\Models\Farmer;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

class AdminDirectoryController extends Controller
{
    public function users(AdminUserFilterRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $filters = $request->validated();
        $perPage = (int) ($filters['per_page'] ?? 20);

        $query = User::query()
            ->select([
                'user_id',
                'username',
                'first_name',
                'last_name',
                'email',
                'role',
                'account_status',
                'registration_date',
                'created_at',
            ]);

        if (! empty($filters['role'])) {
            $query->where('role', $filters['role']);
        }

        if (! empty($filters['account_status'])) {
            $query->where('account_status', $filters['account_status']);
        }

        if (! empty($filters['search'])) {
            $term = '%'.$filters['search'].'%';
            $query->where(function ($q) use ($term): void {
                $q->where('username', 'like', $term)
                    ->orWhere('first_name', 'like', $term)
                    ->orWhere('last_name', 'like', $term)
                    ->orWhere('email', 'like', $term);
            });
        }

        $page = $query->orderBy('user_id')->paginate($perPage);

        return response()->json([
            'success' => true,
            'data' => $page->items(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function showUser(User $user): JsonResponse
    {
        Gate::authorize('admin');

        return response()->json([
            'success' => true,
            'data' => [
                'user_id' => $user->user_id,
                'username' => $user->username,
                'first_name' => $user->first_name,
                'last_name' => $user->last_name,
                'email' => $user->email,
                'role' => $user->role,
                'account_status' => $user->account_status,
                'registration_date' => $user->registration_date?->toISOString(),
                'farmer' => $user->farmer,
                'buyer' => $user->buyer,
            ],
        ]);
    }

    public function farmers(AdminFarmerFilterRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $filters = $request->validated();
        $perPage = (int) ($filters['per_page'] ?? 20);

        $query = Farmer::query()
            ->with([
                'user:user_id,username,email,account_status,registration_date',
                'farms:farm_id,farmer_id,farm_name,governorate,governorate_id,district,district_id',
            ]);

        if (! empty($filters['search'])) {
            $term = '%'.$filters['search'].'%';
            $query->where(function ($q) use ($term): void {
                $q->where('full_name', 'like', $term)
                    ->orWhereHas('user', fn ($u) => $u->where('username', 'like', $term)->orWhere('email', 'like', $term));
            });
        }

        if (! empty($filters['governorate_id'])) {
            $govId = (int) $filters['governorate_id'];
            $query->whereHas('farms', fn ($f) => $f->where('governorate_id', $govId));
        }

        if (! empty($filters['governorate'])) {
            $gov = $filters['governorate'];
            $query->whereHas('farms', fn ($f) => $f->where('governorate', $gov));
        }

        $page = $query->orderBy('farmer_id')->paginate($perPage);

        return response()->json([
            'success' => true,
            'data' => $page->items(),
            'meta' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function showFarmer(Farmer $farmer): JsonResponse
    {
        Gate::authorize('admin');

        $farmer->load([
            'user:user_id,username,first_name,last_name,email,account_status,registration_date',
            'farms.fields',
        ]);

        return response()->json([
            'success' => true,
            'data' => $farmer,
        ]);
    }

    public function updateUserStatus(Request $request, User $user): JsonResponse
    {
        Gate::authorize('admin');

        $validated = $request->validate([
            'account_status' => ['required', 'string', Rule::in(['active', 'suspended', 'deactivated'])],
        ]);

        if ($request->user()->user_id === $user->user_id && $validated['account_status'] !== 'active') {
            return response()->json([
                'success' => false,
                'message' => 'Administrators cannot suspend or deactivate their own account.',
            ], 422);
        }

        $user->account_status = $validated['account_status'];
        $user->save();

        if ($user->account_status !== 'active') {
            $user->tokens()->delete();
        }

        return response()->json([
            'success' => true,
            'data' => [
                'user_id' => $user->user_id,
                'username' => $user->username,
                'email' => $user->email,
                'role' => $user->role,
                'account_status' => $user->account_status,
            ],
        ]);
    }
}
