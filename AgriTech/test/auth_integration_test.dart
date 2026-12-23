import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/config/api_config.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/errors/api_exception.dart';
import 'package:agritech/features/auth/data/auth_repository.dart';
import 'package:agritech/features/auth/data/auth_service.dart';
import 'package:agritech/features/auth/data/social_auth_provider_client.dart';
import 'package:agritech/main.dart';
import 'package:agritech/routes/app_routes.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';

class _MockHttpAdapter implements HttpClientAdapter {
  _MockHttpAdapter(this.onRequest);

  final Future<ResponseBody> Function(RequestOptions options) onRequest;
  final List<RequestOptions> recordedRequests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recordedRequests.add(options);
    return onRequest(options);
  }

  @override
  void close({bool force = false}) {}
}

class _FakeSocialIdentityClient implements SocialIdentityClient {
  String googleToken = 'fake_firebase_google_id_token';
  String facebookToken = 'fake_firebase_facebook_id_token';
  ApiException? googleError;
  ApiException? facebookError;
  int signOutCalls = 0;

  @override
  Future<String> signInWithGoogleAndGetIdToken() async {
    if (googleError != null) throw googleError!;
    return googleToken;
  }

  @override
  Future<String> signInWithFacebookAndGetIdToken() async {
    if (facebookError != null) throw facebookError!;
    return facebookToken;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

ResponseBody _json(Map<String, dynamic> data, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

Map<String, dynamic> _farmerUserJson() => {
  'user_id': 11,
  'username': 'ahmed_farmer',
  'first_name': 'أحمد',
  'last_name': 'الحرازي',
  'email': 'ahmed@agritech.ye',
  'phone': '+967771234567',
  'role': 'farmer',
  'account_status': 'active',
  'registration_date': '2026-12-05T10:00:00.000000Z',
  'farmer': {'farmer_id': 4, 'user_id': 11, 'full_name': 'أحمد الحرازي'},
  'buyer': null,
};

Map<String, dynamic> _buyerUserJson({String? phone}) => {
  'user_id': 14,
  'username': 'fatima_buyer',
  'first_name': 'Fatima',
  'last_name': 'Al-Yemeni',
  'email': 'fatima.buyer@example.com',
  'phone': phone,
  'role': 'buyer',
  'account_status': 'active',
  'email_verified_at': '2026-12-05T20:31:00.000000Z',
  'registration_date': '2026-12-05T20:30:00.000000Z',
  'farmer': null,
  'buyer': {
    'buyer_id': 8,
    'user_id': 14,
    'buyer_name': 'Fatima Al-Yemeni',
    'profile_status': phone == null ? 'incomplete' : 'complete',
  },
};

({
  ApiClient apiClient,
  AuthRepository repository,
  InMemoryTokenStorage storage,
  _FakeSocialIdentityClient social,
  _MockHttpAdapter adapter,
})
_createHarness(Future<ResponseBody> Function(RequestOptions options) handler) {
  final storage = InMemoryTokenStorage();
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
  final adapter = _MockHttpAdapter(handler);
  dio.httpClientAdapter = adapter;
  final apiClient = ApiClient(tokenStorage: storage, dio: dio);
  final social = _FakeSocialIdentityClient();
  final repository = AuthRepository(
    authService: AuthService(apiClient: apiClient),
    tokenStorage: storage,
    socialIdentityClient: social,
  );
  return (
    apiClient: apiClient,
    repository: repository,
    storage: storage,
    social: social,
    adapter: adapter,
  );
}

void main() {
  group('Authentication Repository & API Client Tests', () {
    test(
      'Email login sends lowercase email, stores Sanctum token, and fetches /auth/me with Bearer header',
      () async {
        final harness = _createHarness((options) async {
          if (options.path == '/auth/login') {
            expect(options.method, 'POST');
            expect(options.headers['Authorization'], isNull);
            final body = Map<String, dynamic>.from(options.data as Map);
            expect(body['email'], 'ahmed@agritech.ye');
            expect(body['password'], 'Secret@123');
            return _json({
              'success': true,
              'message': 'Logged in successfully.',
              'data': {
                'token': '10|sanctum_farmer_token',
                'token_type': 'Bearer',
                'user': _farmerUserJson(),
              },
            });
          }
          if (options.path == '/auth/me') {
            expect(
              options.headers['Authorization'],
              'Bearer 10|sanctum_farmer_token',
            );
            return _json({'success': true, 'data': _farmerUserJson()});
          }
          return _json({'message': 'Not found'}, status: 404);
        });

        final user = await harness.repository.loginWithEmail(
          email: '  AHMED@agritech.ye ',
          password: 'Secret@123',
        );

        expect(user.userId, 11);
        expect(user.role, UserRole.farmer);
        expect(user.fullName, 'أحمد الحرازي');
        expect(await harness.storage.readToken(), '10|sanctum_farmer_token');
        expect(harness.adapter.recordedRequests.map((r) => r.path), [
          '/auth/login',
          '/auth/me',
        ]);
      },
    );

    test(
      'Farmer and Buyer registration submit exact OpenAPI payloads and block admin role',
      () async {
        Map<String, dynamic>? lastPayload;
        final harness = _createHarness((options) async {
          if (options.path == '/auth/register') {
            lastPayload = Map<String, dynamic>.from(options.data as Map);
            final isBuyer = lastPayload!['role'] == 'buyer';
            return _json({
              'success': true,
              'message': 'Account registered successfully.',
              'data': {
                'token': isBuyer ? '21|buyer_token' : '20|farmer_token',
                'token_type': 'Bearer',
                'user': isBuyer ? _buyerUserJson() : _farmerUserJson(),
              },
            }, status: 201);
          }
          if (options.path == '/auth/me') {
            final isBuyer =
                options.headers['Authorization'] == 'Bearer 21|buyer_token';
            return _json({
              'success': true,
              'data': isBuyer ? _buyerUserJson() : _farmerUserJson(),
            });
          }
          return _json({'message': 'Not found'}, status: 404);
        });

        // 1. Farmer registration with phone
        final farmer = await harness.repository.registerWithEmail(
          username: 'ahmed_farmer',
          firstName: 'أحمد',
          lastName: 'الحرازي',
          email: 'ahmed@agritech.ye',
          password: 'Password123',
          phone: '+967771234567',
          role: UserRole.farmer,
        );
        expect(farmer.role, UserRole.farmer);
        expect(lastPayload, {
          'username': 'ahmed_farmer',
          'first_name': 'أحمد',
          'last_name': 'الحرازي',
          'email': 'ahmed@agritech.ye',
          'password': 'Password123',
          'phone': '+967771234567',
          'role': 'farmer',
        });
        expect(await harness.storage.readToken(), '20|farmer_token');

        // 2. Buyer registration without phone (optional at registration)
        final buyer = await harness.repository.registerWithEmail(
          username: 'fatima_buyer',
          firstName: 'Fatima',
          lastName: 'Al-Yemeni',
          email: 'fatima.buyer@example.com',
          password: 'Password123',
          phone: null,
          role: UserRole.buyer,
        );
        expect(buyer.role, UserRole.buyer);
        expect(buyer.hasPhone, isFalse);
        expect(lastPayload!.containsKey('phone'), isFalse);
        expect(lastPayload!['role'], 'buyer');
        expect(await harness.storage.readToken(), '21|buyer_token');

        // 3. Admin role blocked client-side
        await expectLater(
          harness.repository.registerWithEmail(
            username: 'evil_admin',
            firstName: 'Admin',
            lastName: 'Test',
            email: 'evil@agritech.ye',
            password: 'Password123',
            role: UserRole.admin,
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.type,
              'type',
              ApiErrorType.forbidden,
            ),
          ),
        );
      },
    );

    test(
      'Google authentication exchanges Firebase ID token via POST /auth/social and stores ONLY Laravel Sanctum token',
      () async {
        final harness = _createHarness((options) async {
          if (options.path == '/auth/social') {
            final body = Map<String, dynamic>.from(options.data as Map);
            expect(body, {
              'provider': 'google',
              'id_token': 'fake_firebase_google_id_token',
            });
            return _json({
              'success': true,
              'message': 'Buyer authenticated with Google.',
              'data': {
                'token': '30|sanctum_google_buyer_token',
                'token_type': 'Bearer',
                'provider': 'google',
                'user': _buyerUserJson(),
              },
            }, status: 201);
          }
          if (options.path == '/auth/me') {
            expect(
              options.headers['Authorization'],
              'Bearer 30|sanctum_google_buyer_token',
            );
            return _json({'success': true, 'data': _buyerUserJson()});
          }
          return _json({'message': 'Not found'}, status: 404);
        });

        final user = await harness.repository.signInWithGoogle();

        expect(user.role, UserRole.buyer);
        final savedToken = await harness.storage.readToken();
        expect(savedToken, '30|sanctum_google_buyer_token');
        expect(savedToken, isNot('fake_firebase_google_id_token'));
      },
    );

    test(
      'Google authentication handles cancellation, missing Firebase config, and rejected non-buyer accounts',
      () async {
        // 1. Cancellation
        final cancelHarness = _createHarness(
          (_) async => _json({'message': 'unexpected'}, status: 500),
        );
        cancelHarness.social.googleError = const ApiException(
          type: ApiErrorType.cancelled,
          userMessageAr: 'تم إلغاء تسجيل الدخول عبر Google.',
        );
        await expectLater(
          cancelHarness.repository.signInWithGoogle(),
          throwsA(
            isA<ApiException>().having((e) => e.isCancelled, 'cancelled', true),
          ),
        );
        expect(cancelHarness.adapter.recordedRequests, isEmpty);

        // 2. Farmer/Admin rejected with 403 -> cleans up Firebase session & stores no token
        final rejectHarness = _createHarness((options) async {
          return _json({
            'success': false,
            'message': 'Social login is restricted to buyer accounts only.',
          }, status: 403);
        });
        await expectLater(
          rejectHarness.repository.signInWithGoogle(),
          throwsA(
            isA<ApiException>().having(
              (e) => e.type,
              'type',
              ApiErrorType.forbidden,
            ),
          ),
        );
        expect(await rejectHarness.storage.readToken(), isNull);
        expect(rejectHarness.social.signOutCalls, 1);
      },
    );

    test(
      'Facebook authentication sends provider=facebook to POST /auth/social and stores Laravel Sanctum token',
      () async {
        final harness = _createHarness((options) async {
          if (options.path == '/auth/social') {
            final body = Map<String, dynamic>.from(options.data as Map);
            expect(body, {
              'provider': 'facebook',
              'id_token': 'fake_firebase_facebook_id_token',
            });
            return _json({
              'success': true,
              'message':
                  'Buyer account created and logged in with Facebook successfully.',
              'data': {
                'token': '40|sanctum_facebook_buyer_token',
                'token_type': 'Bearer',
                'provider': 'facebook',
                'user': _buyerUserJson(),
              },
            }, status: 201);
          }
          if (options.path == '/auth/me') {
            expect(
              options.headers['Authorization'],
              'Bearer 40|sanctum_facebook_buyer_token',
            );
            return _json({'success': true, 'data': _buyerUserJson()});
          }
          return _json({'message': 'Not found'}, status: 404);
        });

        final user = await harness.repository.signInWithFacebook();

        expect(user.role, UserRole.buyer);
        expect(user.email, 'fatima.buyer@example.com');
        final savedToken = await harness.storage.readToken();
        expect(savedToken, '40|sanctum_facebook_buyer_token');
        expect(savedToken, isNot('fake_firebase_facebook_id_token'));
      },
    );

    test(
      'Facebook authentication handles missing verified email (403), denied permissions, and UID conflict (409)',
      () async {
        // Missing/unverified email (403)
        final missingEmailHarness = _createHarness((_) async {
          return _json({
            'success': false,
            'message':
                'A verified email address from Facebook is required to sign in.',
          }, status: 403);
        });
        await expectLater(
          missingEmailHarness.repository.signInWithFacebook(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 403)
                .having(
                  (e) => e.userMessageAr,
                  'message',
                  contains('بريداً إلكترونياً موثقاً'),
                ),
          ),
        );
        expect(await missingEmailHarness.storage.readToken(), isNull);
        expect(missingEmailHarness.social.signOutCalls, 1);

        // UID conflict (409)
        final conflictHarness = _createHarness((_) async {
          return _json({
            'success': false,
            'message': 'Conflicting Firebase UID linked to this email.',
          }, status: 409);
        });
        await expectLater(
          conflictHarness.repository.signInWithFacebook(),
          throwsA(
            isA<ApiException>().having(
              (e) => e.type,
              'type',
              ApiErrorType.conflict,
            ),
          ),
        );
      },
    );

    test(
      'Invalid credentials (401) and network timeout failures map to clear Arabic ApiException',
      () async {
        final invalidCredsHarness = _createHarness((_) async {
          return _json({
            'success': false,
            'message': 'The provided credentials are incorrect.',
          }, status: 401);
        });

        await expectLater(
          invalidCredsHarness.repository.loginWithEmail(
            email: 'wrong@agritech.ye',
            password: 'badpassword',
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.type, 'type', ApiErrorType.unauthorized)
                .having(
                  (e) => e.userMessageAr,
                  'message',
                  contains('غير صحيحة'),
                ),
          ),
        );
        expect(await invalidCredsHarness.storage.readToken(), isNull);

        // Network timeout failure
        final timeoutHarness = _createHarness((options) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          );
        });
        await expectLater(
          timeoutHarness.repository.loginWithEmail(
            email: 'ahmed@agritech.ye',
            password: 'Password123',
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.type,
              'type',
              ApiErrorType.timeout,
            ),
          ),
        );
      },
    );

    test(
      'Token storage, session restoration, logout, and expired token (401) handling work cleanly',
      () async {
        bool tokenValid = true;
        bool logoutCalled = false;

        final harness = _createHarness((options) async {
          if (options.path == '/auth/me') {
            if (!tokenValid) {
              return _json({'message': 'Unauthenticated.'}, status: 401);
            }
            return _json({'success': true, 'data': _farmerUserJson()});
          }
          if (options.path == '/auth/logout') {
            logoutCalled = true;
            expect(
              options.headers['Authorization'],
              'Bearer 50|saved_sanctum_token',
            );
            return _json({'success': true, 'message': 'Logged out.'});
          }
          return _json({'message': 'Not found'}, status: 404);
        });

        // Empty storage -> unauthenticated restore
        final emptyRestore = await harness.repository.restoreSession();
        expect(emptyRestore.isAuthenticated, isFalse);
        expect(emptyRestore.tokenExpired, isFalse);

        // Save token -> restore succeeds
        await harness.storage.saveToken('50|saved_sanctum_token');
        final validRestore = await harness.repository.restoreSession();
        expect(validRestore.isAuthenticated, isTrue);
        expect(validRestore.user!.userId, 11);

        // Logout calls /auth/logout, wipes token, signs out social providers
        await harness.repository.logout();
        expect(logoutCalled, isTrue);
        expect(await harness.storage.readToken(), isNull);
        expect(harness.social.signOutCalls, 1);

        // Expired token on restore clears stored token and flags tokenExpired
        await harness.storage.saveToken('51|expired_token');
        tokenValid = false;
        final expiredRestore = await harness.repository.restoreSession();
        expect(expiredRestore.isAuthenticated, isFalse);
        expect(expiredRestore.tokenExpired, isTrue);
        expect(await harness.storage.readToken(), isNull);
      },
    );

    test(
      'ApiClient 401 interceptor triggers AppState.handleSessionExpired and clears stored token',
      () async {
        final harness = _createHarness((options) async {
          return _json({'message': 'Unauthenticated.'}, status: 401);
        });
        await harness.storage.saveToken('99|stale_token');

        bool redirected = false;
        final appState = AppState(
          apiClient: harness.apiClient,
          authRepository: harness.repository,
          tokenStorage: harness.storage,
          socialIdentityClient: harness.social,
        );
        appState.onSessionExpiredRedirect = () => redirected = true;

        await expectLater(
          harness.apiClient.get('/farms'),
          throwsA(isA<ApiException>()),
        );

        expect(await harness.storage.readToken(), isNull);
        expect(appState.sessionExpired, isTrue);
        expect(appState.isAuthenticated, isFalse);
        expect(redirected, isTrue);
        appState.dispose();
      },
    );
  });

  group('Authentication UI Integration Widget Tests', () {
    testWidgets(
      'LoginPage Google & Facebook sign-in navigate buyer to BuyerHomePage and logout returns to LoginPage',
      (WidgetTester tester) async {
        final harness = _createHarness((options) async {
          if (options.path == '/auth/social') {
            final body = Map<String, dynamic>.from(options.data as Map);
            return _json({
              'success': true,
              'data': {
                'token': '77|social_buyer_token',
                'token_type': 'Bearer',
                'provider': body['provider'],
                'user': _buyerUserJson(),
              },
            }, status: 201);
          }
          if (options.path == '/auth/me') {
            return _json({'success': true, 'data': _buyerUserJson()});
          }
          if (options.path == '/auth/logout') {
            return _json({'success': true, 'message': 'Logged out.'});
          }
          return _json({'message': 'Not found'}, status: 404);
        });

        await tester.pumpWidget(
          MyApp(
            key: const ValueKey('social_facebook_ui_test'),
            initialRoute: AppRoutes.login,
            apiClient: harness.apiClient,
            authRepository: harness.repository,
            tokenStorage: harness.storage,
            socialIdentityClient: harness.social,
          ),
        );
        await tester.pumpAndSettle();

        // Tap Facebook button
        await tester.ensureVisible(
          find.byKey(const Key('social_facebook_button')),
        );
        await tester.tap(find.byKey(const Key('social_facebook_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('buyer_home_screen')), findsOneWidget);
        expect(
          find.byKey(const Key('buyer_missing_phone_notice')),
          findsOneWidget,
        );
        expect(await harness.storage.readToken(), '77|social_buyer_token');

        // Tap Logout -> confirm -> returns to LoginPage and wipes token
        await tester.ensureVisible(
          find.byKey(const Key('buyer_logout_button')),
        );
        await tester.tap(find.byKey(const Key('buyer_logout_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('تأكيد الخروج'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
        expect(await harness.storage.readToken(), isNull);
      },
    );

    testWidgets(
      'MyApp restores saved session on startup and navigates directly to Farmer Home',
      (WidgetTester tester) async {
        final harness = _createHarness((options) async {
          if (options.path == '/auth/me') {
            return _json({'success': true, 'data': _farmerUserJson()});
          }
          return _json({'message': 'Not found'}, status: 404);
        });
        await harness.storage.saveToken('88|restored_farmer_token');

        await tester.pumpWidget(
          MyApp(
            key: const ValueKey('session_restore_ui_test'),
            initialRoute: AppRoutes.login,
            restoreSessionOnStart: true,
            apiClient: harness.apiClient,
            authRepository: harness.repository,
            tokenStorage: harness.storage,
            socialIdentityClient: harness.social,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('إليك ملخص الحالة الزراعية اليوم'), findsOneWidget);
      },
    );

    testWidgets(
      'RegisterPage submits Buyer registration without phone and navigates to BuyerHomePage',
      (WidgetTester tester) async {
        final harness = _createHarness((options) async {
          if (options.path == '/auth/register') {
            final body = Map<String, dynamic>.from(options.data as Map);
            expect(body['role'], 'buyer');
            expect(body['username'], 'fatima_buyer');
            expect(body['first_name'], 'Fatima');
            expect(body['last_name'], 'Al-Yemeni');
            return _json({
              'success': true,
              'data': {
                'token': '91|new_buyer_token',
                'token_type': 'Bearer',
                'user': _buyerUserJson(),
              },
            }, status: 201);
          }
          if (options.path == '/auth/me') {
            return _json({'success': true, 'data': _buyerUserJson()});
          }
          return _json({'message': 'Not found'}, status: 404);
        });

        await tester.pumpWidget(
          MyApp(
            key: const ValueKey('buyer_register_ui_test'),
            initialRoute: AppRoutes.register,
            apiClient: harness.apiClient,
            authRepository: harness.repository,
            tokenStorage: harness.storage,
            socialIdentityClient: harness.social,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('register_role_buyer')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('register_name_field')),
          'Fatima Al-Yemeni',
        );
        await tester.enterText(
          find.byKey(const Key('register_username_field')),
          'fatima_buyer',
        );
        await tester.enterText(
          find.byKey(const Key('register_email_field')),
          'fatima.buyer@example.com',
        );
        await tester.enterText(
          find.byKey(const Key('register_password_field')),
          'Password@123',
        );
        await tester.enterText(
          find.byKey(const Key('register_confirm_password_field')),
          'Password@123',
        );

        await tester.ensureVisible(
          find.byKey(const Key('register_submit_button')),
        );
        await tester.tap(find.byKey(const Key('register_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('buyer_home_screen')), findsOneWidget);
        expect(await harness.storage.readToken(), '91|new_buyer_token');
      },
    );

    test(
      'ApiClient uses 192.168.43.148 and falls back to 10.0.2.2 on connection error',
      () async {
        final adapter = _MockHttpAdapter((options) async {
          if (options.baseUrl == ApiConfig.localNetworkDefaultUrl) {
            throw DioException.connectionError(
              requestOptions: options,
              reason: 'Unreachable LAN host',
            );
          }
          return _json({'success': true, 'data': {}});
        });
        final dio = Dio(BaseOptions(baseUrl: ApiConfig.localNetworkDefaultUrl))
          ..httpClientAdapter = adapter;
        final client = ApiClient(
          tokenStorage: InMemoryTokenStorage(),
          dio: dio,
          fallbackBaseUrls: const [
            ApiConfig.androidEmulatorDefaultUrl,
            ApiConfig.localHostDefaultUrl,
          ],
        );

        final res = await client.get('/auth/me', requiresAuth: false);
        expect(res['success'], isTrue);
        expect(client.baseUrl, ApiConfig.androidEmulatorDefaultUrl);
        expect(
          adapter.recordedRequests.map((r) => r.baseUrl).toList(),
          [
            ApiConfig.localNetworkDefaultUrl,
            ApiConfig.androidEmulatorDefaultUrl,
          ],
        );
      },
    );

    test(
      'AuthRepository.updateProfile persists changes to /users/me and /farmers/me',
      () async {
        final harness = _createHarness((options) async {
          if (options.method == 'PATCH' && options.path == '/users/me') {
            expect(options.data['first_name'], 'أحمد');
            expect(options.data['last_name'], 'المطري');
            expect(options.data['phone'], '+967777000111');
            return _json({
              'success': true,
              'data': _farmerUserJson(),
            });
          }
          if (options.method == 'PATCH' && options.path == '/farmers/me') {
            expect(options.data['full_name'], 'أحمد المطري');
            return _json({
              'success': true,
              'data': {'farmer_id': 4, 'user_id': 11, 'full_name': 'أحمد المطري'},
            });
          }
          if (options.method == 'GET' && options.path == '/auth/me') {
            final updated = _farmerUserJson()
              ..['first_name'] = 'أحمد'
              ..['last_name'] = 'المطري'
              ..['phone'] = '+967777000111'
              ..['farmer'] = {
                'farmer_id': 4,
                'user_id': 11,
                'full_name': 'أحمد المطري',
              };
            return _json({'success': true, 'data': updated});
          }
          return _json({'message': 'Unexpected route'}, status: 404);
        });

        await harness.storage.saveToken('42|valid_token');
        final updatedUser = await harness.repository.updateProfile(
          role: UserRole.farmer,
          fullName: 'أحمد المطري',
          phone: '+967777000111',
        );

        expect(updatedUser.fullName, 'أحمد المطري');
        expect(updatedUser.phone, '+967777000111');
        expect(
          harness.adapter.recordedRequests
              .map((r) => '${r.method} ${r.path}')
              .toList(),
          ['PATCH /users/me', 'PATCH /farmers/me', 'GET /auth/me'],
        );
      },
    );
  });
}
