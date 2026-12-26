import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/features/auth/data/social_auth_provider_client.dart';
import 'package:agritech/main.dart';
import 'package:agritech/routes/app_routes.dart';
import 'package:agritech/services/iot/esp32_connectivity_service.dart';
import 'package:agritech/services/location/yemen_location_service.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:agritech/shared/widgets/agritech_bottom_nav.dart';
import 'package:agritech/shared/widgets/yemen_location_picker.dart';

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

class _NoopSocial implements SocialIdentityClient {
  @override
  Future<String> signInWithFacebookAndGetIdToken() async => 'fb';

  @override
  Future<String> signInWithGoogleAndGetIdToken() async => 'gg';

  @override
  Future<void> signOut() async {}
}

class _FakeEsp32Driver extends Esp32ConnectivityDriver {
  _FakeEsp32Driver({
    required this.state,
    this.grantPermissionResult = true,
    this.scanDevices = const [],
  });

  BluetoothAdapterState state;
  bool grantPermissionResult;
  List<BleDiscoveredDevice> scanDevices;
  int permissionRequests = 0;
  final List<String> openedSettingsTypes = [];

  @override
  Future<BluetoothAdapterState> checkBluetoothStatus() async => state;

  @override
  Future<bool> requestBluetoothPermissions() async {
    permissionRequests++;
    if (grantPermissionResult) {
      state = BluetoothAdapterState(
        supported: state.supported,
        enabled: state.enabled,
        permissionsGranted: true,
        locationEnabled: state.locationEnabled,
        locationRequiredForBleScan: state.locationRequiredForBleScan,
        sdkInt: state.sdkInt,
      );
    }
    return grantPermissionResult;
  }

  @override
  Future<bool> openDeviceSettings(String type) async {
    openedSettingsTypes.add(type);
    return true;
  }

  @override
  Future<List<BleDiscoveredDevice>> scanBleDevices({
    int timeoutMs = 6000,
  }) async => scanDevices;

  @override
  Future<void> stopBleScan() async {}

  @override
  Future<BleConnectionResult> connectBleDevice(
    String deviceId, {
    int timeoutMs = 10000,
  }) async => BleConnectionResult(
    connected: false,
    deviceId: deviceId,
    provisioningSupported: false,
    errorMessage: 'Not connected in test',
  );

  @override
  Future<void> disconnectBleDevice() async {}

  @override
  Future<WifiProvisioningResult> provisionWifiOverBle({
    required String ssid,
    required String password,
    String apiBaseUrl = '',
    String deviceKey = '',
  }) async => const WifiProvisioningResult(sent: false);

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
  }) async => LocalEsp32ProbeResult(reachable: false, host: host, port: port);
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

ApiClient _buildMockFarmerClient({String fullName = 'أحمد صالح الحرازي'}) {
  final storage = InMemoryTokenStorage();
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
  final userJson = {
    'user_id': 42,
    'username': 'farmer42',
    'first_name': 'أحمد',
    'last_name': 'الحرازي',
    'email': 'farmer42@agritech.test',
    'phone': '+967771234542',
    'role': 'farmer',
    'account_status': 'active',
    'farmer': {
      'farmer_id': 42,
      'user_id': 42,
      'full_name': fullName,
      'governorate': 'تعز',
      'district': 'مديرية شرعب السلام',
    },
  };
  dio.httpClientAdapter = _StubAdapter((options) async {
    if (options.path == '/auth/login') {
      return _json({
        'success': true,
        'data': {
          'token': '42|token',
          'token_type': 'Bearer',
          'user': userJson,
        },
      });
    }
    if (options.path == '/auth/me') {
      return _json({'success': true, 'data': userJson});
    }
    if (options.path == '/auth/logout') {
      return _json({'success': true});
    }
    return _json({'success': true, 'data': []});
  });
  return ApiClient(tokenStorage: storage, dio: dio);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Yemen 22 Governorates & 333 Districts Dataset', () {
    test('bundled JSON asset has exactly 22 governorates, 333 districts, no duplicates, no orphans', () {
      final raw = File('assets/data/yemen_admin_divisions.json').readAsStringSync();
      final service = YemenLocationService.fromJsonString(raw);

      expect(service.governorates.length, 22);
      expect(service.districts.length, 333);

      final govIds = service.governorates.map((g) => g.id).toSet();
      expect(govIds.length, 22);
      expect(
        service.governorates.any((g) => g.nameEn == 'Amanat Al-Asimah'),
        isTrue,
      );
      expect(
        service.governorates.any((g) => g.nameEn.contains('Socotra')),
        isTrue,
      );

      final pcodePairs = <String>{};
      for (final d in service.districts) {
        expect(govIds.contains(d.governorateId), isTrue);
        expect(d.code, isNot('haraz')); // legacy inactive row excluded
        expect(pcodePairs.add('${d.governorateId}:${d.pcode}'), isTrue);
      }

      // Filtering strictly returns only selected governorate districts
      final sanaa = service.findGovernorateByName('صنعاء')!;
      final taiz = service.findGovernorateByName('Taiz')!;
      final sanaaDists = service.districtsForGovernorate(sanaa.id);
      final taizDists = service.districtsForGovernorate(taiz.id);
      expect(sanaaDists.length, 16);
      expect(taizDists.length, 23);
      expect(sanaaDists.every((d) => d.governorateId == sanaa.id), isTrue);
      expect(taizDists.every((d) => d.governorateId == taiz.id), isTrue);

      // Tolerant Arabic/English search
      expect(service.searchGovernorates('سقطرى').length, 1);
      expect(service.searchGovernorates('socotra').length, 1);
      expect(
        service.searchDistricts(governorateId: sanaa.id, query: 'مناخة').length,
        1,
      );
      expect(
        service.searchDistricts(governorateId: taiz.id, query: 'مناخة').length,
        0,
      );
    });

    testWidgets('YemenLocationPicker filters districts and clears district when governorate changes', (tester) async {
      final raw = File('assets/data/yemen_admin_divisions.json').readAsStringSync();
      final service = YemenLocationService.fromJsonString(raw);
      YemenGovernorate? lastGov;
      YemenDistrict? lastDist;
      var callCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: YemenLocationPicker(
                  initialGovernorate: 'صنعاء',
                  initialDistrict: 'مديرية مناخة',
                  locationService: service,
                  onChanged: (gov, dist) {
                    callCount++;
                    lastGov = gov;
                    lastDist = dist;
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('صنعاء'), findsOneWidget);
      expect(find.text('مديرية مناخة'), findsOneWidget);

      // Change governorate to Taiz (id=4) -> district must clear immediately
      await tester.tap(find.byKey(const Key('yemen_governorate_picker')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('gov_option_search_field')),
        'تعز',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('gov_option_4')));
      await tester.pumpAndSettle();

      expect(callCount, 1);
      expect(lastGov?.nameAr, 'تعز');
      expect(lastDist, isNull);
      expect(find.text('مديرية مناخة'), findsNothing);
      expect(find.text('اختر المديرية'), findsOneWidget);

      // District list now shows Taiz districts only (no Manakhah)
      await tester.tap(find.byKey(const Key('yemen_district_picker')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('dist_option_search_field')),
        'مناخة',
      );
      await tester.pumpAndSettle();
      expect(find.text('لا توجد نتائج مطابقة'), findsOneWidget);
    });
  });

  group('Bottom Nav Active Circle, Header Settings/Back & Account UI', () {
    testWidgets('Green circle indicator moves across all 5 tabs and main sections show Settings only', (tester) async {
      final tabExpectations = <(String route, AgriTechNavTab tab)>[
        (AppRoutes.home, AgriTechNavTab.home),
        (AppRoutes.monitoring, AgriTechNavTab.monitoring),
        (AppRoutes.diagnosis, AgriTechNavTab.diagnosis),
        (AppRoutes.myFarms, AgriTechNavTab.farms),
        (AppRoutes.myAccount, AgriTechNavTab.account),
      ];

      final startPositions = <double>[];
      for (final (route, _) in tabExpectations) {
        await tester.pumpWidget(
          MyApp(key: ValueKey('main_$route'), initialRoute: route),
        );
        await tester.pumpAndSettle();

        // Main section shows Settings ONLY, never Back
        expect(find.byKey(const Key('header_settings_button')), findsOneWidget);
        expect(find.byKey(const Key('header_back_button')), findsNothing);

        final indicator = tester.widget<AnimatedPositionedDirectional>(
          find.byKey(const Key('bottom_nav_active_indicator')),
        );
        startPositions.add(indicator.start!);
      }

      // Every tab gets a distinct horizontal indicator position (strictly increasing in slot order)
      expect(startPositions.toSet().length, 5);
      for (var i = 1; i < startPositions.length; i++) {
        expect(startPositions[i], greaterThan(startPositions[i - 1]));
      }
    });

    testWidgets('Duplicate Settings button removed from My Account data section', (tester) async {
      await tester.pumpWidget(
        const MyApp(initialRoute: AppRoutes.myAccount),
      );
      await tester.pumpAndSettle();

      // Top app bar has exactly one Settings icon button, none beside بيانات الحساب
      expect(find.byKey(const Key('header_settings_button')), findsOneWidget);
      expect(find.text('بيانات الحساب'), findsOneWidget);
      expect(find.text('الإعدادات'), findsNothing);
    });
  });

  group('Privacy Policy & Terms of Use Versioned Consent Gate', () {
    testWidgets('Farmer cannot enter Home without accepting both documents; persists across logout/login; re-prompts on version bump', (tester) async {
      final client = _buildMockFarmerClient();
      final storage = InMemoryTokenStorage();

      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('consent_flow_1'),
          initialRoute: AppRoutes.login,
          apiClient: client,
          tokenStorage: storage,
          socialIdentityClient: _NoopSocial(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'farmer42@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Pass@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      // Redirected to consent screen
      expect(find.byKey(const Key('privacy_terms_consent_page')), findsOneWidget);

      // Continue disabled when neither accepted
      ElevatedButton continueBtn() => tester.widget<ElevatedButton>(
        find.byKey(const Key('consent_continue_button')),
      );
      expect(continueBtn().onPressed, isNull);

      // Accept only privacy -> still disabled
      await tester.tap(find.byKey(const Key('consent_privacy_checkbox')));
      await tester.pumpAndSettle();
      expect(continueBtn().onPressed, isNull);

      // Accept terms too -> enabled
      await tester.ensureVisible(find.byKey(const Key('consent_terms_checkbox')));
      await tester.tap(find.byKey(const Key('consent_terms_checkbox')));
      await tester.pumpAndSettle();
      expect(continueBtn().onPressed, isNotNull);

      // Continue -> Home
      await tester.ensureVisible(find.byKey(const Key('consent_continue_button')));
      await tester.tap(find.byKey(const Key('consent_continue_button')));
      await tester.pumpAndSettle();
      expect(find.text('إليك ملخص الحالة الزراعية اليوم'), findsOneWidget);

      // Re-login with persisted consent -> skips consent screen straight to Home!
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('consent_flow_2'),
          initialRoute: AppRoutes.login,
          apiClient: _buildMockFarmerClient(),
          tokenStorage: InMemoryTokenStorage(),
          socialIdentityClient: _NoopSocial(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'farmer42@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Pass@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('privacy_terms_consent_page')), findsNothing);
      expect(find.text('إليك ملخص الحالة الزراعية اليوم'), findsOneWidget);

      // Simulate outdated stored policy version -> re-prompts consent screen!
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'privacy_terms_consent_user_42',
        jsonEncode({
          'user_id': 42,
          'privacy_version': '0.9-draft',
          'terms_version': AppState.termsOfUseVersion,
          'accepted_at': '2026-01-01T00:00:00Z',
        }),
      );
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('consent_flow_3'),
          initialRoute: AppRoutes.login,
          apiClient: _buildMockFarmerClient(),
          tokenStorage: InMemoryTokenStorage(),
          socialIdentityClient: _NoopSocial(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'farmer42@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Pass@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('privacy_terms_consent_page')), findsOneWidget);
    });
  });

  group('Bluetooth & Location First-Time Guidance', () {
    testWidgets('Shows guidance for BT disabled, Location disabled (API<=30), and permission rationale/denied flows', (tester) async {
      final driver = _FakeEsp32Driver(
        state: const BluetoothAdapterState(
          supported: true,
          enabled: false,
          permissionsGranted: false,
          locationEnabled: false,
          locationRequiredForBleScan: true,
          sdkInt: 30,
        ),
        grantPermissionResult: false,
      );

      await tester.pumpWidget(
        MyApp(
          initialRoute: AppRoutes.esp32Connect,
          esp32ConnectivityDriver: driver,
        ),
      );
      await tester.pumpAndSettle();

      // Exact requested Arabic guidance message shown
      expect(find.byKey(const Key('ble_first_time_guidance_banner')), findsOneWidget);
      expect(
        find.text(
          'لتوصيل الحساس لأول مرة، يرجى التأكد من تشغيل البلوتوث وخدمة الموقع ومنح التطبيق الأذونات المطلوبة لإتمام عملية البحث والربط.',
        ),
        findsOneWidget,
      );

      // Scan button must stay disabled when BT/Location/permissions missing
      final scanBtn = tester.widget<ElevatedButton>(
        find.byKey(const Key('ble_scan_button')),
      );
      expect(scanBtn.onPressed, isNull);

      // Open Bluetooth settings button triggers driver
      await tester.tap(find.byKey(const Key('ble_open_bt_settings_button')));
      await tester.pumpAndSettle();
      expect(driver.openedSettingsTypes, contains('bluetooth'));

      // Open Location settings button triggers driver
      await tester.tap(find.byKey(const Key('ble_open_location_settings_button')));
      await tester.pumpAndSettle();
      expect(driver.openedSettingsTypes, contains('location'));

      // Request permissions shows rationale dialog BEFORE calling driver
      await tester.ensureVisible(
        find.byKey(const Key('ble_request_permissions_button')),
      );
      await tester.tap(find.byKey(const Key('ble_request_permissions_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ble_permission_rationale_dialog')), findsOneWidget);
      expect(driver.permissionRequests, 0);

      // Confirm rationale -> denied -> shows clear error + App Settings button
      await tester.tap(
        find.byKey(const Key('ble_permission_rationale_continue_button')),
      );
      await tester.pumpAndSettle();
      expect(driver.permissionRequests, 1);
      expect(find.byKey(const Key('ble_error_box')), findsOneWidget);
      expect(find.byKey(const Key('ble_open_app_settings_button')), findsOneWidget);
    });

    testWidgets('Successful first-time discovery lists devices without claiming connected prematurely, and hides guidance after setup', (tester) async {
      final driver = _FakeEsp32Driver(
        state: const BluetoothAdapterState(
          supported: true,
          enabled: true,
          permissionsGranted: true,
          locationEnabled: true,
          locationRequiredForBleScan: false,
          sdkInt: 33,
        ),
        scanDevices: const [
          BleDiscoveredDevice(
            id: 'AA:BB:CC:DD:EE:FF',
            name: 'AgriTech-ESP32',
            rssi: -54,
          ),
        ],
      );

      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('ble_ready_1'),
          initialRoute: AppRoutes.esp32Connect,
          esp32ConnectivityDriver: driver,
        ),
      );
      await tester.pumpAndSettle();

      // Run scan -> discovers device, does NOT show connected panel prematurely
      await tester.ensureVisible(find.byKey(const Key('ble_scan_button')));
      await tester.tap(find.byKey(const Key('ble_scan_button')));
      await tester.pumpAndSettle();
      expect(find.text('AgriTech-ESP32'), findsOneWidget);
      expect(find.byKey(const Key('ble_connected_panel')), findsNothing);

      // Re-opening screen once services/permissions ready & guidance seen does not repeat banner
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('ble_ready_2'),
          initialRoute: AppRoutes.esp32Connect,
          esp32ConnectivityDriver: driver,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('ble_first_time_guidance_banner')),
        findsNothing,
      );
    });

    testWidgets('Shows clear Arabic warning for non-ESP32 weak BLE devices and localizes GATT 133 errors', (tester) async {
      // 1. Verify MethodChannel error mapping for BLE_CONNECT_FAILED (status 133)
      const channel = MethodChannel(Esp32ConnectivityService.channelName);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'connectBleDevice') {
          throw PlatformException(
            code: 'BLE_CONNECT_FAILED',
            message: 'Device disconnected during handshake (GATT status 133).',
            details: const {'status': 133},
          );
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final service = Esp32ConnectivityService(channel: channel);
      await expectLater(
        () => service.connectBleDevice('EA:A0:01:39:EB:00'),
        throwsA(
          isA<Esp32ConnectivityException>()
              .having((e) => e.code, 'code', 'BLE_CONNECT_FAILED')
              .having((e) => e.localizedMessage(true), 'arMsg', contains('GATT 133'))
              .having((e) => e.localizedMessage(true), 'arMsg', contains('AgriTech-ESP32'))
              .having((e) => e.localizedMessage(false), 'enMsg', contains('GATT status 133')),
        ),
      );

      // 2. Verify UI warns when scan only returns unrecognized weak devices
      final driver = _FakeEsp32Driver(
        state: const BluetoothAdapterState(
          supported: true,
          enabled: true,
          permissionsGranted: true,
          locationEnabled: true,
          locationRequiredForBleScan: false,
          sdkInt: 33,
        ),
        scanDevices: const [
          BleDiscoveredDevice(
            id: 'EA:A0:01:39:EB:00',
            name: 'HT17',
            rssi: -98,
          ),
        ],
      );

      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('ble_weak_non_esp32'),
          initialRoute: AppRoutes.esp32Connect,
          esp32ConnectivityDriver: driver,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('ble_scan_button')));
      await tester.tap(find.byKey(const Key('ble_scan_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ble_no_esp32_hint')), findsOneWidget);
      expect(find.text('HT17'), findsOneWidget);
      expect(find.text('جهاز غير معروف • إشارة ضعيفة'), findsOneWidget);
    });
  });

  group('Dynamic Arabic (RTL) / English (LTR) Localization', () {
    testWidgets('Switching language flips directionality immediately and preserves user-generated content', (tester) async {
      await tester.pumpWidget(
        const MyApp(initialRoute: AppRoutes.settings),
      );
      await tester.pumpAndSettle();

      Directionality dirOfSettings() => tester.widget<Directionality>(
        find.descendant(
          of: find.byType(MaterialApp),
          matching: find.byType(Directionality),
        ).first,
      );
      expect(dirOfSettings().textDirection, TextDirection.rtl);

      // Switch to English
      await tester.tap(find.byKey(const Key('settings_lang_en_button')));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(dirOfSettings().textDirection, TextDirection.ltr);

      // Check MyAccountPage in English while keeping user-generated Arabic name unchanged
      await tester.tap(find.byKey(const Key('header_back_button')));
      await tester.pumpAndSettle();
      // Open a fresh MyApp preserving language via Settings inside AppState
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('ugc_check_en'),
          initialRoute: AppRoutes.login,
          apiClient: _buildMockFarmerClient(fullName: 'أحمد الحرازي'),
          tokenStorage: InMemoryTokenStorage(),
          socialIdentityClient: _NoopSocial(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('header_settings_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('general_settings_lang_en_button')));
      await tester.pumpAndSettle();
      expect(find.text('General Settings'), findsOneWidget);
      await tester.tap(find.byKey(const Key('header_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('Sign In'), findsWidgets);

      // Login as farmer with Arabic name while English UI is active
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'privacy_terms_consent_user_42',
        jsonEncode({
          'user_id': 42,
          'privacy_version': AppState.privacyPolicyVersion,
          'terms_version': AppState.termsOfUseVersion,
          'accepted_at': '2026-12-23T00:00:00Z',
        }),
      );
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'farmer42@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Pass@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      // UI chrome switched to English LTR; UGC farmer name stayed Arabic!
      expect(find.text("Here is today's agricultural overview"), findsOneWidget);
      await tester.tap(find.byKey(const Key('nav_tab_account')));
      await tester.pumpAndSettle();
      expect(find.text('Account Details'), findsOneWidget);
      expect(find.text('أحمد الحرازي'), findsWidgets);
    });
  });
}
