<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Farm;
use App\Models\FarmSoilProfile;
use App\Models\Sensor;
use App\Models\SoilSensorCalibration;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

class SoilCalibrationController extends Controller
{
    public function soilProfiles(Farm $farm): JsonResponse
    {
        Gate::authorize('view', $farm);

        return response()->json([
            'success' => true,
            'data' => $farm->soilProfiles()->orderByDesc('soil_profile_id')->get(),
        ]);
    }

    public function storeSoilProfile(Request $request, Farm $farm): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'profile_name' => ['required', 'string', 'max:160'],
            'governorate' => ['nullable', 'string', 'max:120'],
            'district' => ['nullable', 'string', 'max:120'],
            'soil_texture' => ['nullable', 'string', 'max:120'],
            'sample_depth_top_cm' => ['nullable', 'numeric', 'min:0'],
            'sample_depth_bottom_cm' => ['nullable', 'numeric', 'gt:sample_depth_top_cm'],
            'bulk_density_g_cm3' => ['nullable', 'numeric', 'gt:0'],
            'field_capacity_vwc_fraction' => ['nullable', 'numeric', 'between:0,1'],
            'field_capacity_method' => ['nullable', 'string', 'max:255'],
            'field_capacity_pressure_kpa' => ['nullable', 'numeric'],
            'permanent_wilting_vwc_fraction' => ['nullable', 'numeric', 'between:0,1'],
            'permanent_wilting_method' => ['nullable', 'string', 'max:255'],
            'permanent_wilting_pressure_kpa' => ['nullable', 'numeric'],
            'lab_name' => ['nullable', 'string', 'max:255'],
            'lab_report_reference' => ['nullable', 'string', 'max:255'],
            'sample_date' => ['nullable', 'string', 'max:40'],
            'notes' => ['nullable', 'string', 'max:2000'],
        ]);

        if (
            isset($data['field_capacity_vwc_fraction'], $data['permanent_wilting_vwc_fraction'])
            && $data['field_capacity_vwc_fraction'] <= $data['permanent_wilting_vwc_fraction']
        ) {
            return response()->json([
                'success' => false,
                'message' => 'field_capacity_vwc_fraction must be greater than permanent_wilting_vwc_fraction.',
            ], 422);
        }

        $profile = FarmSoilProfile::query()->create(array_merge($data, [
            'farm_id' => $farm->farm_id,
            'validation_status' => 'pending_review',
        ]));

        return response()->json(['success' => true, 'data' => $profile], 201);
    }

    public function reviewSoilProfile(Request $request, FarmSoilProfile $soilProfile): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'validation_status' => ['required', Rule::in(['approved', 'rejected', 'pending_review'])],
            'notes' => ['nullable', 'string', 'max:2000'],
        ]);

        if ($data['validation_status'] === 'approved') {
            if (
                $soilProfile->field_capacity_vwc_fraction === null
                || $soilProfile->permanent_wilting_vwc_fraction === null
                || $soilProfile->field_capacity_vwc_fraction <= $soilProfile->permanent_wilting_vwc_fraction
            ) {
                return response()->json([
                    'success' => false,
                    'message' => 'Cannot approve soil profile without valid lab FC > PWP volumetric fractions.',
                ], 422);
            }
        }

        $soilProfile->validation_status = $data['validation_status'];
        $soilProfile->validated_by = (string) ($request->user()?->email ?? $request->user()?->username ?? 'admin');
        $soilProfile->validated_at = now();
        if (array_key_exists('notes', $data)) {
            $soilProfile->notes = $data['notes'];
        }
        $soilProfile->save();

        return response()->json(['success' => true, 'data' => $soilProfile->refresh()]);
    }

    public function sensorCalibrations(Sensor $sensor): JsonResponse
    {
        Gate::authorize('view', $sensor);

        $calibrations = $sensor->calibrations()
            ->with(['soilProfile', 'points'])
            ->orderByDesc('calibration_id')
            ->get();

        return response()->json([
            'success' => true,
            'data' => $calibrations,
            'meta' => [
                'has_approved_vwc_calibration' => $calibrations->contains(
                    fn (SoilSensorCalibration $c) => $c->calibration_status === 'approved'
                        && $c->is_validated
                        && $c->output_type === 'vwc'
                        && $c->points->count() >= 3
                ),
            ],
        ]);
    }

    public function storeCalibration(Request $request, Sensor $sensor): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'soil_profile_id' => ['nullable', 'integer', 'exists:farm_soil_profiles,soil_profile_id'],
            'calibration_method' => ['required', 'string', 'max:1000'],
            'output_type' => ['required', Rule::in(['relative_index', 'vwc'])],
            'equation_method' => ['sometimes', 'string', 'max:64'],
            'dry_raw_value' => ['nullable', 'integer', 'between:0,4095'],
            'wet_raw_value' => ['nullable', 'integer', 'between:0,4095'],
            'sensor_installation_depth_cm' => ['nullable', 'numeric', 'min:0'],
            'soil_temperature_c' => ['nullable', 'numeric'],
            'r_squared' => ['nullable', 'numeric', 'between:0,1'],
            'rmse' => ['nullable', 'numeric', 'min:0'],
            'calibration_notes' => ['nullable', 'string', 'max:2000'],
            'points' => ['sometimes', 'array', 'min:1'],
            'points.*.raw_adc' => ['required', 'integer', 'between:0,4095'],
            'points.*.reference_vwc_fraction' => ['required', 'numeric', 'between:0,1'],
            'points.*.replicate_count' => ['sometimes', 'integer', 'min:1'],
            'points.*.reference_method' => ['required', 'string', 'max:255'],
            'points.*.measured_at' => ['nullable', 'string', 'max:40'],
        ]);

        $points = $data['points'] ?? [];
        unset($data['points']);

        $calibration = SoilSensorCalibration::query()->create(array_merge($data, [
            'sensor_id' => $sensor->sensor_id,
            'is_validated' => false,
            'calibration_status' => 'pending_review',
        ]));

        foreach (array_values($points) as $idx => $pt) {
            $calibration->points()->create([
                'point_order' => $idx + 1,
                'raw_adc' => $pt['raw_adc'],
                'reference_vwc_fraction' => $pt['reference_vwc_fraction'],
                'replicate_count' => $pt['replicate_count'] ?? 1,
                'reference_method' => $pt['reference_method'],
                'measured_at' => $pt['measured_at'] ?? null,
            ]);
        }

        return response()->json([
            'success' => true,
            'data' => $calibration->load(['points', 'soilProfile']),
        ], 201);
    }

    public function reviewCalibration(Request $request, SoilSensorCalibration $calibration): JsonResponse
    {
        Gate::authorize('admin');

        $data = $request->validate([
            'calibration_status' => ['required', Rule::in(['approved', 'rejected', 'pending_review', 'expired'])],
            'calibration_notes' => ['nullable', 'string', 'max:2000'],
        ]);

        if ($data['calibration_status'] === 'approved' && $calibration->output_type === 'vwc') {
            if ($calibration->points()->count() < 3) {
                return response()->json([
                    'success' => false,
                    'message' => 'VWC calibration requires at least 3 measured calibration points before approval.',
                ], 422);
            }
            if (! $calibration->soilProfile || $calibration->soilProfile->validation_status !== 'approved') {
                return response()->json([
                    'success' => false,
                    'message' => 'VWC calibration requires a linked approved farm_soil_profiles record.',
                ], 422);
            }
        }

        $calibration->calibration_status = $data['calibration_status'];
        $calibration->is_validated = $data['calibration_status'] === 'approved';
        $calibration->validated_by = (string) ($request->user()?->email ?? $request->user()?->username ?? 'admin');
        $calibration->validated_at = now();
        if (array_key_exists('calibration_notes', $data)) {
            $calibration->calibration_notes = $data['calibration_notes'];
        }
        $calibration->save();

        return response()->json([
            'success' => true,
            'data' => $calibration->load(['points', 'soilProfile']),
        ]);
    }
}
