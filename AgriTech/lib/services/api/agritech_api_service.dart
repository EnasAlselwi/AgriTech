import 'package:dio/dio.dart';

import '../../models/admin_models.dart';
import '../../models/agritech_models.dart';
import '../../models/reference_data_models.dart';
import '../network/api_client.dart';

/// Centralized REST API service for Farmer and Admin domain data.
///
/// Uses [ApiClient] (with Sanctum Bearer token and automatic host fallback)
/// to hydrate and mutate real database records in Laravel.
class AgriTechApiService {
  const AgriTechApiService({required ApiClient apiClient})
      : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// Scale factor matching Laravel `Product::QUANTITY_SCALE = 1000`
  /// (e.g., `1` -> `1000`, `2.5` -> `2500`, `0.125` -> `125`).
  static const int quantityScale = 1000;

  /// Converts a user-facing decimal quantity to Laravel's scaled integer
  /// representation (`quantity * 1000`). Handles null, NaN, infinity, and
  /// negative values safely by clamping to `0`.
  static int toScaledQuantity(double? quantity) {
    if (quantity == null || quantity.isNaN || quantity.isInfinite || quantity <= 0) {
      return 0;
    }
    return (quantity * quantityScale).round();
  }

  /// Converts a backend scaled integer `available_quantity` back into the
  /// user-facing decimal representation (`scaled / 1000.0`).
  static double fromScaledQuantity(dynamic raw) {
    if (raw == null) return 0.0;
    final parsed = raw is num
        ? raw.toDouble()
        : double.tryParse(raw.toString().trim());
    if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed <= 0) {
      return 0.0;
    }
    return parsed / quantityScale;
  }

  /// Formats a user-facing quantity without truncating decimals or showing
  /// trailing zeros (`1.0` -> `1`, `2.5` -> `2.5`, `0.125` -> `0.125`).
  static String formatQuantity(double? quantity) {
    if (quantity == null || quantity.isNaN || quantity.isInfinite || quantity <= 0) {
      return '0';
    }
    final fixed = quantity.toStringAsFixed(3);
    return fixed
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  // ===========================================================================
  // Reference Data Endpoints (Public, Database-Driven, Bilingual)
  // ===========================================================================

  Future<ReferenceCatalog> fetchReferenceData() async {
    final res = await _apiClient.get(
      '/reference-data',
      requiresAuth: false,
      skipUnauthorizedCallback: true,
    );
    return ReferenceCatalog.fromJson(_asMap(res['data']));
  }

  Future<List<GovernorateRef>> fetchGovernorates() async {
    final res = await _apiClient.get(
      '/governorates',
      requiresAuth: false,
      skipUnauthorizedCallback: true,
    );
    return _asMapList(res['data']).map(GovernorateRef.fromJson).toList();
  }

  Future<List<DistrictRef>> fetchDistrictsByGovernorate(
    int governorateId,
  ) async {
    final res = await _apiClient.get(
      '/governorates/$governorateId/districts',
      requiresAuth: false,
      skipUnauthorizedCallback: true,
    );
    return _asMapList(res['data']).map(DistrictRef.fromJson).toList();
  }

  Future<List<CropRef>> fetchCrops({int? categoryId}) async {
    final path = categoryId != null ? '/crops?category_id=$categoryId' : '/crops';
    final res = await _apiClient.get(
      path,
      requiresAuth: false,
      skipUnauthorizedCallback: true,
    );
    return _asMapList(res['data']).map(CropRef.fromJson).toList();
  }

  Future<List<CropVarietyRef>> fetchVarietiesByCrop(int cropId) async {
    final res = await _apiClient.get(
      '/crops/$cropId/varieties',
      requiresAuth: false,
      skipUnauthorizedCallback: true,
    );
    return _asMapList(res['data']).map(CropVarietyRef.fromJson).toList();
  }

  // ===========================================================================
  // Farmer Endpoints
  // ===========================================================================

  Future<List<FarmModel>> fetchFarms() async {
    final res = await _apiClient.get('/farms');
    final list = _asMapList(res['data']);
    return list.map(_mapFarm).toList();
  }

  Future<FarmModel> createFarm({
    required String farmName,
    required String governorate,
    required String district,
    int? governorateId,
    int? districtId,
    String? address,
    String? imagePath,
  }) async {
    final trimmedAddress = address?.trim();
    final hasImage = imagePath != null && imagePath.trim().isNotEmpty;
    final res = hasImage
        ? await _apiClient.postMultipart(
            '/farms',
            buildFormData: () => FormData.fromMap({
              'farm_name': farmName,
              if (governorateId != null)
                'governorate_id': governorateId.toString(),
              if (districtId != null) 'district_id': districtId.toString(),
              if (governorate.trim().isNotEmpty) 'governorate': governorate,
              if (district.trim().isNotEmpty) 'district': district,
              if (trimmedAddress != null && trimmedAddress.isNotEmpty)
                'address': trimmedAddress,
              'image': MultipartFile.fromFileSync(imagePath.trim()),
            }),
          )
        : await _apiClient.post(
            '/farms',
            data: {
              'farm_name': farmName,
              if (governorateId != null) 'governorate_id': governorateId,
              if (districtId != null) 'district_id': districtId,
              if (governorate.trim().isNotEmpty) 'governorate': governorate,
              if (district.trim().isNotEmpty) 'district': district,
              if (trimmedAddress != null && trimmedAddress.isNotEmpty)
                'address': trimmedAddress,
            },
          );
    return _mapFarm(_asMap(res['data']));
  }

  Future<FarmModel> updateFarm({
    required String farmId,
    required String farmName,
    required String governorate,
    required String district,
    int? governorateId,
    int? districtId,
    String? address,
    String? imagePath,
    bool removeImage = false,
  }) async {
    final trimmedAddress = address?.trim();
    final hasImage = imagePath != null && imagePath.trim().isNotEmpty;
    if (hasImage || removeImage) {
      await _apiClient.postMultipart(
        '/farms/$farmId',
        buildFormData: () => FormData.fromMap({
          '_method': 'PATCH',
          'farm_name': farmName,
          if (governorateId != null) 'governorate_id': governorateId.toString(),
          if (districtId != null) 'district_id': districtId.toString(),
          if (governorate.trim().isNotEmpty) 'governorate': governorate,
          if (district.trim().isNotEmpty) 'district': district,
          'address': (trimmedAddress == null || trimmedAddress.isEmpty)
              ? ''
              : trimmedAddress,
          if (removeImage && !hasImage) 'remove_image': '1',
          if (hasImage) 'image': MultipartFile.fromFileSync(imagePath.trim()),
        }),
      );
    } else {
      await _apiClient.patch(
        '/farms/$farmId',
        data: {
          'farm_name': farmName,
          if (governorateId != null) 'governorate_id': governorateId,
          if (districtId != null) 'district_id': districtId,
          if (governorate.trim().isNotEmpty) 'governorate': governorate,
          if (district.trim().isNotEmpty) 'district': district,
          'address': (trimmedAddress == null || trimmedAddress.isEmpty)
              ? null
              : trimmedAddress,
        },
      );
    }
    final refreshed = await _apiClient.get('/farms/$farmId');
    return _mapFarm(_asMap(refreshed['data']));
  }

  Future<List<FieldModel>> fetchFields(String farmId) async {
    final res = await _apiClient.get('/farms/$farmId/fields');
    return _asMapList(res['data']).map(_mapField).toList();
  }

  Future<FieldModel> createField({
    required String farmId,
    required String fieldName,
    double? areaValue,
    String areaUnit = 'hectare',
    int? cropId,
    int? varietyId,
    String? cropType,
    String? notes,
  }) async {
    final hasArea = areaValue != null && areaValue > 0;
    final trimmedCrop = cropType?.trim();
    final trimmedNotes = notes?.trim();
    final res = await _apiClient.post(
      '/farms/$farmId/fields',
      data: {
        'field_name': fieldName.trim(),
        if (hasArea) ...{
          'area_value': areaValue,
          'area_unit': areaUnit,
        },
        if (cropId != null) 'crop_id': cropId,
        if (varietyId != null) 'variety_id': varietyId,
        if (trimmedCrop != null && trimmedCrop.isNotEmpty)
          'crop_type': trimmedCrop,
        if (trimmedNotes != null && trimmedNotes.isNotEmpty)
          'notes': trimmedNotes,
      },
    );
    return _mapField(_asMap(res['data']));
  }

  Future<FieldModel> updateField({
    required String fieldId,
    required String fieldName,
    double? areaValue,
    String areaUnit = 'hectare',
    int? cropId,
    int? varietyId,
    String? cropType,
    String? notes,
  }) async {
    final hasArea = areaValue != null && areaValue > 0;
    final trimmedCrop = cropType?.trim();
    final trimmedNotes = notes?.trim();
    final res = await _apiClient.patch(
      '/fields/$fieldId',
      data: {
        'field_name': fieldName.trim(),
        if (hasArea) ...{
          'area_value': areaValue,
          'area_unit': areaUnit,
        } else ...{
          'area_value': null,
          'area_unit': null,
        },
        'crop_id': cropId,
        'variety_id': varietyId,
        'crop_type': (trimmedCrop == null || trimmedCrop.isEmpty)
            ? null
            : trimmedCrop,
        'notes': (trimmedNotes == null || trimmedNotes.isEmpty)
            ? null
            : trimmedNotes,
      },
    );
    return _mapField(_asMap(res['data']));
  }

  Future<void> deleteField(String fieldId) async {
    await _apiClient.delete('/fields/$fieldId');
  }

  Future<List<SensorItemModel>> fetchLatestReadingsByFarm(
    String farmId, {
    String farmName = 'المزرعة',
    String farmRegion = '',
  }) async {
    final res = await _apiClient.get('/farms/$farmId/readings/latest');
    final list = _asMapList(res['data']);
    final sensors = <SensorItemModel>[];
    for (final row in list) {
      sensors.addAll(
        _mapLatestReadingToSensors(
          row,
          farmName: farmName,
          farmRegion: farmRegion,
        ),
      );
    }
    return sensors;
  }

  Future<List<RecommendationModel>> fetchRecommendationsByFarm(
    String farmId,
  ) async {
    final res = await _apiClient.get('/farms/$farmId/recommendations');
    final list = _asMapList(res['data']);
    return list.map(_mapRecommendation).toList();
  }

  Future<List<ProductModel>> fetchFarmerProducts() async {
    final res = await _apiClient.get('/farmer/products');
    final list = _asMapList(res['data']);
    return list.map(_mapFarmerProduct).toList();
  }

  Future<ProductModel> createProduct({
    required String farmId,
    required ProductModel product,
  }) async {
    final res = await _apiClient.post(
      '/products',
      data: _productPayload(farmId: farmId, product: product),
    );
    return _mapFarmerProduct(_asMap(res['data']));
  }

  Future<ProductModel> updateProduct({
    required String productId,
    required ProductModel product,
  }) async {
    final res = await _apiClient.patch(
      '/products/$productId',
      data: _productPayload(product: product),
    );
    return _mapFarmerProduct(_asMap(res['data']));
  }

  Future<void> deleteProduct(String productId) async {
    await _apiClient.delete('/products/$productId');
  }

  Future<List<DiagnosisRecordModel>> fetchDiagnoses() async {
    final res = await _apiClient.get('/diagnoses');
    final list = _asMapList(res['data']);
    return list.map(_mapFarmerDiagnosis).toList();
  }

  Future<void> submitSupportTicket({
    required String issueType,
    required String issueDetails,
  }) async {
    await _apiClient.post(
      '/support-tickets',
      data: {'issue_type': issueType, 'issue_details': issueDetails},
    );
  }

  // ===========================================================================
  // Admin Endpoints
  // ===========================================================================

  Future<Map<String, dynamic>> fetchAdminDashboardSummary() async {
    final res = await _apiClient.get('/admin/dashboard/summary');
    return _asMap(res['data']);
  }

  Future<Map<String, dynamic>> fetchAdminReportsOverview() async {
    final res = await _apiClient.get('/admin/reports/overview');
    return _asMap(res['data']);
  }

  Future<List<AdminFarmerModel>> fetchAdminFarmers() async {
    final res = await _apiClient.get('/admin/farmers?per_page=100');
    final list = _asMapList(res['data']);
    return list.map(_mapAdminFarmer).toList();
  }

  Future<void> updateUserAccountStatus({
    required String userId,
    required String accountStatus,
  }) async {
    await _apiClient.patch(
      '/admin/users/$userId/status',
      data: {'account_status': accountStatus},
    );
  }

  Future<List<AdminProductItemModel>> fetchAdminProducts() async {
    final res = await _apiClient.get('/admin/products');
    final list = _asMapList(res['data']);
    return list.map(_mapAdminProduct).toList();
  }

  Future<void> moderateAdminProduct({
    required String productId,
    required String publicationStatus,
    String? note,
  }) async {
    await _apiClient.patch(
      '/admin/products/$productId/moderation',
      data: {
        'publication_status': publicationStatus,
        if (note != null && note.trim().isNotEmpty)
          'moderation_note': note.trim(),
      },
    );
  }

  Future<void> deleteAdminProduct(String productId) async {
    await _apiClient.delete('/products/$productId');
  }

  Future<List<AdminDeviceItemModel>> fetchAdminDevices() async {
    final res = await _apiClient.get('/admin/devices');
    final list = _asMapList(res['data']);
    return list.map(_mapAdminDevice).toList();
  }

  Future<AdminDeviceItemModel> createAdminDevice({
    required String deviceCode,
    required String deviceName,
    String status = 'active',
  }) async {
    final res = await _apiClient.post(
      '/admin/devices',
      data: {
        'device_code': deviceCode,
        'device_name': deviceName,
        'status': status,
      },
    );
    return _mapAdminDevice(_asMap(res['data']));
  }

  Future<void> updateAdminDeviceStatus({
    required String deviceId,
    required String status,
  }) async {
    await _apiClient.patch(
      '/admin/devices/$deviceId',
      data: {'status': status},
    );
  }

  Future<List<AdminDiseaseModel>> fetchAdminDiseases() async {
    final res = await _apiClient.get('/diseases');
    final list = _asMapList(res['data']);
    return list.map(_mapAdminDisease).toList();
  }

  Future<AdminDiseaseModel> createAdminDisease({
    required String nameAr,
    required String nameEn,
    required String scientificName,
    required String description,
  }) async {
    final res = await _apiClient.post(
      '/admin/diseases',
      data: {
        'name_ar': nameAr,
        'name_en': nameEn,
        'scientific_name': scientificName,
        'description': description,
      },
    );
    return _mapAdminDisease(_asMap(res['data']));
  }

  Future<void> deleteAdminDisease(String diseaseId) async {
    await _apiClient.delete('/admin/diseases/$diseaseId');
  }

  Future<List<AdminTreatmentModel>> fetchAdminTreatments() async {
    final res = await _apiClient.get('/admin/treatments');
    final list = _asMapList(res['data']);
    return list.map(_mapAdminTreatment).toList();
  }

  Future<AdminTreatmentModel> createAdminTreatment({
    required String treatmentName,
    required String treatmentType,
  }) async {
    final res = await _apiClient.post(
      '/admin/treatments',
      data: {
        'treatment_name': treatmentName,
        'treatment_type': treatmentType,
      },
    );
    return _mapAdminTreatment(_asMap(res['data']));
  }

  Future<void> deleteAdminTreatment(String treatmentId) async {
    await _apiClient.delete('/admin/treatments/$treatmentId');
  }

  Future<List<AdminRuleModel>> fetchAdminRules() async {
    final res = await _apiClient.get('/agricultural-rules');
    final list = _asMapList(res['data']);
    return list.map(_mapAdminRule).toList();
  }

  Future<AdminRuleModel> createAdminRule({
    required String ruleName,
    required String metricType,
    required double minThreshold,
    required double maxThreshold,
  }) async {
    final res = await _apiClient.post(
      '/admin/agricultural-rules',
      data: {
        'rule_name': ruleName,
        'metric_type': metricType,
        'min_threshold': minThreshold,
        'max_threshold': maxThreshold,
      },
    );
    return _mapAdminRule(_asMap(res['data']));
  }

  Future<void> deleteAdminRule(String ruleId) async {
    await _apiClient.delete('/admin/agricultural-rules/$ruleId');
  }

  Future<List<AdminContentReferenceModel>> fetchAdminReferences() async {
    final res = await _apiClient.get('/admin/references');
    final list = _asMapList(res['data']);
    return list.map(_mapAdminReference).toList();
  }

  Future<AdminContentReferenceModel> createAdminReference({
    required String title,
    required String publisher,
    required String referenceType,
    required String notes,
  }) async {
    final res = await _apiClient.post(
      '/admin/references',
      data: {
        'title': title,
        'publisher': publisher,
        'reference_type': referenceType,
        'notes': notes,
        'is_active': true,
      },
    );
    return _mapAdminReference(_asMap(res['data']));
  }

  Future<void> updateAdminReferenceActive({
    required String referenceId,
    required bool isActive,
  }) async {
    await _apiClient.patch(
      '/admin/references/$referenceId',
      data: {'is_active': isActive},
    );
  }

  Future<void> deleteAdminReference(String referenceId) async {
    await _apiClient.delete('/admin/references/$referenceId');
  }

  Future<List<AdminDiagnosisLogModel>> fetchAdminDiagnoses() async {
    final res = await _apiClient.get('/diagnoses');
    final list = _asMapList(res['data']);
    return list.map(_mapAdminDiagnosis).toList();
  }

  Future<void> verifyAdminDiagnosis({
    required String caseId,
    required String verificationStatus,
    String? note,
  }) async {
    await _apiClient.patch(
      '/admin/diagnoses/$caseId/verify',
      data: {
        'verification_status': verificationStatus,
        if (note != null && note.trim().isNotEmpty)
          'verification_note': note.trim(),
      },
    );
  }

  Future<Map<String, dynamic>> fetchAdminSettings() async {
    final res = await _apiClient.get('/admin/settings');
    return res;
  }

  Future<void> updateAdminSettings(List<Map<String, String>> settings) async {
    await _apiClient.put('/admin/settings', data: {'settings': settings});
  }

  // ===========================================================================
  // Mappers
  // ===========================================================================

  Map<String, dynamic> _productPayload({
    String? farmId,
    required ProductModel product,
  }) {
    final unit = switch (product.unit.trim()) {
      'كجم' || 'kg' => 'kg',
      'جم' || 'g' => 'g',
      'لتر' || 'liter' => 'liter',
      'صندوق' || 'box' => 'box',
      _ => 'unit',
    };
    return {
      if (farmId != null) 'farm_id': int.tryParse(farmId) ?? 1,
      'product_name': product.name,
      'description': product.description,
      'price': (product.price * 100).round(),
      'currency': product.currency == 'USD' ? 'USD' : 'YER',
      'available_quantity': toScaledQuantity(product.quantity),
      'unit_of_measure': unit,
      'processing_method': product.category,
      'agricultural_region': product.location,
    };
  }

  FieldModel _mapField(Map<String, dynamic> json) {
    final rawArea = json['area_value'];
    final areaVal = rawArea == null ? null : _toDouble(rawArea);
    final rawCrop = _asMap(json['crop']);
    final rawVariety = _asMap(json['variety']);
    final cropRef = rawCrop.isNotEmpty ? CropRef.fromJson(rawCrop) : null;
    final varietyRef =
        rawVariety.isNotEmpty ? CropVarietyRef.fromJson(rawVariety) : null;
    final cropId = (json['crop_id'] as num?)?.toInt() ?? cropRef?.id;
    final varietyId = (json['variety_id'] as num?)?.toInt() ?? varietyRef?.id;
    final rawCropType = (json['crop_type'] ?? '').toString().trim();
    final fallbackCropLabel = rawCropType.isNotEmpty
        ? rawCropType
        : (varietyRef?.nameAr ?? cropRef?.nameAr ?? '');
    return FieldModel(
      id: (json['field_id'] ?? '').toString(),
      farmId: (json['farm_id'] ?? '').toString(),
      name: (json['field_name'] ?? '').toString(),
      areaValue: (areaVal != null && areaVal > 0) ? areaVal : null,
      areaUnit: (json['area_unit'] ?? 'hectare').toString(),
      cropType: fallbackCropLabel,
      cropId: (cropId != null && cropId > 0) ? cropId : null,
      varietyId: (varietyId != null && varietyId > 0) ? varietyId : null,
      cropRef: cropRef,
      varietyRef: varietyRef,
      notes: (json['notes'] ?? '').toString(),
    );
  }

  FarmModel _mapFarm(Map<String, dynamic> json) {
    final rawFields = _asMapList(json['fields']);
    final mappedFields = rawFields.map(_mapField).toList();
    var totalArea = 0.0;
    final summaries = <FarmSensorSummaryModel>[];
    final fieldNotes = <String>[];
    for (var i = 0; i < rawFields.length; i++) {
      final f = rawFields[i];
      totalArea += mappedFields[i].areaInHectares;
      final note = mappedFields[i].notes.trim();
      if (note.isNotEmpty) {
        fieldNotes.add(note);
      }
      for (final s in _asMapList(f['sensors'])) {
        final active = (s['status'] ?? 'active') == 'active';
        summaries.add(
          FarmSensorSummaryModel(
            name: (s['description'] ?? s['serial_number'] ?? 'حساس').toString(),
            type: 'soil',
            statusLabel: active ? 'متصل' : 'غير متصل',
            isConnected: active,
          ),
        );
      }
    }
    final rawGovRef = _asMap(json['governorate_ref']);
    final rawDistRef = _asMap(json['district_ref']);
    final govRef =
        rawGovRef.isNotEmpty ? GovernorateRef.fromJson(rawGovRef) : null;
    final distRef =
        rawDistRef.isNotEmpty ? DistrictRef.fromJson(rawDistRef) : null;
    final govId = (json['governorate_id'] as num?)?.toInt() ?? govRef?.id;
    final distId = (json['district_id'] as num?)?.toInt() ?? distRef?.id;
    final gov = (json['governorate'] ?? govRef?.nameAr ?? '').toString();
    final dist = (json['district'] ?? distRef?.nameAr ?? '').toString();
    final rawAddress = (json['address'] ?? '').toString().trim();
    final fieldCrops = mappedFields
        .map((f) => f.cropType.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .join('، ');
    return FarmModel(
      id: (json['farm_id'] ?? '').toString(),
      name: (json['farm_name'] ?? '').toString(),
      location: '$gov - $dist',
      regionSubtitle: rawAddress.isNotEmpty ? rawAddress : '$gov، $dist',
      areaHectares: totalArea,
      cropType: fieldCrops.isNotEmpty ? fieldCrops : 'لم تُحدد حقول بعد',
      featureBadge: 'مزرعة موثقة',
      connectedSensors: summaries.length,
      bannerAsset: 'lib/assets/images/farm_banner_1.png',
      governorateId: (govId != null && govId > 0) ? govId : null,
      districtId: (distId != null && distId > 0) ? distId : null,
      governorateName: gov,
      districtName: dist,
      governorateRef: govRef,
      districtRef: distRef,
      imageUrl: _apiClient.resolveMediaUrl(json['image_url']?.toString()),
      notes: fieldNotes.join(' • '),
      registeredSensors: summaries,
      fields: mappedFields,
    );
  }

  List<SensorItemModel> _mapLatestReadingToSensors(
    Map<String, dynamic> row, {
    required String farmName,
    required String farmRegion,
  }) {
    final sensorId = (row['sensor_id'] ?? '').toString();
    final serial = (row['serial_number'] ?? 'SNS-$sensorId').toString();
    final desc = (row['description'] ?? serial).toString();
    final fieldName = (row['field_name'] ?? 'الحقل').toString();
    final latest = _asMap(row['latest_reading']);
    final ts = (latest['reading_timestamp'] ?? '').toString();
    final timeLabel = ts.isEmpty ? 'لا توجد قراءة' : ts;

    final result = <SensorItemModel>[];
    if (latest.containsKey('temperature') && latest['temperature'] != null) {
      final v = _toDouble(latest['temperature']);
      final inRange = v >= 15 && v <= 28;
      result.add(
        SensorItemModel(
          id: '${sensorId}_temp',
          name: 'حساس درجة الحرارة ($fieldName)',
          shortName: 'الحرارة ($desc)',
          measurementType: 'درجة الحرارة الجوية (°C)',
          currentValue: v.toStringAsFixed(1),
          unit: '°C',
          idealRangeText: inRange
              ? 'ضمن النطاق الموصى به (15°C - 28°C)'
              : 'خارج النطاق الموصى به (15°C - 28°C)',
          statusText: inRange ? 'متصل ومستقر' : 'تنبيه حراري',
          isOnline: true,
          farmName: farmName,
          farmRegion: farmRegion,
          lastUpdated: timeLabel,
          protocol: 'ESP32 Wi-Fi / HTTP',
          updateInterval: 'كل 15 دقيقة',
          iconType: 'temp',
          minThreshold: 15.0,
          maxThreshold: 28.0,
          optimalRangeLabel: 'النطاق المثالي لأشجار البن (15° - 28°)',
          recentReadings: [
            SensorReadingLogEntry(
              value: v.toStringAsFixed(1),
              unit: '°C',
              timeText: timeLabel,
              statusLabel: inRange ? 'طبيعي' : 'تنبيه',
              isWarning: !inRange,
            ),
          ],
        ),
      );
    }
    if (latest.containsKey('soil_humidity') &&
        latest['soil_humidity'] != null) {
      final v = _toDouble(latest['soil_humidity']);
      final inRange = v >= 30 && v <= 70;
      result.add(
        SensorItemModel(
          id: '${sensorId}_soil',
          name: 'مجس رطوبة التربة ($fieldName)',
          shortName: 'رطوبة التربة ($desc)',
          measurementType: 'نسبة رطوبة التربة (%)',
          currentValue: v.toStringAsFixed(0),
          unit: '%',
          idealRangeText: inRange
              ? 'ضمن النطاق الموصى به (30% - 70%)'
              : 'خارج النطاق الموصى به (30% - 70%)',
          statusText: v < 30 ? 'رطوبة منخفضة' : 'متصل ومستقر',
          isOnline: true,
          farmName: farmName,
          farmRegion: farmRegion,
          lastUpdated: timeLabel,
          protocol: 'ESP32 Wi-Fi / HTTP',
          updateInterval: 'كل 15 دقيقة',
          iconType: 'soil',
          minThreshold: 30.0,
          maxThreshold: 70.0,
          optimalRangeLabel: 'النطاق المثالي لرطوبة التربة (30% - 70%)',
          recentReadings: [
            SensorReadingLogEntry(
              value: v.toStringAsFixed(0),
              unit: '%',
              timeText: timeLabel,
              statusLabel: v < 30 ? 'منخفض' : 'طبيعي',
              isWarning: !inRange,
            ),
          ],
        ),
      );
    }
    if (latest.containsKey('air_humidity') && latest['air_humidity'] != null) {
      final v = _toDouble(latest['air_humidity']);
      final inRange = v >= 40 && v <= 80;
      result.add(
        SensorItemModel(
          id: '${sensorId}_humidity',
          name: 'حساس الرطوبة الجوية ($fieldName)',
          shortName: 'رطوبة الجو ($desc)',
          measurementType: 'الرطوبة النسبية للهواء (%)',
          currentValue: v.toStringAsFixed(0),
          unit: '%',
          idealRangeText: inRange
              ? 'ضمن النطاق الموصى به (40% - 80%)'
              : 'خارج النطاق الموصى به (40% - 80%)',
          statusText: inRange ? 'متصل ومستقر' : 'تنبيه رطوبة',
          isOnline: true,
          farmName: farmName,
          farmRegion: farmRegion,
          lastUpdated: timeLabel,
          protocol: 'ESP32 Wi-Fi / HTTP',
          updateInterval: 'كل 15 دقيقة',
          iconType: 'humidity',
          minThreshold: 40.0,
          maxThreshold: 80.0,
          optimalRangeLabel: 'النطاق المثالي للرطوبة الجوية (40% - 80%)',
          recentReadings: [
            SensorReadingLogEntry(
              value: v.toStringAsFixed(0),
              unit: '%',
              timeText: timeLabel,
              statusLabel: inRange ? 'طبيعي' : 'تنبيه',
              isWarning: !inRange,
            ),
          ],
        ),
      );
    }
    return result;
  }

  RecommendationModel _mapRecommendation(Map<String, dynamic> json) {
    final rule = _asMap(json['rule']);
    final reading = _asMap(json['reading']);
    final sensor = _asMap(reading['sensor']);
    final field = _asMap(sensor['field']);
    final metric = (rule['metric_type'] ?? 'soil_humidity').toString();
    final categoryType = switch (metric) {
      'temperature' || 'air_humidity' => 'air',
      'soil_humidity' => 'water',
      _ => 'fertilizer',
    };
    return RecommendationModel(
      id: (json['recommendation_id'] ?? '').toString(),
      title: (rule['rule_name'] ?? 'توصية زراعية').toString(),
      sectorAndTime:
          '${field['field_name'] ?? 'الحقل'} • ${json['recommended_at'] ?? ''}',
      priority: 'عاجلة',
      metricTitle: metric,
      metricValue: (reading['soil_humidity'] ?? reading['temperature'] ?? '-')
          .toString(),
      metricTarget:
          '${rule['min_threshold'] ?? '-'} - ${rule['max_threshold'] ?? '-'}',
      diagnosisText: (json['recommendation_text'] ?? '').toString(),
      actionText: (json['recommendation_text'] ?? '').toString(),
      actionButtonLabel: 'تم التنفيذ',
      categoryType: categoryType,
    );
  }

  ProductModel _mapFarmerProduct(Map<String, dynamic> json) {
    final farm = _asMap(json['farm']);
    final statusRaw = (json['publication_status'] ?? 'pending').toString();
    final statusAr = switch (statusRaw) {
      'approved' => 'منشور',
      'pending' => 'بانتظار المراجعة',
      _ => 'مسودة',
    };
    return ProductModel(
      id: (json['product_id'] ?? '').toString(),
      name: (json['product_name'] ?? '').toString(),
      category: (json['processing_method'] ?? 'محاصيل البن').toString(),
      originBadge: (json['agricultural_region'] ?? 'اليمن').toString(),
      description: (json['description'] ?? '').toString(),
      quantity: fromScaledQuantity(json['available_quantity']),
      unit: (json['unit_of_measure'] ?? 'kg').toString(),
      price: _toDouble(json['price']) / 100.0,
      currency: (json['currency'] ?? 'USD').toString(),
      farmName: (farm['farm_name'] ?? 'مزرعة').toString(),
      location: (json['agricultural_region'] ?? farm['governorate'] ?? 'اليمن')
          .toString(),
      addedDate: (json['created_at'] ?? '').toString(),
      status: statusAr,
      imageAsset: 'lib/assets/images/product_thumb_harazi.png',
    );
  }

  DiagnosisRecordModel _mapFarmerDiagnosis(Map<String, dynamic> json) {
    final farm = _asMap(json['farm']);
    final disease = _asMap(json['disease']);
    final label = (json['predicted_label'] ?? '').toString();
    final isHealthy = label.toLowerCase() == 'healthy';
    final conf = (_toDouble(json['confidence_score']) * 100).round();
    final diseaseName = disease.isNotEmpty
        ? (disease['name_ar'] ?? disease['name_en'] ?? label).toString()
        : (isHealthy ? 'أوراق سليمة' : label);
    final sciName = disease.isNotEmpty
        ? (disease['scientific_name'] ?? label).toString()
        : label;
    return DiagnosisRecordModel(
      id: (json['case_id'] ?? '').toString(),
      diseaseName: diseaseName,
      scientificName: sciName,
      statusLabel: isHealthy ? 'سليم' : 'تشخيص مؤكد',
      statusType: isHealthy ? 'healthy' : 'confirmed',
      farmName: (farm['farm_name'] ?? 'مزرعة').toString(),
      timestamp: (json['detected_at'] ?? '').toString(),
      confidencePercent: conf,
      actionSummary: isHealthy
          ? 'لا توجد إصابة مرئية، استمر في المتابعة الدورية.'
          : 'راجع خطة العلاج المقترحة في تفاصيل المرض.',
      badgeLabel: isHealthy ? 'سليم' : 'فحص AI',
      thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
      description: (disease['description'] ?? '').toString(),
      severityLabel: isHealthy ? 'سليم' : 'يتطلب متابعة',
      incubationLabel: '10 - 14 يوماً',
    );
  }

  AdminFarmerModel _mapAdminFarmer(Map<String, dynamic> json) {
    final user = _asMap(json['user']);
    final farms = _asMapList(json['farms']);
    final firstFarm = farms.isNotEmpty ? farms.first : <String, dynamic>{};
    return AdminFarmerModel(
      id: (user['user_id'] ?? json['user_id'] ?? json['farmer_id'] ?? '')
          .toString(),
      name: (json['full_name'] ?? '').toString(),
      email: (user['email'] ?? '').toString(),
      phone: (user['phone'] ?? 'غير مضاف').toString(),
      governorate: (firstFarm['governorate'] ?? 'غير محدد').toString(),
      district: (firstFarm['district'] ?? '').toString(),
      farmsCount: _toDouble(json['farms_count'] ?? farms.length).round(),
      connectedDevicesCount: 0,
      publishedProductsCount: 0,
      registrationDate: (user['registration_date'] ?? '').toString(),
      status: (user['account_status'] ?? 'active').toString(),
    );
  }

  AdminProductItemModel _mapAdminProduct(Map<String, dynamic> json) {
    final farm = _asMap(json['farm']);
    final farmer = _asMap(farm['farmer']);
    final statusRaw = (json['publication_status'] ?? 'pending').toString();
    final priceVal = _toDouble(json['price']) / 100.0;
    final curr = (json['currency'] ?? 'USD').toString();
    return AdminProductItemModel(
      id: (json['product_id'] ?? '').toString(),
      code: 'PRD-${json['product_id'] ?? ''}',
      name: (json['product_name'] ?? '').toString(),
      category: (json['processing_method'] ?? 'بن يمني').toString(),
      shortDescription: (json['description'] ?? '').toString(),
      fullDescription: (json['description'] ?? '').toString(),
      farmerName: (farmer['full_name'] ?? 'مزارع').toString(),
      farmName: (farm['farm_name'] ?? 'مزرعة').toString(),
      farmLocation:
          '${farm['governorate'] ?? ''} - ${farm['district'] ?? ''}',
      farmArea: '-',
      farmCropType: (farm['crop_type'] ?? 'بن').toString(),
      addedDate: (json['created_at'] ?? '').toString(),
      publishedDate: (json['published_at'] ?? '-').toString(),
      priceLabel: '${priceVal.toStringAsFixed(2)} $curr',
      quantityLabel:
          '${formatQuantity(fromScaledQuantity(json['available_quantity']))} ${json['unit_of_measure'] ?? 'kg'}',
      viewsCount: 0,
      reviewStatus: statusRaw,
      isPublishedOnPlatform: statusRaw == 'approved',
      imageAsset: 'lib/assets/images/product_thumb_harazi.png',
      galleryAssets: const ['lib/assets/images/product_thumb_harazi.png'],
      farmImageAsset: 'lib/assets/images/farm_banner_1.png',
    );
  }

  AdminDeviceItemModel _mapAdminDevice(Map<String, dynamic> json) {
    final statusRaw = (json['status'] ?? 'active').toString();
    final uiStatus = switch (statusRaw) {
      'active' => 'connected',
      'maintenance' => 'maintenance',
      _ => 'disconnected',
    };
    final sensors = _asMapList(json['sensors']);
    return AdminDeviceItemModel(
      id: (json['device_id'] ?? '').toString(),
      title: (json['device_name'] ?? json['device_code'] ?? 'ESP32').toString(),
      technicalDescription:
          '${json['device_code'] ?? ''} • ${sensors.length} حساسات مرتبطة',
      deviceType: 'device',
      farmName: 'مزرعة مرتبطة',
      lastSyncDate: (json['updated_at'] ?? '').toString(),
      status: uiStatus,
      batteryPercent: 100,
      imageAsset: 'lib/assets/images/farm_banner_1.png',
    );
  }

  AdminDiseaseModel _mapAdminDisease(Map<String, dynamic> json) {
    final treatments = _asMapList(json['treatments']);
    return AdminDiseaseModel(
      id: (json['disease_id'] ?? '').toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      scientificName: (json['scientific_name'] ?? json['name_en'] ?? '')
          .toString(),
      category: 'فطري',
      severity: 'متوسط',
      symptoms: (json['description'] ?? '').toString(),
      incubationPeriod: '10 - 14 يوماً',
      linkedTreatmentsCount: treatments.length,
      thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
    );
  }

  AdminTreatmentModel _mapAdminTreatment(Map<String, dynamic> json) {
    final typeRaw = (json['treatment_type'] ?? 'organic').toString();
    final typeAr = switch (typeRaw) {
      'organic' || 'biological' => 'عضوي / حيوي',
      'chemical' => 'كيميائي مرخص',
      _ => 'وقائي',
    };
    return AdminTreatmentModel(
      id: (json['treatment_id'] ?? '').toString(),
      title: (json['treatment_name'] ?? '').toString(),
      targetDiseaseName: 'أمراض أوراق البن',
      type: typeAr,
      dosage: 'حسب الإرشاد الزراعي',
      applicationMethod: 'رش ورقي / عناية حقلية',
      safetyInterval: '7 أيام',
      isApproved: true,
    );
  }

  AdminRuleModel _mapAdminRule(Map<String, dynamic> json) {
    final metric = (json['metric_type'] ?? 'soil_humidity').toString();
    return AdminRuleModel(
      id: (json['rule_id'] ?? '').toString(),
      code: 'RULE-${json['rule_id'] ?? ''}',
      title: (json['rule_name'] ?? '').toString(),
      sensorCategory: metric == 'temperature'
          ? 'المناخ والحرارة'
          : 'الري والرطوبة',
      parameterName: metric,
      minThreshold: _toDouble(json['min_threshold']),
      maxThreshold: _toDouble(json['max_threshold']),
      unit: metric == 'temperature' ? '°C' : '%',
      priority: 'متوسطة',
      recommendationText: 'مراقبة نطاق $metric بين الحد الأدنى والأعلى',
      isActive: true,
    );
  }

  AdminContentReferenceModel _mapAdminReference(Map<String, dynamic> json) {
    return AdminContentReferenceModel(
      id: (json['reference_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      category: (json['reference_type'] ?? 'general').toString(),
      authorOrSource: (json['publisher'] ?? '').toString(),
      summary: (json['notes'] ?? '').toString(),
      publishedDate: (json['publication_year'] ?? '').toString(),
      viewsCount: 0,
      isPublished: json['is_active'] == true || json['is_active'] == 1,
    );
  }

  AdminDiagnosisLogModel _mapAdminDiagnosis(Map<String, dynamic> json) {
    final farm = _asMap(json['farm']);
    final disease = _asMap(json['disease']);
    final label = (json['predicted_label'] ?? '').toString();
    final isHealthy = label.toLowerCase() == 'healthy';
    final verification = (json['verification_status'] ?? 'pending').toString();
    return AdminDiagnosisLogModel(
      id: (json['case_id'] ?? '').toString(),
      code: 'DX-${json['case_id'] ?? ''}',
      diseaseName: disease.isNotEmpty
          ? (disease['name_ar'] ?? label).toString()
          : (isHealthy ? 'سليم' : label),
      scientificName: (disease['scientific_name'] ?? label).toString(),
      farmerName: 'مزارع #${farm['farmer_id'] ?? '-'}',
      farmName: (farm['farm_name'] ?? 'مزرعة').toString(),
      governorate: (farm['governorate'] ?? '').toString(),
      confidencePercent: (_toDouble(json['confidence_score']) * 100).round(),
      statusType: isHealthy ? 'healthy' : 'confirmed',
      statusLabel: verification == 'verified' ? 'موثق' : 'بانتظار المراجعة',
      dateText: (json['detected_at'] ?? '').toString(),
      thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
      adminNote: (json['verification_note'] ?? '').toString(),
      isVerifiedByAdmin: verification == 'verified',
    );
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map(_asMap).toList();
  }

  double _toDouble(dynamic raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }
}
