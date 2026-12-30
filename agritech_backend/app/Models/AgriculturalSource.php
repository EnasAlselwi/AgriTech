<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class AgriculturalSource extends Model
{
    protected $table = 'agricultural_sources';

    protected $primaryKey = 'source_code';

    public $incrementing = false;

    protected $keyType = 'string';

    protected $fillable = [
        'source_code',
        'source_title',
        'authors',
        'publication_year',
        'publisher_or_journal',
        'volume_issue_pages',
        'doi',
        'source_url',
        'source_type',
        'geographic_scope',
        'notes',
    ];

    protected function casts(): array
    {
        return [
            'publication_year' => 'integer',
            'created_at' => 'datetime',
            'updated_at' => 'datetime',
        ];
    }

    public function sensorSpecs(): HasMany
    {
        return $this->hasMany(SensorMeasurementSpec::class, 'source_code', 'source_code');
    }

    public function referenceData(): HasMany
    {
        return $this->hasMany(AgriculturalReferenceData::class, 'source_code', 'source_code');
    }
}
