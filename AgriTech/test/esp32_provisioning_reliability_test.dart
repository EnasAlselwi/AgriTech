import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/features/monitoring/presentation/pages/esp32_connection_page.dart';
import 'package:agritech/services/iot/esp32_connectivity_service.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Map<String, dynamic> body, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _MutableEsp32Driver extends Esp32ConnectivityDriver {
  _MutableEsp32Driver({
    required this.provisionResults,
    required this.probeResult,
  });

  final List<WifiProvisioningResult> provisionResults;
  LocalEsp32ProbeResult probeResult;
  int provisionCallCount = 0;
  final List<String> sentDeviceKeys = [];

  @override
  Future<BluetoothAdapterState> checkBluetoothStatus() async =>
      const BluetoothAdapterState(
        supported: true,
        enabled: true,
        permissionsGranted: true,
        locationEnabled: true,
        locationRequiredForBleScan: false,
        sdkInt: 34,
      );

  @override
  Future<bool> requestBluetoothPermissions() async => true;

  @override
  Future<List<BleDiscoveredDevice>> scanBleDevices({int timeoutMs = 6000}) async =>
      const [
        BleDiscoveredDevice(
          id: '68:FE:71:8B:39:32',
          name: 'AgriTech-ESP32-01',
          rssi: -52,
          serviceUuids: [Esp32ConnectivityService.provisioningServiceUuid],
        ),
      ];

  @override
  Future<void> stopBleScan() async {}

  @override
  Future<BleConnectionResult> connectBleDevice(
    String deviceId, {
    int timeoutMs = 10000,
  }) async => BleConnectionResult(
    connected: true,
    deviceId: deviceId,
    provisioningSupported: true,
    negotiatedMtu: 247,
    maxWriteSize: 244,
    discoveredServices: const [Esp32ConnectivityService.provisioningServiceUuid],
  );

  @override
  Future<void> disconnectBleDevice() async {}

  @override
  Future<WifiProvisioningResult> provisionWifiOverBle({
    required String ssid,
    required String password,
    String apiBaseUrl = '',
    String deviceKey = '',
  }) async {
    sentDeviceKeys.add(deviceKey);
    final idx = provisionCallCount < provisionResults.length
        ? provisionCallCount
        : provisionResults.length - 1;
    provisionCallCount++;
    return provisionResults[idx];
  }

  @override
  Future<NetworkConnectivityState> getNetworkStatus() async =>
      const NetworkConnectivityState(
        hasWifiTransport: true,
        hasCellularTransport: false,
        hasValidatedInternet: true,
      );

  @override
  Future<LocalEsp32ProbeResult> probeLocalEsp32({
    required String host,
    int port = 80,
    int timeoutMs = 3000,
  }) async => probeResult;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ble_first_time_guidance_seen_v1': true,
    });
  });

  test('MethodChannel maps MTU, ACK metadata, and local HTTP JSON probe fields', () async {
    const channel = MethodChannel(Esp32ConnectivityService.channelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'connectBleDevice':
          return {
            'connected': true,
            'deviceId': '68:FE:71:8B:39:32',
            'provisioningSupported': true,
            'negotiatedMtu': 247,
            'maxWriteSize': 244,
            'discoveredServices': [Esp32ConnectivityService.provisioningServiceUuid],
          };
        case 'provisionWifiOverBle':
          return {
            'sent': true,
            'acknowledged': true,
            'verifiedOnDevice': true,
            'deviceId': '68:FE:71:8B:39:32',
            'chunksSent': 1,
            'negotiatedMtu': 247,
            'maxWriteSize': 244,
            'wifiConnected': false,
          };
        case 'probeLocalEsp32':
          return {
            'reachable': true,
            'host': '192.168.4.1',
            'port': 80,
            'latencyMs': 42,
            'isHttpJsonValid': true,
            'httpStatus': 200,
            'deviceName': 'AgriTech-ESP32-01',
            'wifiConnected': true,
            'staIp': '192.168.8.129',
            'bufferedReadings': 12,
            'authOk': true,
            'lastHttpStatus': 200,
          };
        default:
          return null;
      }
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final service = Esp32ConnectivityService(channel: channel);
    final conn = await service.connectBleDevice('68:FE:71:8B:39:32');
    expect(conn.negotiatedMtu, 247);
    expect(conn.maxWriteSize, 244);

    final prov = await service.provisionWifiOverBle(
      ssid: 'AboudAl-Qutabari',
      password: 'Password123',
      apiBaseUrl: 'http://192.168.8.161:8000/api/v1',
      deviceKey: 'esp32_test_key',
    );
    expect(prov.sent, isTrue);
    expect(prov.acknowledged, isTrue);
    expect(prov.verifiedOnDevice, isTrue);
    expect(prov.chunksSent, 1);

    final probe = await service.probeLocalEsp32(host: '192.168.4.1');
    expect(probe.isHttpJsonValid, isTrue);
    expect(probe.wifiConnected, isTrue);
    expect(probe.staIp, '192.168.8.129');
    expect(probe.bufferedReadings, 12);
    expect(probe.authOk, isTrue);
  });

  testWidgets(
    'BLE retry reuses pending device key without calling provision-key again, and unconfirmed key is never shown connected',
    (tester) async {
      final storage = InMemoryTokenStorage();
      await storage.saveToken('5|farmer-token');
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));

      var provisionKeyApiCalls = 0;
      final revokeFlags = <dynamic>[];

      dio.httpClientAdapter = _StubAdapter((options) async {
        if (options.path == '/auth/me') {
          return _json({
            'success': true,
            'data': {
              'user_id': 5,
              'username': 'farmer5',
              'first_name': 'Ali',
              'last_name': 'Farmer',
              'email': 'ali@test.local',
              'role': 'farmer',
              'account_status': 'active',
              'farmer': {'farmer_id': 5, 'user_id': 5, 'full_name': 'Ali Farmer'},
            },
          });
        }
        if (options.path == '/devices') {
          return _json({
            'success': true,
            'data': [
              {
                'device_id': 1,
                'device_code': 'ESP32-S2ANNB',
                'device_name': 'ESP32-S2ANNB',
                'status': 'active',
                'effective_connection_state': 'not_connected',
                'sensors_count': 2,
                'active_keys_count': 1,
              },
            ],
          });
        }
        if (options.path == '/devices/1/provision-key') {
          provisionKeyApiCalls++;
          final body = options.data is Map ? options.data as Map : const {};
          revokeFlags.add(body['revoke_previous']);
          return _json({
            'success': true,
            'data': {
              'key_id': 9,
              'device_id': 1,
              'plain_key': 'esp32_pending_retry_key',
              'rotation_pending': true,
              'revoked_previous_count': 0,
            },
          }, status: 201);
        }
        if (options.path == '/devices/1/status') {
          return _json({
            'success': true,
            'data': {
              'device_id': 1,
              'device_code': 'ESP32-S2ANNB',
              'device_name': 'ESP32-S2ANNB',
              'status': 'active',
              'effective_connection_state': 'not_connected',
              'last_seen_at': null,
              'has_active_key': true,
              'has_confirmed_key': false,
              'has_pending_key': true,
              'sensor_count': 2,
              'connected_sensor_count': 0,
              'readings_count': 0,
              'last_reading_at': null,
            },
          });
        }
        return _json({'success': true, 'data': []});
      });

      final driver = _MutableEsp32Driver(
        provisionResults: const [
          WifiProvisioningResult(
            sent: false,
            errorCode: 'BLE_WRITE_FAILED',
            errorMessage: 'ESP32 rejected chunk 1/2',
          ),
          WifiProvisioningResult(
            sent: true,
            acknowledged: true,
            verifiedOnDevice: true,
            chunksSent: 1,
            negotiatedMtu: 247,
            maxWriteSize: 244,
            wifiConnected: false,
          ),
        ],
        probeResult: const LocalEsp32ProbeResult(
          reachable: false,
          host: '192.168.4.1',
          port: 80,
          errorMessage: 'timeout',
        ),
      );

      final apiClient = ApiClient(tokenStorage: storage, dio: dio);
      final appState = AppState(
        apiClient: apiClient,
        tokenStorage: storage,
        esp32ConnectivityDriver: driver,
      );
      await tester.runAsync(() async {
        await appState.restoreSession();
        await appState.refreshIoTData();
      });
      expect(appState.currentUser, isNotNull);
      expect(appState.iotDevices.length, 1);

      await tester.pumpWidget(
        AppStateScope(
          notifier: appState,
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: [Locale('ar'), Locale('en')],
            localizationsDelegates: [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Esp32ConnectionPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scan & connect to ESP32 over BLE
      await tester.ensureVisible(find.byKey(const Key('ble_scan_button')));
      await tester.tap(find.byKey(const Key('ble_scan_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('اتصال').first);
      await tester.tap(find.text('اتصال').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('247'), findsOneWidget);

      // Enter Wi-Fi credentials and attempt provisioning (first write fails)
      await tester.enterText(
        find.byKey(const Key('ble_wifi_ssid_input')),
        'AboudAl-Qutabari',
      );
      await tester.enterText(
        find.byKey(const Key('ble_wifi_password_input')),
        'StrongPass123',
      );
      await tester.ensureVisible(
        find.byKey(const Key('ble_provision_wifi_button')),
      );
      await tester.tap(find.byKey(const Key('ble_provision_wifi_button')));
      await tester.pumpAndSettle();

      expect(provisionKeyApiCalls, 1);
      expect(revokeFlags, [false]);
      expect(find.byKey(const Key('ble_error_box')), findsOneWidget);

      // Switch to Wi-Fi tab after failure: Stage 2 MUST say Failed (BLE_WRITE_FAILED), NOT "Not executed"!
      await tester.ensureVisible(find.text('شبكة Wi-Fi'));
      await tester.tap(find.text('شبكة Wi-Fi'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('wifi_verify_device_status_button')),
      );
      await tester.tap(
        find.byKey(const Key('wifi_verify_device_status_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('فشلت (BLE_WRITE_FAILED)'), findsOneWidget);
      expect(find.text('لم تُنفذ بعد في هذه الجلسة'), findsNothing);

      // Go back to BLE tab and retry: MUST reuse cached pending key (no second /provision-key call!)
      await tester.ensureVisible(find.text('بلوتوث BLE'));
      await tester.tap(find.text('بلوتوث BLE'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('ble_provision_wifi_button')),
      );
      await tester.tap(find.byKey(const Key('ble_provision_wifi_button')));
      await tester.pumpAndSettle();

      expect(provisionKeyApiCalls, 1);
      expect(driver.sentDeviceKeys, [
        'esp32_pending_retry_key',
        'esp32_pending_retry_key',
      ]);
      expect(find.byKey(const Key('ble_info_box')), findsOneWidget);

      // Switch to Wi-Fi tab: local SoftAP timeout stays clearly separated from backend check
      await tester.ensureVisible(find.text('شبكة Wi-Fi'));
      await tester.tap(find.text('شبكة Wi-Fi'));
      await tester.pumpAndSettle();
      expect(find.textContaining('AgriTech-ESP32-Setup'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('wifi_probe_esp32_button')),
      );
      await tester.tap(find.byKey(const Key('wifi_probe_esp32_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wifi_probe_result_box')), findsOneWidget);

      // Verify server status: BLE verified, yet unconfirmed key MUST show unconfirmed, NOT connected!
      await tester.ensureVisible(
        find.byKey(const Key('wifi_verify_device_status_button')),
      );
      await tester.tap(
        find.byKey(const Key('wifi_verify_device_status_button')),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('مؤكدة من اللوحة'), findsOneWidget);
      expect(find.text('صادر (لم يوثق بعد)'), findsOneWidget);
      expect(find.text('لم يتصل بالخادم بعد'), findsOneWidget);
      expect(find.text('0 قراءة • 0/2'), findsOneWidget);
    },
  );

  testWidgets(
    'Legacy JSON mode reports write completed honestly without firmware ACK error or false Wi-Fi/server connection',
    (tester) async {
      final storage = InMemoryTokenStorage();
      await storage.saveToken('5|farmer-token');
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
      dio.httpClientAdapter = _StubAdapter((options) async {
        if (options.path == '/auth/me') {
          return _json({
            'success': true,
            'data': {
              'user_id': 5,
              'username': 'farmer5',
              'first_name': 'Ali',
              'last_name': 'Farmer',
              'email': 'ali@test.local',
              'role': 'farmer',
              'account_status': 'active',
              'farmer': {'farmer_id': 5, 'user_id': 5, 'full_name': 'Ali Farmer'},
            },
          });
        }
        if (options.path == '/devices') {
          return _json({
            'success': true,
            'data': [
              {
                'device_id': 1,
                'device_code': 'ESP32-S2ANNB',
                'device_name': 'ESP32-S2ANNB',
                'status': 'active',
                'effective_connection_state': 'not_connected',
                'sensors_count': 2,
                'active_keys_count': 1,
              },
            ],
          });
        }
        if (options.path == '/devices/1/provision-key') {
          return _json({
            'success': true,
            'data': {'key_id': 9, 'device_id': 1, 'plain_key': 'esp32_legacy_key'},
          }, status: 201);
        }
        if (options.path == '/devices/1/status') {
          return _json({
            'success': true,
            'data': {
              'device_id': 1,
              'device_code': 'ESP32-S2ANNB',
              'device_name': 'ESP32-S2ANNB',
              'status': 'active',
              'effective_connection_state': 'not_connected',
              'last_seen_at': null,
              'has_active_key': true,
              'has_confirmed_key': false,
              'has_pending_key': true,
              'sensor_count': 2,
              'connected_sensor_count': 0,
              'readings_count': 0,
            },
          });
        }
        return _json({'success': true, 'data': []});
      });

      final driver = _MutableEsp32Driver(
        provisionResults: const [
          WifiProvisioningResult(
            sent: true,
            writeAcknowledged: true,
            acknowledged: false,
            verifiedOnDevice: false,
            firmwareMode: 'legacy_json',
            chunksSent: 1,
            negotiatedMtu: 247,
            maxWriteSize: 244,
            wifiConnected: false,
          ),
        ],
        probeResult: const LocalEsp32ProbeResult(reachable: false, host: '192.168.4.1', port: 80),
      );
      final apiClient = ApiClient(tokenStorage: storage, dio: dio);
      final appState = AppState(
        apiClient: apiClient,
        tokenStorage: storage,
        esp32ConnectivityDriver: driver,
      );
      await tester.runAsync(() async {
        await appState.restoreSession();
        await appState.refreshIoTData();
      });

      await tester.pumpWidget(
        AppStateScope(
          notifier: appState,
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: [Locale('ar'), Locale('en')],
            localizationsDelegates: [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Esp32ConnectionPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('ble_scan_button')));
      await tester.tap(find.byKey(const Key('ble_scan_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('اتصال').first);
      await tester.tap(find.text('اتصال').first);
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('ble_wifi_ssid_input')), 'AboudAl-Qutabari');
      await tester.enterText(find.byKey(const Key('ble_wifi_password_input')), 'StrongPass123');
      await tester.ensureVisible(find.byKey(const Key('ble_provision_wifi_button')));
      await tester.tap(find.byKey(const Key('ble_provision_wifi_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ble_error_box')), findsNothing);
      expect(find.byKey(const Key('ble_info_box')), findsOneWidget);

      await tester.ensureVisible(find.text('شبكة Wi-Fi'));
      await tester.tap(find.text('شبكة Wi-Fi'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('wifi_verify_device_status_button')));
      await tester.tap(find.byKey(const Key('wifi_verify_device_status_button')));
      await tester.pumpAndSettle();

      expect(find.text('اكتملت الكتابة (Legacy — دون تأكيد داخلي)'), findsOneWidget);
      expect(find.text('غير مؤكد بعد'), findsOneWidget);
      expect(find.text('صادر (لم يوثق بعد)'), findsOneWidget);
      expect(find.text('لم يتصل بالخادم بعد'), findsOneWidget);
    },
  );
}
