import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/errors/api_exception.dart';
import 'package:agritech/features/auth/data/auth_repository.dart';
import 'package:agritech/features/auth/data/auth_service.dart';
import 'package:agritech/features/auth/data/social_auth_provider_client.dart';
import 'package:agritech/models/agritech_models.dart';
import 'package:agritech/services/api/agritech_api_service.dart';
import 'package:agritech/services/database/app_database.dart';
import 'package:agritech/services/iot/esp32_connectivity_service.dart';
import 'package:agritech/services/iot/iot_repository.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/notifications/fcm_notification_service.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:agritech/services/sync/sync_engine.dart';
import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryTokenStorage implements TokenStorage {
  String? _token = 'test-sanctum-token';

  @override
  Future<void> deleteToken() async => _token = null;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> saveToken(String token) async => _token = token;
}

class _FakeConnectivityDriver extends Esp32ConnectivityService {
  @override
  Future<NetworkConnectivityState> getNetworkStatus() async {
    return const NetworkConnectivityState(
      hasWifiTransport: true,
      hasCellularTransport: false,
      hasValidatedInternet: true,
    );
  }
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (requestStream != null && options.path.contains('/images')) {
      await requestStream.drain<void>();
    }
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _NoopSocialIdentityClient implements SocialIdentityClient {
  @override
  Future<String> signInWithFacebookAndGetIdToken() =>
      throw UnimplementedError();

  @override
  Future<String> signInWithGoogleAndGetIdToken() => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  setUp(() {
    AppDatabase.instance.clearInMemoryReferenceCache();
  });

  test('SyncEngine attaches client_event_id to core create operations', () async {
    final sentPayloads = <String, Map<String, dynamic>>{};
    final adapter = _StubAdapter((options) async {
      if (options.path.contains('/sensor-types')) {
        return _jsonResponse(200, {'success': true, 'data': []});
      }
      if (options.data is Map) {
        sentPayloads[options.path] = Map<String, dynamic>.from(
          options.data as Map,
        );
      }
      return _jsonResponse(201, {'success': true, 'deduplicated': false, 'data': {}});
    });

    final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter = adapter;
    final apiClient = ApiClient(
      tokenStorage: _InMemoryTokenStorage(),
      dio: dio,
    );
    final engine = SyncEngine(
      apiClient: apiClient,
      iotRepository: IoTRepository(apiClient: apiClient),
      connectivityDriver: _FakeConnectivityDriver(),
    );

    await engine.enqueueOfflineOperation(
      entityType: 'farm',
      operation: 'create',
      clientEventId: 'evt-farm-1',
      payload: {'farm_name': 'F1', 'governorate': 'Sanaa', 'district': 'Haraz'},
    );
    await engine.enqueueOfflineOperation(
      entityType: 'field',
      operation: 'create',
      clientEventId: 'evt-field-1',
      payload: {'farm_id': 7, 'field_name': 'North'},
    );
    await engine.enqueueOfflineOperation(
      entityType: 'product',
      operation: 'create',
      clientEventId: 'evt-prod-1',
      payload: {'farm_id': 7, 'product_name': 'Harazi'},
    );
    await engine.enqueueOfflineOperation(
      entityType: 'support_ticket',
      operation: 'create',
      clientEventId: 'evt-ticket-1',
      payload: {'issue_type': 'sensor', 'issue_details': 'No reading'},
    );

    final result = await engine.synchronizeNow(ignoreBackoff: true);
    expect(result.syncedCount, 4);
    expect(result.failedCount, 0);
    expect(sentPayloads['/farms']?['client_event_id'], 'evt-farm-1');
    expect(sentPayloads['/farms/7/fields']?['client_event_id'], 'evt-field-1');
    expect(sentPayloads['/products']?['client_event_id'], 'evt-prod-1');
    expect(sentPayloads['/support-tickets']?['client_event_id'], 'evt-ticket-1');
  });

  test('Permanent 4xx stops retrying and only permanent items can be dismissed', () async {
    final adapter = _StubAdapter((options) async {
      if (options.path.contains('/sensor-types')) {
        return _jsonResponse(200, {'success': true, 'data': []});
      }
      if (options.path == '/farms') {
        return _jsonResponse(422, {'message': 'Validation failed'});
      }
      return _jsonResponse(503, {'message': 'Temporary outage'});
    });

    final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter = adapter;
    final apiClient = ApiClient(
      tokenStorage: _InMemoryTokenStorage(),
      dio: dio,
    );
    final engine = SyncEngine(
      apiClient: apiClient,
      iotRepository: IoTRepository(apiClient: apiClient),
      connectivityDriver: _FakeConnectivityDriver(),
    );

    final permItem = await engine.enqueueOfflineOperation(
      entityType: 'farm',
      operation: 'create',
      clientEventId: 'evt-422',
      payload: {'farm_name': ''},
    );
    final tempItem = await engine.enqueueOfflineOperation(
      entityType: 'support_ticket',
      operation: 'create',
      clientEventId: 'evt-503',
      payload: {'issue_type': 'sensor', 'issue_details': 'Temp'},
    );

    final run1 = await engine.synchronizeNow(ignoreBackoff: true);
    expect(run1.failedCount, 2);

    final permanent = await AppDatabase.instance.fetchPermanentFailedSyncItems();
    expect(permanent.length, 1);
    expect(permanent.first.clientEventId, 'evt-422');
    expect(permanent.first.retryCount, 99);
    expect(permanent.first.lastError, contains('CLIENT_ERROR (HTTP 422)'));

    // Retryable 503 item must NOT be dismissible
    final blockedDismiss = await AppDatabase.instance.dismissPermanentFailedSyncItem(
      tempItem.id!,
    );
    expect(blockedDismiss, 0);

    // Permanent 422 item CAN be dismissed
    final dismissed = await AppDatabase.instance.dismissPermanentFailedSyncItem(
      permItem.id!,
    );
    expect(dismissed, 1);
    expect(await AppDatabase.instance.fetchPermanentFailedSyncItems(), isEmpty);

    // Retryable item remains safely in queue
    final remaining = await AppDatabase.instance.fetchPendingSyncItems(
      ignoreBackoff: true,
    );
    expect(remaining.length, 1);
    expect(remaining.first.clientEventId, 'evt-503');
  });

  test('FcmNotificationPayload parses backend keys and service degrades safely offline', () async {
    final payload = FcmNotificationPayload.fromRemoteMessage(
      const RemoteMessage(
        data: {
          'title': 'تنبيه حساس',
          'body': 'ارتفاع الحرارة',
          'notification_type': 'sensor_alert',
          'notification_id': '42',
          'reference_id': '9',
        },
      ),
    );

    expect(payload.title, 'تنبيه حساس');
    expect(payload.body, 'ارتفاع الحرارة');
    expect(payload.notificationType, 'sensor_alert');
    expect(payload.notificationId, 42);
    expect(payload.referenceId, 9);

    final apiClient = ApiClient(tokenStorage: _InMemoryTokenStorage());
    final service = FcmNotificationService(
      apiClient: apiClient,
      isUserAuthenticated: () => true,
    );

    // Must not throw when Firebase is uninitialized in unit test environment
    await service.initialize();
    await service.registerCurrentDeviceToken();
    await service.deactivateCurrentDeviceToken();
    service.dispose();
  });

  test('ApiException and ApiClient distinguish 404, 500, timeout, refused, DNS, and unreachable errors', () async {
    expect(
      ApiException.fromHttpResponse(statusCode: 404).type,
      ApiErrorType.notFound,
    );
    expect(
      ApiException.fromHttpResponse(statusCode: 500).type,
      ApiErrorType.serverError,
    );

    Future<ApiException> captureError(DioExceptionType type, Object? err) async {
      final dio = Dio(BaseOptions(baseUrl: 'http://192.168.8.161:8000/api/v1'))
        ..httpClientAdapter = _StubAdapter((options) async {
          throw DioException(requestOptions: options, type: type, error: err);
        });
      final client = ApiClient(tokenStorage: _InMemoryTokenStorage(), dio: dio);
      try {
        await client.get('/sensor-types', requiresAuth: false);
        fail('Expected ApiException');
      } on ApiException catch (e) {
        return e;
      }
    }

    final refused = await captureError(
      DioExceptionType.connectionError,
      'SocketException: Connection refused (errno = 111)',
    );
    expect(refused.type, ApiErrorType.network);
    expect(refused.userMessageAr, contains('رفض الاتصال'));

    final unreachable = await captureError(
      DioExceptionType.connectionError,
      'SocketException: Network is unreachable (errno = 101)',
    );
    expect(unreachable.userMessageAr, contains('لا توجد شبكة متاحة'));

    final dns = await captureError(
      DioExceptionType.connectionError,
      'SocketException: Failed host lookup',
    );
    expect(dns.userMessageAr, contains('DNS'));

    final timeout = await captureError(
      DioExceptionType.connectionTimeout,
      'timed out',
    );
    expect(timeout.type, ApiErrorType.timeout);
    expect(timeout.userMessageAr, contains('مهلة الاتصال'));
  });

  test('Email verification HTTP errors and mail_delivery state parse truthfully', () async {
    final mail502 = ApiException.fromHttpResponse(
      statusCode: 502,
      data: {'message': 'Could not send verification email right now.'},
    );
    expect(mail502.type, ApiErrorType.serverError);
    expect(mail502.statusCode, 502);
    expect(mail502.userMessageAr, contains('SMTP'));

    final generic502 = ApiException.fromHttpResponse(
      statusCode: 502,
      data: {'message': 'Upstream gateway error'},
    );
    expect(generic502.userMessageAr, contains('HTTP 502'));

    final expiredOtp = ApiException.fromHttpResponse(
      statusCode: 422,
      data: {'message': 'Verification code has expired.'},
    );
    expect(expiredOtp.type, ApiErrorType.validation);
    expect(expiredOtp.userMessageAr, contains('انتهت صلاحية رمز التحقق'));

    final invalidOtp = ApiException.fromHttpResponse(
      statusCode: 422,
      data: {'message': 'Invalid verification code.'},
    );
    expect(invalidOtp.userMessageAr, contains('رمز التحقق غير صحيح'));

    final badCodeFormat = ApiException.fromHttpResponse(
      statusCode: 422,
      data: {
        'message': 'Validation failed.',
        'errors': {
          'code': ['The code field must be 6 characters.'],
        },
      },
    );
    expect(badCodeFormat.userMessageAr, contains('6 أرقام'));

    final session = AuthSession.fromEnvelopeJson({
      'success': true,
      'message': 'Verification code was written to log only.',
      'data': {
        'token': 'sanctum-token-xyz',
        'token_type': 'Bearer',
        'verification_email_sent': false,
        'mail_delivery': 'failed',
        'user': {
          'user_id': 9,
          'username': 'tester',
          'first_name': 'Test',
          'last_name': 'User',
          'email': 'test@example.com',
          'role': 'farmer',
          'account_status': 'active',
        },
      },
    });
    expect(session.verificationEmailSent, isFalse);
    expect(session.mailDelivery, 'failed');

    var nextStatus = 200;
    var nextBody = <String, dynamic>{
      'success': true,
      'data': {
        'verification_email_sent': true,
        'mail_delivery': 'logged_locally',
      },
    };
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter = _StubAdapter(
        (options) async => _jsonResponse(nextStatus, nextBody),
      );
    final apiClient = ApiClient(
      tokenStorage: _InMemoryTokenStorage(),
      dio: dio,
    );
    final repo = AuthRepository(
      authService: AuthService(apiClient: apiClient),
      tokenStorage: _InMemoryTokenStorage(),
      socialIdentityClient: _NoopSocialIdentityClient(),
    );

    final logged = await repo.sendEmailVerificationCode();
    expect(logged, 'logged_locally');
    expect(repo.lastVerificationEmailSent, isTrue);
    expect(repo.lastVerificationMailDelivery, 'logged_locally');

    nextStatus = 502;
    nextBody = {
      'success': false,
      'message': 'Could not send verification email right now.',
      'data': {
        'verification_email_sent': false,
        'mail_delivery': 'failed',
      },
    };
    await expectLater(
      repo.sendEmailVerificationCode(),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 502)
            .having((e) => e.userMessageAr, 'msg', contains('SMTP')),
      ),
    );
    expect(repo.lastVerificationEmailSent, isFalse);
    expect(repo.lastVerificationMailDelivery, 'failed');
  });

  test('Product create sends exact Laravel fields, flags non-JSON responses, and keeps saved product on image failure', () async {
    // 1. FormatException inside DioExceptionType.unknown maps to serverError (not network error)
    final formatErrDio = Dio(BaseOptions(baseUrl: 'http://192.168.8.161:8000/api/v1'))
      ..httpClientAdapter = _StubAdapter((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: const FormatException('Unexpected character <br />'),
        );
      });
    final formatErrClient = ApiClient(
      tokenStorage: _InMemoryTokenStorage(),
      dio: formatErrDio,
    );
    await expectLater(
      formatErrClient.get('/products', requiresAuth: false),
      throwsA(
        isA<ApiException>()
            .having((e) => e.type, 'type', ApiErrorType.serverError)
            .having((e) => e.userMessageAr, 'msg', contains('JSON')),
      ),
    );

    // 2. AgriTechApiService.createProduct maps Arabic UI fields to exact Laravel schema
    Map<String, dynamic>? capturedProductBody;
    final tmpFile = File('${Directory.systemTemp.path}/agritech_prod_test.png');
    tmpFile.writeAsBytesSync(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=',
      ),
    );
    addTearDown(() {
      if (tmpFile.existsSync()) tmpFile.deleteSync();
    });

    final stubDio = Dio(BaseOptions(baseUrl: 'http://192.168.8.161:8000/api/v1'))
      ..httpClientAdapter = _StubAdapter((options) async {
        if (options.path == '/auth/login') {
          return _jsonResponse(200, {
            'success': true,
            'data': {
              'token': 'test-token',
              'token_type': 'Bearer',
              'user': {
                'user_id': 5,
                'username': 'farmer_test',
                'first_name': 'Ali',
                'last_name': 'Haraz',
                'email': 'farmer@example.com',
                'role': 'farmer',
                'account_status': 'active',
              },
            },
          });
        }
        if (options.path == '/auth/me') {
          return _jsonResponse(200, {
            'success': true,
            'data': {
              'user_id': 5,
              'username': 'farmer_test',
              'first_name': 'Ali',
              'last_name': 'Haraz',
              'email': 'farmer@example.com',
              'role': 'farmer',
              'account_status': 'active',
            },
          });
        }
        if (options.path == '/products' && options.method == 'POST') {
          capturedProductBody = Map<String, dynamic>.from(options.data as Map);
          return _jsonResponse(201, {
            'success': true,
            'deduplicated': false,
            'data': {
              'product_id': 42,
              'farm_id': 2,
              'product_name': 'بن حرازي',
              'description': 'محصول بن يمني مختار بعناية.',
              'price': 150000,
              'currency': 'YER',
              'available_quantity': 5,
              'unit_of_measure': 'kg',
              'processing_method': 'بن مختص',
              'agricultural_region': 'تعز - قدس',
              'publication_status': 'pending',
              'farm': {'farm_name': 'مزرعة الوادي الشرقي'},
              'images': [],
            },
          });
        }
        if (options.path == '/products/42/images' && options.method == 'POST') {
          return _jsonResponse(500, {'message': 'Upload temp dir missing'});
        }
        return _jsonResponse(200, {'success': true, 'data': []});
      });

    final apiClient = ApiClient(
      tokenStorage: _InMemoryTokenStorage(),
      dio: stubDio,
    );
    final apiService = AgriTechApiService(apiClient: apiClient);
    final productModel = ProductModel(
      id: 'local_1',
      name: 'بن حرازي',
      category: 'بن مختص',
      originBadge: 'تعز - قدس',
      description: 'محصول بن يمني مختار بعناية.',
      quantity: 5,
      unit: 'كجم',
      price: 1500,
      currency: 'YER',
      farmName: 'مزرعة الوادي الشرقي',
      location: 'تعز - قدس',
      addedDate: 'اليوم',
      status: 'منشور',
      imageAsset: 'lib/assets/images/product_thumb_harazi.png',
    );

    final directCreated = await apiService.createProduct(
      farmId: '2',
      product: productModel,
      clientEventId: 'prod-evt-42',
    );
    expect(directCreated.id, '42');
    expect(capturedProductBody?['farm_id'], 2);
    expect(capturedProductBody?['product_name'], 'بن حرازي');
    expect(capturedProductBody?['processing_method'], 'بن مختص');
    expect(capturedProductBody?['available_quantity'], 5);
    expect(capturedProductBody?['unit_of_measure'], 'kg');
    expect(capturedProductBody?['price'], 150000);
    expect(capturedProductBody?['currency'], 'YER');
    expect(capturedProductBody?['client_event_id'], 'prod-evt-42');

    // 3. AppState.addProduct keeps created product in memory when image upload fails
    final appState = AppState(
      apiClient: apiClient,
      tokenStorage: _InMemoryTokenStorage(),
      socialIdentityClient: _NoopSocialIdentityClient(),
    );
    await appState.loginWithEmail(
      email: 'farmer@example.com',
      password: 'Password123!',
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    appState.farms.add(
      FarmModel(
        id: '2',
        name: 'مزرعة الوادي الشرقي',
        location: 'تعز - قدس',
        regionSubtitle: 'تعز، قدس',
        areaHectares: 1.0,
        cropType: 'بن',
        featureBadge: 'مزرعة موثقة',
        connectedSensors: 0,
        bannerAsset: 'lib/assets/images/farm_banner_1.png',
      ),
    );
    appState.products.clear();

    await expectLater(
      appState.addProduct(
        productModel,
        farmId: '2',
        imagePath: tmpFile.path,
        clientEventId: 'prod-evt-42',
      ),
      throwsA(
        isA<ApiException>()
            .having(
              (e) => e.serverMessage,
              'serverMessage',
              startsWith('PRODUCT_SAVED_IMAGE_UPLOAD_FAILED'),
            )
            .having(
              (e) => e.userMessageAr,
              'userMessageAr',
              contains('تم حفظ المنتج بنجاح'),
            ),
      ),
    );
    expect(appState.products.length, 1);
    expect(appState.products.first.id, '42');
    appState.syncEngine.stopAutoSyncMonitor();
  });

  test('Admin products map real image URLs, status labels, refresh notifications, and reject failed moderation', () async {
    var serverStatus = 'pending';
    var nextModerationStatus = 500;
    final stubDio = Dio(BaseOptions(baseUrl: 'http://192.168.8.161:8000/api/v1'))
      ..httpClientAdapter = _StubAdapter((options) async {
        if (options.path == '/auth/login' || options.path == '/auth/me') {
          return _jsonResponse(200, {
            'success': true,
            'data': {
              if (options.path == '/auth/login') 'token': 'admin-token',
              if (options.path == '/auth/login') 'token_type': 'Bearer',
              if (options.path == '/auth/login')
                'user': {
                  'user_id': 1,
                  'username': 'agritech_admin',
                  'first_name': 'System',
                  'last_name': 'Admin',
                  'email': 'admin@agritech.local',
                  'role': 'admin',
                  'account_status': 'active',
                },
              if (options.path == '/auth/me') 'user_id': 1,
              if (options.path == '/auth/me') 'username': 'agritech_admin',
              if (options.path == '/auth/me') 'first_name': 'System',
              if (options.path == '/auth/me') 'last_name': 'Admin',
              if (options.path == '/auth/me') 'email': 'admin@agritech.local',
              if (options.path == '/auth/me') 'role': 'admin',
              if (options.path == '/auth/me') 'account_status': 'active',
            },
          });
        }
        if (options.path == '/admin/products' && options.method == 'GET') {
          return _jsonResponse(200, {
            'success': true,
            'data': [
              {
                'product_id': 3,
                'product_name': 'بن حرازي',
                'description': 'محصول بن يمني مختار بعناية.',
                'price': 150000,
                'currency': 'YER',
                'available_quantity': 5,
                'unit_of_measure': 'kg',
                'processing_method': 'بن مختص',
                'publication_status': serverStatus,
                'created_at': '2026-12-23T15:50:18.000000Z',
                'published_at': serverStatus == 'approved'
                    ? '2026-12-23T16:30:00.000000Z'
                    : null,
                'farm': {
                  'farm_name': 'مزرعة الوادي الشرقي',
                  'governorate': 'تعز',
                  'district': 'قدس',
                  'image_url':
                      '/storage/farms/57f8bc37-0409-4f04-86e7-2566f06feea1.jpg',
                  'farmer': {
                    'full_name': 'إيناس عبدالرزاق عبدالعزيز الصلوي',
                  },
                },
                'images': [
                  {
                    'image_id': 2,
                    'image_url': '/storage/products/secondary.jpg',
                    'is_primary': false,
                  },
                  {
                    'image_id': 1,
                    'image_url':
                        '/storage/products/ef948986-bd56-4e31-aebf-8a21f88e0420.jpg',
                    'is_primary': true,
                  },
                ],
              },
            ],
          });
        }
        if (options.path == '/admin/products/3/moderation' &&
            options.method == 'PATCH') {
          if (nextModerationStatus >= 400) {
            return _jsonResponse(nextModerationStatus, {
              'message': 'Moderation failed on server.',
            });
          }
          final body = Map<String, dynamic>.from(options.data as Map);
          serverStatus = body['publication_status'].toString();
          return _jsonResponse(200, {'success': true, 'data': {}});
        }
        return _jsonResponse(200, {'success': true, 'data': []});
      });

    final apiClient = ApiClient(
      tokenStorage: _InMemoryTokenStorage(),
      dio: stubDio,
    );
    final appState = AppState(
      initialRole: UserRole.admin,
      apiClient: apiClient,
      tokenStorage: _InMemoryTokenStorage(),
      socialIdentityClient: _NoopSocialIdentityClient(),
    );
    await appState.loginWithEmail(
      email: 'admin@agritech.local',
      password: 'Password123!',
    );

    var notifications = 0;
    appState.addListener(() => notifications++);
    await appState.refreshAdminProducts();
    expect(notifications, greaterThan(0));
    expect(appState.adminProducts.length, 1);

    final p3 = appState.adminProducts.first;
    expect(p3.id, '3');
    expect(
      p3.imageUrl,
      'http://192.168.8.161:8000/storage/products/ef948986-bd56-4e31-aebf-8a21f88e0420.jpg',
    );
    expect(p3.galleryUrls.length, 2);
    expect(p3.galleryUrls.first, p3.imageUrl);
    expect(
      p3.farmImageUrl,
      'http://192.168.8.161:8000/storage/farms/57f8bc37-0409-4f04-86e7-2566f06feea1.jpg',
    );
    expect(p3.reviewStatusLabelAr, 'بانتظار المراجعة');

    // Failure must throw and MUST NOT change local status optimistically
    await expectLater(
      appState.approveAdminProduct('3'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'code', 500)),
    );
    expect(appState.adminProducts.first.reviewStatus, 'pending');
    expect(appState.adminProducts.first.isPublishedOnPlatform, isFalse);

    // Success updates local state and refreshes from backend
    nextModerationStatus = 200;
    await appState.approveAdminProduct('3');
    expect(appState.adminProducts.first.reviewStatus, 'approved');
    expect(appState.adminProducts.first.isPublishedOnPlatform, isTrue);
    expect(appState.adminProducts.first.reviewStatusLabelAr, 'معتمد');

    await appState.rejectAdminProduct('3');
    expect(appState.adminProducts.first.reviewStatusLabelAr, 'مرفوض');

    appState.adminProducts.first.reviewStatus = 'suspended';
    expect(appState.adminProducts.first.reviewStatusLabelAr, 'موقوف');
    appState.syncEngine.stopAutoSyncMonitor();
  });
}
