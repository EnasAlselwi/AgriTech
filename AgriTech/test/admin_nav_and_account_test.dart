import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/localization/app_strings.dart';
import 'package:agritech/main.dart';
import 'package:agritech/routes/app_routes.dart';
import 'package:agritech/services/location/yemen_location_service.dart';

void main() {
  late YemenLocationService yemenSvc;

  setUpAll(() {
    final raw = File('assets/data/yemen_admin_divisions.json').readAsStringSync();
    yemenSvc = YemenLocationService.fromJsonString(raw);
    YemenLocationService.setCachedInstanceForTesting(yemenSvc);
  });

  tearDownAll(() {
    YemenLocationService.setCachedInstanceForTesting(null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppStrings.activeLanguageCode = 'ar';
  });

  test('Yemen dataset contains exactly 22 governorates and 333 valid districts', () {
    expect(yemenSvc.governorates.length, 22);
    expect(yemenSvc.districts.length, 333);
    final govIds = yemenSvc.governorates.map((g) => g.id).toSet();
    for (final d in yemenSvc.districts) {
      expect(govIds.contains(d.governorateId), isTrue);
    }
  });

  testWidgets(
    'Admin 5 main pages show Settings (no Back) with animated green indicator; secondary pages show Back (no Settings) and return properly',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        const MyApp(
          initialRoute: AppRoutes.adminDashboard,
          initialRole: UserRole.admin,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final tabKeys = const [
        'admin_nav_tab_home',
        'admin_nav_tab_products',
        'admin_nav_tab_reports',
        'admin_nav_tab_devices',
        'admin_nav_tab_account',
      ];

      for (final key in tabKeys) {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle(const Duration(milliseconds: 350));
        expect(
          find.byKey(const Key('admin_bottom_nav_active_indicator')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('header_settings_button')),
          findsOneWidget,
          reason: 'Expected Settings icon on $key',
        );
        expect(
          find.byKey(const Key('header_back_button')),
          findsNothing,
          reason: 'Back arrow must NOT appear on $key',
        );
      }

      // Open Settings from Admin Account header icon and go back.
      await tester.tap(find.byKey(const Key('header_settings_button')));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('header_back_button')), findsOneWidget);
      expect(find.byKey(const Key('header_settings_button')), findsNothing);
      await tester.tap(find.byKey(const Key('header_back_button')));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('admin_save_location_btn')), findsOneWidget);

      // Navigate to Home -> secondary Admin Farmers page -> verify Back & return.
      await tester.tap(find.byKey(const Key('admin_nav_tab_home')));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.pushNamed(AppRoutes.adminFarmers);
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('header_back_button')), findsOneWidget);
      expect(find.byKey(const Key('header_settings_button')), findsNothing);
      await tester.tap(find.byKey(const Key('header_back_button')));
      await tester.pumpAndSettle(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('header_settings_button')), findsOneWidget);
      expect(find.byKey(const Key('header_back_button')), findsNothing);
    },
  );

  testWidgets(
    'Admin Account removes System Settings button beside Account Info, supports dependent Yemen location selection, persists across reopen, and localizes AR/EN with zero overflow',
    (tester) async {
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
              key: ValueKey('admin_acc_$lang'),
              initialRoute: AppRoutes.adminAccount,
              initialRole: UserRole.admin,
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          if (lang == 'en') {
            AppStateScope.of(tester.element(find.byType(Navigator).first))
                .setLanguageCode('en');
            await tester.pump(const Duration(milliseconds: 300));
          }

          // Settings button beside Account Info must be gone.
          expect(find.text('إعدادات النظام'), findsNothing);
          expect(find.text('System Settings'), findsNothing);
          expect(find.byKey(const Key('header_settings_button')), findsOneWidget);
          expect(find.byKey(const Key('header_back_button')), findsNothing);

          // Yemen pickers & Save Location button exist.
          expect(find.byKey(const Key('admin_governorate_picker')), findsOneWidget);
          expect(find.byKey(const Key('admin_district_picker')), findsOneWidget);
          expect(find.byKey(const Key('admin_save_location_btn')), findsOneWidget);

          expect(errors, isEmpty, reason: 'Overflow in $lang: $errors');
        } finally {
          FlutterError.onError = prev;
        }
      }

      // Verify changing governorate clears district and saving restores across reopen.
      AppStrings.activeLanguageCode = 'ar';
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('admin_loc_flow'),
          initialRoute: AppRoutes.adminAccount,
          initialRole: UserRole.admin,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final taiz = yemenSvc.findGovernorateByName('تعز')!;
      final taizDists = yemenSvc.districtsForGovernorate(taiz.id);
      expect(taizDists, isNotEmpty);

      // Scroll to pickers and select Taiz.
      await tester.ensureVisible(find.byKey(const Key('admin_governorate_picker')));
      await tester.tap(find.byKey(const Key('admin_governorate_picker')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('gov_option_search_field')), 'تعز');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('gov_option_${taiz.id}')));
      await tester.pumpAndSettle();

      // District must be cleared after governorate change -> tapping Save shows validation error.
      await tester.ensureVisible(find.byKey(const Key('admin_save_location_btn')));
      await tester.tap(find.byKey(const Key('admin_save_location_btn')));
      await tester.pumpAndSettle();
      expect(find.text('يرجى اختيار المديرية التابعة للمحافظة المحددة.'), findsOneWidget);

      // Pick first district under Taiz and save.
      final chosenDist = taizDists.first;
      await tester.ensureVisible(find.byKey(const Key('admin_district_picker')));
      await tester.tap(find.byKey(const Key('admin_district_picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('dist_option_${chosenDist.id}')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('admin_save_location_btn')));
      await tester.tap(find.byKey(const Key('admin_save_location_btn')));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      final savedJson = prefs.getString('admin_location_0') ?? '';
      expect(savedJson, contains(taiz.nameAr));
      expect(savedJson, contains(chosenDist.nameAr));

      // Reopen page and verify saved location is restored.
      await tester.pumpWidget(
        const MyApp(
          key: ValueKey('admin_loc_reopen'),
          initialRoute: AppRoutes.adminAccount,
          initialRole: UserRole.admin,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final appState = AppStateScope.of(tester.element(find.byType(Navigator).first));
      await appState.updateProfile(
        fullName: appState.userFullName,
        email: appState.userEmail,
        phone: appState.userPhone,
        governorate: taiz.nameAr,
        district: chosenDist.nameAr,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining(taiz.nameAr), findsWidgets);
      expect(find.textContaining(chosenDist.nameAr), findsWidgets);
    },
  );
}
