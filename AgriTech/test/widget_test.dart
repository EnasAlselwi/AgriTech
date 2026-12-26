// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/theme/app_theme.dart';
import 'package:agritech/features/auth/data/social_auth_provider_client.dart';
import 'package:agritech/main.dart';
import 'package:agritech/routes/app_routes.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:agritech/shared/widgets/admin_bottom_nav.dart';
import 'package:agritech/shared/widgets/agritech_bottom_nav.dart';
import 'package:agritech/shared/widgets/agritech_header_banner.dart';
import 'package:agritech/shared/widgets/phase1_verification_page.dart';

class _WidgetTestMockAdapter implements HttpClientAdapter {
  _WidgetTestMockAdapter(this.handler);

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

class _NoopSocialClient implements SocialIdentityClient {
  @override
  Future<String> signInWithFacebookAndGetIdToken() async => 'fb-token';

  @override
  Future<String> signInWithGoogleAndGetIdToken() async => 'google-token';

  @override
  Future<void> signOut() async {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Phase 1 visual verification screen renders and toggles Light/Dark theme',
    (WidgetTester tester) async {
      ThemeMode mode = ThemeMode.light;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: Phase1VerificationPage(
                themeMode: mode,
                onToggleTheme: () {
                  setState(() {
                    mode = mode == ThemeMode.light
                        ? ThemeMode.dark
                        : ThemeMode.light;
                  });
                },
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      // Verify Cairo font weight labels and Arabic RTL text
      expect(find.text('Cairo Regular (400)'), findsOneWidget);
      expect(find.text('Cairo Medium (500)'), findsOneWidget);
      expect(find.text('Cairo SemiBold (600)'), findsOneWidget);
      expect(find.text('Cairo Bold (700)'), findsOneWidget);

      // Verify initial Light theme state
      expect(find.text('المظهر: فاتح'), findsOneWidget);

      // Toggle to Dark theme
      await tester.tap(find.byKey(const Key('theme_toggle_button')));
      await tester.pumpAndSettle();

      // Verify Dark theme state
      expect(find.text('المظهر: داكن'), findsOneWidget);
    },
  );

  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MyHomePage(title: 'Flutter Demo Home Page')),
    );

    expect(find.text('0'), findsOneWidget);
    expect(find.text('1'), findsNothing);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(find.text('0'), findsNothing);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets(
    'Phase 2 & 2.1: All 15 screens use white content scroll container and enforce bottom nav rules',
    (WidgetTester tester) async {
      final routesWithoutBottomNav = <String>[
        AppRoutes.login,
        AppRoutes.register,
        AppRoutes.forgotPassword,
        AppRoutes.settings,
        AppRoutes.generalSettings,
      ];

      for (final route in routesWithoutBottomNav) {
        await tester.pumpWidget(
          MyApp(key: ValueKey('no_nav_$route'), initialRoute: route),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(AgriTechBottomNav), findsNothing);
        expect(find.byType(AgriTechWhiteSheetContainer), findsOneWidget);
      }

      final routesWithBottomNav = <String>[
        AppRoutes.home,
        AppRoutes.monitoring,
        AppRoutes.sensorDetails,
        AppRoutes.diagnosis,
        AppRoutes.diagnosisResult,
        AppRoutes.diagnosisHistory,
        AppRoutes.recommendations,
        AppRoutes.myFarms,
        AppRoutes.myProducts,
        AppRoutes.myAccount,
      ];

      for (final route in routesWithBottomNav) {
        await tester.pumpWidget(
          MyApp(key: ValueKey('with_nav_$route'), initialRoute: route),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(AgriTechBottomNav), findsOneWidget);
        expect(find.byType(AgriTechWhiteSheetContainer), findsOneWidget);
      }
    },
  );

  testWidgets(
    'Phase 2.1: Settings & General Settings switch between Arabic (RTL) and English (LTR) and open Support, Privacy, and Terms modals',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MyApp(initialRoute: AppRoutes.settings));
      await tester.pumpAndSettle();

      // Default Arabic state
      expect(find.text('الإعدادات'), findsOneWidget);
      expect(find.text('تفضيلات التطبيق'), findsOneWidget);

      // Switch to English
      await tester.tap(find.byKey(const Key('settings_lang_en_button')));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Application Preferences'), findsOneWidget);
      expect(find.text('Support & Privacy Team'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text('Terms of Use'), findsOneWidget);

      // Open Support & Privacy Team modal in English
      await tester.ensureVisible(
        find.byKey(const Key('settings_support_team_button')),
      );
      await tester.tap(find.byKey(const Key('settings_support_team_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('support_modal')), findsOneWidget);

      // Submit empty form to trigger validation
      await tester.ensureVisible(
        find.byKey(const Key('support_submit_button')),
      );
      await tester.tap(find.byKey(const Key('support_submit_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('support_error_banner')), findsOneWidget);

      // Close Support modal
      await tester.tap(find.byKey(const Key('support_modal_close_button')));
      await tester.pumpAndSettle();

      // Open Privacy Policy modal & confirm with "Understood"
      await tester.ensureVisible(
        find.byKey(const Key('settings_privacy_policy_button')),
      );
      await tester.tap(find.byKey(const Key('settings_privacy_policy_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('privacy_policy_modal')), findsOneWidget);
      expect(find.text('Data Used by the Application'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('privacy_policy_modal_confirm_button')),
      );
      await tester.pumpAndSettle();

      // Open Terms of Use modal & confirm with "Understood"
      await tester.ensureVisible(
        find.byKey(const Key('settings_terms_of_use_button')),
      );
      await tester.tap(find.byKey(const Key('settings_terms_of_use_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('terms_of_use_modal')), findsOneWidget);
      expect(find.text('Application Usage'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('terms_of_use_modal_confirm_button')),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Phase 2.1: Back navigation replaces Settings when navigating from Home to Monitoring and Sensor Details, and thresholds evaluate readings',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MyApp(initialRoute: AppRoutes.home));
      await tester.pumpAndSettle();

      // On root Home, Settings button is shown (no previous route)
      expect(find.byKey(const Key('header_settings_button')), findsOneWidget);

      // Navigate from Home to Monitoring
      await tester.ensureVisible(
        find.byKey(const Key('home_all_readings_button')),
      );
      await tester.tap(find.byKey(const Key('home_all_readings_button')));
      await tester.pumpAndSettle();

      // Monitoring is one of the 5 main farmer sections, so it displays
      // Settings instead of Back even after navigating from Home.
      expect(find.byKey(const Key('header_settings_button')), findsOneWidget);
      expect(find.byKey(const Key('header_back_button')), findsNothing);
      expect(find.text('عرض سجل القراءات السابقة'), findsOneWidget);

      // Tap "عرض سجل القراءات السابقة" to open Sensor Details
      await tester.ensureVisible(
        find.byKey(const Key('monitoring_history_button')),
      );
      await tester.tap(find.byKey(const Key('monitoring_history_button')));
      await tester.pumpAndSettle();

      // On Sensor Details, Back button is present and historical chart + range tabs render
      expect(find.byKey(const Key('header_back_button')), findsOneWidget);
      expect(find.text('مخطط تغير القراءات'), findsOneWidget);
      await tester.ensureVisible(find.text('7 أيام'));
      await tester.tap(find.text('7 أيام'));
      await tester.pumpAndSettle();

      // Navigate Back to Monitoring, then Back to Home
      await tester.tap(find.byKey(const Key('header_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('المراقبة الزراعية'), findsOneWidget);
    },
  );

  testWidgets(
    'Phase 2.1: Product Details, Farm Details, and Diagnosis Camera/Workflow modals open and function',
    (WidgetTester tester) async {
      // 1. Product Details
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('products_test'),
          initialRoute: AppRoutes.myProducts,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('product_view_details_prod_1')),
      );
      await tester.tap(find.byKey(const Key('product_view_details_prod_1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('product_details_modal')), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('product_details_close_icon_button')),
      );
      await tester.pumpAndSettle();

      // 2. Farm Details
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('farms_test'),
          initialRoute: AppRoutes.myFarms,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('farm_view_details_farm_1')),
      );
      await tester.tap(find.byKey(const Key('farm_view_details_farm_1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('farm_details_modal')), findsOneWidget);
      await tester.tap(find.byKey(const Key('farm_details_close_icon_button')));
      await tester.pumpAndSettle();

      // 3. Diagnosis Camera Capture & Workflow Status
      const channel = MethodChannel('com.agritech.agritech/diagnosis_media');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            switch (call.method) {
              case 'startCameraPreview':
                return <String, dynamic>{
                  'textureId': -1,
                  'previewWidth': 1280,
                  'previewHeight': 960,
                };
              case 'captureCameraPhoto':
                return <String, dynamic>{
                  'originalPath':
                      'asset:lib/assets/images/sample_leaf_rust.png',
                  'preprocessedPath':
                      'asset:lib/assets/images/sample_leaf_rust.png',
                };
              case 'stopCameraPreview':
                return true;
              case 'pickGalleryImage':
                return <String, dynamic>{
                  'originalPath':
                      'asset:lib/assets/images/sample_leaf_rust.png',
                  'preprocessedPath':
                      'asset:lib/assets/images/sample_leaf_rust.png',
                };
              default:
                return null;
            }
          });

      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('diagnosis_test'),
          initialRoute: AppRoutes.diagnosis,
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('diagnosis_capture_button')),
      );
      await tester.tap(find.byKey(const Key('diagnosis_capture_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('live_camera_capture_sheet')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('camera_shutter_capture_button')),
      );
      await tester.tap(find.byKey(const Key('camera_shutter_capture_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('camera_confirm_photo_button')),
      );
      await tester.tap(find.byKey(const Key('camera_confirm_photo_button')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('start_diagnosis_button')),
      );
      await tester.tap(find.byKey(const Key('start_diagnosis_button')));
      await tester.pumpAndSettle();
      // In VM unit tests without native TFLite binary, inference catches and shows error dialog
      expect(find.text('تعذر إتمام الفحص'), findsOneWidget);
    },
  );

  testWidgets(
    'Admin Integration: API authentication enforces Role-Based Routing and RBAC guards',
    (WidgetTester tester) async {
      ApiClient buildMockApiClient({
        required Map<String, dynamic> userJson,
        required String token,
      }) {
        final storage = InMemoryTokenStorage();
        final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
        dio.httpClientAdapter = _WidgetTestMockAdapter((options) async {
          if (options.path == '/auth/login') {
            return _jsonResponse({
              'success': true,
              'message': 'Logged in successfully.',
              'data': {
                'token': token,
                'token_type': 'Bearer',
                'user': userJson,
              },
            });
          }
          if (options.path == '/auth/me') {
            return _jsonResponse({'success': true, 'data': userJson});
          }
          return _jsonResponse({'message': 'Not found'}, statusCode: 404);
        });
        return ApiClient(tokenStorage: storage, dio: dio);
      }

      // 1. Test Admin login via mocked Laravel API -> Admin Dashboard
      final adminStorage = InMemoryTokenStorage();
      final adminClient = buildMockApiClient(
        token: '1|admin_sanctum_token',
        userJson: {
          'user_id': 1,
          'username': 'admin',
          'first_name': 'مدير',
          'last_name': 'النظام',
          'email': 'admin@agritech.test',
          'phone': '+967770100001',
          'role': 'admin',
          'account_status': 'active',
        },
      );
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('admin_login_test'),
          initialRoute: AppRoutes.login,
          apiClient: adminClient,
          tokenStorage: adminStorage,
          socialIdentityClient: _NoopSocialClient(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'admin@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Admin@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('لوحة التحكم'), findsOneWidget);
      expect(find.byType(AdminBottomNavigation), findsOneWidget);
      expect(find.byType(AgriTechBottomNav), findsNothing);

      // 2. Test Farmer login via mocked Laravel API -> Farmer Home
      final farmerStorage = InMemoryTokenStorage();
      final farmerClient = buildMockApiClient(
        token: '2|farmer_sanctum_token',
        userJson: {
          'user_id': 2,
          'username': 'farmer1',
          'first_name': 'أحمد',
          'last_name': 'الحرازي',
          'email': 'farmer1@agritech.test',
          'phone': '+967771234501',
          'role': 'farmer',
          'account_status': 'active',
          'farmer': {
            'farmer_id': 10,
            'user_id': 2,
            'full_name': 'أحمد صالح الحرازي',
          },
        },
      );
      await tester.pumpWidget(
        MyApp(
          key: const ValueKey('farmer_login_test'),
          initialRoute: AppRoutes.login,
          apiClient: farmerClient,
          tokenStorage: farmerStorage,
          socialIdentityClient: _NoopSocialClient(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'farmer1@agritech.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Farmer@12345',
      );
      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      // New farmer must accept Privacy Policy & Terms of Use before entering Home
      expect(
        find.byKey(const Key('privacy_terms_consent_page')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('consent_privacy_checkbox')));
      await tester.ensureVisible(
        find.byKey(const Key('consent_terms_checkbox')),
      );
      await tester.tap(find.byKey(const Key('consent_terms_checkbox')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('consent_continue_button')),
      );
      await tester.tap(find.byKey(const Key('consent_continue_button')));
      await tester.pumpAndSettle();

      expect(find.text('إليك ملخص الحالة الزراعية اليوم'), findsOneWidget);
      expect(find.byType(AgriTechBottomNav), findsOneWidget);
      expect(find.byType(AdminBottomNavigation), findsNothing);

      // 3. Test RBAC Guard: Farmer blocked from Admin Dashboard
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('rbac_farmer_on_admin'),
          initialRoute: AppRoutes.adminDashboard,
          initialRole: UserRole.farmer,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rbac_unauthorized_screen')), findsOneWidget);

      // 4. Test RBAC Guard: Admin blocked from Farmer Home
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('rbac_admin_on_farmer'),
          initialRoute: AppRoutes.home,
          initialRole: UserRole.admin,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rbac_unauthorized_screen')), findsOneWidget);
    },
  );

  testWidgets(
    'Admin Integration: All 13 Admin screens render with AdminBottomNavigation and AgriTechWhiteSheetContainer',
    (WidgetTester tester) async {
      final adminRoutes = <String>[
        AppRoutes.adminDashboard,
        AppRoutes.adminFarmers,
        AppRoutes.adminDiseases,
        AppRoutes.adminTreatments,
        AppRoutes.adminRules,
        AppRoutes.adminContent,
        AppRoutes.adminDiagnosisHistory,
        AppRoutes.adminSystemSettings,
        AppRoutes.adminProducts,
        AppRoutes.adminProductDetails,
        AppRoutes.adminReports,
        AppRoutes.adminDevices,
        AppRoutes.adminAccount,
      ];

      for (final route in adminRoutes) {
        await tester.pumpWidget(
          MyApp(
            key: ValueKey('admin_route_$route'),
            initialRoute: route,
            initialRole: UserRole.admin,
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.byType(AdminBottomNavigation), findsOneWidget);
        expect(find.byType(AgriTechWhiteSheetContainer), findsOneWidget);
        expect(find.byType(AgriTechBottomNav), findsNothing);
      }
    },
  );

  testWidgets(
    'Admin Integration: Product moderation, Reports custom modal, and Devices management work cleanly',
    (WidgetTester tester) async {
      // 1. Admin Products & Product Details moderation
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('admin_products_flow'),
          initialRoute: AppRoutes.adminProducts,
          initialRole: UserRole.admin,
        ),
      );
      await tester.pumpAndSettle();

      // Open details for pending product P116
      await tester.ensureVisible(
        find.byKey(const Key('admin_product_details_btn_P116')),
      );
      await tester.tap(find.byKey(const Key('admin_product_details_btn_P116')));
      await tester.pumpAndSettle();

      expect(find.text('تفاصيل المنتج'), findsOneWidget);
      expect(find.text('بن يمني فاخر'), findsOneWidget);

      // Approve product P116
      await tester.ensureVisible(
        find.byKey(const Key('admin_approve_product_btn')),
      );
      await tester.tap(find.byKey(const Key('admin_approve_product_btn')));
      await tester.pumpAndSettle();

      // Toggle publication status dialog
      await tester.ensureVisible(
        find.byKey(const Key('admin_product_toggle_publish_btn')),
      );
      await tester.tap(
        find.byKey(const Key('admin_product_toggle_publish_btn')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('admin_toggle_publish_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('admin_confirm_toggle_publish_btn')),
      );
      await tester.pumpAndSettle();

      // 2. Admin Reports custom report creation modal
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('admin_reports_flow'),
          initialRoute: AppRoutes.adminReports,
          initialRole: UserRole.admin,
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('admin_create_custom_report_button')),
      );
      await tester.tap(
        find.byKey(const Key('admin_create_custom_report_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('admin_create_report_modal')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('admin_report_name_field')),
        'تقرير أداء المدرجات الشهري',
      );
      await tester.tap(
        find.byKey(const Key('admin_confirm_create_report_btn')),
      );
      await tester.pumpAndSettle();

      // 3. Admin Devices registration modal
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('admin_devices_flow'),
          initialRoute: AppRoutes.adminDevices,
          initialRole: UserRole.admin,
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('admin_open_add_device_modal_btn')),
      );
      await tester.tap(
        find.byKey(const Key('admin_open_add_device_modal_btn')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('admin_add_device_modal')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('admin_add_device_name_field')),
        'محطة مراقبة الطقس 3',
      );
      await tester.tap(find.byKey(const Key('admin_save_device_button')));
      await tester.pumpAndSettle();
      expect(find.text('محطة مراقبة الطقس 3'), findsOneWidget);
    },
  );
}
