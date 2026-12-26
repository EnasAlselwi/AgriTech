import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/errors/api_exception.dart';
import 'package:agritech/core/localization/app_strings.dart';
import 'package:agritech/main.dart';
import 'package:agritech/routes/app_routes.dart';
import 'package:agritech/services/database/app_database.dart';
import 'package:agritech/services/iot/esp32_connectivity_service.dart';
import 'package:agritech/services/iot/iot_repository.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:agritech/services/sync/sync_engine.dart';

class _FakeTokenStorage implements TokenStorage {
  String? _token = 'test-token';
  @override
  Future<void> deleteToken() async => _token = null;
  @override
  Future<String?> readToken() async => _token;
  @override
  Future<void> saveToken(String token) async => _token = token;
}

class _OfflineConnectivityDriver implements Esp32ConnectivityDriver {
  _OfflineConnectivityDriver({this.online = false});
  bool online;
  @override
  Future<BluetoothAdapterState> checkBluetoothStatus() async =>
      const BluetoothAdapterState(supported: false, enabled: false, permissionsGranted: false);
  @override
  Future<BleConnectionResult> connectBleDevice(String deviceId, {int timeoutMs = 10000}) async =>
      BleConnectionResult(connected: false, deviceId: deviceId, provisioningSupported: false);
  @override
  Future<void> disconnectBleDevice() async {}
  @override
  Future<NetworkConnectivityState> getNetworkStatus() async => NetworkConnectivityState(
        hasWifiTransport: online,
        hasCellularTransport: false,
        hasValidatedInternet: online,
      );
  @override
  Future<bool> openDeviceSettings(String type) async => false;
  @override
  Future<LocalEsp32ProbeResult> probeLocalEsp32({required String host, int port = 80, int timeoutMs = 3000}) async =>
      LocalEsp32ProbeResult(reachable: false, host: host, port: port);
  @override
  Future<WifiProvisioningResult> provisionWifiOverBle({required String ssid, required String password, String apiBaseUrl = '', String deviceKey = ''}) async =>
      const WifiProvisioningResult(sent: false);
  @override
  Future<bool> requestBluetoothPermissions() async => false;
  @override
  Future<List<BleDiscoveredDevice>> scanBleDevices({int timeoutMs = 6000}) async => const [];
  @override
  Future<void> stopBleScan() async {}
}

class _RecordingApiClient extends ApiClient {
  _RecordingApiClient({this.failNetwork = false})
      : super(tokenStorage: _FakeTokenStorage(), baseUrl: 'http://test.local/api/v1');

  bool failNetwork;
  final List<String> calls = [];
  final List<Map<String, dynamic>> postedData = [];

  @override
  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? queryParameters, bool requiresAuth = true, bool skipUnauthorizedCallback = false}) async {
    calls.add('GET $path');
    if (failNetwork) {
      throw ApiException(type: ApiErrorType.network, userMessageAr: 'offline');
    }
    return {'success': true, 'data': []};
  }

  @override
  Future<Map<String, dynamic>> post(String path, {Object? data, Map<String, dynamic>? headers, bool requiresAuth = true, bool skipUnauthorizedCallback = false}) async {
    calls.add('POST $path');
    if (data is Map) postedData.add(Map<String, dynamic>.from(data));
    if (failNetwork) {
      throw ApiException(type: ApiErrorType.network, userMessageAr: 'offline');
    }
    return {'success': true, 'data': {'id': 1}};
  }

  @override
  Future<Map<String, dynamic>> postMultipart(String path, {required FormData Function() buildFormData, bool requiresAuth = true, bool skipUnauthorizedCallback = false}) async {
    calls.add('MULTIPART $path');
    if (failNetwork) {
      throw ApiException(type: ApiErrorType.network, userMessageAr: 'offline');
    }
    final form = buildFormData();
    expect(form.files.isNotEmpty, isTrue);
    return {'success': true, 'data': {'image_url': '/storage/products/test.jpg'}};
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppDatabase.instance.clearInMemoryReferenceCache();
    AppStrings.activeLanguageCode = 'ar';
  });

  test('SyncEngine dispatches support_reply:create idempotently and handles missing/valid product_image:upload', () async {
    final api = _RecordingApiClient(failNetwork: false);
    final driver = _OfflineConnectivityDriver(online: true);
    final engine = SyncEngine(
      apiClient: api,
      iotRepository: IoTRepository(apiClient: api),
      connectivityDriver: driver,
    );

    final replyItem = await engine.enqueueOfflineOperation(
      entityType: 'support_reply',
      operation: 'create',
      payload: {'ticket_id': 7, 'is_admin': true, 'message': 'Checked'},
    );
    await engine.enqueueOfflineOperation(
      entityType: 'product_image',
      operation: 'upload',
      payload: {'product_id': 3, 'image_path': 'Z:/nonexistent/missing.jpg', 'is_primary': true},
    );

    final tempFile = File('${Directory.systemTemp.path}/agritech_test_upload.jpg');
    await tempFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
    try {
      await engine.enqueueOfflineOperation(
        entityType: 'product_image',
        operation: 'upload',
        payload: {'product_id': 3, 'image_path': tempFile.path, 'is_primary': true},
      );

      final result = await engine.synchronizeNow(ignoreBackoff: true);
      expect(result.syncedCount, 2);
      expect(result.failedCount, 1);
      expect(api.calls, contains('POST /admin/support/tickets/7/replies'));
      expect(api.calls, contains('MULTIPART /products/3/images'));
      expect(api.postedData.first['client_event_id'], replyItem.clientEventId);

      final permanent = await AppDatabase.instance.fetchPermanentFailedSyncItems();
      expect(permanent.length, 1);
      expect(permanent.first.entityType, 'product_image');
    } finally {
      if (await tempFile.exists()) await tempFile.delete();
    }
  });

  testWidgets('SettingsPage renders notification history tile and sync diagnostics without overflow in AR and EN', (tester) async {
    for (final lang in ['ar', 'en']) {
      AppStrings.activeLanguageCode = lang;
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.resetPhysicalSize);

      final errors = <String>[];
      final prev = FlutterError.onError;
      FlutterError.onError = (details) {
        final msg = details.exceptionAsString();
        if (msg.contains('overflowed') || msg.contains('RenderFlex')) {
          errors.add(msg);
        }
      };
      try {
        await tester.pumpWidget(
          MyApp(
            key: ValueKey('settings_$lang'),
            initialRoute: AppRoutes.settings,
            initialRole: UserRole.farmer,
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        if (lang == 'en') {
          AppStateScope.of(tester.element(find.byType(Navigator).first))
              .setLanguageCode('en');
          await tester.pump(const Duration(milliseconds: 250));
        }

        expect(find.byKey(const Key('settings_notification_history_tile')), findsOneWidget);
        expect(find.byKey(const Key('settings_sync_diagnostics_card')), findsOneWidget);
        await tester.tap(find.byKey(const Key('settings_notification_history_tile')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(errors, isEmpty, reason: 'Overflow in $lang: $errors');
      } finally {
        FlutterError.onError = prev;
      }
    }
  });
}
