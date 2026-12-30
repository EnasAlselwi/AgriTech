<?php

namespace Tests\Feature;

use App\Models\Disease;
use App\Models\Farm;
use App\Models\Farmer;
use App\Services\DiseaseLabelResolver;
use Database\Seeders\DiseaseTreatmentSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DiseaseLabelResolverAndTreatmentTest extends TestCase
{
    use RefreshDatabase;

    public function test_seeder_is_idempotent_and_populates_all_supported_diseases_with_treatments(): void
    {
        $this->seed(DiseaseTreatmentSeeder::class);
        $this->seed(DiseaseTreatmentSeeder::class);

        $this->assertDatabaseCount('diseases', 3);
        $this->assertDatabaseCount('treatments', 3);

        foreach (['Fungal_Disease', 'Miner', 'Phoma'] as $label) {
            $disease = Disease::query()->with('treatments')->where('name_en', $label)->first();
            $this->assertNotNull($disease, "Expected disease record for {$label}");
            $this->assertGreaterThan(0, $disease->treatments->count(), "Expected treatments linked to {$label}");
        }
    }

    public function test_label_resolver_handles_case_spaces_and_aliases(): void
    {
        $this->seed(DiseaseTreatmentSeeder::class);
        $resolver = new DiseaseLabelResolver();

        $fungalId = $resolver->resolveDiseaseId('Fungal_Disease');
        $minerId = $resolver->resolveDiseaseId('Miner');
        $phomaId = $resolver->resolveDiseaseId('Phoma');

        $this->assertNotNull($fungalId);
        $this->assertNotNull($minerId);
        $this->assertNotNull($phomaId);

        $this->assertSame($fungalId, $resolver->resolveDiseaseId('fungal disease'));
        $this->assertSame($fungalId, $resolver->resolveDiseaseId('FUNGAL-DISEASE'));
        $this->assertSame($fungalId, $resolver->resolveDiseaseId('Hemileia vastatrix'));
        $this->assertSame($minerId, $resolver->resolveDiseaseId('leaf miner'));
        $this->assertSame($phomaId, $resolver->resolveDiseaseId('phoma costarricensis'));
        $this->assertNull($resolver->resolveDiseaseId('Healthy'));
        $this->assertNull($resolver->resolveDiseaseId('healthy'));
        $this->assertNull($resolver->resolveDiseaseId('Unknown_Label'));
    }

    public function test_diagnosis_store_returns_disease_and_treatments_for_all_classes(): void
    {
        $this->seed(DiseaseTreatmentSeeder::class);
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        Sanctum::actingAs($farmer->user);

        foreach (['Fungal_Disease', 'Miner', 'Phoma'] as $idx => $label) {
            $res = $this->postJson('/api/v1/diagnoses', [
                'farm_id' => $farm->farm_id,
                'predicted_label' => $label,
                'confidence_score' => 0.95,
                'model_version' => 'coffee_model_adapted_v6_2+gk_v3_1_hsv2_tta4',
                'client_event_id' => "evt-disease-{$idx}",
            ])->assertCreated();

            $this->assertNotNull($res->json('data.disease_id'));
            $this->assertSame($label, $res->json('data.predicted_label'));
            $this->assertNotEmpty($res->json('data.disease.treatments'));
        }

        $healthy = $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'predicted_label' => 'Healthy',
            'confidence_score' => 0.98,
            'model_version' => 'coffee_model_adapted_v6_2+gk_v3_1_hsv2_tta4',
            'client_event_id' => 'evt-healthy-1',
        ])->assertCreated();

        $this->assertNull($healthy->json('data.disease_id'));
        $this->assertNull($healthy->json('data.disease'));
    }
}
