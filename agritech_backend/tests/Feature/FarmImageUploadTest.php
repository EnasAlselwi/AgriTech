<?php

namespace Tests\Feature;

use App\Models\Farmer;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class FarmImageUploadTest extends TestCase
{
    use RefreshDatabase;

    public function test_farmer_can_upload_compressed_single_image_and_replace_or_delete_it(): void
    {
        Storage::fake('public');

        $user = User::factory()->create(['role' => 'farmer']);
        Farmer::factory()->create(['user_id' => $user->user_id]);
        $token = $user->createToken('test')->plainTextToken;

        // 1. Create farm with a 2400x1800 PNG image -> should be resized to max 1280px & compressed as JPEG
        $largeImage = UploadedFile::fake()->image('farm.png', 2400, 1800);
        $createRes = $this->withToken($token)->post('/api/v1/farms', [
            'farm_name' => 'مزرعة الصور',
            'governorate' => 'صنعاء',
            'district' => 'حراز',
            'address' => 'قرية بيت القاضي',
            'image' => $largeImage,
        ], ['Accept' => 'application/json']);

        $createRes->assertStatus(201);
        $firstUrl = $createRes->json('data.image_url');
        $farmId = $createRes->json('data.farm_id');

        $this->assertNotNull($firstUrl);
        $this->assertStringStartsWith('/storage/farms/', $firstUrl);
        $this->assertStringEndsWith('.jpg', $firstUrl);

        $firstPath = substr($firstUrl, strlen('/storage/'));
        Storage::disk('public')->assertExists($firstPath);

        if (extension_loaded('gd')) {
            $storedBytes = Storage::disk('public')->get($firstPath);
            $info = getimagesizefromstring($storedBytes);
            $this->assertNotFalse($info);
            $this->assertLessThanOrEqual(1280, $info[0]);
            $this->assertLessThanOrEqual(1280, $info[1]);
        }

        // 2. Replace image -> old image must be deleted, new one stored
        $replacement = UploadedFile::fake()->image('farm2.jpg', 800, 600);
        $updateRes = $this->withToken($token)->post("/api/v1/farms/{$farmId}", [
            '_method' => 'PATCH',
            'farm_name' => 'مزرعة الصور المحدثة',
            'image' => $replacement,
        ], ['Accept' => 'application/json']);

        $updateRes->assertOk();
        $secondUrl = $updateRes->json('data.image_url');
        $this->assertNotSame($firstUrl, $secondUrl);

        $secondPath = substr($secondUrl, strlen('/storage/'));
        Storage::disk('public')->assertMissing($firstPath);
        Storage::disk('public')->assertExists($secondPath);

        // 3. Delete farm -> second image must also be deleted
        $deleteRes = $this->withToken($token)->deleteJson("/api/v1/farms/{$farmId}");
        $deleteRes->assertOk();
        Storage::disk('public')->assertMissing($secondPath);
    }

    public function test_non_image_upload_is_rejected_for_farms(): void
    {
        Storage::fake('public');

        $user = User::factory()->create(['role' => 'farmer']);
        Farmer::factory()->create(['user_id' => $user->user_id]);
        $token = $user->createToken('test')->plainTextToken;

        $pdf = UploadedFile::fake()->create('not_an_image.pdf', 100, 'application/pdf');
        $res = $this->withToken($token)->post('/api/v1/farms', [
            'farm_name' => 'مزرعة مرفوضة',
            'governorate' => 'صنعاء',
            'district' => 'حراز',
            'image' => $pdf,
        ], ['Accept' => 'application/json']);

        $res->assertStatus(422)->assertJsonValidationErrors(['image']);
    }
}
