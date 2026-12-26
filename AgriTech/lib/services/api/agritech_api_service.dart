import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../core/errors/api_exception.dart';
import '../../models/admin_models.dart';
import '../../models/agritech_models.dart';
import '../network/api_client.dart';
import '../../core/localization/app_strings.dart';

/// Centralized REST API service for Farmer and Admin domain data.
///
/// Uses [ApiClient] (with Sanctum Bearer token and automatic host fallback)
/// to hydrate and mutate real database records in Laravel.
class AgriTechApiService {
  const AgriTechApiService({required ApiClient apiClient})
      : _apiClient = apiClient;

  final ApiClient _apiClient;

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
    String? address,
    String? imagePath,
    String? clientEventId,
  }) async {
    final trimmedAddress = address?.trim();
    final trimmedEventId = clientEventId?.trim();
    final hasImage = imagePath != null && imagePath.trim().isNotEmpty;
    if (hasImage) _ensureReadableImageFile(imagePath.trim());
    final res = hasImage
        ? await _apiClient.postMultipart(
            '/farms',
            buildFormData: () => FormData.fromMap({
              'farm_name': farmName,
              'governorate': governorate,
              'district': district,
              if (trimmedAddress != null && trimmedAddress.isNotEmpty)
                'address': trimmedAddress,
              if (trimmedEventId != null && trimmedEventId.isNotEmpty)
                'client_event_id': trimmedEventId,
              'image': MultipartFile.fromFileSync(imagePath.trim()),
            }),
          )
        : await _apiClient.post(
            '/farms',
            data: {
              'farm_name': farmName,
              'governorate': governorate,
              'district': district,
              if (trimmedAddress != null && trimmedAddress.isNotEmpty)
                'address': trimmedAddress,
              if (trimmedEventId != null && trimmedEventId.isNotEmpty)
                'client_event_id': trimmedEventId,
            },
          );
    return _mapFarm(_asMap(res['data']));
  }

  Future<FarmModel> updateFarm({
    required String farmId,
    required String farmName,
    required String governorate,
    required String district,
    String? address,
    String? imagePath,
    bool removeImage = false,
  }) async {
    final trimmedAddress = address?.trim();
    final hasImage = imagePath != null && imagePath.trim().isNotEmpty;
    if (hasImage) _ensureReadableImageFile(imagePath.trim());
    if (hasImage || removeImage) {
      await _apiClient.postMultipart(
        '/farms/$farmId',
        buildFormData: () => FormData.fromMap({
          '_method': 'PATCH',
          'farm_name': farmName,
          'governorate': governorate,
          'district': district,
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
          'governorate': governorate,
          'district': district,
          'address': (trimmedAddress == null || trimmedAddress.isEmpty)
              ? null
              : trimmedAddress,
        },
      );
    }
    final refreshed = await _apiClient.get('/farms/$farmId');
    return _mapFarm(_asMap(refreshed['data']));
  }

  Future<void> deleteFarm(String farmId) async {
    await _apiClient.delete('/farms/$farmId');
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
    String? cropType,
    String? notes,
    String? clientEventId,
  }) async {
    final hasArea = areaValue != null && areaValue > 0;
    final trimmedCrop = cropType?.trim();
    final trimmedNotes = notes?.trim();
    final trimmedEventId = clientEventId?.trim();
    final res = await _apiClient.post(
      '/farms/$farmId/fields',
      data: {
        'field_name': fieldName.trim(),
        if (hasArea) ...{
          'area_value': areaValue,
          'area_unit': areaUnit,
        },
        if (trimmedCrop != null && trimmedCrop.isNotEmpty)
          'crop_type': trimmedCrop,
        if (trimmedNotes != null && trimmedNotes.isNotEmpty)
          'notes': trimmedNotes,
        if (trimmedEventId != null && trimmedEventId.isNotEmpty)
          'client_event_id': trimmedEventId,
      },
    );
    return _mapField(_asMap(res['data']));
  }

  Future<FieldModel> updateField({
    required String fieldId,
    required String fieldName,
    double? areaValue,
    String areaUnit = 'hectare',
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

  Future<List<SensorChartPointModel>> fetchSensorReadingsSummary(
    String sensorId, {
    required String range,
    required String iconType,
  }) async {
    final numericId = sensorId.split('_').first;
    final res = await _apiClient.get(
      '/sensors/$numericId/readings/summary',
      queryParameters: {'range': range},
    );
    final data = _asMap(res['data']);
    final points = _asMapList(data['points']);
    final metricKey = sensorId.endsWith('_soil_adc')
        ? 'soil_moisture_raw_adc'
        : switch (iconType) {
            'temp' => 'temperature',
            'humidity' => 'air_humidity',
            _ => 'soil_humidity',
          };
    return points
        .where((p) => p[metricKey] != null)
        .map(
          (p) => SensorChartPointModel(
            label: (p['label'] ?? '').toString(),
            timestamp: (p['timestamp'] ?? '').toString(),
            value: _toDouble(p[metricKey]),
          ),
        )
        .toList();
  }

  Future<List<SensorReadingLogEntry>> fetchSensorReadingsHistory(
    String sensorId, {
    required String iconType,
    required String unit,
    required double minThreshold,
    required double maxThreshold,
    int perPage = 30,
  }) async {
    final numericId = sensorId.split('_').first;
    final res = await _apiClient.get(
      '/sensors/$numericId/readings',
      queryParameters: {'per_page': perPage},
    );
    final rows = _asMapList(res['data']);
    final metricKey = sensorId.endsWith('_soil_adc')
        ? 'soil_moisture_raw_adc'
        : switch (iconType) {
            'temp' => 'temperature',
            'humidity' => 'air_humidity',
            _ => 'soil_humidity',
          };
    return rows
        .where((r) => r[metricKey] != null)
        .map((r) {
          final v = _toDouble(r[metricKey]);
          final isRawAdc = metricKey == 'soil_moisture_raw_adc';
          final inRange = isRawAdc || (v >= minThreshold && v <= maxThreshold);
          final status = isRawAdc
              ? AppStrings.tr('قراءة خام')
              : (inRange ? AppStrings.tr('طبيعي') : (v < minThreshold ? AppStrings.tr('منخفض') : AppStrings.tr('مرتفع')));
          return SensorReadingLogEntry(
            value: iconType == 'temp'
                ? v.toStringAsFixed(1)
                : v.toStringAsFixed(0),
            unit: unit,
            timeText: (r['reading_timestamp'] ?? '').toString(),
            statusLabel: status,
            isWarning: !inRange,
          );
        })
        .toList();
  }

  Future<List<RecommendationModel>> fetchRecommendationsByFarm(
    String farmId,
  ) async {
    final res = await _apiClient.get('/farms/$farmId/recommendations');
    final list = _asMapList(res['data']);
    return list.map(_mapRecommendation).toList();
  }

  Future<void> completeRecommendation(String recommendationId) async {
    await _apiClient.patch('/recommendations/$recommendationId/complete');
  }

  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    final res = await _apiClient.get('/notifications');
    return _asMapList(res['data']);
  }

  Future<void> markAllNotificationsRead() async {
    await _apiClient.patch('/notifications/read-all');
  }

  Future<void> markNotificationRead(int notificationId) async {
    await _apiClient.patch('/notifications/$notificationId/read');
  }

  Future<List<ProductModel>> fetchFarmerProducts() async {
    final res = await _apiClient.get('/farmer/products');
    final list = _asMapList(res['data']);
    return list.map(_mapFarmerProduct).toList();
  }

  Future<ProductModel> createProduct({
    required String farmId,
    required ProductModel product,
    String? clientEventId,
  }) async {
    final res = await _apiClient.post(
      '/products',
      data: _productPayload(
        farmId: farmId,
        product: product,
        clientEventId: clientEventId,
      ),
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

  Future<String?> uploadProductImage({
    required String productId,
    required String imagePath,
    bool isPrimary = true,
  }) async {
    final cleanPath = imagePath.trim();
    _ensureReadableImageFile(cleanPath);
    final res = await _apiClient.postMultipart(
      '/products/$productId/images',
      buildFormData: () => FormData.fromMap({
        'image': MultipartFile.fromFileSync(cleanPath),
        'is_primary': isPrimary ? '1' : '0',
      }),
    );
    final data = _asMap(res['data']);
    final resolved = _apiClient.resolveMediaUrl(data['image_url']?.toString());
    return resolved.isNotEmpty ? resolved : null;
  }

  void _ensureReadableImageFile(String path) {
    final file = File(path);
    if (!file.existsSync() || file.lengthSync() <= 0) {
      throw ApiException(
        type: ApiErrorType.validation,
        statusCode: 400,
        serverMessage: 'Selected image file is missing or empty: $path',
        userMessageAr: AppStrings.tr('ملف الصورة المحدد غير موجود أو فارغ.'),
      );
    }
  }

  Future<List<Map<String, dynamic>>> fetchFarmerOrderDetails() async {
    final res = await _apiClient.get('/farmer/order-details');
    return _asMapList(res['data']);
  }

  Future<void> updateOrderDetailStatus({
    required String orderDetailId,
    required String itemStatus,
  }) async {
    await _apiClient.patch(
      '/order-details/$orderDetailId/status',
      data: {'item_status': itemStatus},
    );
  }

  Future<List<DiagnosisRecordModel>> fetchDiagnoses() async {
    final res = await _apiClient.get('/diagnoses');
    final list = _asMapList(res['data']);
    return list.map(_mapFarmerDiagnosis).toList();
  }

  Future<DiagnosisRecordModel> createDiagnosis({
    required String farmId,
    required String predictedLabel,
    required double confidenceScore,
    required String modelVersion,
    required String clientEventId,
    double? gatekeeperScore,
    Map<String, double>? probabilities,
    String? imagePath,
    String? detectedAt,
  }) async {
    final hasImage = imagePath != null && imagePath.trim().isNotEmpty;
    if (hasImage) _ensureReadableImageFile(imagePath.trim());
    final baseFields = <String, dynamic>{
      'farm_id': int.tryParse(farmId) ?? 1,
      'predicted_label': predictedLabel,
      'confidence_score': confidenceScore,
      'model_version': modelVersion,
      'client_event_id': clientEventId,
      if (gatekeeperScore != null) 'gatekeeper_score': gatekeeperScore,
      if (probabilities != null && probabilities.isNotEmpty)
        'probabilities_json': jsonEncode(probabilities),
      if (detectedAt != null) 'detected_at': detectedAt,
    };

    final res = hasImage
        ? await _apiClient.postMultipart(
            '/diagnoses',
            buildFormData: () => FormData.fromMap({
              ...baseFields,
              'image': MultipartFile.fromFileSync(imagePath.trim()),
            }),
          )
        : await _apiClient.post('/diagnoses', data: baseFields);

    return _mapFarmerDiagnosis(_asMap(res['data']));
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
    String conditionType = 'outside_range',
    bool isActive = true,
    String? recommendationTemplateAr,
  }) async {
    final res = await _apiClient.post(
      '/admin/agricultural-rules',
      data: {
        'rule_name': ruleName,
        'metric_type': metricType,
        'min_threshold': minThreshold,
        'max_threshold': maxThreshold,
        'condition_type': conditionType,
        'is_active': isActive,
        if (recommendationTemplateAr != null &&
            recommendationTemplateAr.trim().isNotEmpty)
          'recommendation_template_ar': recommendationTemplateAr.trim(),
      },
    );
    return _mapAdminRule(_asMap(res['data']));
  }

  Future<void> updateAdminRuleActive({
    required String ruleId,
    required bool isActive,
  }) async {
    await _apiClient.patch(
      '/admin/agricultural-rules/$ruleId',
      data: {'is_active': isActive},
    );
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
    String? clientEventId,
  }) {
    final unit = switch (product.unit.trim()) {
      'كجم' || 'kg' => 'kg',
      'جم' || 'g' => 'g',
      'لتر' || 'liter' => 'liter',
      'صندوق' || 'box' => 'box',
      _ => 'unit',
    };
    final trimmedEventId = clientEventId?.trim() ?? '';
    return {
      if (farmId != null) 'farm_id': int.tryParse(farmId) ?? 1,
      'product_name': product.name,
      'description': product.description,
      'price': (product.price * 100).round(),
      'currency': (product.currency == 'USD' || product.currency == r'$')
          ? 'USD'
          : 'YER',
      'available_quantity': product.quantity.round(),
      'unit_of_measure': unit,
      'processing_method': product.category,
      'agricultural_region': product.location,
      if (trimmedEventId.isNotEmpty) 'client_event_id': trimmedEventId,
    };
  }

  FieldModel _mapField(Map<String, dynamic> json) {
    final rawArea = json['area_value'];
    final areaVal = rawArea == null ? null : _toDouble(rawArea);
    return FieldModel(
      id: (json['field_id'] ?? '').toString(),
      farmId: (json['farm_id'] ?? '').toString(),
      name: (json['field_name'] ?? '').toString(),
      areaValue: (areaVal != null && areaVal > 0) ? areaVal : null,
      areaUnit: (json['area_unit'] ?? 'hectare').toString(),
      cropType: (json['crop_type'] ?? '').toString(),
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
            name: (s['description'] ?? s['serial_number'] ?? AppStrings.tr('حساس')).toString(),
            type: 'soil',
            statusLabel: active ? AppStrings.tr('متصل') : AppStrings.tr('غير متصل'),
            isConnected: active,
          ),
        );
      }
    }
    final gov = (json['governorate'] ?? '').toString();
    final dist = (json['district'] ?? '').toString();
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
      regionSubtitle: rawAddress.isNotEmpty ? rawAddress : AppStrings.tr('$gov، $dist'),
      areaHectares: totalArea,
      cropType: fieldCrops.isNotEmpty ? fieldCrops : AppStrings.tr('لم تُحدد حقول بعد'),
      featureBadge: AppStrings.tr('مزرعة موثقة'),
      connectedSensors: summaries.length,
      bannerAsset: 'lib/assets/images/farm_banner_1.png',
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
    final fieldName = (row['field_name'] ?? AppStrings.tr('الحقل')).toString();
    final deviceStatus = (row['device_status'] ?? 'active').toString();
    final sensorStatus = (row['status'] ?? 'active').toString();
    final isOnline = deviceStatus == 'active' && sensorStatus == 'active';
    final rules = _asMap(row['rules']);
    final tempRule = _asMap(rules['temperature']);
    final soilRule = _asMap(rules['soil_humidity']);
    final airRule = _asMap(rules['air_humidity']);
    final latest = _asMap(row['latest_reading']);
    final ts = (latest['reading_timestamp'] ?? '').toString();
    final timeLabel = ts.isEmpty ? AppStrings.tr('لا توجد قراءة') : ts;

    final tempMin = tempRule['min_threshold'] != null
        ? _toDouble(tempRule['min_threshold'])
        : 15.0;
    final tempMax = tempRule['max_threshold'] != null
        ? _toDouble(tempRule['max_threshold'])
        : 28.0;
    final soilMin = soilRule['min_threshold'] != null
        ? _toDouble(soilRule['min_threshold'])
        : 30.0;
    final soilMax = soilRule['max_threshold'] != null
        ? _toDouble(soilRule['max_threshold'])
        : 70.0;
    final airMin = airRule['min_threshold'] != null
        ? _toDouble(airRule['min_threshold'])
        : 40.0;
    final airMax = airRule['max_threshold'] != null
        ? _toDouble(airRule['max_threshold'])
        : 80.0;

    final result = <SensorItemModel>[];
    if (latest.containsKey('temperature') && latest['temperature'] != null) {
      final v = _toDouble(latest['temperature']);
      final inRange = v >= tempMin && v <= tempMax;
      result.add(
        SensorItemModel(
          id: '${sensorId}_temp',
          name: AppStrings.tr('حساس درجة الحرارة ($fieldName)'),
          shortName: AppStrings.tr('الحرارة ($desc)'),
          measurementType: AppStrings.tr('درجة الحرارة الجوية (°C)'),
          currentValue: v.toStringAsFixed(1),
          unit: '°C',
          idealRangeText: inRange
              ? AppStrings.tr('ضمن النطاق الموصى به (${tempMin.toInt()}°C - ${tempMax.toInt()}°C)')
              : AppStrings.tr('خارج النطاق الموصى به (${tempMin.toInt()}°C - ${tempMax.toInt()}°C)'),
          statusText: !isOnline
              ? AppStrings.tr('غير متصل')
              : (inRange ? AppStrings.tr('متصل ومستقر') : AppStrings.tr('تنبيه حراري')),
          isOnline: isOnline,
          farmName: farmName,
          farmRegion: farmRegion,
          lastUpdated: timeLabel,
          protocol: 'ESP32 Wi-Fi / HTTPS',
          updateInterval: AppStrings.tr('كل 15 دقيقة'),
          iconType: 'temp',
          minThreshold: tempMin,
          maxThreshold: tempMax,
          optimalRangeLabel:
              AppStrings.tr('النطاق المثالي لأشجار البن (${tempMin.toInt()}° - ${tempMax.toInt()}°)'),
          recentReadings: [
            SensorReadingLogEntry(
              value: v.toStringAsFixed(1),
              unit: '°C',
              timeText: timeLabel,
              statusLabel: inRange ? AppStrings.tr('طبيعي') : AppStrings.tr('تنبيه'),
              isWarning: !inRange,
            ),
          ],
        ),
      );
    }
    if (latest.containsKey('soil_humidity') &&
        latest['soil_humidity'] != null) {
      final v = _toDouble(latest['soil_humidity']);
      final inRange = v >= soilMin && v <= soilMax;
      result.add(
        SensorItemModel(
          id: '${sensorId}_soil',
          name: AppStrings.tr('مجس رطوبة التربة ($fieldName)'),
          shortName: AppStrings.tr('رطوبة التربة ($desc)'),
          measurementType: AppStrings.tr('نسبة رطوبة التربة (%)'),
          currentValue: v.toStringAsFixed(0),
          unit: '%',
          idealRangeText: inRange
              ? AppStrings.tr('ضمن النطاق الموصى به (${soilMin.toInt()}% - ${soilMax.toInt()}%)')
              : AppStrings.tr('خارج النطاق الموصى به (${soilMin.toInt()}% - ${soilMax.toInt()}%)'),
          statusText: !isOnline
              ? AppStrings.tr('غير متصل')
              : (v < soilMin
                    ? AppStrings.tr('رطوبة منخفضة')
                    : (v > soilMax ? AppStrings.tr('رطوبة مرتفعة') : AppStrings.tr('متصل ومستقر'))),
          isOnline: isOnline,
          farmName: farmName,
          farmRegion: farmRegion,
          lastUpdated: timeLabel,
          protocol: 'ESP32 Wi-Fi / HTTPS',
          updateInterval: AppStrings.tr('كل 15 دقيقة'),
          iconType: 'soil',
          minThreshold: soilMin,
          maxThreshold: soilMax,
          optimalRangeLabel:
              AppStrings.tr('النطاق المثالي لرطوبة التربة (${soilMin.toInt()}% - ${soilMax.toInt()}%)'),
          recentReadings: [
            SensorReadingLogEntry(
              value: v.toStringAsFixed(0),
              unit: '%',
              timeText: timeLabel,
              statusLabel: inRange ? AppStrings.tr('طبيعي') : (v < soilMin ? AppStrings.tr('منخفض') : AppStrings.tr('مرتفع')),
              isWarning: !inRange,
            ),
          ],
        ),
      );
    }
    if (latest.containsKey('soil_moisture_raw_adc') &&
        latest['soil_moisture_raw_adc'] != null) {
      final rawAdc = _toDouble(latest['soil_moisture_raw_adc']);
      result.add(
        SensorItemModel(
          id: '${sensorId}_soil_adc',
          name: AppStrings.tr('حساس رطوبة التربة الخام ($fieldName)'),
          shortName: AppStrings.tr('رطوبة التربة ($desc)'),
          measurementType: AppStrings.tr('قيمة ADC الخام للتربة (0 - 4095)'),
          currentValue: rawAdc.toStringAsFixed(0),
          unit: 'ADC',
          idealRangeText: AppStrings.tr('قراءة خام غير معايرة (0 - 4095)'),
          statusText: !isOnline ? AppStrings.tr('غير متصل') : AppStrings.tr('متصل (خام)'),
          isOnline: isOnline,
          farmName: farmName,
          farmRegion: farmRegion,
          lastUpdated: timeLabel,
          protocol: 'ESP32 Wi-Fi / HTTP',
          updateInterval: AppStrings.tr('كل 10 ثوانٍ'),
          iconType: 'soil',
          minThreshold: 0,
          maxThreshold: 4095,
          optimalRangeLabel: AppStrings.tr('قراءة خام ADC (0 - 4095) — تتطلب معايرة محلية'),
          recentReadings: [
            SensorReadingLogEntry(
              value: rawAdc.toStringAsFixed(0),
              unit: 'ADC',
              timeText: timeLabel,
              statusLabel: AppStrings.tr('قراءة خام'),
              isWarning: false,
            ),
          ],
        ),
      );
    }
    if (latest.containsKey('air_humidity') && latest['air_humidity'] != null) {
      final v = _toDouble(latest['air_humidity']);
      final inRange = v >= airMin && v <= airMax;
      result.add(
        SensorItemModel(
          id: '${sensorId}_humidity',
          name: AppStrings.tr('حساس الرطوبة الجوية ($fieldName)'),
          shortName: AppStrings.tr('رطوبة الجو ($desc)'),
          measurementType: AppStrings.tr('الرطوبة النسبية للهواء (%)'),
          currentValue: v.toStringAsFixed(0),
          unit: '%',
          idealRangeText: inRange
              ? AppStrings.tr('ضمن النطاق الموصى به (${airMin.toInt()}% - ${airMax.toInt()}%)')
              : AppStrings.tr('خارج النطاق الموصى به (${airMin.toInt()}% - ${airMax.toInt()}%)'),
          statusText: !isOnline
              ? AppStrings.tr('غير متصل')
              : (inRange ? AppStrings.tr('متصل ومستقر') : AppStrings.tr('تنبيه رطوبة')),
          isOnline: isOnline,
          farmName: farmName,
          farmRegion: farmRegion,
          lastUpdated: timeLabel,
          protocol: 'ESP32 Wi-Fi / HTTPS',
          updateInterval: AppStrings.tr('كل 15 دقيقة'),
          iconType: 'humidity',
          minThreshold: airMin,
          maxThreshold: airMax,
          optimalRangeLabel:
              AppStrings.tr('النطاق المثالي للرطوبة الجوية (${airMin.toInt()}% - ${airMax.toInt()}%)'),
          recentReadings: [
            SensorReadingLogEntry(
              value: v.toStringAsFixed(0),
              unit: '%',
              timeText: timeLabel,
              statusLabel: inRange ? AppStrings.tr('طبيعي') : AppStrings.tr('تنبيه'),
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
    final metricTitleAr = switch (metric) {
      'temperature' => 'درجة الحرارة',
      'air_humidity' => 'رطوبة الهواء',
      'soil_humidity' => 'رطوبة التربة',
      _ => metric,
    };
    final metricValueRaw = switch (metric) {
      'temperature' => reading['temperature'],
      'air_humidity' => reading['air_humidity'],
      _ => reading['soil_humidity'],
    };
    final metricUnit = metric == 'temperature' ? '°C' : '%';
    return RecommendationModel(
      id: (json['recommendation_id'] ?? '').toString(),
      title: (rule['rule_name'] ?? AppStrings.tr('توصية زراعية')).toString(),
      sectorAndTime:
          '${field['field_name'] ?? 'الحقل'} • ${json['recommended_at'] ?? ''}',
      priority: metric == 'soil_humidity' ? 'عاجلة' : 'متوسطة',
      metricTitle: metricTitleAr,
      metricValue: metricValueRaw != null ? '$metricValueRaw$metricUnit' : '-',
      metricTarget:
          '${rule['min_threshold'] ?? '-'} - ${rule['max_threshold'] ?? '-'}',
      diagnosisText: (json['recommendation_text'] ?? '').toString(),
      actionText: (json['recommendation_text'] ?? '').toString(),
      actionButtonLabel: AppStrings.tr('تم التنفيذ'),
      categoryType: categoryType,
      isCompleted: json['is_completed'] == true || json['is_completed'] == 1,
    );
  }

  ProductModel _mapFarmerProduct(Map<String, dynamic> json) {
    final farm = _asMap(json['farm']);
    final statusRaw = (json['publication_status'] ?? 'pending').toString();
    final statusAr = switch (statusRaw) {
      'approved' => 'منشور',
      'pending' => 'بانتظار المراجعة',
      'suspended' => 'موقوف',
      'rejected' => 'مرفوض',
      _ => AppStrings.tr('مسودة'),
    };
    final rawImages = _asMapList(json['images']);
    final resolvedUrls = <String>[];
    String? primaryUrl;
    for (final img in rawImages) {
      final url = _apiClient.resolveMediaUrl(img['image_url']?.toString());
      if (url.isNotEmpty) {
        resolvedUrls.add(url);
        if (img['is_primary'] == true || img['is_primary'] == 1) {
          primaryUrl ??= url;
        }
      }
    }
    primaryUrl ??= resolvedUrls.isNotEmpty ? resolvedUrls.first : null;

    return ProductModel(
      id: (json['product_id'] ?? '').toString(),
      name: (json['product_name'] ?? '').toString(),
      category: (json['processing_method'] ?? AppStrings.tr('محاصيل البن')).toString(),
      originBadge: (json['agricultural_region'] ?? AppStrings.tr('اليمن')).toString(),
      description: (json['description'] ?? '').toString(),
      quantity: _toDouble(json['available_quantity']),
      unit: (json['unit_of_measure'] ?? 'kg').toString(),
      price: _toDouble(json['price']) / 100.0,
      currency: (json['currency'] ?? 'USD').toString(),
      farmName: (farm['farm_name'] ?? AppStrings.tr('مزرعة')).toString(),
      location: (json['agricultural_region'] ?? farm['governorate'] ?? AppStrings.tr('اليمن'))
          .toString(),
      addedDate: (json['created_at'] ?? '').toString(),
      status: statusAr,
      imageAsset: 'lib/assets/images/product_thumb_harazi.png',
      imageUrl: primaryUrl,
      galleryUrls: resolvedUrls,
    );
  }

  DiagnosisRecordModel _mapFarmerDiagnosis(Map<String, dynamic> json) {
    final farm = _asMap(json['farm']);
    final disease = _asMap(json['disease']);
    final label = (json['predicted_label'] ?? '').toString();
    final isHealthy = label.toLowerCase() == 'healthy';
    final conf = (_toDouble(json['confidence_score']) * 100).round();
    final rawImageUrl = json['image_url']?.toString();
    final resolvedImageUrl = _apiClient.resolveMediaUrl(rawImageUrl);
    final treatments = _asMapList(disease['treatments'])
        .map(
          (t) => DiagnosisTreatmentModel(
            id: (t['treatment_id'] ?? '').toString(),
            name: (t['treatment_name'] ?? '').toString(),
            type: (t['treatment_type'] ?? 'preventive').toString(),
          ),
        )
        .toList();
    final diseaseName = disease.isNotEmpty
        ? (disease['name_ar'] ?? disease['name_en'] ?? label).toString()
        : (isHealthy ? AppStrings.tr('أوراق سليمة') : label);
    final sciName = disease.isNotEmpty
        ? (disease['scientific_name'] ?? label).toString()
        : (isHealthy ? 'Coffea arabica (Healthy)' : label);
    final verification = (json['verification_status'] ?? 'pending').toString();
    final statusType = isHealthy
        ? 'healthy'
        : (verification == 'verified' ? 'confirmed' : 'followup');
    final statusLabel = isHealthy
        ? AppStrings.tr('سليم')
        : (verification == 'verified' ? 'تشخيص مؤكد' : 'قيد المتابعة');
    return DiagnosisRecordModel(
      id: (json['case_id'] ?? '').toString(),
      diseaseName: diseaseName,
      scientificName: sciName,
      statusLabel: statusLabel,
      statusType: statusType,
      farmName: (farm['farm_name'] ?? AppStrings.tr('مزرعة')).toString(),
      timestamp: (json['detected_at'] ?? '').toString(),
      confidencePercent: conf,
      actionSummary: isHealthy
          ? AppStrings.tr('لا توجد إصابة مرئية، استمر في المتابعة الدورية.')
          : (treatments.isNotEmpty
                ? treatments.first.name
                : AppStrings.tr('راجع خطة العلاج المقترحة في تفاصيل المرض.')),
      badgeLabel: isHealthy ? AppStrings.tr('سليم') : AppStrings.tr('فحص AI'),
      thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
      imageUrl: resolvedImageUrl.isNotEmpty ? resolvedImageUrl : null,
      predictedLabel: label,
      modelVersion: json['model_version']?.toString(),
      gatekeeperScore: json['gatekeeper_score'] != null
          ? _toDouble(json['gatekeeper_score'])
          : null,
      treatments: treatments,
      description: (disease['description'] ?? '').toString(),
      severityLabel: isHealthy ? AppStrings.tr('سليم') : AppStrings.tr('يتطلب متابعة'),
      incubationLabel: isHealthy ? '-' : AppStrings.tr('10 - 14 يوماً'),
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
      phone: (user['phone'] ?? AppStrings.tr('غير مضاف')).toString(),
      governorate: (firstFarm['governorate'] ?? AppStrings.tr('غير محدد')).toString(),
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
    final rawImages = _asMapList(json['images']);
    final resolvedGallery = <String>[];
    String? primaryUrl;
    for (final img in rawImages) {
      final resolved = _apiClient.resolveMediaUrl(img['image_url']?.toString());
      if (resolved.isNotEmpty) {
        resolvedGallery.add(resolved);
        if (img['is_primary'] == true || img['is_primary'] == 1) {
          primaryUrl ??= resolved;
        }
      }
    }
    primaryUrl ??= resolvedGallery.isNotEmpty ? resolvedGallery.first : null;
    if (primaryUrl != null &&
        resolvedGallery.isNotEmpty &&
        resolvedGallery.first != primaryUrl) {
      resolvedGallery
        ..remove(primaryUrl)
        ..insert(0, primaryUrl);
    }
    final resolvedFarmImage = _apiClient.resolveMediaUrl(
      farm['image_url']?.toString(),
    );
    return AdminProductItemModel(
      id: (json['product_id'] ?? '').toString(),
      code: 'PRD-${json['product_id'] ?? ''}',
      name: (json['product_name'] ?? '').toString(),
      category: (json['processing_method'] ?? AppStrings.tr('بن يمني')).toString(),
      shortDescription: (json['description'] ?? '').toString(),
      fullDescription: (json['description'] ?? '').toString(),
      farmerName: (farmer['full_name'] ?? AppStrings.tr('مزارع')).toString(),
      farmName: (farm['farm_name'] ?? AppStrings.tr('مزرعة')).toString(),
      farmLocation:
          '${farm['governorate'] ?? ''} - ${farm['district'] ?? ''}',
      farmArea: '-',
      farmCropType: (farm['crop_type'] ?? AppStrings.tr('بن')).toString(),
      addedDate: (json['created_at'] ?? '').toString(),
      publishedDate: (json['published_at'] ?? '-').toString(),
      priceLabel: '${priceVal.toStringAsFixed(2)} $curr',
      quantityLabel:
          '${json['available_quantity'] ?? 0} ${json['unit_of_measure'] ?? 'kg'}',
      viewsCount: 0,
      reviewStatus: statusRaw,
      isPublishedOnPlatform: statusRaw == 'approved',
      imageAsset: 'lib/assets/images/product_thumb_harazi.png',
      galleryAssets: const ['lib/assets/images/product_thumb_harazi.png'],
      farmImageAsset: 'lib/assets/images/farm_banner_1.png',
      imageUrl: primaryUrl,
      galleryUrls: resolvedGallery,
      farmImageUrl: resolvedFarmImage.isNotEmpty ? resolvedFarmImage : null,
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
      farmName: AppStrings.tr('مزرعة مرتبطة'),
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
      category: AppStrings.tr('فطري'),
      severity: AppStrings.tr('متوسط'),
      symptoms: (json['description'] ?? '').toString(),
      incubationPeriod: AppStrings.tr('10 - 14 يوماً'),
      linkedTreatmentsCount: treatments.length,
      thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
    );
  }

  AdminTreatmentModel _mapAdminTreatment(Map<String, dynamic> json) {
    final typeRaw = (json['treatment_type'] ?? 'organic').toString();
    final typeAr = switch (typeRaw) {
      'organic' || 'biological' => AppStrings.tr('عضوي / حيوي'),
      'chemical' => 'كيميائي مرخص',
      _ => AppStrings.tr('وقائي'),
    };
    return AdminTreatmentModel(
      id: (json['treatment_id'] ?? '').toString(),
      title: (json['treatment_name'] ?? '').toString(),
      targetDiseaseName: AppStrings.tr('أمراض أوراق البن'),
      type: typeAr,
      dosage: AppStrings.tr('حسب الإرشاد الزراعي'),
      applicationMethod: AppStrings.tr('رش ورقي / عناية حقلية'),
      safetyInterval: AppStrings.tr('7 أيام'),
      isApproved: true,
    );
  }

  AdminRuleModel _mapAdminRule(Map<String, dynamic> json) {
    final metric = (json['metric_type'] ?? 'soil_humidity').toString();
    final templateAr = (json['recommendation_template_ar'] ?? '').toString().trim();
    return AdminRuleModel(
      id: (json['rule_id'] ?? '').toString(),
      code: 'RULE-${json['rule_id'] ?? ''}',
      title: (json['rule_name'] ?? '').toString(),
      sensorCategory: metric == 'temperature'
          ? AppStrings.tr('المناخ والحرارة')
          : AppStrings.tr('الري والرطوبة'),
      parameterName: metric,
      minThreshold: _toDouble(json['min_threshold']),
      maxThreshold: _toDouble(json['max_threshold']),
      unit: metric == 'temperature' ? '°C' : '%',
      priority: 'متوسطة',
      recommendationText: templateAr.isNotEmpty
          ? templateAr
          : AppStrings.tr('مراقبة نطاق $metric بين الحد الأدنى والأعلى'),
      isActive: json['is_active'] != false,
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
    final farmer = _asMap(farm['farmer']);
    final disease = _asMap(json['disease']);
    final label = (json['predicted_label'] ?? '').toString();
    final isHealthy = label.toLowerCase() == 'healthy';
    final verification = (json['verification_status'] ?? 'pending').toString();
    final farmerName = (farmer['full_name'] ?? '').toString().trim();
    return AdminDiagnosisLogModel(
      id: (json['case_id'] ?? '').toString(),
      code: 'DX-${json['case_id'] ?? ''}',
      diseaseName: disease.isNotEmpty
          ? (disease['name_ar'] ?? label).toString()
          : (isHealthy ? AppStrings.tr('سليم') : label),
      scientificName: (disease['scientific_name'] ?? label).toString(),
      farmerName: farmerName.isNotEmpty
          ? farmerName
          : 'مزارع #${farm['farmer_id'] ?? '-'}',
      farmName: (farm['farm_name'] ?? AppStrings.tr('مزرعة')).toString(),
      governorate: (farm['governorate'] ?? '').toString(),
      confidencePercent: (_toDouble(json['confidence_score']) * 100).round(),
      statusType: isHealthy ? 'healthy' : 'confirmed',
      statusLabel: verification == 'verified'
          ? AppStrings.tr('موثق')
          : (verification == 'rejected' ? 'مرفوض' : 'بانتظار المراجعة'),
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
