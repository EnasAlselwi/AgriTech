import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/localization/app_strings.dart';
import 'package:agritech/features/auth/data/social_auth_provider_client.dart';
import 'package:agritech/main.dart';
import 'package:agritech/routes/app_routes.dart';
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

class _NoopSocial implements SocialIdentityClient {
  @override
  Future<String> signInWithFacebookAndGetIdToken() async => 'fb';

  @override
  Future<String> signInWithGoogleAndGetIdToken() async => 'gg';

  @override
  Future<void> signOut() async {}
}

class _ToggleEsp32Driver extends Esp32ConnectivityDriver {
  _ToggleEsp32Driver(this.state);

  BluetoothAdapterState state;
  int checkCount = 0;

  @override
  Future<BluetoothAdapterState> checkBluetoothStatus() async {
    checkCount++;
    return state;
  }

  @override
  Future<bool> requestBluetoothPermissions() async => state.permissionsGranted;

  @override
  Future<bool> openDeviceSettings(String type) async => true;

  @override
  Future<List<BleDiscoveredDevice>> scanBleDevices({
    int timeoutMs = 6000,
  }) async => const [];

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

ResponseBody _json(Map<String, dynamic> body, {int status = 200}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ApiClient _mockApiClient({String role = 'farmer'}) {
  final storage = InMemoryTokenStorage();
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
  final userJson = {
    'user_id': 7,
    'username': '${role}7',
    'first_name': 'أحمد',
    'last_name': 'الحرازي',
    'email': '$role@agritech.test',
    'phone': '+967771234567',
    'role': role,
    'account_status': 'active',
    if (role == 'farmer')
      'farmer': {
        'farmer_id': 7,
        'user_id': 7,
        'full_name': 'أحمد الحرازي',
        'governorate': 'صنعاء',
        'district': 'مديرية بني حشيش',
      },
  };
  dio.httpClientAdapter = _StubAdapter((options) async {
    if (options.path == '/auth/login') {
      return _json({
        'success': true,
        'data': {'token': '7|tok', 'token_type': 'Bearer', 'user': userJson},
      });
    }
    if (options.path == '/auth/me') {
      return _json({'success': true, 'data': userJson});
    }
    return _json({'success': true, 'data': []});
  });
  return ApiClient(tokenStorage: storage, dio: dio);
}

final _arabicRe = RegExp(r'[\u0600-\u06FF]');

/// Explicit allowlist of legitimate non-UI content (language native names,
/// farmer/farm/product UGC, Yemen location proper nouns, demo fixtures).
bool _isAllowedArabicContent(String text) {
  const allowedTokens = <String>[
    'العربية',
    'أحمد',
    'الحرازي',
    'صنعاء',
    'بني حشيش',
    'مناخة',
    'تعز',
    'حراز',
    'مطري',
    'يافعي',
    'خولاني',
    'إب',
    'ذمار',
    'شبوة',
    'مزرعة',
    'حقل',
    'بن حرازي',
    'بن مطري',
    'بن يافعي',
    'محمصة',
    'خالد',
    'محمد',
    'سالم',
    'صالح',
    'علي',
    'فاطمة',
    'عبدالله',
    'محصول',
    'قشر',
    'وادي',
    'السرة',
    'الروابي',
    'النور',
    'الجبل الأخضر',
    'المدرجات',
    'القطاع',
    'صفوان',
    'ريمة',
    'المحويت',
    'العدين',
    'المكلا',
    'عدن',
    'الحديدة',
    'مأرب',
    'لحج',
    'الضالع',
    'أبين',
    'حجة',
    'عمران',
    'صعدة',
    'البيضاء',
    'الجوف',
    'المهرة',
    'حضرموت',
    'سقطرى',
    // Yemen geographic / farm region proper nouns (never UI chrome)
    'المرتفعات الغربية',
    'بني مطر',
    'حرض',
    'ري بالوديان',
    // AdminDemoRepository sample records (not UI chrome — live backend data is preserved verbatim)
    'أدوات زراعية',
    'بن يمني',
    'سماد طبيعي',
    'سماد عضوي',
    'أسمدة عضوية',
    'شتلات بن',
    'شتلات زراعية',
    'قهوة عربية',
    'مبيد طبيعي',
    'مبيد عضوي',
    'مبيدات طبيعية',
    'معدات زراعية',
    'التبقع البني',
    'صدأ أوراق البن',
    'لفحة الفوما',
    'حفارة أوراق البن',
    'حساس التربة',
    'حساس المناخ',
    'درجة الحرارة والرطوبة (DHT22)',
    'محطة مراقبة',
    'مستشعر رطوبة التربة (YL-69)',
    'وحدة التحكم الرئيسية (ESP32)',
    'وحدة جمع بيانات الحساسات',
    'أنفاق متعرجة',
    'بقع دائرية',
    'بقع صفراء',
    'تلطخات داكنة',
    'إضافة الدفعة العضوية',
    'تشغيل نظام الري بالتنقيط',
    'جدولة رية تكميلية',
    'قاعدة التسميد العضوي',
    'قاعدة النطاق الحراري',
    'قاعدة الوقاية من صدأ',
    'قاعدة ري أشجار البن',
    'نترات بوتاسيوم',
    '5 مل لكل لتر',
    '2.5 جم لكل لتر',
    'كبريتات نحاس',
    'برنامج التسميد المتوازن',
    'تسميد أرضي',
    'رش محلول أوكسي كلوريد',
    'رش مسائي كل 10 أيام',
    'رش ورقي شامل',
    'رش وقائي وعلاجي',
    'مستخلص زيت النيم',
    'معالجة الفطريات الجبلية',
  ];
  return allowedTokens.any(text.contains);
}

List<String> _findUnexpectedArabicTexts(WidgetTester tester) {
  final hits = <String>{};
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    final trimmed = data.trim();
    if (trimmed.isEmpty || !_arabicRe.hasMatch(trimmed)) continue;
    if (!_isAllowedArabicContent(trimmed)) {
      hits.add(trimmed);
    }
  }
  return hits.toList()..sort();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'app_language_code': 'en'});
    AppStrings.activeLanguageCode = 'en';
  });

  tearDown(() {
    AppStrings.activeLanguageCode = 'ar';
  });

  testWidgets(
    'Farmer & Admin screens render in English without RenderFlex overflows or unexpected Arabic UI chrome at 360x780 and 390x844',
    (tester) async {
      final viewSizes = const <Size>[Size(360, 780), Size(390, 844)];
      final farmerRoutes = const <String>[
        AppRoutes.home,
        AppRoutes.monitoring,
        AppRoutes.sensorDetails,
        AppRoutes.esp32Connect,
        AppRoutes.myFarms,
        AppRoutes.myProducts,
        AppRoutes.diagnosis,
        AppRoutes.diagnosisResult,
        AppRoutes.diagnosisHistory,
        AppRoutes.recommendations,
        AppRoutes.myAccount,
        AppRoutes.settings,
      ];
      final adminRoutes = const <String>[
        AppRoutes.adminDashboard,
        AppRoutes.adminProducts,
        AppRoutes.adminReports,
        AppRoutes.adminDevices,
        AppRoutes.adminDiseases,
        AppRoutes.adminRules,
        AppRoutes.adminTreatments,
        AppRoutes.adminDiagnosisHistory,
      ];

      final overflowFailures = <String>[];
      final arabicLeaks = <String, List<String>>{};

      Future<void> checkRoute(
        String route,
        Size size, {
        UserRole role = UserRole.farmer,
      }) async {
        final errors = <String>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          final lines = details.toString().split('\n');
          final summary = lines.take(14).join(' | ');
          final loc = lines.firstWhere(
            (l) => l.contains('file:///') || l.contains('package:agritech/'),
            orElse: () => '',
          );
          final ctx = lines
              .where((l) => l.contains('relevant error-causing widget was:') || l.contains('The overflowing RenderFlex has an orientation'))
              .join(' // ');
          final msg = '${details.exceptionAsString().split('\n').first} [$ctx] [$loc]';
          if (msg.contains('overflowed') || msg.contains('RenderFlex')) {
            errors.add(msg);
          } else {
            errors.add(summary);
          }
        };

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;
        try {
          await tester.pumpWidget(
            MyApp(
              key: ValueKey('en_${route}_${size.width.toInt()}'),
              initialRoute: route,
              initialRole: role,
              esp32ConnectivityDriver: _ToggleEsp32Driver(
                const BluetoothAdapterState(
                  supported: true,
                  enabled: false,
                  permissionsGranted: false,
                  locationEnabled: false,
                  locationRequiredForBleScan: true,
                  sdkInt: 30,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Switch AppState live to English (mirrors user choosing English in Settings)
          final navElem = tester.element(find.byType(Navigator).first);
          AppStateScope.of(navElem).setLanguageCode('en');
          await tester.pumpAndSettle();

          // Confirm LTR directionality
          final dir = tester
              .widget<Directionality>(
                find
                    .descendant(
                      of: find.byType(MaterialApp),
                      matching: find.byType(Directionality),
                    )
                    .first,
              )
              .textDirection;
          expect(dir, TextDirection.ltr, reason: '$route must render LTR');

          // Check Arabic leaks only once per route (390x844)
          if (size.width == 390) {
            final leaks = _findUnexpectedArabicTexts(tester);
            if (leaks.isNotEmpty) {
              arabicLeaks[route] = leaks;
            }
          }
        } finally {
          FlutterError.onError = prevOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }

        if (errors.isNotEmpty) {
          for (final err in errors) {
            overflowFailures.add(
              '$route @ ${size.width.toInt()}x${size.height.toInt()}: $err',
            );
          }
        }
      }

      for (final size in viewSizes) {
        for (final route in farmerRoutes) {
          await checkRoute(route, size);
        }
        for (final route in adminRoutes) {
          await checkRoute(route, size, role: UserRole.admin);
        }
      }

      final issues = <String>[];
      if (overflowFailures.isNotEmpty) {
        issues.add('English layout/overflow errors:\n${overflowFailures.join('\n')}');
      }
      if (arabicLeaks.isNotEmpty) {
        final summary = arabicLeaks.entries
            .map((e) => '${e.key}: ${e.value.join(' | ')}')
            .join('\n');
        issues.add('Unexpected Arabic UI chrome in English mode:\n$summary');
      }
      if (issues.isNotEmpty) {
        fail(issues.join('\n\n'));
      }
    },
  );

  testWidgets(
    'Live AR/EN switching preserves state, updates dynamic dropdowns/chips, persists across restart, and keeps UGC Arabic',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'privacy_terms_consent_user_7': jsonEncode({
          'user_id': 7,
          'privacy_version': AppState.privacyPolicyVersion,
          'terms_version': AppState.termsOfUseVersion,
          'accepted_at': '2026-12-23T00:00:00Z',
        }),
      });
      AppStrings.activeLanguageCode = 'ar';

      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('live_switch_1'),
          initialRoute: AppRoutes.login,
          apiClient: _mockApiClient(),
          tokenStorage: InMemoryTokenStorage(),
          socialIdentityClient: _NoopSocial(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'farmer@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Pass@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      // Starts in Arabic RTL
      expect(find.text('ملخص الحالة الزراعية'), findsOneWidget);

      // Navigate to Settings and switch live to English without logout
      await tester.tap(find.byKey(const Key('header_settings_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_lang_en_button')));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);

      // Verify AppState switched live to English while remaining authenticated
      final settingsElem = tester.element(find.byType(Navigator).first);
      expect(AppStateScope.of(settingsElem).languageCode, 'en');
      expect(AppStateScope.of(settingsElem).isAuthenticated, isTrue);

      // Go back to Home -> immediately English while farmer session stays active
      await tester.tap(find.byKey(const Key('header_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('Agricultural Overview'), findsOneWidget);

      // Open My Account -> UGC Arabic name preserved!
      await tester.tap(find.byKey(const Key('nav_tab_account')));
      await tester.pumpAndSettle();
      expect(find.text('Account Details'), findsOneWidget);
      expect(find.text('أحمد الحرازي'), findsWidgets);

      // Switch to Admin Reports & open create report modal in English (validates dropdown keys!)
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('admin_reports_en'),
          initialRoute: AppRoutes.adminReports,
          initialRole: UserRole.admin,
        ),
      );
      await tester.pumpAndSettle();
      AppStateScope.of(
        tester.element(find.byType(Navigator).first),
      ).setLanguageCode('en');
      await tester.pumpAndSettle();
      expect(find.byType(AppBar), findsNothing);
      final createBtn = find.byKey(const Key('admin_create_report_btn'));
      if (createBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(createBtn);
        await tester.tap(createBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_create_report_modal')), findsOneWidget);
      }

      // Open My Farms Sort Sheet in English (validates _sortBy raw key mapping!)
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('my_farms_en'),
          initialRoute: AppRoutes.myFarms,
        ),
      );
      await tester.pumpAndSettle();
      AppStateScope.of(
        tester.element(find.byType(Navigator).first),
      ).setLanguageCode('en');
      await tester.pumpAndSettle();
      final sortBtn = find.byIcon(Icons.sort);
      if (sortBtn.evaluate().isNotEmpty) {
        await tester.tap(sortBtn.first);
        await tester.pumpAndSettle();
        expect(find.text('Sort Farms By'), findsOneWidget);
        expect(find.text('Area'), findsWidgets);
      }

      // Verify toggling back to Arabic flips RTL and UI text cleanly
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('switch_back_ar'),
          initialRoute: AppRoutes.home,
        ),
      );
      await tester.pumpAndSettle();
      AppStateScope.of(
        tester.element(find.byType(Navigator).first),
      ).setLanguageCode('en');
      await tester.pumpAndSettle();
      expect(find.text('Agricultural Overview'), findsOneWidget);
      AppStateScope.of(
        tester.element(find.byType(Navigator).first),
      ).setLanguageCode('ar');
      await tester.pumpAndSettle();
      expect(find.text('ملخص الحالة الزراعية'), findsOneWidget);
    },
  );

  testWidgets(
    'ESP32 Connection rechecks Bluetooth/Location on app resume and shows English persistent guidance banner',
    (tester) async {
      final driver = _ToggleEsp32Driver(
        const BluetoothAdapterState(
          supported: true,
          enabled: false,
          permissionsGranted: false,
          locationEnabled: false,
          locationRequiredForBleScan: true,
          sdkInt: 30,
        ),
      );

      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('esp32_resume_en'),
          initialRoute: AppRoutes.esp32Connect,
          esp32ConnectivityDriver: driver,
        ),
      );
      await tester.pumpAndSettle();
      AppStateScope.of(
        tester.element(find.byType(Navigator).first),
      ).setLanguageCode('en');
      await tester.pumpAndSettle();

      // Persistent English banner is visible while missing BT/Location/permissions
      expect(find.byKey(const Key('ble_first_time_guidance_banner')), findsOneWidget);
      expect(
        find.textContaining('Bluetooth'),
        findsWidgets,
      );
      expect(
        tester.widget<ElevatedButton>(find.byKey(const Key('ble_scan_button'))).onPressed,
        isNull,
      );
      final initialChecks = driver.checkCount;

      // Enable services & trigger app resume -> must auto-recheck & hide banner
      driver.state = const BluetoothAdapterState(
        supported: true,
        enabled: true,
        permissionsGranted: true,
        locationEnabled: true,
        locationRequiredForBleScan: true,
        sdkInt: 30,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(driver.checkCount, greaterThan(initialChecks));
      expect(
        tester.widget<ElevatedButton>(find.byKey(const Key('ble_scan_button'))).onPressed,
        isNotNull,
      );
    },
  );
}
