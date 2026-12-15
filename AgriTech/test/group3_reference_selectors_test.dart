import 'dart:convert';
import 'dart:typed_data';

import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/features/home/presentation/pages/farm_fields_page.dart';
import 'package:agritech/features/home/presentation/pages/my_farms_page.dart';
import 'package:agritech/models/agritech_models.dart';
import 'package:agritech/models/reference_data_models.dart';
import 'package:agritech/services/api/agritech_api_service.dart';
import 'package:agritech/services/database/app_database.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _CapturedHttpRequest {
  _CapturedHttpRequest({
    required this.method,
    required this.path,
    required this.data,
  });

  final String method;
  final String path;
  final dynamic data;
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  final List<_CapturedHttpRequest> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _CapturedHttpRequest(
        method: options.method,
        path: options.path,
        data: options.data,
      ),
    );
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

ReferenceCatalog _sampleCatalog() {
  return const ReferenceCatalog(
    governorates: [
      GovernorateRef(
        id: 1,
        code: 'sanaa',
        adminType: 'governorate',
        isoCode: 'YE-SN',
        pcode: 'YE23',
        nameAr: 'صنعاء',
        nameEn: "Sana'a",
        districts: [
          DistrictRef(
            id: 1,
            governorateId: 1,
            code: 'manakhah',
            pcode: 'YE2316',
            nameAr: 'مديرية مناخة',
            nameEn: 'Manakhah District',
          ),
          DistrictRef(
            id: 3,
            governorateId: 1,
            code: 'bani_matar',
            pcode: 'YE2313',
            nameAr: 'مديرية بني مطر',
            nameEn: 'Bani Matar District',
          ),
        ],
      ),
      GovernorateRef(
        id: 3,
        code: 'dhamar',
        adminType: 'governorate',
        isoCode: 'YE-DH',
        pcode: 'YE20',
        nameAr: 'ذمار',
        nameEn: 'Dhamar',
        districts: [
          DistrictRef(
            id: 40,
            governorateId: 3,
            code: 'utmah',
            pcode: 'YE2011',
            nameAr: 'مديرية عتمة',
            nameEn: 'Utmah District',
          ),
        ],
      ),
      GovernorateRef(
        id: 7,
        code: 'amanat_al_asimah',
        adminType: 'capital_municipality',
        isoCode: 'YE-SA',
        pcode: 'YE13',
        nameAr: 'أمانة العاصمة',
        nameEn: 'Amanat Al-Asimah',
        districts: [
          DistrictRef(
            id: 120,
            governorateId: 7,
            code: 'bani_al_harith',
            pcode: 'YE1310',
            nameAr: 'مديرية بني الحارث',
            nameEn: 'Bani Al Harith District',
          ),
        ],
      ),
    ],
    cropCategories: [
      CropCategoryRef(
        id: 2,
        code: 'green',
        nameAr: 'بن أخضر خام',
        nameEn: 'Raw Green Coffee',
      ),
    ],
    crops: [
      CropRef(
        id: 1,
        categoryId: 2,
        code: 'yemeni_coffee',
        nameAr: 'البن اليمني',
        nameEn: 'Yemeni Coffee',
        varieties: [
          CropVarietyRef(
            id: 2,
            cropId: 1,
            code: 'udaini',
            nameAr: 'عديني',
            nameEn: 'Udaini',
          ),
          CropVarietyRef(
            id: 4,
            cropId: 1,
            code: 'matari',
            nameAr: 'بن يمني مطري',
            nameEn: 'Matari',
          ),
        ],
      ),
      CropRef(
        id: 2,
        categoryId: 2,
        code: 'sorghum_demo',
        nameAr: 'ذرة رفيعة',
        nameEn: 'Sorghum',
        varieties: [],
      ),
    ],
  );
}

void main() {
  group('Group 3 — Reference Catalog & API Contract', () {
    test('ReferenceCatalog strictly scopes districts and varieties to parent ID', () {
      final catalog = _sampleCatalog();

      final sanaaDists = catalog.districtsForGovernorateId(1);
      expect(sanaaDists.map((d) => d.id), [1, 3]);
      expect(sanaaDists.every((d) => d.governorateId == 1), isTrue);

      final dhamarDists = catalog.districtsForGovernorateId(3);
      expect(dhamarDists.map((d) => d.id), [40]);
      final capital = catalog.findGovernorateById(7)!;
      expect(capital.isCapitalMunicipality, isTrue);
      expect(capital.isoCode, 'YE-SA');
      expect(capital.pcode, 'YE13');
      final capitalDists = catalog.districtsForGovernorateId(7);
      expect(capitalDists.map((d) => d.pcode), ['YE1310']);
      expect(catalog.districtsForGovernorateId(999), isEmpty);

      final coffeeVars = catalog.varietiesForCropId(1);
      expect(coffeeVars.map((v) => v.id), [2, 4]);
      expect(catalog.varietiesForCropId(2), isEmpty);
      expect(catalog.varietiesForCropId(999), isEmpty);
    });

    test('AgriTechApiService sends reference IDs on farm/field CRUD and maps relations', () async {
      final adapter = _StubAdapter((options) {
        if (options.method == 'POST' && options.path == '/farms') {
          return _jsonBody({
            'success': true,
            'data': {
              'farm_id': 11,
              'farm_name': 'Utmah Coffee Farm',
              'governorate': 'ذمار',
              'governorate_id': 3,
              'district': 'مديرية عتمة',
              'district_id': 40,
              'governorate_ref': {
                'governorate_id': 3,
                'code': 'dhamar',
                'name_ar': 'ذمار',
                'name_en': 'Dhamar',
              },
              'district_ref': {
                'district_id': 40,
                'governorate_id': 3,
                'code': 'utmah',
                'name_ar': 'مديرية عتمة',
                'name_en': 'Utmah District',
              },
              'fields': [],
            },
          }, statusCode: 201);
        }

        if (options.method == 'POST' && options.path == '/farms/11/fields') {
          return _jsonBody({
            'success': true,
            'data': {
              'field_id': 22,
              'farm_id': 11,
              'field_name': 'North Plot',
              'area_value': 1.5,
              'area_unit': 'hectare',
              'crop_id': 1,
              'variety_id': 2,
              'crop_type': 'عديني',
              'crop': {
                'crop_id': 1,
                'category_id': 2,
                'code': 'yemeni_coffee',
                'name_ar': 'البن اليمني',
                'name_en': 'Yemeni Coffee',
              },
              'variety': {
                'variety_id': 2,
                'crop_id': 1,
                'code': 'udaini',
                'name_ar': 'عديني',
                'name_en': 'Udaini',
              },
            },
          }, statusCode: 201);
        }

        if (options.method == 'PATCH' && options.path == '/fields/22') {
          return _jsonBody({
            'success': true,
            'data': {
              'field_id': 22,
              'farm_id': 11,
              'field_name': 'North Plot',
              'crop_id': 2,
              'variety_id': null,
              'crop_type': 'ذرة رفيعة',
              'crop': {
                'crop_id': 2,
                'category_id': 2,
                'code': 'sorghum_demo',
                'name_ar': 'ذرة رفيعة',
                'name_en': 'Sorghum',
              },
              'variety': null,
            },
          });
        }

        return _jsonBody({'success': true, 'data': []});
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'))
        ..httpClientAdapter = adapter;
      final api = AgriTechApiService(
        apiClient: ApiClient(
          tokenStorage: InMemoryTokenStorage('sanctum_token'),
          dio: dio,
        ),
      );

      final farm = await api.createFarm(
        farmName: 'Utmah Coffee Farm',
        governorate: 'ذمار',
        district: 'مديرية عتمة',
        governorateId: 3,
        districtId: 40,
      );
      final farmReq = Map<String, dynamic>.from(adapter.requests[0].data as Map);
      expect(farmReq['governorate_id'], 3);
      expect(farmReq['district_id'], 40);
      expect(farm.governorateId, 3);
      expect(farm.districtId, 40);
      expect(farm.localizedLocation(false), 'Dhamar - Utmah District');

      final field = await api.createField(
        farmId: '11',
        fieldName: 'North Plot',
        areaValue: 1.5,
        cropId: 1,
        varietyId: 2,
      );
      final fieldCreateReq =
          Map<String, dynamic>.from(adapter.requests[1].data as Map);
      expect(fieldCreateReq['crop_id'], 1);
      expect(fieldCreateReq['variety_id'], 2);
      expect(field.cropId, 1);
      expect(field.varietyId, 2);
      expect(field.localizedCropLabel(false), 'Yemeni Coffee — Udaini');

      // Switching crop clears variety_id cleanly
      final updatedField = await api.updateField(
        fieldId: '22',
        fieldName: 'North Plot',
        cropId: 2,
        varietyId: null,
      );
      final fieldPatchReq =
          Map<String, dynamic>.from(adapter.requests[2].data as Map);
      expect(fieldPatchReq['crop_id'], 2);
      expect(fieldPatchReq.containsKey('variety_id'), isTrue);
      expect(fieldPatchReq['variety_id'], isNull);
      expect(updatedField.cropId, 2);
      expect(updatedField.varietyId, isNull);
    });

    test('Offline reference cache persists across failed network refresh without duplicating entries', () async {
      AppDatabase.instance.clearInMemoryReferenceCache();
      var failNetwork = false;
      final adapter = _StubAdapter((options) {
        if (failNetwork) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        }
        return _jsonBody({
          'success': true,
          'data': _sampleCatalog().toJson(),
        });
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000/api/v1'))
        ..httpClientAdapter = adapter;
      final client = ApiClient(
        tokenStorage: InMemoryTokenStorage(),
        dio: dio,
      );

      final onlineState = AppState(apiClient: client);
      await onlineState.loadReferenceData(forceRefresh: true);
      expect(onlineState.referenceCatalog.governorates.length, 3);

      // Refresh online again -> must replace cleanly without duplicating rows
      await onlineState.loadReferenceData(forceRefresh: true);
      expect(onlineState.referenceCatalog.governorates.length, 3);

      // Simulate restart while offline -> loads preserved catalog from cache
      failNetwork = true;
      final offlineState = AppState(apiClient: client);
      await offlineState.loadReferenceData();
      expect(offlineState.referenceCatalog.governorates.length, 3);
      expect(
        offlineState.referenceCatalog.findGovernorateById(7)?.isCapitalMunicipality,
        isTrue,
      );
      expect(
        offlineState.referenceCatalog.districtsForGovernorateId(3).single.code,
        'utmah',
      );
      expect(offlineState.referenceDataError, isNull);
    });
  });

  group('Group 3 — Flutter Farm & Field Reference Selector Widgets', () {
    testWidgets(
      'Farm form uses governorate->district selectors and clears incompatible district on governorate change',
      (tester) async {
        final appState = AppState()..referenceCatalog = _sampleCatalog();

        await tester.pumpWidget(
          AppStateScope(
            notifier: appState,
            child: const MaterialApp(home: MyFarmsPage()),
          ),
        );
        await tester.pumpAndSettle();

        // Open Add Farm modal sheet
        await tester.tap(find.text('إضافة مزرعة جديدة'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('farm_name_input')),
          'مزرعة ذمار التجريبية',
        );

        // Select Sana'a -> Manakhah
        await tester.tap(find.byKey(const Key('farm_governorate_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('صنعاء').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('farm_district_dropdown_1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('مديرية مناخة').last);
        await tester.pumpAndSettle();

        // Switch Governorate to Dhamar -> incompatible district must be cleared
        await tester.tap(find.byKey(const Key('farm_governorate_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('ذمار').last);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('farm_district_dropdown_3')), findsOneWidget);
        expect(find.text('مديرية مناخة'), findsNothing);

        // Select Dhamar's valid district (Utmah) and save
        await tester.tap(find.byKey(const ValueKey('farm_district_dropdown_3')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('مديرية عتمة').last);
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('farm_save_button')));
        await tester.tap(find.byKey(const Key('farm_save_button')));
        await tester.pumpAndSettle();

        expect(appState.farms.first.name, 'مزرعة ذمار التجريبية');
        expect(appState.farms.first.governorateId, 3);
        expect(appState.farms.first.districtId, 40);
      },
    );

    testWidgets(
      'Field form clears incompatible variety on crop change and allows crop with zero varieties',
      (tester) async {
        final appState = AppState()..referenceCatalog = _sampleCatalog();
        final farm = FarmModel(
          id: 'farm_g3',
          name: 'مزرعة الاختبار',
          location: 'ذمار - مديرية عتمة',
          regionSubtitle: 'ذمار - مديرية عتمة',
          areaHectares: 0,
          cropType: '',
          featureBadge: 'مزرعة موثقة',
          connectedSensors: 0,
          bannerAsset: 'lib/assets/images/farm_banner_1.png',
          governorateId: 3,
          districtId: 40,
        );
        appState.farms
          ..clear()
          ..add(farm);

        await tester.pumpWidget(
          AppStateScope(
            notifier: appState,
            child: const MaterialApp(home: FarmFieldsPage()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('add_field_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('field_name_input')),
          'حقل الذرة الشمالي',
        );

        // Select Yemeni Coffee -> Udaini variety
        await tester.tap(find.byKey(const Key('field_crop_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('البن اليمني').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('field_variety_dropdown_1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('عديني').last);
        await tester.pumpAndSettle();

        // Switch to Sorghum (which has 0 varieties) -> Udaini must clear and save cleanly
        await tester.tap(find.byKey(const Key('field_crop_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('ذرة رفيعة').last);
        await tester.pumpAndSettle();

        expect(find.text('عديني'), findsNothing);
        expect(find.byKey(const ValueKey('field_variety_dropdown_2')), findsNothing);

        await tester.ensureVisible(find.byKey(const Key('field_save_button')));
        await tester.tap(find.byKey(const Key('field_save_button')));
        await tester.pumpAndSettle();

        expect(farm.fields.length, 1);
        expect(farm.fields.single.name, 'حقل الذرة الشمالي');
        expect(farm.fields.single.cropId, 2);
        expect(farm.fields.single.varietyId, isNull);
      },
    );
  });
}
