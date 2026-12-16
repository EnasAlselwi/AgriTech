<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Crop;
use App\Models\CropCategory;
use App\Models\CropVariety;
use App\Models\District;
use App\Models\Governorate;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

class ReferenceDataController extends Controller
{
    public function index(): JsonResponse
    {
        $governorates = Governorate::query()
            ->where('is_active', true)
            ->with('activeDistricts')
            ->orderBy('sort_order')
            ->orderBy('governorate_id')
            ->get()
            ->map(fn (Governorate $g): array => [
                'governorate_id' => $g->governorate_id,
                'code' => $g->code,
                'admin_type' => $g->admin_type ?? Governorate::TYPE_GOVERNORATE,
                'iso_code' => $g->iso_code,
                'pcode' => $g->pcode,
                'name_ar' => $g->name_ar,
                'name_en' => $g->name_en,
                'is_active' => $g->is_active,
                'sort_order' => $g->sort_order,
                'districts' => $g->activeDistricts->values()->all(),
            ]);

        $categories = CropCategory::query()
            ->where('is_active', true)
            ->orderBy('sort_order')
            ->orderBy('category_id')
            ->get();

        $crops = Crop::query()
            ->where('is_active', true)
            ->with('activeVarieties')
            ->orderBy('sort_order')
            ->orderBy('crop_id')
            ->get()
            ->map(fn (Crop $c): array => [
                'crop_id' => $c->crop_id,
                'category_id' => $c->category_id,
                'code' => $c->code,
                'name_ar' => $c->name_ar,
                'name_en' => $c->name_en,
                'is_active' => $c->is_active,
                'sort_order' => $c->sort_order,
                'varieties' => $c->activeVarieties->values()->all(),
            ]);

        return response()->json([
            'success' => true,
            'data' => [
                'governorates' => $governorates,
                'crop_categories' => $categories,
                'crops' => $crops,
            ],
        ]);
    }

    public function governorates(Request $request): JsonResponse
    {
        $includeInactive = $request->boolean('include_inactive') && $request->user()?->isAdmin();
        $query = Governorate::query()->orderBy('sort_order')->orderBy('governorate_id');
        if (! $includeInactive) {
            $query->where('is_active', true);
        }
        if ($request->filled('admin_type')) {
            $request->validate([
                'admin_type' => ['string', Rule::in([Governorate::TYPE_GOVERNORATE, Governorate::TYPE_CAPITAL_MUNICIPALITY])],
            ]);
            $query->where('admin_type', $request->query('admin_type'));
        }
        if ($request->boolean('include_districts', true)) {
            $query->with($includeInactive ? 'districts' : 'activeDistricts');
        }

        return response()->json([
            'success' => true,
            'data' => $query->get(),
        ]);
    }

    public function showGovernorate(Request $request, Governorate $governorate): JsonResponse
    {
        $isAdmin = $request->user()?->isAdmin() === true;
        if (! $governorate->is_active && ! $isAdmin) {
            return response()->json(['success' => false, 'message' => 'Governorate not found.'], 404);
        }

        $governorate->load($isAdmin ? 'districts' : 'activeDistricts');

        return response()->json([
            'success' => true,
            'data' => $governorate,
        ]);
    }

    public function districtsByGovernorate(Request $request, Governorate $governorate): JsonResponse
    {
        $isAdmin = $request->user()?->isAdmin() === true;
        if (! $governorate->is_active && ! $isAdmin) {
            return response()->json(['success' => false, 'message' => 'Governorate not found.'], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $governorate->activeDistricts()->get(),
        ]);
    }

    public function showDistrict(Request $request, District $district): JsonResponse
    {
        $isAdmin = $request->user()?->isAdmin() === true;
        if (! $district->is_active && ! $isAdmin) {
            return response()->json(['success' => false, 'message' => 'District not found.'], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $district->load('governorate'),
        ]);
    }

    public function cropCategories(): JsonResponse
    {
        return response()->json([
            'success' => true,
            'data' => CropCategory::query()
                ->where('is_active', true)
                ->orderBy('sort_order')
                ->orderBy('category_id')
                ->get(),
        ]);
    }

    public function showCropCategory(Request $request, CropCategory $category): JsonResponse
    {
        $isAdmin = $request->user()?->isAdmin() === true;
        if (! $category->is_active && ! $isAdmin) {
            return response()->json(['success' => false, 'message' => 'Crop category not found.'], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $category->load($isAdmin ? 'crops' : 'activeCrops'),
        ]);
    }

    public function cropsByCategory(Request $request, CropCategory $category): JsonResponse
    {
        $isAdmin = $request->user()?->isAdmin() === true;
        if (! $category->is_active && ! $isAdmin) {
            return response()->json(['success' => false, 'message' => 'Crop category not found.'], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $category->activeCrops()->with('activeVarieties')->get(),
        ]);
    }

    public function crops(Request $request): JsonResponse
    {
        if ($request->filled('category_id')) {
            $request->validate([
                'category_id' => ['integer', 'exists:crop_categories,category_id'],
            ]);
        }

        $query = Crop::query()
            ->where('is_active', true)
            ->with('activeVarieties')
            ->orderBy('sort_order')
            ->orderBy('crop_id');

        if ($request->filled('category_id')) {
            $query->where('category_id', (int) $request->query('category_id'));
        }

        return response()->json([
            'success' => true,
            'data' => $query->get(),
        ]);
    }

    public function showCrop(Request $request, Crop $crop): JsonResponse
    {
        $isAdmin = $request->user()?->isAdmin() === true;
        if (! $crop->is_active && ! $isAdmin) {
            return response()->json(['success' => false, 'message' => 'Crop not found.'], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $crop->load(['category', $isAdmin ? 'varieties' : 'activeVarieties']),
        ]);
    }

    public function varietiesByCrop(Request $request, Crop $crop): JsonResponse
    {
        $isAdmin = $request->user()?->isAdmin() === true;
        if (! $crop->is_active && ! $isAdmin) {
            return response()->json(['success' => false, 'message' => 'Crop not found.'], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $crop->activeVarieties()->get(),
        ]);
    }

    public function showCropVariety(Request $request, CropVariety $variety): JsonResponse
    {
        $isAdmin = $request->user()?->isAdmin() === true;
        if (! $variety->is_active && ! $isAdmin) {
            return response()->json(['success' => false, 'message' => 'Crop variety not found.'], 404);
        }

        return response()->json([
            'success' => true,
            'data' => $variety->load('crop'),
        ]);
    }

    // --- Admin CRUD: Governorates ---
    public function storeGovernorate(Request $request): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'code' => ['required', 'string', 'max:64', 'alpha_dash', 'unique:governorates,code'],
            'name_ar' => ['required', 'string', 'max:120'],
            'name_en' => ['required', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        $gov = Governorate::query()->create($data);

        return response()->json(['success' => true, 'data' => $gov], 201);
    }

    public function updateGovernorate(Request $request, Governorate $governorate): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'code' => ['sometimes', 'string', 'max:64', 'alpha_dash', Rule::unique('governorates', 'code')->ignore($governorate->governorate_id, 'governorate_id')],
            'name_ar' => ['sometimes', 'string', 'max:120'],
            'name_en' => ['sometimes', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        $governorate->update($data);

        return response()->json(['success' => true, 'data' => $governorate->refresh()]);
    }

    public function destroyGovernorate(Governorate $governorate): JsonResponse
    {
        Gate::authorize('admin');

        if ($governorate->farms()->exists() || $governorate->districts()->whereHas('farms')->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete governorate while referenced by existing farms. Deactivate it instead.',
            ], 409);
        }

        $governorate->delete();

        return response()->json(['success' => true, 'message' => 'Governorate deleted.']);
    }

    // --- Admin CRUD: Districts ---
    public function storeDistrict(Request $request): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'governorate_id' => ['required', 'integer', 'exists:governorates,governorate_id'],
            'code' => ['required', 'string', 'max:64', 'alpha_dash', 'unique:districts,code'],
            'name_ar' => ['required', 'string', 'max:120'],
            'name_en' => ['required', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        $district = District::query()->create($data);

        return response()->json(['success' => true, 'data' => $district], 201);
    }

    public function updateDistrict(Request $request, District $district): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'governorate_id' => ['sometimes', 'integer', 'exists:governorates,governorate_id'],
            'code' => ['sometimes', 'string', 'max:64', 'alpha_dash', Rule::unique('districts', 'code')->ignore($district->district_id, 'district_id')],
            'name_ar' => ['sometimes', 'string', 'max:120'],
            'name_en' => ['sometimes', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        if (
            isset($data['governorate_id'])
            && (int) $data['governorate_id'] !== (int) $district->governorate_id
            && $district->farms()->exists()
        ) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot move district to another governorate while referenced by existing farms.',
            ], 409);
        }

        $district->update($data);

        return response()->json(['success' => true, 'data' => $district->refresh()]);
    }

    public function destroyDistrict(District $district): JsonResponse
    {
        Gate::authorize('admin');

        if ($district->farms()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete district while referenced by existing farms. Deactivate it instead.',
            ], 409);
        }

        $district->delete();

        return response()->json(['success' => true, 'message' => 'District deleted.']);
    }

    // --- Admin CRUD: Crop Categories ---
    public function storeCropCategory(Request $request): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'code' => ['required', 'string', 'max:64', 'alpha_dash', 'unique:crop_categories,code'],
            'name_ar' => ['required', 'string', 'max:120'],
            'name_en' => ['required', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        $category = CropCategory::query()->create($data);

        return response()->json(['success' => true, 'data' => $category], 201);
    }

    public function updateCropCategory(Request $request, CropCategory $category): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'code' => ['sometimes', 'string', 'max:64', 'alpha_dash', Rule::unique('crop_categories', 'code')->ignore($category->category_id, 'category_id')],
            'name_ar' => ['sometimes', 'string', 'max:120'],
            'name_en' => ['sometimes', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        $category->update($data);

        return response()->json(['success' => true, 'data' => $category->refresh()]);
    }

    public function destroyCropCategory(CropCategory $category): JsonResponse
    {
        Gate::authorize('admin');

        if ($category->crops()->whereHas('fields')->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete crop category while its crops are referenced by existing fields. Deactivate it instead.',
            ], 409);
        }

        $category->delete();

        return response()->json(['success' => true, 'message' => 'Crop category deleted.']);
    }

    // --- Admin CRUD: Crops ---
    public function storeCrop(Request $request): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'category_id' => ['required', 'integer', 'exists:crop_categories,category_id'],
            'code' => ['required', 'string', 'max:64', 'alpha_dash', 'unique:crops,code'],
            'name_ar' => ['required', 'string', 'max:120'],
            'name_en' => ['required', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        $crop = Crop::query()->create($data);

        return response()->json(['success' => true, 'data' => $crop], 201);
    }

    public function updateCrop(Request $request, Crop $crop): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'category_id' => ['sometimes', 'integer', 'exists:crop_categories,category_id'],
            'code' => ['sometimes', 'string', 'max:64', 'alpha_dash', Rule::unique('crops', 'code')->ignore($crop->crop_id, 'crop_id')],
            'name_ar' => ['sometimes', 'string', 'max:120'],
            'name_en' => ['sometimes', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        $crop->update($data);

        return response()->json(['success' => true, 'data' => $crop->refresh()]);
    }

    public function destroyCrop(Crop $crop): JsonResponse
    {
        Gate::authorize('admin');

        if ($crop->fields()->exists() || $crop->varieties()->whereHas('fields')->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete crop while referenced by existing fields. Deactivate it instead.',
            ], 409);
        }

        $crop->delete();

        return response()->json(['success' => true, 'message' => 'Crop deleted.']);
    }

    // --- Admin CRUD: Crop Varieties ---
    public function storeCropVariety(Request $request): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'crop_id' => ['required', 'integer', 'exists:crops,crop_id'],
            'code' => ['required', 'string', 'max:64', 'alpha_dash', 'unique:crop_varieties,code'],
            'name_ar' => ['required', 'string', 'max:120'],
            'name_en' => ['required', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        $variety = CropVariety::query()->create($data);

        return response()->json(['success' => true, 'data' => $variety], 201);
    }

    public function updateCropVariety(Request $request, CropVariety $variety): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'crop_id' => ['sometimes', 'integer', 'exists:crops,crop_id'],
            'code' => ['sometimes', 'string', 'max:64', 'alpha_dash', Rule::unique('crop_varieties', 'code')->ignore($variety->variety_id, 'variety_id')],
            'name_ar' => ['sometimes', 'string', 'max:120'],
            'name_en' => ['sometimes', 'string', 'max:120'],
            'is_active' => ['sometimes', 'boolean'],
            'sort_order' => ['sometimes', 'integer', 'min:0'],
        ]);

        if (
            isset($data['crop_id'])
            && (int) $data['crop_id'] !== (int) $variety->crop_id
            && $variety->fields()->exists()
        ) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot reassign crop variety to another crop while referenced by existing fields.',
            ], 409);
        }

        $variety->update($data);

        return response()->json(['success' => true, 'data' => $variety->refresh()]);
    }

    public function destroyCropVariety(CropVariety $variety): JsonResponse
    {
        Gate::authorize('admin');

        if ($variety->fields()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete crop variety while referenced by existing fields. Deactivate it instead.',
            ], 409);
        }

        $variety->delete();

        return response()->json(['success' => true, 'message' => 'Crop variety deleted.']);
    }
}
