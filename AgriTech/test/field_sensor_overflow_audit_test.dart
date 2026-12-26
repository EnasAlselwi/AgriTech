import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/auth/auth_user.dart';
import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/localization/app_strings.dart';
import 'package:agritech/main.dart';
import 'package:agritech/routes/app_routes.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppStrings.activeLanguageCode = 'ar';
  });

  tearDown(() {
    AppStrings.activeLanguageCode = 'ar';
  });

  testWidgets(
    'FieldSensorManagementPage and all other farmer/admin screens have zero RenderFlex overflows in Arabic (RTL) and English (LTR) at 360x780 and 390x844',
    (tester) async {
      final sizes = const <Size>[Size(360, 780), Size(390, 844)];
      final routes = const <(String route, UserRole role)>[
        (AppRoutes.fieldSensors, UserRole.farmer),
        (AppRoutes.registerSensor, UserRole.farmer),
        (AppRoutes.farmFields, UserRole.farmer),
        (AppRoutes.monitoring, UserRole.farmer),
        (AppRoutes.sensorDetails, UserRole.farmer),
        (AppRoutes.esp32Connect, UserRole.farmer),
        (AppRoutes.myFarms, UserRole.farmer),
        (AppRoutes.myProducts, UserRole.farmer),
        (AppRoutes.myAccount, UserRole.farmer),
        (AppRoutes.home, UserRole.farmer),
        (AppRoutes.mySupportTickets, UserRole.farmer),
        (AppRoutes.adminDashboard, UserRole.admin),
        (AppRoutes.adminFarmers, UserRole.admin),
        (AppRoutes.adminContent, UserRole.admin),
        (AppRoutes.adminSystemSettings, UserRole.admin),
        (AppRoutes.adminAccount, UserRole.admin),
        (AppRoutes.adminSupportTickets, UserRole.admin),
      ];

      final failures = <String>[];

      for (final lang in const ['ar', 'en']) {
        for (final size in sizes) {
          for (final (route, role) in routes) {
            final errors = <String>[];
            final prev = FlutterError.onError;
            FlutterError.onError = (details) {
              final msg = details.exceptionAsString();
              if (msg.contains('overflowed') || msg.contains('RenderFlex')) {
                final lines = details.toString().split('\n');
                final loc = lines.firstWhere(
                  (l) => l.contains('file:///') || l.contains('package:agritech/'),
                  orElse: () => '',
                );
                errors.add('${msg.split('\n').first} [$loc]');
              }
            };

            tester.view.devicePixelRatio = 1.0;
            tester.view.physicalSize = size;
            try {
              AppStrings.activeLanguageCode = lang;
              await tester.pumpWidget(
                MyApp(
                  key: ValueKey('${lang}_${route}_${size.width.toInt()}'),
                  initialRoute: route,
                  initialRole: role,
                ),
              );
              await tester.pump(const Duration(milliseconds: 250));
              await tester.pump(const Duration(milliseconds: 250));
              if (lang == 'en') {
                AppStateScope.of(
                  tester.element(find.byType(Navigator).first),
                ).setLanguageCode('en');
                await tester.pump(const Duration(milliseconds: 250));
              }
              if (route == AppRoutes.fieldSensors) {
                expect(
                  find.byKey(const Key('open_register_sensor_button')),
                  findsOneWidget,
                );
                expect(
                  find.byKey(const Key('open_esp32_connect_button')),
                  findsOneWidget,
                );
                expect(
                  find.byKey(const Key('export_all_readings_csv_button')),
                  findsOneWidget,
                );
              }
            } finally {
              FlutterError.onError = prev;
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            }

            for (final err in errors) {
              failures.add(
                '[$lang] $route @ ${size.width.toInt()}x${size.height.toInt()}: $err',
              );
            }
          }
        }
      }

      if (failures.isNotEmpty) {
        fail('RenderFlex overflows detected:\n${failures.join('\n')}');
      }
    },
  );
}
