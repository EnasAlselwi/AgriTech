import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/features/home/presentation/pages/farm_fields_page.dart';
import 'package:agritech/features/monitoring/presentation/pages/monitoring_page.dart';
import 'package:agritech/features/monitoring/presentation/pages/recommendations_page.dart';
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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<AppState> buildHydratedState({
    required bool withReadings,
    required int activeRulesCount,
  }) async {
    final storage = InMemoryTokenStorage();
    await storage.saveToken('5|farmer');
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
    dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == '/auth/me') {
        return _json({
          'success': true,
          'data': {
            'user_id': 5,
            'username': 'farmer5',
            'first_name': 'Inas',
            'last_name': 'Farmer',
            'email': 'inas@test.local',
            'role': 'farmer',
            'account_status': 'active',
            'farmer': {'farmer_id': 3, 'user_id': 5, 'full_name': 'Inas'},
          },
        });
      }
      if (options.path == '/farms') {
        return _json({
          'success': true,
          'data': [
            {
              'farm_id': 2,
              'farmer_id': 3,
              'farm_name': 'مزرعة الوادي الشرقي',
              'governorate': 'تعز',
              'district': 'مديرية سامع',
              'fields': [
                {
                  'field_id': 1,
                  'farm_id': 2,
                  'field_name': 'حقل بني عُبيد',
                  'area_value': 1,
                  'area_unit': 'hectare',
                  'crop_type': 'تفاحي',
                  'sensors': [
                    {
                      'sensor_id': 1,
                      'field_id': 1,
                      'device_id': 1,
                      'serial_number': 'DHT22-F1-ETWFE',
                      'sensor_type': 'DHT22',
                      'status': 'active',
                      'effective_connection_state': 'connected',
                      'latest_reading': withReadings
                          ? {
                              'reading_id': 10,
                              'sensor_id': 1,
                              'temperature': 23.0,
                              'air_humidity': 46.2,
                              'reading_timestamp': '2026-12-27T20:00:47Z',
                            }
                          : null,
                    },
                    {
                      'sensor_id': 2,
                      'field_id': 1,
                      'device_id': 1,
                      'serial_number': 'YL69-F1-TYAF1',
                      'sensor_type': 'YL-69',
                      'status': 'active',
                      'effective_connection_state': 'connected',
                      'latest_reading': withReadings
                          ? {
                              'reading_id': 11,
                              'sensor_id': 2,
                              'soil_moisture_raw_adc': 4095,
                              'reading_timestamp': '2026-12-27T20:00:47Z',
                            }
                          : null,
                    },
                  ],
                },
              ],
            },
          ],
        });
      }
      if (options.path == '/sensors') {
        return _json({
          'success': true,
          'data': [
            {
              'sensor_id': 1,
              'field_id': 1,
              'field': {'field_id': 1, 'farm_id': 2, 'field_name': 'حقل بني عُبيد', 'farm': {'farm_id': 2, 'farm_name': 'مزرعة الوادي الشرقي'}},
              'device': {'device_id': 1, 'device_code': 'ESP32-S2ANNB'},
              'serial_number': 'DHT22-F1-ETWFE',
              'sensor_type': 'DHT22',
              'unit_of_measure': '°C / %',
              'status': 'active',
              'effective_connection_state': 'connected',
              'latest_reading': withReadings
                  ? {
                      'reading_id': 10,
                      'sensor_id': 1,
                      'temperature': 23.0,
                      'air_humidity': 46.2,
                      'reading_timestamp': '2026-12-27T20:00:47Z',
                    }
                  : null,
            },
            {
              'sensor_id': 2,
              'field_id': 1,
              'field': {'field_id': 1, 'farm_id': 2, 'field_name': 'حقل بني عُبيد', 'farm': {'farm_id': 2, 'farm_name': 'مزرعة الوادي الشرقي'}},
              'device': {'device_id': 1, 'device_code': 'ESP32-S2ANNB'},
              'serial_number': 'YL69-F1-TYAF1',
              'sensor_type': 'YL-69',
              'unit_of_measure': 'ADC (0-4095)',
              'status': 'active',
              'effective_connection_state': 'connected',
              'latest_reading': withReadings
                  ? {
                      'reading_id': 11,
                      'sensor_id': 2,
                      'soil_moisture_raw_adc': 4095,
                      'reading_timestamp': '2026-12-27T20:00:47Z',
                    }
                  : null,
            },
          ],
        });
      }
      if (options.path == '/farms/2/readings/latest') {
        return _json({
          'success': true,
          'data': [
            {
              'sensor_id': 1,
              'serial_number': 'DHT22-F1-ETWFE',
              'sensor_type': 'DHT22',
              'status': 'active',
              'effective_connection_state': 'connected',
              'field_name': 'حقل بني عُبيد',
              'rules': {'temperature': null, 'air_humidity': null, 'soil_humidity': null},
              'latest_reading': withReadings
                  ? {
                      'temperature': 23.0,
                      'air_humidity': 46.2,
                      'reading_timestamp': '2026-12-27T20:00:47Z',
                    }
                  : null,
            },
            {
              'sensor_id': 2,
              'serial_number': 'YL69-F1-TYAF1',
              'sensor_type': 'YL-69',
              'status': 'active',
              'effective_connection_state': 'connected',
              'field_name': 'حقل بني عُبيد',
              'rules': {'temperature': null, 'air_humidity': null, 'soil_humidity': null},
              'latest_reading': withReadings
                  ? {
                      'soil_moisture_raw_adc': 4095,
                      'reading_timestamp': '2026-12-27T20:00:47Z',
                    }
                  : null,
            },
          ],
        });
      }
      if (options.path == '/agricultural-rules') {
        return _json({
          'success': true,
          'data': List.generate(
            activeRulesCount,
            (i) => {'rule_id': i + 1, 'is_active': true},
          ),
        });
      }
      if (options.path == '/farms/2/recommendations') {
        return _json({'success': true, 'data': [], 'meta': {'total': 0}});
      }
      return _json({'success': true, 'data': []});
    });

    final state = AppState(
      apiClient: ApiClient(tokenStorage: storage, dio: dio),
      tokenStorage: storage,
    );
    return state;
  }

  Widget wrap(AppState state, Widget child) {
    return AppStateScope(
      notifier: state,
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Directionality(textDirection: TextDirection.rtl, child: child),
      ),
    );
  }

  testWidgets('MonitoringPage shows 2 total / 2 connected matching physical sensors and renders live readings', (tester) async {
    final state = await buildHydratedState(withReadings: true, activeRulesCount: 0);
    await tester.runAsync(() async {
      await state.restoreSession();
      await state.refreshFarmMonitoring();
    });

    await tester.pumpWidget(wrap(state, const MonitoringPage()));
    await tester.pumpAndSettle();

    expect(find.text('2'), findsNWidgets(2)); // total=2, connected=2 (NOT 3 and NOT 0!)
    expect(find.text('23.0'), findsOneWidget);
    expect(find.text('46'), findsOneWidget);
    expect(find.text('4095'), findsOneWidget);
    expect(find.text('0'), findsOneWidget); // 0 alerts when no rules active
  });

  testWidgets('FarmFieldsPage renders both assigned sensors and latest readings under field', (tester) async {
    final state = await buildHydratedState(withReadings: true, activeRulesCount: 0);
    await tester.runAsync(() async {
      await state.restoreSession();
      await state.refreshFarmMonitoring();
    });

    await tester.pumpWidget(wrap(state, const FarmFieldsPage()));
    await tester.pumpAndSettle();

    expect(find.text('الحساسات المرتبطة بالحقل (2)'), findsOneWidget);
    expect(find.textContaining('DHT22-F1-ETWFE'), findsOneWidget);
    expect(find.textContaining('YL69-F1-TYAF1'), findsOneWidget);
    expect(find.textContaining('4095 ADC'), findsOneWidget);
  });

  testWidgets('RecommendationsPage truthfully reports missing active rules vs no readings', (tester) async {
    final noRulesState = await buildHydratedState(withReadings: true, activeRulesCount: 0);
    await tester.runAsync(() async {
      await noRulesState.restoreSession();
      await noRulesState.refreshFarmMonitoring();
    });
    await tester.pumpWidget(wrap(noRulesState, const RecommendationsPage()));
    await tester.pumpAndSettle();
    expect(find.text('لا توجد قواعد زراعية معتمدة ومفعّلة حالياً'), findsOneWidget);

    final noReadingsState = await buildHydratedState(withReadings: false, activeRulesCount: 0);
    await tester.runAsync(() async {
      await noReadingsState.restoreSession();
      await noReadingsState.refreshFarmMonitoring();
    });
    await tester.pumpWidget(wrap(noReadingsState, const RecommendationsPage()));
    await tester.pumpAndSettle();
    expect(find.text('بانتظار وصول القراءات'), findsOneWidget);
  });

  test('AppState starts with no hardcoded mock recommendations', () {
    final storage = InMemoryTokenStorage();
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
    final state = AppState(
      apiClient: ApiClient(tokenStorage: storage, dio: dio),
      tokenStorage: storage,
    );

    expect(state.recommendations, isEmpty);
  });

  testWidgets('RecommendationsPage renders server-generated recommendation with sensor, field, reading, condition, and single recommended action without diagnosis section', (tester) async {
    final storage = InMemoryTokenStorage();
    await storage.saveToken('5|farmer');
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
    const serverActionText = 'تنبيه نطاق درجة الحرارة الملائم لنمو البن: قيمة درجة الحرارة (28.6°C) أعلى من الحد الأعلى وتتطلب متابعة.';
    dio.httpClientAdapter = _StubAdapter((options) async {
      if (options.path == '/auth/me') {
        return _json({
          'success': true,
          'data': {
            'user_id': 5,
            'username': 'farmer5',
            'first_name': 'Inas',
            'last_name': 'Farmer',
            'email': 'inas@test.local',
            'role': 'farmer',
            'account_status': 'active',
            'farmer': {'farmer_id': 3, 'user_id': 5, 'full_name': 'Inas'},
          },
        });
      }
      if (options.path == '/farms') {
        return _json({
          'success': true,
          'data': [
            {
              'farm_id': 2,
              'farmer_id': 3,
              'farm_name': 'مزرعة الوادي الشرقي',
              'governorate': 'تعز',
              'district': 'مديرية سامع',
              'fields': [
                {'field_id': 1, 'farm_id': 2, 'field_name': 'حقل بني عُبيد', 'area_value': 1, 'area_unit': 'hectare', 'sensors': []},
              ],
            },
          ],
        });
      }
      if (options.path == '/agricultural-rules') {
        return _json({
          'success': true,
          'data': [
            {'rule_id': 1, 'is_active': true, 'validation_status': 'approved'},
            {'rule_id': 2, 'is_active': true, 'validation_status': 'approved'},
            {'rule_id': 3, 'is_active': true, 'validation_status': 'approved'},
          ],
          'meta': {'executable_count': 3},
        });
      }
      if (options.path == '/farms/2/recommendations') {
        return _json({
          'success': true,
          'data': [
            {
              'recommendation_id': 1,
              'recommendation_text': serverActionText,
              'recommended_at': '2026-12-28T04:40:14.000000Z',
              'is_completed': false,
              'rule': {
                'rule_id': 1,
                'rule_name': 'نطاق درجة الحرارة الملائم لنمو البن',
                'metric_type': 'temperature',
                'min_threshold': 15,
                'max_threshold': 28,
                'condition_type': 'outside_range',
              },
              'reading': {
                'reading_id': 457,
                'temperature': 28.6,
                'reading_timestamp': '2026-12-28T04:36:40.000000Z',
                'sensor': {
                  'sensor_id': 1,
                  'serial_number': 'DHT22-F1-ETWFE',
                  'field': {'field_id': 1, 'farm_id': 2, 'field_name': 'حقل بني عُبيد'},
                },
              },
            },
          ],
          'meta': {'total': 1},
        });
      }
      return _json({'success': true, 'data': []});
    });

    final state = AppState(
      apiClient: ApiClient(tokenStorage: storage, dio: dio),
      tokenStorage: storage,
    );
    await tester.runAsync(() async {
      await state.restoreSession();
      await state.refreshFarmMonitoring();
    });

    await tester.pumpWidget(wrap(state, const RecommendationsPage()));
    await tester.pumpAndSettle();

    expect(find.text('نطاق درجة الحرارة الملائم لنمو البن'), findsOneWidget);
    expect(find.textContaining('DHT22-F1-ETWFE'), findsOneWidget);
    expect(find.textContaining('حقل بني عُبيد'), findsOneWidget);
    expect(find.textContaining('2026-12-28 04:36:40'), findsOneWidget);
    expect(find.textContaining('04:40:14'), findsNothing);
    expect(find.text('28.6°C'), findsOneWidget);
    expect(find.text('15 - 28°C'), findsOneWidget);
    expect(find.textContaining('خارج النطاق المعتمد'), findsOneWidget);
    expect(find.text('الإجراء الموصى به:'), findsOneWidget);
    expect(find.text(serverActionText), findsOneWidget); // shown ONCE, never duplicated!
    expect(find.textContaining('التشخيص الزراعي'), findsNothing);
    expect(find.text('الكل (1)'), findsOneWidget);
  });

  testWidgets('Completed recommendation card renders without horizontal overflow at 360x780 and 390x844 and transitions cleanly on complete', (tester) async {
    for (final size in const [Size(360, 780), Size(390, 844)]) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final errors = <FlutterErrorDetails>[];
      final prevOnError = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details);

      try {
        final storage = InMemoryTokenStorage();
        await storage.saveToken('5|farmer');
        final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'));
        var completed = false;
        dio.httpClientAdapter = _StubAdapter((options) async {
          if (options.path == '/auth/me') {
            return _json({
              'success': true,
              'data': {
                'user_id': 5,
                'username': 'farmer5',
                'first_name': 'Inas',
                'last_name': 'Farmer',
                'email': 'inas@test.local',
                'role': 'farmer',
                'account_status': 'active',
                'farmer': {'farmer_id': 3, 'user_id': 5, 'full_name': 'Inas'},
              },
            });
          }
          if (options.path == '/farms') {
            return _json({
              'success': true,
              'data': [
                {
                  'farm_id': 2,
                  'farmer_id': 3,
                  'farm_name': 'مزرعة الوادي الشرقي',
                  'governorate': 'تعز',
                  'district': 'مديرية سامع',
                  'fields': [
                    {'field_id': 1, 'farm_id': 2, 'field_name': 'حقل بني عُبيد العلوي', 'area_value': 1, 'area_unit': 'hectare', 'sensors': []},
                  ],
                },
              ],
            });
          }
          if (options.path == '/agricultural-rules') {
            return _json({'success': true, 'data': [], 'meta': {'executable_count': 0}});
          }
          if (options.path == '/recommendations/1/complete') {
            completed = true;
            return _json({'success': true, 'data': {'recommendation_id': 1, 'is_completed': true}});
          }
          if (options.path == '/farms/2/recommendations') {
            return _json({
              'success': true,
              'data': [
                {
                  'recommendation_id': 1,
                  'diagnosis_text': 'تشير البيانات إلى أن المتوسط اليومي لقيمة درجة حرارة الهواء (26.2°C) أعلى من الحد الأعلى 24°C اعتماداً على 12 قراءة.',
                  'recommendation_text': 'تنبيه للمزارع لمراجعة متوسط الحرارة والظل وتوفر الماء؛ لا يُصدر قرار ري آلياً.',
                  'evaluation_value': 26.2,
                  'evaluation_unit': '°C',
                  'recommended_at': '2026-12-28T08:00:00Z',
                  'is_completed': completed,
                  'rule': {
                    'rule_id': 102,
                    'rule_code': 'ARABICA_TEMP_ABOVE_24C',
                    'rule_name': 'ارتفاع متوسط حرارة الهواء فوق المجال الإرشادي للبن العربي',
                    'metric_type': 'temperature',
                    'operator': '>',
                    'min_threshold': 24,
                    'max_threshold': 24,
                    'unit': '°C',
                    'source_title': 'Arabica Coffee Handbook',
                    'source_year': 2019,
                    'source_page': 'Chapter 2, section 2.3, printed p.9',
                  },
                  'reading': {
                    'reading_id': 457,
                    'temperature': 26.2,
                    'reading_timestamp': '2026-12-28T04:36:40.000000Z',
                    'sensor': {
                      'sensor_id': 1,
                      'serial_number': 'DHT22-LONG-SERIAL-0001-HARAZ-FIELD',
                      'field': {'field_id': 1, 'farm_id': 2, 'field_name': 'حقل بني عُبيد العلوي'},
                    },
                  },
                },
              ],
              'meta': {'total': 1},
            });
          }
          return _json({'success': true, 'data': []});
        });

        final state = AppState(
          apiClient: ApiClient(tokenStorage: storage, dio: dio),
          tokenStorage: storage,
        );
        await tester.runAsync(() async {
          await state.restoreSession();
          await state.refreshFarmMonitoring();
        });

        await tester.pumpWidget(wrap(state, const RecommendationsPage()));
        await tester.pumpAndSettle();

        // Active card displays distinct diagnosis AND recommended action + citation
        expect(find.text('التشخيص الزراعي:'), findsOneWidget);
        expect(find.text('الإجراء الموصى به:'), findsOneWidget);
        expect(find.textContaining('Arabica Coffee Handbook (2019)'), findsOneWidget);
        expect(find.textContaining('> 24°C'), findsOneWidget);

        // Press تم التنفيذ -> moves cleanly into تمت معالجتها مؤخرًا (1)
        final completeBtn = find.text('تم التنفيذ');
        await tester.ensureVisible(completeBtn);
        await tester.pumpAndSettle();
        await tester.tap(completeBtn);
        await tester.pumpAndSettle();

        expect(find.text('تمت معالجتها مؤخرًا (1)'), findsOneWidget);
        expect(find.text('مكتملة'), findsOneWidget);
        expect(find.textContaining('DHT22-LONG-SERIAL-0001-HARAZ-FIELD'), findsOneWidget);
        expect(find.textContaining('2026-12-28 04:36:40'), findsOneWidget);
        expect(errors, isEmpty, reason: 'No RenderFlex overflow at ${size.width}x${size.height}');
      } finally {
        FlutterError.onError = prevOnError;
      }
    }
  });
}
