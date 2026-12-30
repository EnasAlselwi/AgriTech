import '../../core/errors/api_exception.dart';
import '../../models/iot_models.dart';
import '../database/app_database.dart';
import '../network/api_client.dart';
import '../../core/localization/app_strings.dart';

/// Repository for real database-driven IoT sensor registry, ESP32 controller
/// management, and historical sensor readings with offline SQLite caching.
///
/// Architecture:
///   Flutter UI -> IoTRepository -> ApiClient -> Laravel REST API -> SQLite DB
///   Offline fallback -> AppDatabase (`cached_entities`), clearly marked as cached.
class IoTRepository {
  IoTRepository({
    required ApiClient apiClient,
    AppDatabase? database,
  }) : _apiClient = apiClient,
       _db = database ?? AppDatabase.instance;

  final ApiClient _apiClient;
  final AppDatabase _db;

  static const String _typeSensorTypes = 'iot_sensor_types';
  static const String _typeDevices = 'iot_devices';
  static const String _typeSensors = 'iot_sensors';
  static const String _typeReadings = 'iot_sensor_readings';

  // ===========================================================================
  // Sensor Types Reference Data
  // ===========================================================================

  Future<CachedIoTLoadResult<List<SensorTypeModel>>> fetchSensorTypes() async {
    try {
      final res = await _apiClient.get(
        '/sensor-types',
        requiresAuth: false,
        skipUnauthorizedCallback: true,
      );
      final items = _asMapList(res['data'])
          .map(SensorTypeModel.fromJson)
          .toList(growable: false);
      await _db.saveCachedEntity(
        entityType: _typeSensorTypes,
        entityId: 'all',
        payload: {'items': items.map((e) => e.toJson()).toList()},
      );
      return CachedIoTLoadResult(
        data: items,
        isFromCache: false,
        cachedAtUtc: DateTime.now().toUtc(),
      );
    } on ApiException {
      final cached = await _db.readCachedEntity(
        entityType: _typeSensorTypes,
        entityId: 'all',
      );
      if (cached != null) {
        final items = _asMapList(cached.payload['items'])
            .map(SensorTypeModel.fromJson)
            .toList(growable: false);
        return CachedIoTLoadResult(
          data: items,
          isFromCache: true,
          cachedAtUtc: DateTime.tryParse(cached.updatedAtUtc),
        );
      }
      rethrow;
    }
  }

  // ===========================================================================
  // ESP32 Controllers
  // ===========================================================================

  Future<CachedIoTLoadResult<List<Esp32DeviceModel>>> fetchDevices() async {
    try {
      final res = await _apiClient.get('/devices');
      final items = _asMapList(res['data'])
          .map(Esp32DeviceModel.fromJson)
          .toList(growable: false);
      await _db.saveCachedEntity(
        entityType: _typeDevices,
        entityId: 'owned',
        payload: {'items': items.map((e) => e.toJson()).toList()},
      );
      return CachedIoTLoadResult(
        data: items,
        isFromCache: false,
        cachedAtUtc: DateTime.now().toUtc(),
      );
    } on ApiException {
      final cached = await _db.readCachedEntity(
        entityType: _typeDevices,
        entityId: 'owned',
      );
      if (cached != null) {
        final items = _asMapList(cached.payload['items'])
            .map(Esp32DeviceModel.fromJson)
            .toList(growable: false);
        return CachedIoTLoadResult(
          data: items,
          isFromCache: true,
          cachedAtUtc: DateTime.tryParse(cached.updatedAtUtc),
        );
      }
      rethrow;
    }
  }

  Future<Esp32DeviceModel> registerDevice({
    String? deviceCode,
    String? deviceName,
    String? firmwareVersion,
  }) async {
    final trimmedCode = deviceCode?.trim() ?? '';
    final res = await _apiClient.post(
      '/devices',
      data: {
        if (trimmedCode.isNotEmpty) 'device_code': trimmedCode,
        if (deviceName != null && deviceName.trim().isNotEmpty)
          'device_name': deviceName.trim(),
        if (firmwareVersion != null && firmwareVersion.trim().isNotEmpty)
          'firmware_version': firmwareVersion.trim(),
      },
    );
    return Esp32DeviceModel.fromJson(_asMap(res['data']));
  }

  Future<Esp32DeviceStatusModel> fetchDeviceStatus(int deviceId) async {
    final res = await _apiClient.get('/devices/$deviceId/status');
    return Esp32DeviceStatusModel.fromJson(_asMap(res['data']));
  }

  Future<bool> checkBackendReachable() async {
    try {
      await _apiClient.get(
        '/sensor-types',
        requiresAuth: false,
        skipUnauthorizedCallback: true,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  // ===========================================================================
  // Sensors & Field Assignment
  // ===========================================================================

  Future<CachedIoTLoadResult<List<IoTSensorModel>>> fetchSensors({
    int? farmId,
    int? fieldId,
  }) async {
    final cacheId = fieldId != null
        ? 'field_$fieldId'
        : (farmId != null ? 'farm_$farmId' : 'all');
    try {
      final String path;
      if (fieldId != null) {
        path = '/fields/$fieldId/sensors';
      } else if (farmId != null) {
        path = '/sensors?farm_id=$farmId';
      } else {
        path = '/sensors';
      }
      final res = await _apiClient.get(path);
      final items = _asMapList(res['data'])
          .map(IoTSensorModel.fromJson)
          .toList(growable: false);
      await _db.saveCachedEntity(
        entityType: _typeSensors,
        entityId: cacheId,
        payload: {'items': items.map((e) => e.toJson()).toList()},
      );
      return CachedIoTLoadResult(
        data: items,
        isFromCache: false,
        cachedAtUtc: DateTime.now().toUtc(),
      );
    } on ApiException {
      final cached = await _db.readCachedEntity(
        entityType: _typeSensors,
        entityId: cacheId,
      );
      if (cached != null) {
        final items = _asMapList(cached.payload['items'])
            .map(IoTSensorModel.fromJson)
            .toList(growable: false);
        return CachedIoTLoadResult(
          data: items,
          isFromCache: true,
          cachedAtUtc: DateTime.tryParse(cached.updatedAtUtc),
        );
      }
      rethrow;
    }
  }

  Future<IoTSensorModel> registerSensor({
    required int fieldId,
    required int deviceId,
    String? serialNumber,
    required String sensorType,
    required String unitOfMeasure,
    String? description,
    String status = 'active',
  }) async {
    final trimmedSerial = serialNumber?.trim() ?? '';
    final res = await _apiClient.post(
      '/fields/$fieldId/sensors',
      data: {
        'device_id': deviceId,
        if (trimmedSerial.isNotEmpty) 'serial_number': trimmedSerial,
        'sensor_type': sensorType.trim(),
        'unit_of_measure': unitOfMeasure.trim(),
        'status': status,
        if (description != null && description.trim().isNotEmpty)
          'description': description.trim(),
      },
    );
    return IoTSensorModel.fromJson(_asMap(res['data']));
  }

  Future<IoTSensorModel> updateSensor({
    required int sensorId,
    int? fieldId,
    int? deviceId,
    String? description,
    String? status,
  }) async {
    final res = await _apiClient.patch(
      '/sensors/$sensorId',
      data: {
        if (fieldId != null) 'field_id': fieldId,
        if (deviceId != null) 'device_id': deviceId,
        if (description != null) 'description': description.trim(),
        if (status != null) 'status': status,
      },
    );
    return IoTSensorModel.fromJson(_asMap(res['data']));
  }

  Future<CachedIoTLoadResult<IoTSensorModel>> fetchSensorDetails(
    int sensorId,
  ) async {
    try {
      final res = await _apiClient.get('/sensors/$sensorId');
      final sensor = IoTSensorModel.fromJson(_asMap(res['data']));
      await _db.saveCachedEntity(
        entityType: _typeSensors,
        entityId: 'detail_$sensorId',
        payload: sensor.toJson(),
      );
      return CachedIoTLoadResult(
        data: sensor,
        isFromCache: false,
        cachedAtUtc: DateTime.now().toUtc(),
      );
    } on ApiException {
      final cached = await _db.readCachedEntity(
        entityType: _typeSensors,
        entityId: 'detail_$sensorId',
      );
      if (cached != null) {
        return CachedIoTLoadResult(
          data: IoTSensorModel.fromJson(cached.payload),
          isFromCache: true,
          cachedAtUtc: DateTime.tryParse(cached.updatedAtUtc),
        );
      }
      rethrow;
    }
  }

  // ===========================================================================
  // Historical & Latest Readings (Real Server Data + Timestamp-Guarded Cache)
  // ===========================================================================

  Future<PaginatedReadingsResult> fetchReadingHistory(
    int sensorId, {
    int page = 1,
    int perPage = 30,
    DateTime? from,
    DateTime? to,
  }) async {
    final query = <String>[
      'page=$page',
      'per_page=$perPage',
      if (from != null) 'from=${Uri.encodeQueryComponent(from.toUtc().toIso8601String())}',
      if (to != null) 'to=${Uri.encodeQueryComponent(to.toUtc().toIso8601String())}',
    ].join('&');
    final cacheId = 'sensor_${sensorId}_p$page';

    try {
      final res = await _apiClient.get('/sensors/$sensorId/readings?$query');
      final readings = _asMapList(res['data'])
          .map(SensorReadingModel.fromJson)
          .toList(growable: false);
      final meta = _asMap(res['meta']);
      final newestServerTs = readings.isNotEmpty
          ? readings.first.readingTimestamp.toUtc()
          : DateTime.now().toUtc();

      if (from == null && to == null && page == 1) {
        await _db.saveCachedEntity(
          entityType: _typeReadings,
          entityId: cacheId,
          payload: {
            'readings': readings.map((e) => e.toJson()).toList(),
            'meta': meta,
          },
          serverTimestampUtc: newestServerTs,
        );
      }

      return PaginatedReadingsResult(
        readings: readings,
        currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
        lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
        total: (meta['total'] as num?)?.toInt() ?? readings.length,
        isFromCache: false,
        cachedAtUtc: DateTime.now().toUtc(),
      );
    } on ApiException {
      if (from == null && to == null) {
        final cached = await _db.readCachedEntity(
          entityType: _typeReadings,
          entityId: cacheId,
        );
        if (cached != null) {
          final readings = _asMapList(cached.payload['readings'])
              .map(SensorReadingModel.fromJson)
              .toList(growable: false);
          final meta = _asMap(cached.payload['meta']);
          return PaginatedReadingsResult(
            readings: readings,
            currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
            lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
            total: (meta['total'] as num?)?.toInt() ?? readings.length,
            isFromCache: true,
            cachedAtUtc: DateTime.tryParse(cached.updatedAtUtc),
          );
        }
      }
      rethrow;
    }
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const {};
  }

  /// Provisions a board-level `X-Device-Key` owned by the farmer.
  /// Defaults to `revokePrevious = false` so existing active keys stay usable
  /// until the ESP32 successfully authenticates with the new key over Wi-Fi.
  Future<String> provisionDeviceKey({
    required int deviceId,
    bool revokePrevious = false,
  }) async {
    final res = await _apiClient.post(
      '/devices/$deviceId/provision-key',
      requiresAuth: true,
      data: {'revoke_previous': revokePrevious},
    );
    final data = _asMap(res['data']);
    final key = (data['plain_key'] ?? '').toString().trim();
    if (key.isEmpty) {
      throw ApiException(
        type: ApiErrorType.unknown,
        userMessageAr: AppStrings.tr('تعذر إصدار مفتاح الجهاز من الخادم.'),
      );
    }
    return key;
  }

  List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return const [];
  }
}
