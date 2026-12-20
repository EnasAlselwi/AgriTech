<?php

namespace Tests\Feature;

use App\Models\Disease;
use App\Models\Farm;
use App\Models\Farmer;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DiagnosisUploadTest extends TestCase
{
    use RefreshDatabase;

    public function test_farmer_can_upload_diagnosis_with_server_label_resolution_and_idempotency(): void
    {
        Storage::fake('public');

        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);
        $fungal = Disease::query()->create([
            'name_ar' => 'أمراض فطرية',
            'name_en' => 'Fungal_Disease',
            'scientific_name' => 'Hemileia vastatrix',
            'description' => 'Coffee leaf rust and fungal spots.',
        ]);

        Sanctum::actingAs($farmer->user);

        $image = UploadedFile::fake()->image('leaf.png', 1600, 1600);
        $res = $this->post('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'predicted_label' => 'Fungal_Disease',
            'confidence_score' => 0.9421,
            'gatekeeper_score' => 0.9612,
            'model_version' => 'coffee_model_adapted_v5+gk_v1_tta5',
            'client_event_id' => 'diag-evt-001',
            'probabilities_json' => json_encode([
                'Fungal_Disease' => 0.9421,
                'Healthy' => 0.02,
                'Miner' => 0.0179,
                'Phoma' => 0.02,
            ]),
            'image' => $image,
        ], ['Accept' => 'application/json']);

        $res->assertCreated()
            ->assertJsonPath('deduplicated', false)
            ->assertJsonPath('data.disease_id', $fungal->disease_id)
            ->assertJsonPath('data.predicted_label', 'Fungal_Disease');

        $imageUrl = $res->json('data.image_url');
        $this->assertNotNull($imageUrl);
        $this->assertStringStartsWith('/storage/diagnoses/', $imageUrl);
        $path = substr($imageUrl, strlen('/storage/'));
        Storage::disk('public')->assertExists($path);

        // Retry with same client_event_id -> deduplicated
        $retry = $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'predicted_label' => 'Fungal_Disease',
            'confidence_score' => 0.9421,
            'client_event_id' => 'diag-evt-001',
        ]);
        $retry->assertOk()->assertJsonPath('deduplicated', true);

        // Healthy case resolves disease_id = null
        $healthy = $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'predicted_label' => 'Healthy',
            'confidence_score' => 0.96,
            'client_event_id' => 'diag-evt-002',
        ]);
        $healthy->assertCreated()->assertJsonPath('data.disease_id', null);

        // Delete first diagnosis cleans up image
        $caseId = $res->json('data.case_id');
        $this->deleteJson("/api/v1/diagnoses/{$caseId}")->assertOk();
        Storage::disk('public')->assertMissing($path);
    }

    public function test_invalid_predicted_label_without_disease_id_is_rejected(): void
    {
        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);

        Sanctum::actingAs($farmer->user);
        $this->postJson('/api/v1/diagnoses', [
            'farm_id' => $farm->farm_id,
            'predicted_label' => 'Invalid_Label',
            'confidence_score' => 0.91,
        ])->assertStatus(422)->assertJsonValidationErrors(['predicted_label']);
    }
}
