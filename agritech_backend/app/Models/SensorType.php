<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class SensorType extends Model
{
    protected $table = 'sensor_types';

    protected $primaryKey = 'sensor_type_id';

    protected $fillable = [
        'code',
        'name_ar',
        'name_en',
        'default_unit',
        'measurement_fields',
        'description_ar',
        'description_en',
        'is_active',
        'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'measurement_fields' => 'array',
            'is_active' => 'boolean',
            'sort_order' => 'integer',
        ];
    }
}
