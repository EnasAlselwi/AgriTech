import 'dart:convert';
import 'dart:typed_data';

import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/features/monitoring/presentation/pages/esp32_connection_page.dart';
import 'package:agritech/features/monitoring/presentation/pages/iot_sensor_details_page.dart';
import 'package:agritech/features/monitoring/presentation/pages/register_sensor_page.dart';
import 'package:agritech/features/monitoring/presentation/pages/sensor_reading_history_page.dart';
import 'package:agritech/models/agritech_models.dart';
import 'package:agritech/models/iot_models.dart';
import 'package:agritech/services/database/app_database.dart';
import 'package:agritech/services/iot/esp32_connectivity_service.dart';
import 'package:agritech/services/iot/iot_repository.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  final List<String> paths = [];
  final List<dynamic> payloads = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add('${options.method} ${options.path}');
    payloads.add(options.data);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromBytes(
    Uint8List.fromList(utf8.encode(jsonEncode(body))),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _FakeEsp32Driver implements Esp32ConnectivityDriver {
  BluetoothAdapterState adapterState = const BluetoothAdapterState(
    supported: true,
    enabled: false,
    permissionsGranted: false,
    sdkInt: 33,
  );
  List<BleDiscoveredDevice> scanResults = const [];
  BleConnectionResult? nextConnectResult;
  NetworkConnectivityState netState = const NetworkConnectivityState(
    hasWifiTransport: true,
    hasCellularTransport: false,
    hasValidatedInternet: false,
  );
  LocalEsp32ProbeResult nextProbeResult = const LocalEsp32ProbeResult(
    reachable: true,
    host: '192.168.4.1',
    port: 80,
    latencyMs: 18,
  );

  bool permissionsRequested = false;
  bool disconnectedCalled = false;

  @override
  Future<BluetoothAdapterState> checkBluetoothStatus() async => adapterState;

  @override
  Future<bool> requestBluetoothPermissions() async {
    permissionsRequested = true;
    adapterState = BluetoothAdapterState(
      supported: adapterState.supported,
      enabled: adapterState.enabled,
      permissionsGranted: true,
      sdkInt: adapterState.sdkInt,
    );
    return true;
  }

  @override
  Future<List<BleDiscoveredDevice>> scanBleDevices({int timeoutMs = 6000}) async {
    return scanResults;
  }

  @override
  Future<void> stopBleScan() async {}

  @override
  Future<BleConnectionResult> connectBleDevice(
    String deviceId, {
    int timeoutMs = 10000,
  }) async {
    return nextConnectResult ??
        BleConnectionResult(
          connected: true,
          deviceId: deviceId,
          provisioningSupported: false,
        );
  }

  @override
  Future<void> disconnectBleDevice() async {
    disconnectedCalled = true;
  }

  @override
  Future<WifiProvisioningResult> provisionWifiOverBle({
    required String ssid,
    required String password,
    String apiBaseUrl = '',
  }) async {
    return const WifiProvisioningResult(
      sent: false,
      errorCode: 'FIRMWARE_PROTOCOL_UNSUPPORTED',
      errorMessage: 'Firmware does not expose provisioning characteristic.',
    );
  }

  @override
  Future<NetworkConnectivityState> getNetworkStatus() async => netState;

  @override
  Future<LocalEsp32ProbeResult> probeLocalEsp32({
    required String host,
    int port = 80,
    int timeoutMs = 3000,
  }) async {
    return nextProbeResult;
  }
}

Widget _wrapPage(AppState state, Widget child) {
  return AppStateScope(
    notifier: state,
    child: MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    ),
  );
}

void main() {
  setUp(() {
    AppDatabase.instance.clearInMemoryReferenceCache();
  });

  test(
    'IoTRepository fetches real API data and falls back to timestamp-guarded cache when offline',
    () async {
      bool failNetwork = false;
      final adapter = _StubAdapter((options) {
        if (failNetwork) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        if (options.path.contains('/sensor-types')) {
          return _jsonBody({
            'success': true,
            'data': [
              {
                'sensor_type_id': 1,
                'code': 'DHT22',
                'name_ar': 'حساس الحرارة والرطوبة',
                'name_en': 'DHT22 Temp & Humidity',
                'default_unit': 'C/%',
                'measurement_fields': ['temperature_c', 'air_humidity_percent'],
              },
              {
                'sensor_type_id': 2,
                'code': 'YL-69',
                'name_ar': 'حساس رطوبة التربة الخام',
                'name_en': 'YL-69 Raw Soil ADC',
                'default_unit': 'raw_adc',
                'measurement_fields': ['soil_moisture_raw_adc'],
              },
            ],
          });
        }
        if (options.path.contains('/sensors/77/readings')) {
          return _jsonBody({
            'success': true,
            'data': [
              {
                'reading_id': 501,
                'sensor_id': 77,
                'soil_moisture_raw_adc': 2850,
                'soil_humidity': null,
                'reading_timestamp': '2026-12-15T10:00:00Z',
              },
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
          });
        }
        return _jsonBody({'success': true, 'data': []});
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final apiClient = ApiClient(
        tokenStorage: InMemoryTokenStorage('test-sanctum-token'),
        dio: dio,
      );
      final db = AppDatabase.instance;
      final repo = IoTRepository(apiClient: apiClient, database: db);

      // 1. Live fetch succeeds and populates cache
      final liveTypes = await repo.fetchSensorTypes();
      expect(liveTypes.isFromCache, isFalse);
      expect(liveTypes.data.map((e) => e.code), ['DHT22', 'YL-69']);

      final liveHistory = await repo.fetchReadingHistory(77);
      expect(liveHistory.isFromCache, isFalse);
      expect(liveHistory.readings.single.soilMoistureRawAdc, 2850);
      expect(liveHistory.readings.single.legacySoilHumidity, isNull);

      // 2. Timestamp guard rejects older cache write over newer cached data
      await db.saveCachedEntity(
        entityType: 'iot_sensor_readings',
        entityId: 'sensor_77_p1',
        payload: {'readings': [], 'meta': {'total': 0}},
        serverTimestampUtc: DateTime.utc(2026, 12, 1, 0, 0),
      );

      // 3. Offline mode serves preserved newer cache and flags isFromCache = true
      failNetwork = true;
      final cachedTypes = await repo.fetchSensorTypes();
      expect(cachedTypes.isFromCache, isTrue);
      expect(cachedTypes.data.length, 2);

      final cachedHistory = await repo.fetchReadingHistory(77);
      expect(cachedHistory.isFromCache, isTrue);
      expect(cachedHistory.readings.single.soilMoistureRawAdc, 2850);
    },
  );

  testWidgets(
    'IoTSensorDetailsPage shows exact empty state and renders YL-69 strictly as raw ADC without %',
    (tester) async {
      final adapter = _StubAdapter((_) => _jsonBody({'success': true, 'data': []}));
      final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final apiClient = ApiClient(
        tokenStorage: InMemoryTokenStorage('test-sanctum-token'),
        dio: dio,
      );
      final repo = IoTRepository(
        apiClient: apiClient,
        database: AppDatabase.instance,
      );
      final state = AppState(apiClient: apiClient, iotRepository: repo);

      // Case A: Sensor with NO readings yet
      const emptySensor = IoTSensorModel(
        id: 10,
        fieldId: 3,
        fieldName: 'الحقل الشمالي',
        farmName: 'مزرعة حراز',
        deviceId: 5,
        deviceCode: 'ESP32-HARAZ-01',
        serialNumber: 'SNS-DHT-01',
        sensorType: 'DHT22',
        unitOfMeasure: 'C/%',
        effectiveConnectionState: 'not_connected',
      );

      await tester.pumpWidget(
        _wrapPage(state, const IoTSensorDetailsPage(initialSensor: emptySensor)),
      );
      await tester.pumpAndSettle();

      expect(find.text('لا توجد قراءات حتى الآن'), findsOneWidget);
      expect(find.text('غير متصل بعد'), findsOneWidget);

      // Case B: YL-69 sensor with real raw ADC reading (never converted to %)
      final yl69Sensor = IoTSensorModel(
        id: 11,
        fieldId: 3,
        fieldName: 'الحقل الشمالي',
        farmName: 'مزرعة حراز',
        deviceId: 5,
        deviceCode: 'ESP32-HARAZ-01',
        serialNumber: 'SNS-YL69-01',
        sensorType: 'YL-69',
        unitOfMeasure: 'raw_adc',
        effectiveConnectionState: 'connected',
        latestReading: SensorReadingModel(
          id: 90,
          sensorId: 11,
          soilMoistureRawAdc: 2740,
          readingTimestamp: DateTime.utc(2026, 12, 15, 10, 0),
        ),
      );

      await tester.pumpWidget(
        _wrapPage(
          state,
          IoTSensorDetailsPage(
            key: const ValueKey('yl69_sensor_details'),
            initialSensor: yl69Sensor,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2740 ADC'), findsOneWidget);
      expect(find.textContaining('2740%'), findsNothing);
      expect(find.textContaining('ADC خام'), findsWidgets);
    },
  );

  testWidgets(
    'SensorReadingHistoryPage displays API readings and error retry cleanly',
    (tester) async {
      bool shouldFail = true;
      final adapter = _StubAdapter((options) {
        if (shouldFail) {
          return _jsonBody(
            {'success': false, 'message': 'Server unavailable'},
            statusCode: 500,
          );
        }
        return _jsonBody({
          'success': true,
          'data': [
            {
              'reading_id': 101,
              'sensor_id': 20,
              'soil_moisture_raw_adc': 3120,
              'reading_timestamp': '2026-12-15T08:00:00Z',
            },
          ],
          'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
        });
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final apiClient = ApiClient(
        tokenStorage: InMemoryTokenStorage('test-sanctum-token'),
        dio: dio,
      );
      final repo = IoTRepository(
        apiClient: apiClient,
        database: AppDatabase.instance,
      );
      final state = AppState(apiClient: apiClient, iotRepository: repo);

      const sensor = IoTSensorModel(
        id: 20,
        fieldId: 4,
        deviceId: 2,
        serialNumber: 'YL69-HIST-1',
        sensorType: 'YL-69',
        unitOfMeasure: 'raw_adc',
      );

      await tester.pumpWidget(
        _wrapPage(state, const SensorReadingHistoryPage(initialSensor: sensor)),
      );
      await tester.pumpAndSettle();

      // Error box with retry button shown on failure
      expect(find.byKey(const Key('history_error_box')), findsOneWidget);
      expect(find.byKey(const Key('history_retry_button')), findsOneWidget);

      // Retry succeeds and shows raw ADC reading
      shouldFail = false;
      await tester.tap(find.byKey(const Key('history_retry_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('3120 ADC'), findsOneWidget);
      expect(find.textContaining('3120%'), findsNothing);
    },
  );

  testWidgets(
    'Esp32ConnectionPage handles BLE permissions/scan/unsupported firmware and Wi-Fi local vs internet distinction',
    (tester) async {
      final driver = _FakeEsp32Driver()
        ..adapterState = const BluetoothAdapterState(
          supported: true,
          enabled: true,
          permissionsGranted: false,
          sdkInt: 33,
        )
        ..scanResults = const [
          BleDiscoveredDevice(
            id: 'AA:BB:CC:DD:EE:01',
            name: 'AgriTech-ESP32-01',
            rssi: -58,
          ),
        ]
        ..nextConnectResult = const BleConnectionResult(
          connected: true,
          deviceId: 'AA:BB:CC:DD:EE:01',
          provisioningSupported: false,
        );

      final adapter = _StubAdapter((options) {
        if (options.path.contains('/sensor-types')) {
          return _jsonBody({'success': true, 'data': []});
        }
        return _jsonBody({'success': true, 'data': {}});
      });
      final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final apiClient = ApiClient(
        tokenStorage: InMemoryTokenStorage('test-sanctum-token'),
        dio: dio,
      );
      final repo = IoTRepository(
        apiClient: apiClient,
        database: AppDatabase.instance,
      );
      final state = AppState(
        apiClient: apiClient,
        iotRepository: repo,
        esp32ConnectivityDriver: driver,
      );

      // Use a realistic tall mobile viewport so bottom sheet/list buttons aren't clipped
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(_wrapPage(state, const Esp32ConnectionPage()));
      await tester.pumpAndSettle();

      // Request BLE permissions
      expect(
        find.byKey(const Key('ble_request_permissions_button')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('ble_request_permissions_button')));
      await tester.pumpAndSettle();
      expect(driver.permissionsRequested, isTrue);

      // Scan and connect to discovered ESP32 whose firmware lacks provisioning UUID
      await tester.tap(find.byKey(const Key('ble_scan_button')));
      await tester.pumpAndSettle();
      expect(find.text('AgriTech-ESP32-01'), findsOneWidget);

      await tester.ensureVisible(find.text('اتصال'));
      await tester.tap(find.text('اتصال'));
      await tester.pumpAndSettle();

      // Must explicitly report unsupported firmware instead of faking provisioning
      expect(
        find.byKey(const Key('ble_firmware_unsupported_notice')),
        findsOneWidget,
      );

      // Switch to Wi-Fi tab and verify local Wi-Fi vs validated internet distinction + local probe
      await tester.tap(find.byKey(const Key('esp32_tab_wifi')));
      await tester.pumpAndSettle();

      expect(find.text('متصل بشبكة Wi-Fi'), findsOneWidget);
      expect(find.text('غير متوفر'), findsOneWidget); // validated internet false

      await tester.ensureVisible(
        find.byKey(const Key('wifi_probe_esp32_button')),
      );
      await tester.tap(find.byKey(const Key('wifi_probe_esp32_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('wifi_probe_result_box')), findsOneWidget);
      expect(find.textContaining('192.168.4.1:80'), findsOneWidget);
    },
  );

  testWidgets(
    'RegisterSensorPage validates required fields and registers sensor via API',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final adapter = _StubAdapter((options) {
        if (options.method == 'GET' && options.path == '/sensor-types') {
          return _jsonBody({
            'success': true,
            'data': [
              {
                'sensor_type_id': 1,
                'code': 'DHT22',
                'name_ar': 'حساس الحرارة والرطوبة (DHT22)',
                'name_en': 'DHT22',
                'default_unit': 'C/%',
                'measurement_fields': ['temperature_c', 'air_humidity_percent'],
              },
              {
                'sensor_type_id': 2,
                'code': 'YL-69',
                'name_ar': 'حساس رطوبة التربة (YL-69)',
                'name_en': 'YL-69',
                'default_unit': 'raw_adc',
                'measurement_fields': ['soil_moisture_raw_adc'],
              },
            ],
          });
        }
        if (options.method == 'GET' && options.path == '/devices') {
          return _jsonBody({
            'success': true,
            'data': [
              {
                'device_id': 5,
                'device_code': 'ESP32-BM-01',
                'device_name': 'لوحة الحقل الغربي',
                'status': 'active',
                'effective_connection_state': 'not_connected',
              },
            ],
          });
        }
        if (options.method == 'POST' && options.path.contains('/sensors')) {
          return _jsonBody({
            'success': true,
            'data': {
              'sensor_id': 99,
              'field_id': 1,
              'device_id': 5,
              'serial_number': 'YL69-TEST-99',
              'sensor_type': 'YL-69',
              'unit_of_measure': 'raw_adc',
              'status': 'active',
              'effective_connection_state': 'not_connected',
            },
          }, statusCode: 201);
        }
        return _jsonBody({'success': true, 'data': []});
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final apiClient = ApiClient(
        tokenStorage: InMemoryTokenStorage('test-sanctum-token'),
        dio: dio,
      );
      final repo = IoTRepository(
        apiClient: apiClient,
        database: AppDatabase.instance,
      );
      final state = AppState(apiClient: apiClient, iotRepository: repo);

      // Seed farm+field and load real devices + sensor types via refreshIoTData()
      state.farms
        ..clear()
        ..add(
          FarmModel(
            id: '1',
            name: 'مزرعة بني مطر',
            location: 'صنعاء',
            regionSubtitle: 'صنعاء • بني مطر',
            cropType: 'بن يمني',
            areaHectares: 2.0,
            connectedSensors: 0,
            featureBadge: 'بن يمني',
            bannerAsset: 'assets/images/farm_banner_1.jpg',
            fields: [
              FieldModel(
                id: '1',
                farmId: '1',
                name: 'الحقل الغربي',
                areaValue: 2.0,
                areaUnit: 'hectare',
              ),
            ],
          ),
        );
      state.iotDevices = const [
        Esp32DeviceModel(
          id: 5,
          deviceCode: 'ESP32-BM-01',
          deviceName: 'لوحة الحقل الغربي',
        ),
      ];
      state.iotSensorTypes = const [
        SensorTypeModel(
          id: 1,
          code: 'DHT22',
          nameAr: 'حساس الحرارة والرطوبة (DHT22)',
          nameEn: 'DHT22',
          defaultUnit: 'C/%',
          measurementFields: ['temperature_c', 'air_humidity_percent'],
        ),
        SensorTypeModel(
          id: 2,
          code: 'YL-69',
          nameAr: 'حساس رطوبة التربة (YL-69)',
          nameEn: 'YL-69',
          defaultUnit: 'raw_adc',
          measurementFields: ['soil_moisture_raw_adc'],
        ),
      ];

      await tester.pumpWidget(_wrapPage(state, const RegisterSensorPage()));
      await tester.pumpAndSettle();

      // 1. Attempting submit without selecting field shows validation error
      await tester.ensureVisible(
        find.byKey(const Key('register_sensor_submit_button')),
      );
      await tester.tap(find.byKey(const Key('register_sensor_submit_button')));
      await tester.pumpAndSettle();
      expect(adapter.paths.any((p) => p.startsWith('POST')), isFalse);

      // 2. Select field from dropdown
      await tester.tap(find.byKey(const ValueKey('sensor_field_dropdown_1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الحقل الغربي').last);
      await tester.pumpAndSettle();

      // 3. Enter serial number and submit
      await tester.enterText(
        find.byKey(const Key('sensor_serial_input')),
        'YL69-TEST-99',
      );
      await tester.ensureVisible(
        find.byKey(const Key('register_sensor_submit_button')),
      );
      await tester.tap(find.byKey(const Key('register_sensor_submit_button')));
      await tester.pumpAndSettle();

      expect(adapter.paths.any((p) => p == 'POST /fields/1/sensors'), isTrue);
    },
  );
}
