import 'dart:convert';
import 'dart:typed_data';

import 'package:agritech/core/auth/demo_auth_service.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/features/admin/presentation/pages/admin_account_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_content_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_dashboard_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_devices_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_diagnosis_history_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_diseases_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_farmers_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_product_details_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_products_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_reports_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_rules_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_system_settings_page.dart';
import 'package:agritech/features/admin/presentation/pages/admin_treatments_page.dart';
import 'package:agritech/features/auth/presentation/pages/register_page.dart';
import 'package:agritech/features/diagnosis/presentation/pages/diagnosis_history_page.dart';
import 'package:agritech/features/diagnosis/presentation/pages/diagnosis_page.dart';
import 'package:agritech/features/diagnosis/presentation/pages/diagnosis_result_page.dart';
import 'package:agritech/features/home/presentation/pages/farm_fields_page.dart';
import 'package:agritech/features/home/presentation/pages/home_page.dart';
import 'package:agritech/features/home/presentation/pages/my_farms_page.dart';
import 'package:agritech/features/home/presentation/pages/my_products_page.dart';
import 'package:agritech/features/monitoring/presentation/pages/monitoring_page.dart';
import 'package:agritech/features/monitoring/presentation/pages/recommendations_page.dart';
import 'package:agritech/features/monitoring/presentation/pages/sensor_details_page.dart';
import 'package:agritech/features/profile/presentation/pages/my_account_page.dart';
import 'package:agritech/models/agritech_models.dart';
import 'package:agritech/models/iot_models.dart';
import 'package:agritech/routes/app_routes.dart';
import 'package:agritech/services/database/app_database.dart';
import 'package:agritech/services/iot/esp32_connectivity_service.dart';
import 'package:agritech/services/iot/iot_repository.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:agritech/services/sync/sync_engine.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  final List<String> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add('${options.method} ${options.path}');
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

class _FakeConnectivityDriver implements Esp32ConnectivityDriver {
  NetworkConnectivityState netState = const NetworkConnectivityState(
    hasWifiTransport: true,
    hasCellularTransport: false,
    hasValidatedInternet: true,
  );

  @override
  Future<BluetoothAdapterState> checkBluetoothStatus() async =>
      const BluetoothAdapterState(
        supported: false,
        enabled: false,
        permissionsGranted: false,
      );

  @override
  Future<BleConnectionResult> connectBleDevice(
    String deviceId, {
    int timeoutMs = 10000,
  }) async => BleConnectionResult(
    connected: false,
    deviceId: deviceId,
    provisioningSupported: false,
  );

  @override
  Future<void> disconnectBleDevice() async {}

  @override
  Future<NetworkConnectivityState> getNetworkStatus() async => netState;

  @override
  Future<LocalEsp32ProbeResult> probeLocalEsp32({
    required String host,
    int port = 80,
    int timeoutMs = 3000,
  }) async => LocalEsp32ProbeResult(reachable: false, host: host, port: port);

  @override
  Future<WifiProvisioningResult> provisionWifiOverBle({
    required String ssid,
    required String password,
    String apiBaseUrl = '',
  }) async => const WifiProvisioningResult(sent: false);

  @override
  Future<bool> requestBluetoothPermissions() async => false;

  @override
  Future<List<BleDiscoveredDevice>> scanBleDevices({
    int timeoutMs = 6000,
  }) async => const [];

  @override
  Future<void> stopBleScan() async {}
}

void main() {
  setUp(() {
    AppDatabase.instance.clearInMemoryReferenceCache();
    SharedPreferences.setMockInitialValues({});
  });

  group('Group 4 — Complete Arabic & English Localization and RTL/LTR', () {
    test('Language preference persists across simulated app restart', () async {
      final state1 = AppState();
      expect(state1.languageCode, 'ar');
      expect(state1.textDirection, TextDirection.rtl);

      state1.setLanguageCode('en');
      await Future<void>.delayed(Duration.zero);
      expect(state1.languageCode, 'en');
      expect(state1.textDirection, TextDirection.ltr);

      // Simulate restart with fresh AppState reading SharedPreferences
      final state2 = AppState();
      await state2.loadSavedPreferences();
      expect(state2.languageCode, 'en');
      expect(state2.textDirection, TextDirection.ltr);

      state2.setLanguageCode('ar');
      await Future<void>.delayed(Duration.zero);
      final state3 = AppState();
      await state3.loadSavedPreferences();
      expect(state3.languageCode, 'ar');
      expect(state3.textDirection, TextDirection.rtl);
    });

    final farmerScreens = <(String, Widget, String, String)>[
      ('RegisterPage', const RegisterPage(), 'إنشاء حساب جديد', 'Create New Account'),
      ('HomePage', const HomePage(), 'الرئيسية', 'Home'),
      ('MyFarmsPage', const MyFarmsPage(), 'مزارعي', 'My Farms'),
      ('FarmFieldsPage', const FarmFieldsPage(), 'إضافة حقل جديد', 'Add New Field'),
      ('MyProductsPage', const MyProductsPage(), 'إدارة منتجاتي', 'My Products'),
      (
        'MonitoringPage',
        const MonitoringPage(),
        'المراقبة الزراعية',
        'Agricultural Monitoring',
      ),
      ('SensorDetailsPage', const SensorDetailsPage(), 'تفاصيل الحساس', 'Sensor Details'),
      (
        'RecommendationsPage',
        const RecommendationsPage(),
        'التوصيات الزراعية',
        'Agricultural Recommendations',
      ),
      (
        'DiagnosisPage',
        const DiagnosisPage(),
        'تشخيص مرض نباتي',
        'Plant Disease Diagnosis',
      ),
      (
        'DiagnosisResultPage',
        const DiagnosisResultPage(),
        'نتيجة التشخيص',
        'Diagnosis Result',
      ),
      (
        'DiagnosisHistoryPage',
        const DiagnosisHistoryPage(),
        'سجل التشخيصات',
        'Diagnosis History',
      ),
      ('MyAccountPage', const MyAccountPage(), 'حسابي', 'My Account'),
    ];

    final adminScreens = <(String, Widget, String, String)>[
      ('AdminDashboardPage', const AdminDashboardPage(), 'لوحة التحكم', 'Admin Dashboard'),
      ('AdminFarmersPage', const AdminFarmersPage(), 'إدارة المزارعين', 'Farmers Management'),
      (
        'AdminProductsPage',
        const AdminProductsPage(),
        'إدارة المنصة والمنتجات',
        'Marketplace & Products',
      ),
      (
        'AdminProductDetailsPage',
        const AdminProductDetailsPage(),
        'تفاصيل المنتج',
        'Product Details',
      ),
      (
        'AdminDiseasesPage',
        const AdminDiseasesPage(),
        'إدارة أمراض النباتات',
        'Plant Diseases Management',
      ),
      (
        'AdminTreatmentsPage',
        const AdminTreatmentsPage(),
        'إدارة المعالجات',
        'Treatments Management',
      ),
      (
        'AdminRulesPage',
        const AdminRulesPage(),
        'إدارة القواعد والتوصيات',
        'Rules & Recommendations',
      ),
      (
        'AdminContentPage',
        const AdminContentPage(),
        'إدارة المحتوى والمراجع',
        'Content & References',
      ),
      (
        'AdminDiagnosisHistoryPage',
        const AdminDiagnosisHistoryPage(),
        'سجل التشخيصات العام',
        'Global Diagnosis Log',
      ),
      ('AdminDevicesPage', const AdminDevicesPage(), 'إدارة الأجهزة والحساسات', 'Devices & Sensors'),
      ('AdminReportsPage', const AdminReportsPage(), 'التقارير والاحصاءات', 'Reports & Analytics'),
      (
        'AdminSystemSettingsPage',
        const AdminSystemSettingsPage(),
        'إعدادات النظام',
        'System Settings',
      ),
      ('AdminAccountPage', const AdminAccountPage(), 'حسابي', 'My Account'),
    ];

    const viewportCases = <(String, Size, String, TextDirection)>[
      ('AR RTL 390x844', Size(390, 844), 'ar', TextDirection.rtl),
      ('EN LTR 390x844', Size(390, 844), 'en', TextDirection.ltr),
      ('AR RTL 540x1200', Size(540, 1200), 'ar', TextDirection.rtl),
      ('EN LTR 540x1200', Size(540, 1200), 'en', TextDirection.ltr),
    ];

    for (final vp in viewportCases) {
      testWidgets(
        'All 25 audited screens render with 0 RenderFlex overflows in ${vp.$1}',
        (tester) async {
          const dpr = 2.0;
          tester.view.physicalSize = Size(vp.$2.width * dpr, vp.$2.height * dpr);
          tester.view.devicePixelRatio = dpr;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final farmerState = AppState(initialRole: UserRole.farmer)
            ..setLanguageCode(vp.$3);
          addTearDown(farmerState.dispose);

          final adminState = AppState(initialRole: UserRole.admin)
            ..setLanguageCode(vp.$3);
          addTearDown(adminState.dispose);

          Future<void> verifyScreen(
            AppState state,
            (String, Widget, String, String) entry,
          ) async {
            final previousOnError = FlutterError.onError;
            final capturedErrors = <String>[];
            FlutterError.onError = (FlutterErrorDetails details) {
              capturedErrors.add(details.exceptionAsString());
            };
            Object? exception;
            try {
              await tester.pumpWidget(
                AppStateScope(
                  notifier: state,
                  child: MaterialApp(
                    locale: Locale(vp.$3),
                    home: Directionality(
                      textDirection: state.textDirection,
                      child: entry.$2,
                    ),
                  ),
                ),
              );
              await tester.pump();
              exception = tester.takeException();
            } finally {
              FlutterError.onError = previousOnError;
            }
            expect(
              exception,
              isNull,
              reason: '${entry.$1} threw an exception in ${vp.$1}: $exception',
            );
            expect(
              capturedErrors,
              isEmpty,
              reason:
                  '${entry.$1} had FlutterError/RenderFlex overflow in ${vp.$1}:\n${capturedErrors.join('\n')}',
            );

            final expectedHeading = vp.$3 == 'ar' ? entry.$3 : entry.$4;
            expect(
              find.text(expectedHeading),
              findsWidgets,
              reason:
                  '${entry.$1} must render "$expectedHeading" in ${vp.$1}',
            );
            final actualDir = Directionality.of(
              tester.element(find.text(expectedHeading).first),
            );
            expect(
              actualDir,
              vp.$4,
              reason: '${entry.$1} must render ${vp.$4} in ${vp.$1}',
            );
          }

          for (final entry in farmerScreens) {
            await verifyScreen(farmerState, entry);
          }
          for (final entry in adminScreens) {
            await verifyScreen(adminState, entry);
          }
        },
      );
    }
  });

  group('Group 5 — Offline-First sync_queue & Recovery Scenarios', () {
    test(
      'Scenarios 1–5: Offline queueing, restart survival, restoration sync, backoff retry, 401 pause, and 409 conflict',
      () async {
        bool backendOnline = false;
        int serverStatusForDiagnosis = 500;
        final adapter = _StubAdapter((options) {
          if (!backendOnline) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          }
          if (options.path.contains('/sensor-types')) {
            return _jsonBody({'success': true, 'data': []});
          }
          if (options.method == 'POST' && options.path == '/farms') {
            return _jsonBody({'success': true, 'data': {'farm_id': 10}}, statusCode: 201);
          }
          if (options.method == 'POST' && options.path == '/diagnoses') {
            if (serverStatusForDiagnosis == 409) {
              return _jsonBody(
                {
                  'success': false,
                  'error_code': 'IDEMPOTENCY_PAYLOAD_CONFLICT',
                  'message': 'Conflict payload mismatch',
                },
                statusCode: 409,
              );
            }
            if (serverStatusForDiagnosis == 401) {
              return _jsonBody({'message': 'Unauthenticated'}, statusCode: 401);
            }
            if (serverStatusForDiagnosis == 500) {
              return _jsonBody({'message': 'Temporary error'}, statusCode: 500);
            }
            return _jsonBody({'success': true, 'deduplicated': false, 'data': {}}, statusCode: 201);
          }
          return _jsonBody({'success': true, 'data': {}});
        });

        final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
          ..httpClientAdapter = adapter;
        final apiClient = ApiClient(
          tokenStorage: InMemoryTokenStorage('sanctum-token'),
          dio: dio,
        );
        final iotRepo = IoTRepository(apiClient: apiClient);
        final netDriver = _FakeConnectivityDriver();
        bool authExpiredTriggered = false;

        final engine1 = SyncEngine(
          apiClient: apiClient,
          iotRepository: iotRepo,
          connectivityDriver: netDriver,
          onAuthExpired: () async {
            authExpiredTriggered = true;
          },
        );

        // Scenario 2: While offline, enqueue two operations + verify duplicate event ID ignored
        final t0 = DateTime.utc(2026, 12, 15, 10, 0, 0);
        final farmEvt = await engine1.enqueueOfflineOperation(
          entityType: 'farm',
          operation: 'create',
          payload: {'farm_name': 'Offline Farm', 'governorate': 'صنعاء', 'district': 'مناخة'},
          createdAtUtc: t0,
        );
        final diagEvt = await engine1.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          payload: {'farm_id': 10, 'confidence_score': 0.88},
          clientEventId: 'fixed-diag-uuid-1',
          createdAtUtc: t0,
        );
        // Duplicate event ID enqueue must not create a second row
        await engine1.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          payload: {'farm_id': 10, 'confidence_score': 0.88},
          clientEventId: 'fixed-diag-uuid-1',
          createdAtUtc: t0,
        );

        expect(farmEvt.clientEventId, isNotEmpty);
        expect(diagEvt.clientEventId, 'fixed-diag-uuid-1');
        expect((await AppDatabase.instance.fetchAllSyncItems()).length, 2);

        // Sync while offline keeps items pending without dropping them
        final offlineRun = await engine1.synchronizeNow(nowUtc: t0);
        expect(offlineRun.backendReachable, isFalse);
        expect(engine1.status.pendingCount, 2);

        // Scenario 4: Simulate app restart while offline (brand-new SyncEngine)
        final engine2 = SyncEngine(
          apiClient: apiClient,
          iotRepository: iotRepo,
          connectivityDriver: netDriver,
          onAuthExpired: () async {
            authExpiredTriggered = true;
          },
        );
        await engine2.refreshQueueMetrics();
        expect(engine2.status.pendingCount, 2);

        // Scenario 3: Connectivity restored -> farm syncs, diagnosis hits 500 -> failed with backoff
        backendOnline = true;
        final run1 = await engine2.synchronizeNow(nowUtc: t0);
        expect(run1.backendReachable, isTrue);
        expect(run1.syncedCount, 1);
        expect(run1.failedCount, 1);

        // Immediately retrying at t0+10s respects exponential backoff (not due yet)
        final runTooEarly = await engine2.synchronizeNow(
          nowUtc: t0.add(const Duration(seconds: 10)),
        );
        expect(runTooEarly.syncedCount, 0);
        expect(runTooEarly.failedCount, 0);

        // Auth expiration (401) at t0+5min pauses sync safely and restores item to pending
        serverStatusForDiagnosis = 401;
        final run401 = await engine2.synchronizeNow(
          nowUtc: t0.add(const Duration(minutes: 5)),
        );
        expect(run401.authPaused, isTrue);
        expect(authExpiredTriggered, isTrue);
        expect(engine2.status.pendingCount, 1);

        // After re-auth, server accepts diagnosis (201)
        engine2.clearAuthPaused();
        serverStatusForDiagnosis = 201;
        final runRecovered = await engine2.synchronizeNow(
          ignoreBackoff: true,
          nowUtc: t0.add(const Duration(minutes: 6)),
        );
        expect(runRecovered.syncedCount, 1);
        expect(engine2.status.totalUnsynced, 0);

        // Scenario 5: 409 Conflict payload mismatch marks item non-retryable conflict
        await engine2.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          payload: {'farm_id': 10, 'confidence_score': 0.11},
          clientEventId: 'conflict-uuid-409',
        );
        serverStatusForDiagnosis = 409;
        final runConflict = await engine2.synchronizeNow(ignoreBackoff: true);
        expect(runConflict.conflictCount, 1);
        // Should not be fetched again for infinite retries
        final remainingDue = await AppDatabase.instance.fetchPendingSyncItems(
          ignoreBackoff: true,
        );
        expect(remainingDue, isEmpty);
      },
    );

    testWidgets(
      'Scenario 6: RecommendationsPage clearly distinguishes missing approved rules / YL-69 calibration with 0 overflows in AR & EN at 390x844',
      (tester) async {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final lang in ['ar', 'en']) {
          final state = AppState()..setLanguageCode(lang);
          state.recommendations.clear();
          addTearDown(state.dispose);

          final previousOnError = FlutterError.onError;
          final capturedErrors = <String>[];
          FlutterError.onError = (details) {
            capturedErrors.add(details.exceptionAsString());
          };
          try {
            await tester.pumpWidget(
              AppStateScope(
                notifier: state,
                child: MaterialApp(
                  locale: Locale(lang),
                  home: Directionality(
                    textDirection: state.textDirection,
                    child: const RecommendationsPage(),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          } finally {
            FlutterError.onError = previousOnError;
          }

          expect(capturedErrors, isEmpty, reason: 'Overflow in $lang');
          expect(
            find.byKey(const Key('recommendations_rules_dependency_notice')),
            findsOneWidget,
          );
          if (lang == 'en') {
            expect(
              find.textContaining('uncalibrated YL-69 raw ADC'),
              findsOneWidget,
            );
          }
        }
      },
    );

    testWidgets(
      'Scenario 7: MonitoringPage history button routes authenticated farmers to real IoT history/management (never legacy SensorDetailsPage) preserving farm/sensor IDs',
      (tester) async {
        tester.view.physicalSize = const Size(780, 1688);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final adapter = _StubAdapter((options) {
          if (options.method == 'POST' && options.path == '/auth/login') {
            return _jsonBody({
              'success': true,
              'data': {
                'token': 'farmer-sanctum-token',
                'user': {
                  'user_id': 7,
                  'username': 'farmer_real',
                  'first_name': 'أحمد',
                  'last_name': 'الحرازي',
                  'email': 'farmer@agritech.ye',
                  'phone': '+967770000001',
                  'role': 'farmer',
                  'account_status': 'active',
                },
              },
            });
          }
          return _jsonBody({'success': true, 'data': []});
        });

        final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
          ..httpClientAdapter = adapter;
        final apiClient = ApiClient(
          tokenStorage: InMemoryTokenStorage(),
          dio: dio,
        );
        final appState = AppState(
          apiClient: apiClient,
          tokenStorage: InMemoryTokenStorage(),
          esp32ConnectivityDriver: _FakeConnectivityDriver(),
        );
        addTearDown(appState.dispose);

        await tester.runAsync(() async {
          await appState.loginWithEmail(
            email: 'farmer@agritech.ye',
            password: 'Password123!',
          );
          appState.syncEngine.stopAutoSyncMonitor();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });

        final farm42 = FarmModel(
          id: '42',
          name: 'مزرعة حراز الحقيقية',
          location: 'صنعاء - مناخة',
          regionSubtitle: 'مدرجات حراز',
          areaHectares: 3.5,
          cropType: 'البن اليمني',
          featureBadge: 'مراقبة ذكية',
          connectedSensors: 2,
          bannerAsset: '',
          governorateName: 'صنعاء',
          districtName: 'مناخة',
          fields: [
            FieldModel(
              id: '101',
              farmId: '42',
              name: 'الحقل الشمالي',
              cropType: 'البن اليمني',
              areaValue: 1.5,
            ),
            FieldModel(
              id: '102',
              farmId: '42',
              name: 'الحقل الجنوبي',
              cropType: 'البن اليمني',
              areaValue: 2.0,
            ),
          ],
        );

        final sensor1 = IoTSensorModel(
          id: 501,
          fieldId: 101,
          fieldName: 'الحقل الشمالي',
          farmId: 42,
          farmName: 'مزرعة حراز الحقيقية',
          deviceId: 11,
          deviceCode: 'ESP32-HRZ-01',
          deviceName: 'عقدة حراز 1',
          serialNumber: 'DHT22-HRZ-501',
          sensorType: 'DHT22',
          unitOfMeasure: '°C',
          status: 'active',
          effectiveConnectionState: 'connected',
        );
        final sensor2 = IoTSensorModel(
          id: 502,
          fieldId: 102,
          fieldName: 'الحقل الجنوبي',
          farmId: 42,
          farmName: 'مزرعة حراز الحقيقية',
          deviceId: 11,
          deviceCode: 'ESP32-HRZ-01',
          deviceName: 'عقدة حراز 1',
          serialNumber: 'YL69-HRZ-502',
          sensorType: 'YL-69',
          unitOfMeasure: 'ADC',
          status: 'active',
          effectiveConnectionState: 'not_connected',
        );

        appState.farms
          ..clear()
          ..add(farm42);
        appState.selectedFarmIndex = 0;

        String? pushedRoute;
        Object? pushedArgs;

        Future<void> pumpAndTapHistory() async {
          pushedRoute = null;
          pushedArgs = null;
          await tester.pumpWidget(
            AppStateScope(
              notifier: appState,
              child: MaterialApp(
                key: UniqueKey(),
                locale: const Locale('ar'),
                onGenerateRoute: (settings) {
                  if (settings.name == '/') {
                    return MaterialPageRoute<void>(
                      settings: settings,
                      builder: (_) => const Directionality(
                        textDirection: TextDirection.rtl,
                        child: MonitoringPage(),
                      ),
                    );
                  }
                  pushedRoute = settings.name;
                  pushedArgs = settings.arguments;
                  return MaterialPageRoute<void>(
                    settings: settings,
                    builder: (_) => Scaffold(
                      body: Text('TARGET:${settings.name}'),
                    ),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          final btn = find.byKey(const Key('monitoring_history_button'));
          await tester.ensureVisible(btn);
          await tester.tap(btn);
          await tester.pumpAndSettle();
        }

        // Case 1: Authenticated farmer with 1 real sensor -> AppRoutes.sensorReadingHistory with exact sensor
        appState.iotSensors = [sensor1];
        await pumpAndTapHistory();
        expect(pushedRoute, AppRoutes.sensorReadingHistory);
        expect(pushedRoute, isNot(AppRoutes.sensorDetails));
        expect(pushedArgs, isA<IoTSensorModel>());
        final passedSensor = pushedArgs as IoTSensorModel;
        expect(passedSensor.id, 501);
        expect(passedSensor.farmId, 42);
        expect(passedSensor.fieldId, 101);
        expect(passedSensor.serialNumber, 'DHT22-HRZ-501');

        // Case 2: Authenticated farmer with multiple real sensors -> AppRoutes.fieldSensors preserving farm/field/sensor IDs
        appState.iotSensors = [sensor1, sensor2];
        await pumpAndTapHistory();
        expect(pushedRoute, AppRoutes.fieldSensors);
        expect(pushedRoute, isNot(AppRoutes.sensorDetails));
        expect(pushedArgs, isA<Map<String, Object?>>());
        final multiArgs = pushedArgs as Map<String, Object?>;
        expect(multiArgs['farm_id'], 42);
        expect(multiArgs['farm_index'], 0);
        expect(multiArgs['field_ids'], containsAll([101, 102]));
        expect(multiArgs['sensor_ids'], [501, 502]);

        // Case 3: Authenticated farmer with 0 real sensors -> AppRoutes.fieldSensors empty state (no fake values)
        appState.iotSensors = const [];
        await pumpAndTapHistory();
        expect(pushedRoute, AppRoutes.fieldSensors);
        expect(pushedRoute, isNot(AppRoutes.sensorDetails));
        final emptyArgs = pushedArgs as Map<String, Object?>;
        expect(emptyArgs['farm_id'], 42);
        expect(emptyArgs['sensor_ids'], isEmpty);
      },
    );
  });
}
