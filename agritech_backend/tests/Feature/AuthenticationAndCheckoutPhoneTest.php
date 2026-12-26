<?php

namespace Tests\Feature;

use App\Contracts\Firebase\FirebaseIdTokenVerifierInterface;
use App\Models\Buyer;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Product;
use App\Models\User;
use App\Services\ExchangeRateService;
use App\Services\Firebase\FirebaseIdTokenVerifier;
use App\Services\Firebase\FirebaseNotConfiguredException;
use App\Services\Firebase\InvalidFirebaseIdTokenException;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\Fakes\FakeFirebaseIdTokenVerifier;
use Tests\TestCase;

class AuthenticationAndCheckoutPhoneTest extends TestCase
{
    use RefreshDatabase;

    private FakeFirebaseIdTokenVerifier $fakeVerifier;

    protected function setUp(): void
    {
        parent::setUp();

        $this->fakeVerifier = new FakeFirebaseIdTokenVerifier;
        $this->app->instance(FirebaseIdTokenVerifierInterface::class, $this->fakeVerifier);
    }

    public function test_01_standard_email_registration_normalizes_email_and_blocks_admin_role(): void
    {
        // Admin public registration is strictly forbidden
        $this->postJson('/api/v1/auth/register', [
            'username' => 'rogue_admin',
            'first_name' => 'Rogue',
            'last_name' => 'Admin',
            'email' => 'rogue@example.com',
            'password' => 'StrongPass123',
            'role' => 'admin',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['role']);

        // Password is required for normal email/password registration
        $this->postJson('/api/v1/auth/register', [
            'username' => 'no_pass_buyer',
            'first_name' => 'No',
            'last_name' => 'Pass',
            'email' => 'nopass@example.com',
            'role' => 'buyer',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['password']);

        // Standard email registration with uppercase/padded email and optional phone
        $response = $this->postJson('/api/v1/auth/register', [
            'username' => 'sara_buyer',
            'first_name' => 'Sara',
            'last_name' => 'Al-Harazi',
            'email' => '  Sara.Buyer@Example.COM  ',
            'password' => 'StrongPass123',
            'role' => 'buyer',
        ])->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.token_type', 'Bearer')
            ->assertJsonPath('data.user.email', 'sara.buyer@example.com')
            ->assertJsonPath('data.user.role', 'buyer')
            ->assertJsonPath('data.user.phone', null)
            ->assertJsonPath('data.user.buyer.buyer_name', 'Sara Al-Harazi')
            ->assertJsonMissingPath('data.user.password_hash')
            ->assertJsonMissingPath('data.user.firebase_uid');

        $this->assertNotEmpty($response->json('data.token'));
        $this->assertDatabaseHas('users', [
            'email' => 'sara.buyer@example.com',
            'phone' => null,
            'role' => 'buyer',
        ]);
    }

    public function test_02_standard_email_login_accepts_normalized_email_and_rejects_phone_only_login(): void
    {
        User::factory()->buyer()->create([
            'email' => 'buyer.login@example.com',
            'phone' => '+967771000001',
            'password_hash' => Hash::make('MySecret123'),
        ]);

        // Phone-only login MUST be rejected (email is primary login identifier)
        $this->postJson('/api/v1/auth/login', [
            'phone' => '+967771000001',
            'password' => 'MySecret123',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['email']);

        // Case-insensitive normalized email login succeeds
        $this->postJson('/api/v1/auth/login', [
            'email' => '  BUYER.LOGIN@EXAMPLE.COM ',
            'password' => 'MySecret123',
        ])->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.token_type', 'Bearer')
            ->assertJsonPath('data.user.email', 'buyer.login@example.com')
            ->assertJsonMissingPath('data.user.password_hash')
            ->assertJsonMissingPath('data.user.firebase_uid');
    }

    public function test_03_invalid_credentials_and_passwordless_account_return_401(): void
    {
        User::factory()->buyer()->create([
            'email' => 'valid@example.com',
            'password_hash' => Hash::make('CorrectPass123'),
        ]);

        // Wrong password
        $this->postJson('/api/v1/auth/login', [
            'email' => 'valid@example.com',
            'password' => 'WrongPass999',
        ])->assertUnauthorized();

        // Unknown email
        $this->postJson('/api/v1/auth/login', [
            'email' => 'nonexistent@example.com',
            'password' => 'CorrectPass123',
        ])->assertUnauthorized();

        // Passwordless Google account cannot authenticate via password endpoint
        User::query()->create([
            'username' => 'google_only_user',
            'first_name' => 'Google',
            'last_name' => 'Only',
            'email' => 'googleonly@example.com',
            'password_hash' => null,
            'phone' => null,
            'firebase_uid' => 'uid-google-only',
            'role' => 'buyer',
            'account_status' => 'active',
            'registration_date' => now(),
        ]);

        $this->postJson('/api/v1/auth/login', [
            'email' => 'googleonly@example.com',
            'password' => 'Anything123',
        ])->assertUnauthorized();
    }

    public function test_04_duplicate_email_registration_is_rejected_case_insensitively(): void
    {
        User::factory()->buyer()->create([
            'email' => 'duplicate@example.com',
        ]);

        $this->postJson('/api/v1/auth/register', [
            'username' => 'new_user_1',
            'first_name' => 'Dup',
            'last_name' => 'Buyer',
            'email' => 'DUPLICATE@Example.com',
            'password' => 'StrongPass123',
            'role' => 'buyer',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['email']);
    }

    public function test_05_google_registration_of_new_buyer_ignores_client_spoofed_fields(): void
    {
        $idToken = str_repeat('a', 32).'.google_new_buyer_token';
        $this->fakeVerifier->registerToken($idToken, [
            'uid' => 'firebase-uid-new-001',
            'email' => 'NewGoogleBuyer@Gmail.com',
            'email_verified' => true,
            'given_name' => 'Nadia',
            'family_name' => 'Yemeni',
        ]);

        // Attempt to spoof email, uid, and role=admin from client payload
        $response = $this->postJson('/api/v1/auth/google', [
            'id_token' => $idToken,
            'email' => 'spoofed-admin@example.com',
            'uid' => 'spoofed-uid',
            'role' => 'admin',
        ])->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.token_type', 'Bearer')
            ->assertJsonPath('data.user.email', 'newgooglebuyer@gmail.com')
            ->assertJsonPath('data.user.first_name', 'Nadia')
            ->assertJsonPath('data.user.last_name', 'Yemeni')
            ->assertJsonPath('data.user.role', 'buyer')
            ->assertJsonPath('data.user.phone', null)
            ->assertJsonPath('data.user.buyer.buyer_name', 'Nadia Yemeni')
            ->assertJsonMissingPath('data.user.password_hash')
            ->assertJsonMissingPath('data.user.firebase_uid');

        $token = $response->json('data.token');
        $this->assertNotEmpty($token);

        $created = User::query()->where('email', 'newgooglebuyer@gmail.com')->firstOrFail();
        $this->assertSame('firebase-uid-new-001', $created->firebase_uid);
        $this->assertNull($created->password_hash);
        $this->assertNull($created->phone);
        $this->assertSame('buyer', $created->role);

        // Sanctum token works immediately against /auth/me
        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.email', 'newgooglebuyer@gmail.com');
    }

    public function test_06_google_login_for_existing_google_linked_buyer_does_not_duplicate(): void
    {
        $existing = User::query()->create([
            'username' => 'linked_buyer',
            'first_name' => 'Omar',
            'last_name' => 'Buyer',
            'email' => 'omar.google@gmail.com',
            'password_hash' => null,
            'phone' => null,
            'firebase_uid' => 'firebase-uid-existing-002',
            'role' => 'buyer',
            'account_status' => 'active',
            'registration_date' => now(),
        ]);

        Buyer::query()->create([
            'user_id' => $existing->user_id,
            'buyer_name' => 'Omar Buyer',
            'profile_status' => 'incomplete',
        ]);

        $idToken = str_repeat('b', 32).'.google_existing_buyer';
        $this->fakeVerifier->registerToken($idToken, [
            'uid' => 'firebase-uid-existing-002',
            'email' => 'omar.google@gmail.com',
            'email_verified' => true,
        ]);

        $this->postJson('/api/v1/auth/google', ['id_token' => $idToken])
            ->assertOk()
            ->assertJsonPath('data.user.user_id', $existing->user_id)
            ->assertJsonPath('data.user.role', 'buyer')
            ->assertJsonStructure(['data' => ['token', 'token_type', 'user']]);

        $this->assertDatabaseCount('users', 1);
        $this->assertDatabaseCount('buyers', 1);
    }

    public function test_07_google_links_to_existing_verified_email_buyer_without_duplicate(): void
    {
        $buyerUser = User::factory()->buyer()->create([
            'email' => 'existing.buyer@gmail.com',
            'phone' => '+967772222222',
            'firebase_uid' => null,
        ]);
        Buyer::factory()->create(['user_id' => $buyerUser->user_id]);

        $idToken = str_repeat('c', 32).'.google_link_buyer';
        $this->fakeVerifier->registerToken($idToken, [
            'uid' => 'firebase-uid-link-003',
            'email' => 'EXISTING.BUYER@gmail.com',
            'email_verified' => true,
        ]);

        $this->postJson('/api/v1/auth/google', ['id_token' => $idToken])
            ->assertOk()
            ->assertJsonPath('data.user.user_id', $buyerUser->user_id)
            ->assertJsonPath('data.user.phone', '+967772222222');

        $this->assertDatabaseCount('users', 1);
        $this->assertSame('firebase-uid-link-003', $buyerUser->refresh()->firebase_uid);
    }

    public function test_08_unverified_google_email_is_rejected(): void
    {
        $idToken = str_repeat('d', 32).'.unverified_email';
        $this->fakeVerifier->registerToken($idToken, [
            'uid' => 'firebase-uid-unverified-004',
            'email' => 'unverified@gmail.com',
            'email_verified' => false,
        ]);

        $this->postJson('/api/v1/auth/google', ['id_token' => $idToken])
            ->assertForbidden();

        $this->assertDatabaseMissing('users', ['email' => 'unverified@gmail.com']);
    }

    public function test_09_google_login_allows_active_farmer_and_rejects_admin_and_suspended_farmer(): void
    {
        $admin = User::factory()->admin()->create(['email' => 'admin.user@gmail.com']);
        $farmer = User::factory()->farmer()->create(['email' => 'farmer.user@gmail.com']);
        Farmer::factory()->create(['user_id' => $farmer->user_id]);
        $suspendedFarmer = User::factory()->farmer()->create([
            'email' => 'suspended.farmer@gmail.com',
            'account_status' => 'suspended',
        ]);
        Farmer::factory()->create(['user_id' => $suspendedFarmer->user_id]);

        $adminToken = str_repeat('e', 32).'.google_admin';
        $this->fakeVerifier->registerToken($adminToken, [
            'uid' => 'firebase-uid-admin-attempt',
            'email' => 'admin.user@gmail.com',
            'email_verified' => true,
        ]);

        $farmerToken = str_repeat('f', 32).'.google_farmer';
        $this->fakeVerifier->registerToken($farmerToken, [
            'uid' => 'firebase-uid-farmer-link',
            'email' => 'farmer.user@gmail.com',
            'email_verified' => true,
        ]);

        $suspendedToken = str_repeat('s', 32).'.google_farmer_suspended';
        $this->fakeVerifier->registerToken($suspendedToken, [
            'uid' => 'firebase-uid-farmer-suspended',
            'email' => 'suspended.farmer@gmail.com',
            'email_verified' => true,
        ]);

        // Admin MUST stay rejected
        $this->postJson('/api/v1/auth/google', ['id_token' => $adminToken])->assertForbidden();
        $this->assertNull($admin->refresh()->firebase_uid);

        // Suspended farmer MUST be rejected
        $this->postJson('/api/v1/auth/google', ['id_token' => $suspendedToken])->assertForbidden();
        $this->assertNull($suspendedFarmer->refresh()->firebase_uid);

        // Active farmer IS allowed, linked safely without duplicate user or spurious Buyer row
        $this->postJson('/api/v1/auth/google', ['id_token' => $farmerToken])
            ->assertOk()
            ->assertJsonPath('data.user.user_id', $farmer->user_id)
            ->assertJsonPath('data.user.role', 'farmer');

        $this->assertSame('firebase-uid-farmer-link', $farmer->refresh()->firebase_uid);
        $this->assertDatabaseMissing('buyers', ['user_id' => $farmer->user_id]);

        // Repeat login reuses linked farmer without duplication
        $this->postJson('/api/v1/auth/google', ['id_token' => $farmerToken])
            ->assertOk()
            ->assertJsonPath('data.user.user_id', $farmer->user_id);

        $this->assertDatabaseCount('users', 3);
        $this->assertDatabaseCount('farmers', 2);
    }

    public function test_10_duplicate_and_conflicting_firebase_uid_protection(): void
    {
        $buyerA = User::factory()->buyer()->create([
            'email' => 'buyera@gmail.com',
            'firebase_uid' => 'firebase-uid-shared-005',
        ]);
        Buyer::factory()->create(['user_id' => $buyerA->user_id]);

        $buyerB = User::factory()->buyer()->create([
            'email' => 'buyerb@gmail.com',
            'firebase_uid' => 'firebase-uid-original-b',
        ]);
        Buyer::factory()->create(['user_id' => $buyerB->user_id]);

        // Case A: Token carries Buyer A's UID with Buyer B's email -> 409 Conflict
        $conflictTokenA = str_repeat('g', 32).'.conflict_uid_email';
        $this->fakeVerifier->registerToken($conflictTokenA, [
            'uid' => 'firebase-uid-shared-005',
            'email' => 'buyerb@gmail.com',
            'email_verified' => true,
        ]);
        $this->postJson('/api/v1/auth/google', ['id_token' => $conflictTokenA])
            ->assertStatus(409);

        // Case B: Token carries a new UID with Buyer B's email (already linked to another UID) -> 409 Conflict
        $conflictTokenB = str_repeat('h', 32).'.conflict_relink';
        $this->fakeVerifier->registerToken($conflictTokenB, [
            'uid' => 'firebase-uid-different-999',
            'email' => 'buyerb@gmail.com',
            'email_verified' => true,
        ]);
        $this->postJson('/api/v1/auth/google', ['id_token' => $conflictTokenB])
            ->assertStatus(409);

        // Case C: SQLite UNIQUE constraint strictly forbids duplicate non-NULL firebase_uid
        $this->expectException(QueryException::class);
        User::query()->create([
            'username' => 'dup_uid_db',
            'first_name' => 'Dup',
            'last_name' => 'Uid',
            'email' => 'dupuid@example.com',
            'password_hash' => null,
            'phone' => null,
            'firebase_uid' => 'firebase-uid-shared-005',
            'role' => 'buyer',
            'account_status' => 'active',
            'registration_date' => now(),
        ]);
    }

    public function test_11_multiple_google_buyers_can_exist_with_null_phone_and_null_password(): void
    {
        $token1 = str_repeat('i', 32).'.google_null_1';
        $token2 = str_repeat('j', 32).'.google_null_2';

        $this->fakeVerifier->registerToken($token1, [
            'uid' => 'firebase-uid-null-1',
            'email' => 'nullbuyer1@gmail.com',
            'email_verified' => true,
            'name' => 'First Buyer',
        ]);
        $this->fakeVerifier->registerToken($token2, [
            'uid' => 'firebase-uid-null-2',
            'email' => 'nullbuyer2@gmail.com',
            'email_verified' => true,
            'name' => 'Second Buyer',
        ]);

        $this->postJson('/api/v1/auth/google', ['id_token' => $token1])->assertCreated();
        $this->postJson('/api/v1/auth/google', ['id_token' => $token2])->assertCreated();

        $this->assertSame(2, User::query()->whereNull('phone')->whereNull('password_hash')->count());
    }

    public function test_12_checkout_requires_phone_when_missing_and_saves_it_transactionally(): void
    {
        [$product] = $this->seedApprovedMarketplaceProduct();

        // Register Google buyer (phone = NULL)
        $googleToken = str_repeat('k', 32).'.google_checkout_buyer';
        $this->fakeVerifier->registerToken($googleToken, [
            'uid' => 'firebase-uid-checkout-006',
            'email' => 'checkout.google@gmail.com',
            'email_verified' => true,
            'name' => 'Checkout Buyer',
        ]);

        $authRes = $this->postJson('/api/v1/auth/google', ['id_token' => $googleToken])->assertCreated();
        $sanctumToken = $authRes->json('data.token');
        $buyerUserId = $authRes->json('data.user.user_id');

        // Step A: Empty cart + valid phone => checkout fails AND phone update rolls back atomically!
        $this->withToken($sanctumToken)
            ->postJson('/api/v1/reservation-orders', [
                'reservation_expires_at' => now()->addDays(2)->toISOString(),
                'phone' => '+967773333333',
            ])->assertUnprocessable()
            ->assertJsonValidationErrors(['cart']);

        $this->assertNull(User::query()->findOrFail($buyerUserId)->phone);

        // Add approved product to cart
        $this->withToken($sanctumToken)
            ->postJson('/api/v1/cart/items', [
                'product_id' => $product->product_id,
                'quantity' => 1000,
            ])->assertCreated();

        // Step B: Missing phone on checkout MUST fail 422
        $this->withToken($sanctumToken)
            ->postJson('/api/v1/reservation-orders', [
                'reservation_expires_at' => now()->addDays(2)->toISOString(),
            ])->assertUnprocessable()
            ->assertJsonValidationErrors(['phone']);

        // Step C: Valid phone on checkout succeeds, creates reservation order, and persists phone
        $this->withToken($sanctumToken)
            ->postJson('/api/v1/reservation-orders', [
                'reservation_expires_at' => now()->addDays(2)->toISOString(),
                'description' => 'Deliver to Sanaa',
                'phone' => '+967773333333',
            ])->assertCreated()
            ->assertJsonPath('data.order_status', 'pending')
            ->assertJsonPath('data.currency', 'USD')
            ->assertJsonPath('data.total_price', 1500);

        $this->assertSame('+967773333333', User::query()->findOrFail($buyerUserId)->phone);
    }

    public function test_13_checkout_uses_existing_saved_phone_without_requiring_phone_in_request(): void
    {
        [$product] = $this->seedApprovedMarketplaceProduct();

        $buyerUser = User::factory()->buyer()->create(['phone' => '+967774444444']);
        Buyer::factory()->create(['user_id' => $buyerUser->user_id]);

        Sanctum::actingAs($buyerUser);
        $this->postJson('/api/v1/cart/items', [
            'product_id' => $product->product_id,
            'quantity' => 2000,
        ])->assertCreated();

        // No phone field supplied — saved phone is used automatically
        $this->postJson('/api/v1/reservation-orders', [
            'reservation_expires_at' => now()->addDays(2)->toISOString(),
            'description' => 'Using saved phone',
        ])->assertCreated()
            ->assertJsonPath('data.order_status', 'pending')
            ->assertJsonPath('data.total_price', 3000);

        $this->assertSame('+967774444444', $buyerUser->refresh()->phone);
    }

    public function test_14_phone_uniqueness_is_enforced_during_registration_and_checkout(): void
    {
        [$product] = $this->seedApprovedMarketplaceProduct();

        User::factory()->buyer()->create(['phone' => '+967775555555']);

        // Registration rejects duplicate phone
        $this->postJson('/api/v1/auth/register', [
            'username' => 'dup_phone_reg',
            'first_name' => 'Dup',
            'last_name' => 'Phone',
            'email' => 'dupphone@example.com',
            'password' => 'StrongPass123',
            'phone' => '+967775555555',
            'role' => 'buyer',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['phone']);

        // Checkout rejects duplicate phone for a buyer without a saved phone
        $googleBuyerUser = User::query()->create([
            'username' => 'google_dup_phone',
            'first_name' => 'Google',
            'last_name' => 'Buyer',
            'email' => 'googledup@gmail.com',
            'password_hash' => null,
            'phone' => null,
            'firebase_uid' => 'firebase-uid-dup-phone',
            'role' => 'buyer',
            'account_status' => 'active',
            'registration_date' => now(),
        ]);
        Buyer::query()->create([
            'user_id' => $googleBuyerUser->user_id,
            'buyer_name' => 'Google Buyer',
            'profile_status' => 'incomplete',
        ]);

        Sanctum::actingAs($googleBuyerUser);
        $this->postJson('/api/v1/cart/items', [
            'product_id' => $product->product_id,
            'quantity' => 1000,
        ])->assertCreated();

        $this->postJson('/api/v1/reservation-orders', [
            'reservation_expires_at' => now()->addDays(2)->toISOString(),
            'phone' => '+967775555555',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['phone']);

        $this->assertNull($googleBuyerUser->refresh()->phone);
    }

    public function test_15_real_firebase_id_token_verifier_validates_rs256_signature_claims_and_unconfigured_state(): void
    {
        Cache::flush();

        // 1. Unconfigured FIREBASE_PROJECT_ID fails safely (503 via HTTP, never simulates auth)
        config(['firebase.project_id' => null]);
        $this->app->bind(FirebaseIdTokenVerifierInterface::class, FirebaseIdTokenVerifier::class);

        $this->postJson('/api/v1/auth/google', [
            'id_token' => 'header.payload.signature_placeholder_token',
        ])->assertStatus(503);

        try {
            app(FirebaseIdTokenVerifier::class)->verifyIdToken('a.b.c');
            $this->fail('Expected FirebaseNotConfiguredException when FIREBASE_PROJECT_ID is missing.');
        } catch (FirebaseNotConfiguredException) {
            $this->assertTrue(true);
        }

        // 2. Cryptographic RS256 verification with ephemeral RSA keypair + mocked Google X.509 cert response
        $opensslConfig = [
            'private_key_bits' => 2048,
            'private_key_type' => OPENSSL_KEYTYPE_RSA,
        ];
        $bundledCnf = dirname(PHP_BINARY).DIRECTORY_SEPARATOR.'extras'.DIRECTORY_SEPARATOR.'ssl'.DIRECTORY_SEPARATOR.'openssl.cnf';
        if (is_file($bundledCnf)) {
            $opensslConfig['config'] = $bundledCnf;
        }

        $keyResource = openssl_pkey_new($opensslConfig);
        $this->assertNotFalse($keyResource);

        $csr = openssl_csr_new(['commonName' => 'test-firebase'], $keyResource, $opensslConfig);
        $x509 = openssl_csr_sign($csr, null, $keyResource, 1, $opensslConfig);
        openssl_x509_export($x509, $certPem);
        openssl_pkey_export($keyResource, $privateKeyPem, null, $opensslConfig);

        config(['firebase.project_id' => 'agritech-test-project']);
        Http::fake([
            FirebaseIdTokenVerifier::CERTS_URL => Http::response(
                ['test-kid-1' => $certPem],
                200,
                ['Cache-Control' => 'public, max-age=3600'],
            ),
        ]);

        $now = time();
        $validJwt = $this->signRs256Jwt(
            ['alg' => 'RS256', 'typ' => 'JWT', 'kid' => 'test-kid-1'],
            [
                'iss' => 'https://securetoken.google.com/agritech-test-project',
                'aud' => 'agritech-test-project',
                'auth_time' => $now - 10,
                'sub' => 'real-rs256-uid-123',
                'iat' => $now - 5,
                'exp' => $now + 3600,
                'email' => 'Verified.RS256@Gmail.com',
                'email_verified' => true,
                'name' => 'RS256 Buyer',
                'firebase' => ['sign_in_provider' => 'google.com'],
            ],
            $privateKeyPem,
        );

        $claims = app(FirebaseIdTokenVerifier::class)->verifyIdToken($validJwt);
        $this->assertSame('real-rs256-uid-123', $claims['uid']);
        $this->assertSame('verified.rs256@gmail.com', $claims['email']);
        $this->assertTrue($claims['email_verified']);

        // Tampered token signature must fail
        $tamperedJwt = substr($validJwt, 0, -4).'AAAA';
        try {
            app(FirebaseIdTokenVerifier::class)->verifyIdToken($tamperedJwt);
            $this->fail('Tampered RS256 token must be rejected.');
        } catch (InvalidFirebaseIdTokenException) {
            $this->assertTrue(true);
        }

        // Expired token must fail
        $expiredJwt = $this->signRs256Jwt(
            ['alg' => 'RS256', 'typ' => 'JWT', 'kid' => 'test-kid-1'],
            [
                'iss' => 'https://securetoken.google.com/agritech-test-project',
                'aud' => 'agritech-test-project',
                'sub' => 'uid-expired',
                'iat' => $now - 7200,
                'exp' => $now - 300,
                'email' => 'expired@gmail.com',
                'email_verified' => true,
                'firebase' => ['sign_in_provider' => 'google.com'],
            ],
            $privateKeyPem,
        );
        try {
            app(FirebaseIdTokenVerifier::class)->verifyIdToken($expiredJwt);
            $this->fail('Expired token must be rejected.');
        } catch (InvalidFirebaseIdTokenException) {
            $this->assertTrue(true);
        }

        // Wrong audience must fail
        $wrongAudJwt = $this->signRs256Jwt(
            ['alg' => 'RS256', 'typ' => 'JWT', 'kid' => 'test-kid-1'],
            [
                'iss' => 'https://securetoken.google.com/agritech-test-project',
                'aud' => 'other-firebase-project',
                'sub' => 'uid-wrong-aud',
                'iat' => $now - 5,
                'exp' => $now + 3600,
                'email' => 'wrongaud@gmail.com',
                'email_verified' => true,
                'firebase' => ['sign_in_provider' => 'google.com'],
            ],
            $privateKeyPem,
        );
        try {
            app(FirebaseIdTokenVerifier::class)->verifyIdToken($wrongAudJwt);
            $this->fail('Wrong audience token must be rejected.');
        } catch (InvalidFirebaseIdTokenException) {
            $this->assertTrue(true);
        }

        // Wrong issuer must fail
        $wrongIssJwt = $this->signRs256Jwt(
            ['alg' => 'RS256', 'typ' => 'JWT', 'kid' => 'test-kid-1'],
            [
                'iss' => 'https://securetoken.google.com/evil-project',
                'aud' => 'agritech-test-project',
                'sub' => 'uid-wrong-iss',
                'iat' => $now - 5,
                'exp' => $now + 3600,
                'email' => 'wrongiss@gmail.com',
                'email_verified' => true,
                'firebase' => ['sign_in_provider' => 'google.com'],
            ],
            $privateKeyPem,
        );
        try {
            app(FirebaseIdTokenVerifier::class)->verifyIdToken($wrongIssJwt);
            $this->fail('Wrong issuer token must be rejected.');
        } catch (InvalidFirebaseIdTokenException) {
            $this->assertTrue(true);
        }
    }

    public function test_16_reservation_workflow_regression_works_via_primary_endpoint_and_preserves_stock_rules(): void
    {
        [$product, $farmer] = $this->seedApprovedMarketplaceProduct();

        $buyerUser = User::factory()->buyer()->create(['phone' => '+967776666666']);
        Buyer::factory()->create(['user_id' => $buyerUser->user_id]);

        Sanctum::actingAs($buyerUser);
        $this->postJson('/api/v1/cart/items', [
            'product_id' => $product->product_id,
            'quantity' => 3000, // 3.000 kg
        ])->assertCreated();

        $orderRes = $this->postJson('/api/v1/reservation-orders', [
            'reservation_expires_at' => now()->addDays(2)->toISOString(),
            'description' => 'Regression check via POST /reservation-orders',
        ])->assertCreated()
            ->assertJsonPath('data.currency', 'USD')
            ->assertJsonPath('data.total_price', 4500)
            ->assertJsonPath('data.display_totals.usd_minor', 4500)
            ->assertJsonPath('data.display_totals.yer_minor', 1125000)
            ->assertJsonPath('data.order_status', 'pending');

        $detailId = $orderRes->json('data.details.0.order_detail_id');
        // Stock is unchanged while pending
        $this->assertSame(10000, $product->refresh()->available_quantity);

        // Farmer confirms -> stock decrements
        Sanctum::actingAs($farmer->user);
        $this->patchJson("/api/v1/order-details/{$detailId}/status", ['item_status' => 'confirmed'])
            ->assertOk()
            ->assertJsonPath('data.reservation_order.order_status', 'confirmed');
        $this->assertSame(7000, $product->refresh()->available_quantity);

        // Buyer cancels confirmed item -> stock restores
        Sanctum::actingAs($buyerUser);
        $this->patchJson("/api/v1/order-details/{$detailId}/status", ['item_status' => 'cancelled'])
            ->assertOk()
            ->assertJsonPath('data.reservation_order.order_status', 'cancelled');
        $this->assertSame(10000, $product->refresh()->available_quantity);
    }

    /**
     * @return array{0: Product, 1: Farmer, 2: User}
     */
    private function seedApprovedMarketplaceProduct(): array
    {
        $admin = User::factory()->admin()->create();
        app(ExchangeRateService::class)->updateRate($admin, 2500000);

        $farmer = Farmer::factory()->create();
        $farm = Farm::factory()->create(['farmer_id' => $farmer->farmer_id]);

        $product = Product::query()->create([
            'farm_id' => $farm->farm_id,
            'product_name' => 'Harazi Specialty Coffee',
            'price' => 1500, // $15.00
            'currency' => 'USD',
            'available_quantity' => 10000, // 10.000 kg
            'unit_of_measure' => 'kg',
            'publication_status' => 'approved',
            'published_at' => now(),
        ]);

        return [$product, $farmer, $admin];
    }

    /**
     * @param  array<string, mixed>  $header
     * @param  array<string, mixed>  $payload
     */
    private function signRs256Jwt(array $header, array $payload, string $privateKeyPem): string
    {
        $encode = static fn (string $data): string => rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
        $headerB64 = $encode((string) json_encode($header));
        $payloadB64 = $encode((string) json_encode($payload));
        $signingInput = "{$headerB64}.{$payloadB64}";

        $signature = '';
        openssl_sign($signingInput, $signature, $privateKeyPem, OPENSSL_ALGO_SHA256);

        return "{$signingInput}.".$encode($signature);
    }
}
