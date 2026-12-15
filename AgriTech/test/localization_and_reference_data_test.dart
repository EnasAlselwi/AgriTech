import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/localization/app_strings.dart';
import 'package:agritech/main.dart';
import 'package:agritech/models/reference_data_models.dart';
import 'package:agritech/routes/app_routes.dart';
import 'package:agritech/services/database/app_database.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';

void main() {
  group('Bilingual Reference Data Models & Offline Client Event IDs', () {
    test('ReferenceCatalog parses bilingual governorates, districts, categories, and varieties', () {
      final catalog = ReferenceCatalog.fromJson({
        'governorates': [
          {
            'governorate_id': 1,
            'code': 'sanaa',
            'name_ar': 'صنعاء',
            'name_en': "Sana'a",
            'districts': [
              {
                'district_id': 10,
                'governorate_id': 1,
                'code': 'manakhah',
                'name_ar': 'مديرية مناخة',
                'name_en': 'Manakhah District',
              },
            ],
          },
        ],
        'crop_categories': [
          {
            'category_id': 2,
            'code': 'roasted',
            'name_ar': 'بن محمص مختص',
            'name_en': 'Specialty Roasted',
          },
        ],
        'crops': [
          {
            'crop_id': 3,
            'category_id': 2,
            'code': 'yemeni_coffee',
            'name_ar': 'البن اليمني',
            'name_en': 'Yemeni Coffee',
            'varieties': [
              {
                'variety_id': 7,
                'crop_id': 3,
                'code': 'udaini',
                'name_ar': 'عديني',
                'name_en': 'Udaini',
              },
            ],
          },
        ],
      });

      expect(catalog.isEmpty, isFalse);
      expect(catalog.governorates.first.localizedName(true), 'صنعاء');
      expect(catalog.governorates.first.localizedName(false), "Sana'a");
      expect(catalog.districtsForGovernorate('صنعاء').length, 1);
      expect(catalog.districtsForGovernorate("Sana'a").first.code, 'manakhah');
      expect(catalog.allVarieties.first.localizedName(false), 'Udaini');
    });

    test('AppDatabase.generateClientEventId produces unique valid UUIDv4 IDs', () {
      final uuidV4Regex = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      final generated = <String>{};
      for (var i = 0; i < 200; i++) {
        final id = AppDatabase.generateClientEventId();
        expect(uuidV4Regex.hasMatch(id), isTrue, reason: 'Invalid UUIDv4: $id');
        generated.add(id);
      }
      expect(generated.length, 200);
    });
  });

  group('Complete Arabic (RTL) & English (LTR) Live Localization', () {
    testWidgets('LoginPage toggles live between Arabic (RTL) and English (LTR)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MyApp(
          initialRoute: AppRoutes.login,
          tokenStorage: InMemoryTokenStorage(),
          restoreSessionOnStart: false,
        ),
      );
      await tester.pumpAndSettle();

      // Default Arabic RTL
      expect(find.text('تسجيل الدخول'), findsWidgets);
      expect(find.text('المتابعة باستخدام Google'), findsOneWidget);
      expect(find.text('المتابعة باستخدام Facebook'), findsOneWidget);

      // Tap language toggle in header
      await tester.tap(find.byKey(const Key('header_language_toggle')));
      await tester.pumpAndSettle();

      // Now English LTR
      expect(find.text('Sign In'), findsWidgets);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Continue with Facebook'), findsOneWidget);
      expect(find.text('Email Address'), findsOneWidget);

      final scaffoldDir = Directionality.of(
        tester.element(find.byKey(const Key('login_submit_button'))),
      );
      expect(scaffoldDir, TextDirection.ltr);
    });

    testWidgets('AdminDashboardPage switches cleanly to English LTR without hardcoded RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        MyApp(
          initialRoute: AppRoutes.adminDashboard,
          initialRole: UserRole.admin,
          tokenStorage: InMemoryTokenStorage(),
          restoreSessionOnStart: false,
        ),
      );
      await tester.pumpAndSettle();

      final appState = AppStateScope.of(
        tester.element(find.byKey(const Key('admin_bottom_nav'))),
      );
      appState.setLanguageCode('en');
      await tester.pumpAndSettle();

      expect(find.text('Admin Dashboard'), findsOneWidget);
      expect(find.text('System Management Modules'), findsOneWidget);
      expect(find.text('Farmers Management'), findsOneWidget);

      final navDir = Directionality.of(
        tester.element(find.byKey(const Key('admin_bottom_nav'))),
      );
      expect(navDir, TextDirection.ltr);
    });

    test('AppStrings.tr covers Farmer, Buyer, and Admin headers', () {
      const en = AppStrings('en');
      expect(en.tr('لوحة التحكم'), 'Admin Dashboard');
      expect(en.tr('إدارة المزارعين'), 'Farmers Management');
      expect(en.tr('حساب المشتري'), 'Buyer Account');
      expect(en.tr('المراقبة الزراعية'), 'Agricultural Monitoring');
      expect(en.tr('تشخيص مرض نباتي'), 'Plant Disease Diagnosis');
      expect(en.tr('حقول مزرعة حراز'), 'Fields — مزرعة حراز');
    });
  });
}
