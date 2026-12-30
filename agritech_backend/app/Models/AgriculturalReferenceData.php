<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AgriculturalReferenceData extends Model
{
    public const UPDATED_AT = null;

    protected $table = 'agricultural_reference_data';

    protected $primaryKey = 'reference_data_id';

    protected $fillable = [
        'ref_key',
        'source_code',
        'source_title',
        'source_authors',
        'publication_year',
        'doi',
        'source_url',
        'source_page',
        'crop_type',
        'cultivar',
        'country',
        'governorate',
        'district',
        'metric_code',
        'metric_name',
        'min_value',
        'max_value',
        'value_text',
        'unit',
        'sample_count',
        'sample_period',
        'data_class',
        'interpretation_note',
        'location_latitude',
        'location_longitude',
        'altitude_m',
        'sample_depth_cm',
        'sample_method',
        'sample_design',
    ];

    protected function casts(): array
    {
        return [
            'publication_year' => 'integer',
            'min_value' => 'float',
            'max_value' => 'float',
            'sample_count' => 'integer',
            'location_latitude' => 'float',
            'location_longitude' => 'float',
            'altitude_m' => 'float',
            'sample_depth_cm' => 'float',
            'created_at' => 'datetime',
        ];
    }

    public function source(): BelongsTo
    {
        return $this->belongsTo(AgriculturalSource::class, 'source_code', 'source_code');
    }
}
