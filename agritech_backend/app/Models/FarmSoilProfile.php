<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class FarmSoilProfile extends Model
{
    protected $table = 'farm_soil_profiles';

    protected $primaryKey = 'soil_profile_id';

    protected $fillable = [
        'farm_id',
        'profile_name',
        'governorate',
        'district',
        'soil_texture',
        'sample_depth_top_cm',
        'sample_depth_bottom_cm',
        'bulk_density_g_cm3',
        'field_capacity_vwc_fraction',
        'field_capacity_method',
        'field_capacity_pressure_kpa',
        'permanent_wilting_vwc_fraction',
        'permanent_wilting_method',
        'permanent_wilting_pressure_kpa',
        'lab_name',
        'lab_report_reference',
        'sample_date',
        'validation_status',
        'validated_by',
        'validated_at',
        'notes',
    ];

    protected function casts(): array
    {
        return [
            'farm_id' => 'integer',
            'sample_depth_top_cm' => 'float',
            'sample_depth_bottom_cm' => 'float',
            'bulk_density_g_cm3' => 'float',
            'field_capacity_vwc_fraction' => 'float',
            'field_capacity_pressure_kpa' => 'float',
            'permanent_wilting_vwc_fraction' => 'float',
            'permanent_wilting_pressure_kpa' => 'float',
            'validated_at' => 'datetime',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function farm(): BelongsTo
    {
        return $this->belongsTo(Farm::class, 'farm_id', 'farm_id');
    }

    public function calibrations(): HasMany
    {
        return $this->hasMany(SoilSensorCalibration::class, 'soil_profile_id', 'soil_profile_id');
    }
}
