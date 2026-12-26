<?php

namespace Tests\Feature;

use App\Contracts\Firebase\FirebaseIdTokenVerifierInterface;
use App\Models\Buyer;
use App\Models\Farmer;
use App\Models\User;
use App\Services\Firebase\FirebaseIdTokenVerifier;
use App\Services\Firebase\InvalidFirebaseIdTokenException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Tests\Fakes\FakeFirebaseIdTokenVerifier;
use Tests\TestCase;

class SocialAuthenticationTest extends TestCase
{
    use RefreshDatabase;

    private FakeFirebaseIdTokenVerifier $fakeVerifier;

    protected function setUp(): void
    {
        parent::setUp();

        $this->fakeVerifier = new FakeFirebaseIdTokenVerifier;
        $this->app->instance(FirebaseIdTokenVerifierInterface::class, $this->fakeVerifier);
    }

    public function test_facebook_authentication_creates_new_buyer_ignores_spoofed_fields_and_issues_sanctum_token(): void
    {
        $idToken = str_repeat('f', 32).'.facebook_new_buyer';
        $this->fakeVerifier->registerToken($idToken, [
            'uid' => 'fb-firebase-uid-001',
            'email' => 'Fatima.Buyer@FacebookMail.com',
            'email_verified' => true,
            'name' => 'Fatima Al-Yemeni',
            'sign_in_provider' => 'facebook.com',
        ]);

        // Attempt to spoof email, uid, and role=admin from client payload
        $response = $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $idToken,
            'email' => 'attacker@example.com',
            'uid' => 'spoofed-uid',
            'role' => 'admin',
        ])->assertCreated()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.token_type', 'Bearer')
            ->assertJsonPath('data.provider', 'facebook')
            ->assertJsonPath('data.user.email', 'fatima.buyer@facebookmail.com')
            ->assertJsonPath('data.user.first_name', 'Fatima')
            ->assertJsonPath('data.user.last_name', 'Al-Yemeni')
            ->assertJsonPath('data.user.role', 'buyer')
            ->assertJsonPath('data.user.phone', null)
            ->assertJsonPath('data.user.buyer.buyer_name', 'Fatima Al-Yemeni')
            ->assertJsonMissingPath('data.user.password_hash')
            ->assertJsonMissingPath('data.user.firebase_uid');

        $token = $response->json('data.token');
        $this->assertNotEmpty($token);

        $user = User::query()->where('email', 'fatima.buyer@facebookmail.com')->firstOrFail();
        $this->assertSame('fb-firebase-uid-001', $user->firebase_uid);
        $this->assertNull($user->password_hash);
        $this->assertNull($user->phone);
        $this->assertSame('buyer', $user->role);

        // Issued Sanctum token works on protected endpoints
        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertOk()
            ->assertJsonPath('data.email', 'fatima.buyer@facebookmail.com');

        // Logout revokes the Sanctum token
        $this->withToken($token)
            ->postJson('/api/v1/auth/logout')
            ->assertOk();

        $this->assertDatabaseCount('personal_access_tokens', 0);

        // Reset auth guard cache and verify revoked token is rejected
        $this->app['auth']->forgetGuards();
        $this->withToken($token)
            ->getJson('/api/v1/auth/me')
            ->assertUnauthorized();
    }

    public function test_google_authentication_works_via_unified_social_and_legacy_google_endpoints(): void
    {
        $idToken = str_repeat('g', 32).'.google_unified';
        $this->fakeVerifier->registerToken($idToken, [
            'uid' => 'google-unified-uid-001',
            'email' => 'unified.google@gmail.com',
            'email_verified' => true,
            'given_name' => 'Salma',
            'family_name' => 'Harazi',
            'sign_in_provider' => 'google.com',
        ]);

        // Create via unified endpoint
        $first = $this->postJson('/api/v1/auth/social', [
            'provider' => 'google',
            'id_token' => $idToken,
        ])->assertCreated()
            ->assertJsonPath('data.provider', 'google')
            ->assertJsonPath('data.user.role', 'buyer');

        $userId = $first->json('data.user.user_id');

        // Repeat via legacy /auth/google endpoint reuses same buyer without duplication
        $this->postJson('/api/v1/auth/google', [
            'id_token' => $idToken,
        ])->assertOk()
            ->assertJsonPath('data.provider', 'google')
            ->assertJsonPath('data.user.user_id', $userId);

        $this->assertDatabaseCount('users', 1);
        $this->assertDatabaseCount('buyers', 1);
    }

    public function test_invalid_token_and_provider_mismatch_are_rejected_with_401(): void
    {
        // Unknown / invalid token
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => str_repeat('x', 32).'.invalid_token',
        ])->assertUnauthorized();

        // Client claims provider=facebook, but verified token has google.com
        $googleToken = str_repeat('m', 32).'.actually_google';
        $this->fakeVerifier->registerToken($googleToken, [
            'uid' => 'uid-mismatch-google',
            'email' => 'mismatch@gmail.com',
            'email_verified' => true,
            'sign_in_provider' => 'google.com',
        ]);

        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $googleToken,
        ])->assertUnauthorized();

        // Client calls /auth/google with a facebook.com token
        $fbToken = str_repeat('n', 32).'.actually_facebook';
        $this->fakeVerifier->registerToken($fbToken, [
            'uid' => 'uid-mismatch-fb',
            'email' => 'mismatch@fb.com',
            'email_verified' => true,
            'sign_in_provider' => 'facebook.com',
        ]);

        $this->postJson('/api/v1/auth/google', [
            'id_token' => $fbToken,
        ])->assertUnauthorized();

        $this->assertDatabaseCount('users', 0);
    }

    public function test_unsupported_provider_is_rejected_in_request_and_token_claims(): void
    {
        // Unsupported provider field in request body -> 422
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'twitter',
            'id_token' => str_repeat('t', 32).'.twitter_token',
        ])->assertUnprocessable()
            ->assertJsonValidationErrors(['provider']);

        // Supported provider field in request, but token has unsupported Firebase sign_in_provider -> 401
        $anonToken = str_repeat('a', 32).'.anonymous_provider';
        $this->fakeVerifier->registerToken($anonToken, [
            'uid' => 'uid-anon-001',
            'email' => 'anon@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'anonymous',
        ]);

        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $anonToken,
        ])->assertUnauthorized();
    }

    public function test_facebook_unverified_or_missing_email_is_rejected_without_creating_or_linking_account(): void
    {
        $existingBuyer = User::factory()->buyer()->create([
            'email' => 'unverified.fb@example.com',
            'firebase_uid' => null,
        ]);
        Buyer::factory()->create(['user_id' => $existingBuyer->user_id]);

        // Case A: Unverified email matching an existing buyer MUST NOT link
        $unverifiedToken = str_repeat('u', 32).'.fb_unverified';
        $this->fakeVerifier->registerToken($unverifiedToken, [
            'uid' => 'fb-uid-unverified-001',
            'email' => 'unverified.fb@example.com',
            'email_verified' => false,
            'sign_in_provider' => 'facebook.com',
        ]);

        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $unverifiedToken,
        ])->assertForbidden()
            ->assertJsonPath('message', 'A verified email address from Facebook is required to sign in. Please verify your email address on Facebook and grant email permission, or sign in with email and password.');

        $this->assertNull($existingBuyer->refresh()->firebase_uid);

        // Case B: Facebook token omitting email altogether MUST NOT create incomplete account
        $missingEmailToken = str_repeat('v', 32).'.fb_no_email';
        $this->fakeVerifier->registerToken($missingEmailToken, [
            'uid' => 'fb-uid-no-email-002',
            'email' => null,
            'email_verified' => false,
            'name' => 'No Email User',
            'sign_in_provider' => 'facebook.com',
        ]);

        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $missingEmailToken,
        ])->assertForbidden();

        $this->assertDatabaseMissing('users', ['firebase_uid' => 'fb-uid-no-email-002']);
    }

    public function test_facebook_links_existing_verified_email_buyer_and_prevents_duplicates(): void
    {
        $existingBuyer = User::factory()->buyer()->create([
            'email' => 'buyer.link@example.com',
            'phone' => '+967778888881',
            'firebase_uid' => null,
        ]);
        Buyer::factory()->create(['user_id' => $existingBuyer->user_id]);

        $fbToken = str_repeat('l', 32).'.fb_link_existing';
        $this->fakeVerifier->registerToken($fbToken, [
            'uid' => 'fb-uid-linked-100',
            'email' => 'BUYER.LINK@Example.com',
            'email_verified' => true,
            'sign_in_provider' => 'facebook.com',
        ]);

        // First Facebook login links existing buyer
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $fbToken,
        ])->assertOk()
            ->assertJsonPath('data.provider', 'facebook')
            ->assertJsonPath('data.user.user_id', $existingBuyer->user_id)
            ->assertJsonPath('data.user.phone', '+967778888881');

        $this->assertSame('fb-uid-linked-100', $existingBuyer->refresh()->firebase_uid);
        $this->assertDatabaseCount('users', 1);
        $this->assertDatabaseCount('buyers', 1);

        // Second Facebook login returns same buyer without duplication
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $fbToken,
        ])->assertOk()
            ->assertJsonPath('data.user.user_id', $existingBuyer->user_id);

        $this->assertDatabaseCount('users', 1);
    }

    public function test_facebook_social_authentication_rejects_farmer_and_admin_accounts(): void
    {
        $farmer = User::factory()->farmer()->create(['email' => 'farmer.fb@example.com']);
        Farmer::factory()->create(['user_id' => $farmer->user_id]);

        $admin = User::factory()->admin()->create(['email' => 'admin.fb@example.com']);

        $farmerToken = str_repeat('p', 32).'.fb_farmer';
        $this->fakeVerifier->registerToken($farmerToken, [
            'uid' => 'fb-uid-farmer-attempt',
            'email' => 'farmer.fb@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'facebook.com',
        ]);

        $adminToken = str_repeat('q', 32).'.fb_admin';
        $this->fakeVerifier->registerToken($adminToken, [
            'uid' => 'fb-uid-admin-attempt',
            'email' => 'admin.fb@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'facebook.com',
        ]);

        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $farmerToken,
        ])->assertForbidden();

        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $adminToken,
        ])->assertForbidden();

        $this->assertNull($farmer->refresh()->firebase_uid);
        $this->assertNull($admin->refresh()->firebase_uid);
    }

    public function test_google_unified_social_allows_farmer_rejects_admin_and_never_creates_admin(): void
    {
        $farmer = User::factory()->farmer()->create(['email' => 'farmer.google@example.com']);
        Farmer::factory()->create(['user_id' => $farmer->user_id]);
        $admin = User::factory()->admin()->create(['email' => 'admin.google@example.com']);

        $farmerToken = str_repeat('k', 32).'.google_farmer_unified';
        $this->fakeVerifier->registerToken($farmerToken, [
            'uid' => 'google-uid-farmer-unified',
            'email' => 'farmer.google@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'google.com',
        ]);

        $adminToken = str_repeat('j', 32).'.google_admin_unified';
        $this->fakeVerifier->registerToken($adminToken, [
            'uid' => 'google-uid-admin-unified',
            'email' => 'admin.google@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'google.com',
        ]);

        $newUserToken = str_repeat('h', 32).'.google_new_spoof_admin';
        $this->fakeVerifier->registerToken($newUserToken, [
            'uid' => 'google-uid-new-spoof',
            'email' => 'new.spoof@example.com',
            'email_verified' => true,
            'name' => 'New User',
            'sign_in_provider' => 'google.com',
        ]);

        // Farmer allowed & role preserved; no buyer profile created
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'google',
            'id_token' => $farmerToken,
            'role' => 'admin',
        ])->assertOk()
            ->assertJsonPath('data.user.user_id', $farmer->user_id)
            ->assertJsonPath('data.user.role', 'farmer');
        $this->assertSame('google-uid-farmer-unified', $farmer->refresh()->firebase_uid);
        $this->assertDatabaseMissing('buyers', ['user_id' => $farmer->user_id]);

        // Admin strictly rejected
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'google',
            'id_token' => $adminToken,
        ])->assertForbidden();
        $this->assertNull($admin->refresh()->firebase_uid);

        // Brand-new Google user spoofing role=admin MUST become buyer (web marketplace)
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'google',
            'id_token' => $newUserToken,
            'role' => 'admin',
        ])->assertCreated()
            ->assertJsonPath('data.user.role', 'buyer');
    }

    public function test_mobile_google_auth_creates_farmers_only_and_rejects_existing_buyer_and_admin(): void
    {
        $existingFarmer = User::factory()->farmer()->create(['email' => 'existing.mobile.farmer@example.com']);
        Farmer::factory()->create(['user_id' => $existingFarmer->user_id]);

        $existingBuyer = User::factory()->buyer()->create(['email' => 'existing.mobile.buyer@example.com']);
        Buyer::factory()->create(['user_id' => $existingBuyer->user_id]);

        $existingAdmin = User::factory()->admin()->create(['email' => 'existing.mobile.admin@example.com']);

        $newFarmerToken = str_repeat('m', 32).'.google_mobile_new_farmer';
        $this->fakeVerifier->registerToken($newFarmerToken, [
            'uid' => 'google-uid-mobile-new-farmer',
            'email' => 'brandnew.farmer@example.com',
            'email_verified' => true,
            'name' => 'Saleh',
            'sign_in_provider' => 'google.com',
        ]);

        $existingFarmerToken = str_repeat('n', 32).'.google_mobile_existing_farmer';
        $this->fakeVerifier->registerToken($existingFarmerToken, [
            'uid' => 'google-uid-mobile-existing-farmer',
            'email' => 'existing.mobile.farmer@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'google.com',
        ]);

        $existingBuyerToken = str_repeat('o', 32).'.google_mobile_existing_buyer';
        $this->fakeVerifier->registerToken($existingBuyerToken, [
            'uid' => 'google-uid-mobile-existing-buyer',
            'email' => 'existing.mobile.buyer@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'google.com',
        ]);

        $existingAdminToken = str_repeat('p', 32).'.google_mobile_existing_admin';
        $this->fakeVerifier->registerToken($existingAdminToken, [
            'uid' => 'google-uid-mobile-existing-admin',
            'email' => 'existing.mobile.admin@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'google.com',
        ]);

        // 1. New mobile Google account creates farmer (ignoring spoofed buyer/admin role)
        $created = $this->withHeaders(['X-Client-Platform' => 'mobile'])
            ->postJson('/api/v1/auth/social', [
                'provider' => 'google',
                'id_token' => $newFarmerToken,
                'role' => 'buyer',
            ])
            ->assertCreated()
            ->assertJsonPath('message', 'Farmer account created and logged in with Google successfully.')
            ->assertJsonPath('data.user.role', 'farmer')
            ->assertJsonPath('data.user.last_name', 'Farmer')
            ->assertJsonPath('data.user.buyer', null);
        $newFarmerId = (int) $created->json('data.user.user_id');
        $this->assertNotNull($created->json('data.user.farmer'));
        $this->assertDatabaseHas('farmers', ['user_id' => $newFarmerId]);
        $this->assertDatabaseMissing('buyers', ['user_id' => $newFarmerId]);
        $this->assertNotNull(User::find($newFarmerId)?->email_verified_at);

        // Repeat login reuses same farmer (no duplicate)
        $this->withHeaders(['X-Client-Platform' => 'mobile'])
            ->postJson('/api/v1/auth/social', [
                'provider' => 'google',
                'id_token' => $newFarmerToken,
            ])
            ->assertOk()
            ->assertJsonPath('data.user.user_id', $newFarmerId);

        // 2. Existing farmer links firebase_uid safely
        $this->withHeaders(['X-Client-Platform' => 'mobile'])
            ->postJson('/api/v1/auth/social', [
                'provider' => 'google',
                'id_token' => $existingFarmerToken,
            ])
            ->assertOk()
            ->assertJsonPath('data.user.user_id', $existingFarmer->user_id)
            ->assertJsonPath('data.user.role', 'farmer');
        $this->assertSame('google-uid-mobile-existing-farmer', $existingFarmer->refresh()->firebase_uid);
        $this->assertDatabaseMissing('buyers', ['user_id' => $existingFarmer->user_id]);

        // 3. Existing buyer rejected (403) without linking or conversion
        $this->withHeaders(['X-Client-Platform' => 'mobile'])
            ->postJson('/api/v1/auth/social', [
                'provider' => 'google',
                'id_token' => $existingBuyerToken,
            ])
            ->assertForbidden()
            ->assertJsonPath('message', 'Buyer accounts use the web marketplace. This mobile app is for farmers only.');
        $this->assertSame('buyer', $existingBuyer->refresh()->role);
        $this->assertNull($existingBuyer->firebase_uid);
        $this->assertDatabaseHas('buyers', ['user_id' => $existingBuyer->user_id]);

        // 4. Existing admin rejected (403)
        $this->withHeaders(['X-Client-Platform' => 'mobile'])
            ->postJson('/api/v1/auth/social', [
                'provider' => 'google',
                'id_token' => $existingAdminToken,
            ])
            ->assertForbidden();
        $this->assertNull($existingAdmin->refresh()->firebase_uid);

        // 5. Mobile email/password registration rejects buyer and admin (422) and creates farmer
        $this->withHeaders(['X-Client-Platform' => 'mobile'])
            ->postJson('/api/v1/auth/register', [
                'username' => 'mob_buyer_blocked',
                'first_name' => 'Test',
                'last_name' => 'Buyer',
                'email' => 'mob.buyer.blocked@example.com',
                'password' => 'Password123',
                'role' => 'buyer',
            ])->assertStatus(422);

        $this->withHeaders(['X-Client-Platform' => 'mobile'])
            ->postJson('/api/v1/auth/register', [
                'username' => 'mob_admin_blocked',
                'first_name' => 'Test',
                'last_name' => 'Admin',
                'email' => 'mob.admin.blocked@example.com',
                'password' => 'Password123',
                'role' => 'admin',
            ])->assertStatus(422);

        $this->withHeaders(['X-Client-Platform' => 'mobile'])
            ->postJson('/api/v1/auth/register', [
                'username' => 'mob_farmer_default',
                'first_name' => 'Ali',
                'last_name' => 'Farmer',
                'email' => 'mob.farmer.default@example.com',
                'password' => 'Password123',
            ])->assertCreated()
            ->assertJsonPath('data.user.role', 'farmer');

        // 6. Web marketplace (no mobile header) still registers buyers
        $this->defaultHeaders = [];
        $this->postJson('/api/v1/auth/register', [
            'username' => 'web_buyer_ok',
            'first_name' => 'Mona',
            'last_name' => 'Buyer',
            'email' => 'web.buyer.ok@example.com',
            'password' => 'Password123',
            'role' => 'buyer',
        ])->assertCreated()
            ->assertJsonPath('data.user.role', 'buyer');
    }

    public function test_facebook_rejects_conflicting_firebase_uid_links(): void
    {
        $buyerA = User::factory()->buyer()->create([
            'email' => 'fb-a@example.com',
            'firebase_uid' => 'fb-uid-owner-a',
        ]);
        Buyer::factory()->create(['user_id' => $buyerA->user_id]);

        $buyerB = User::factory()->buyer()->create([
            'email' => 'fb-b@example.com',
            'firebase_uid' => 'fb-uid-owner-b',
        ]);
        Buyer::factory()->create(['user_id' => $buyerB->user_id]);

        // Buyer B's email with a different UID -> 409 Conflict
        $relinkToken = str_repeat('r', 32).'.fb_relink_conflict';
        $this->fakeVerifier->registerToken($relinkToken, [
            'uid' => 'fb-uid-brand-new',
            'email' => 'fb-b@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'facebook.com',
        ]);

        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $relinkToken,
        ])->assertStatus(409);

        // Buyer A's UID with Buyer B's email -> 409 Conflict
        $crossUidToken = str_repeat('s', 32).'.fb_cross_uid';
        $this->fakeVerifier->registerToken($crossUidToken, [
            'uid' => 'fb-uid-owner-a',
            'email' => 'fb-b@example.com',
            'email_verified' => true,
            'sign_in_provider' => 'facebook.com',
        ]);

        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $crossUidToken,
        ])->assertStatus(409);
    }

    public function test_real_firebase_id_token_verifier_accepts_facebook_rs256_and_rejects_unsupported_provider(): void
    {
        Cache::flush();
        $this->app->bind(FirebaseIdTokenVerifierInterface::class, FirebaseIdTokenVerifier::class);

        // Unconfigured FIREBASE_PROJECT_ID returns 503 via /auth/social
        config(['firebase.project_id' => null]);
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => str_repeat('z', 32).'.unconfigured',
        ])->assertStatus(503);

        // Ephemeral RS256 keypair + mocked Google X.509 cert endpoint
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

        $csr = openssl_csr_new(['commonName' => 'test-firebase-social'], $keyResource, $opensslConfig);
        $x509 = openssl_csr_sign($csr, null, $keyResource, 1, $opensslConfig);
        openssl_x509_export($x509, $certPem);
        openssl_pkey_export($keyResource, $privateKeyPem, null, $opensslConfig);

        config(['firebase.project_id' => 'agritech-social-test']);
        Http::fake([
            FirebaseIdTokenVerifier::CERTS_URL => Http::response(
                ['fb-kid-1' => $certPem],
                200,
                ['Cache-Control' => 'public, max-age=3600'],
            ),
        ]);

        $now = time();
        $facebookJwt = $this->signRs256Jwt(
            ['alg' => 'RS256', 'typ' => 'JWT', 'kid' => 'fb-kid-1'],
            [
                'iss' => 'https://securetoken.google.com/agritech-social-test',
                'aud' => 'agritech-social-test',
                'auth_time' => $now - 10,
                'sub' => 'real-rs256-fb-uid',
                'iat' => $now - 5,
                'exp' => $now + 3600,
                'email' => 'RS256.Facebook@Example.com',
                'email_verified' => true,
                'name' => 'Facebook RS256 Buyer',
                'firebase' => ['sign_in_provider' => 'facebook.com'],
            ],
            $privateKeyPem,
        );

        // Full HTTP flow through real RS256 verifier
        $this->postJson('/api/v1/auth/social', [
            'provider' => 'facebook',
            'id_token' => $facebookJwt,
        ])->assertCreated()
            ->assertJsonPath('data.provider', 'facebook')
            ->assertJsonPath('data.user.email', 'rs256.facebook@example.com')
            ->assertJsonPath('data.user.role', 'buyer');

        // Unsupported sign_in_provider ('password') inside valid RS256 token MUST be rejected
        $passwordProviderJwt = $this->signRs256Jwt(
            ['alg' => 'RS256', 'typ' => 'JWT', 'kid' => 'fb-kid-1'],
            [
                'iss' => 'https://securetoken.google.com/agritech-social-test',
                'aud' => 'agritech-social-test',
                'sub' => 'uid-password-provider',
                'iat' => $now - 5,
                'exp' => $now + 3600,
                'email' => 'pw@example.com',
                'email_verified' => true,
                'firebase' => ['sign_in_provider' => 'password'],
            ],
            $privateKeyPem,
        );

        try {
            app(FirebaseIdTokenVerifier::class)->verifyIdToken($passwordProviderJwt);
            $this->fail('Firebase token with sign_in_provider=password must be rejected.');
        } catch (InvalidFirebaseIdTokenException) {
            $this->assertTrue(true);
        }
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
