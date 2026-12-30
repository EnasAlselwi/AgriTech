/// Database-driven IoT models matching Laravel's `/api/v1/sensor-types`,
/// `/api/v1/devices`, `/api/v1/sensors`, and `/api/v1/sensors/{id}/readings`
/// contracts. Never fabricates readings or converts YL-69 raw ADC to percentage.
library;

import '../core/localization/app_strings.dart';

class SensorTypeModel {
  const SensorTypeModel({
    required this.id,
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.defaultUnit,
    required this.measurementFields,
    this.descriptionAr = '',
    this.descriptionEn = '',
  });

  final int id;
  final String code;
  final String nameAr;
  final String nameEn;
  final String defaultUnit;
  final List<String> measurementFields;
  final String descriptionAr;
  final String descriptionEn;

  String localizedName(bool isArabic) =>
      isArabic ? nameAr : (nameEn.isNotEmpty ? nameEn : nameAr);

  String localizedDescription(bool isArabic) =>
      isArabic ? descriptionAr : (descriptionEn.isNotEmpty ? descriptionEn : descriptionAr);

  factory SensorTypeModel.fromJson(Map<String, dynamic> json) {
    final rawFields = json['measurement_fields'];
    final fields = rawFields is List
        ? rawFields.map((e) => e.toString()).toList()
        : const <String>[];
    return SensorTypeModel(
      id: (json['sensor_type_id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      nameEn: (json['name_en'] ?? '').toString(),
      defaultUnit: (json['default_unit'] ?? '').toString(),
      measurementFields: fields,
      descriptionAr: (json['description_ar'] ?? '').toString(),
      descriptionEn: (json['description_en'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'sensor_type_id': id,
    'code': code,
    'name_ar': nameAr,
    'name_en': nameEn,
    'default_unit': defaultUnit,
    'measurement_fields': measurementFields,
    'description_ar': descriptionAr,
    'description_en': descriptionEn,
  };
}

class Esp32DeviceModel {
  const Esp32DeviceModel({
    required this.id,
    this.farmerId,
    required this.deviceCode,
    this.deviceName = '',
    this.status = 'active',
    this.effectiveConnectionState = 'not_connected',
    this.lastSeenAt,
    this.firmwareVersion,
    this.sensorCount = 0,
    this.activeKeysCount = 0,
  });

  final int id;
  final int? farmerId;
  final String deviceCode;
  final String deviceName;
  final String status; // active | inactive | maintenance | retired
  final String effectiveConnectionState; // connected | disconnected | not_connected
  final DateTime? lastSeenAt;
  final String? firmwareVersion;
  final int sensorCount;
  final int activeKeysCount;

  bool get isConnected => effectiveConnectionState == 'connected';
  bool get isNotConnected => effectiveConnectionState == 'not_connected';

  String displayName(bool isArabic) =>
      deviceName.trim().isNotEmpty ? deviceName.trim() : deviceCode;

  String localizedConnectionState(bool isArabic) {
    return switch (effectiveConnectionState) {
      'connected' => isArabic ? 'متصل' : 'Connected',
      'disconnected' => isArabic ? 'غير متصل (منقطع)' : 'Disconnected',
      _ => isArabic ? 'لم يتصل بعد' : 'Not Connected Yet',
    };
  }

  factory Esp32DeviceModel.fromJson(Map<String, dynamic> json) {
    final sensorsRaw = json['sensors'];
    final inferredSensorCount = sensorsRaw is List ? sensorsRaw.length : 0;
    return Esp32DeviceModel(
      id: (json['device_id'] as num?)?.toInt() ?? 0,
      farmerId: (json['farmer_id'] as num?)?.toInt(),
      deviceCode: (json['device_code'] ?? '').toString(),
      deviceName: (json['device_name'] ?? '').toString(),
      status: (json['status'] ?? 'active').toString(),
      effectiveConnectionState:
          (json['effective_connection_state'] ??
                  json['connection_state'] ??
                  'not_connected')
              .toString(),
      lastSeenAt: _parseDate(json['last_seen_at']),
      firmwareVersion: json['firmware_version']?.toString(),
      sensorCount: (json['sensors_count'] as num?)?.toInt() ??
          (json['sensor_count'] as num?)?.toInt() ??
          inferredSensorCount,
      activeKeysCount: (json['active_keys_count'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'device_id': id,
    'farmer_id': farmerId,
    'device_code': deviceCode,
    'device_name': deviceName,
    'status': status,
    'effective_connection_state': effectiveConnectionState,
    'last_seen_at': lastSeenAt?.toUtc().toIso8601String(),
    'firmware_version': firmwareVersion,
    'sensors_count': sensorCount,
    'active_keys_count': activeKeysCount,
  };
}

class Esp32DeviceStatusModel {
  const Esp32DeviceStatusModel({
    required this.deviceId,
    required this.deviceCode,
    required this.deviceName,
    required this.status,
    required this.effectiveConnectionState,
    this.lastSeenAt,
    this.firmwareVersion,
    required this.hasActiveKey,
    this.hasConfirmedKey = false,
    this.hasPendingKey = false,
    required this.sensorCount,
    required this.connectedSensorCount,
    this.readingsCount = 0,
    this.lastReadingAt,
    this.serverTime,
  });

  final int deviceId;
  final String deviceCode;
  final String deviceName;
  final String status;
  final String effectiveConnectionState;
  final DateTime? lastSeenAt;
  final String? firmwareVersion;
  final bool hasActiveKey;
  final bool hasConfirmedKey;
  final bool hasPendingKey;
  final int sensorCount;
  final int connectedSensorCount;
  final int readingsCount;
  final DateTime? lastReadingAt;
  final DateTime? serverTime;

  factory Esp32DeviceStatusModel.fromJson(Map<String, dynamic> json) {
    final lastSeen = _parseDate(json['last_seen_at']);
    final hasActive = json['has_active_key'] == true;
    return Esp32DeviceStatusModel(
      deviceId: (json['device_id'] as num?)?.toInt() ?? 0,
      deviceCode: (json['device_code'] ?? '').toString(),
      deviceName: (json['device_name'] ?? '').toString(),
      status: (json['status'] ?? 'active').toString(),
      effectiveConnectionState:
          (json['effective_connection_state'] ?? 'not_connected').toString(),
      lastSeenAt: lastSeen,
      firmwareVersion: json['firmware_version']?.toString(),
      hasActiveKey: hasActive,
      hasConfirmedKey: json['has_confirmed_key'] is bool
          ? json['has_confirmed_key'] as bool
          : (hasActive && lastSeen != null),
      hasPendingKey: json['has_pending_key'] is bool
          ? json['has_pending_key'] as bool
          : (hasActive && lastSeen == null),
      sensorCount: (json['sensor_count'] as num?)?.toInt() ?? 0,
      connectedSensorCount: (json['connected_sensor_count'] as num?)?.toInt() ?? 0,
      readingsCount: (json['readings_count'] as num?)?.toInt() ?? 0,
      lastReadingAt: _parseDate(json['last_reading_at']),
      serverTime: _parseDate(json['server_time']),
    );
  }
}

class SensorReadingModel {
  const SensorReadingModel({
    required this.id,
    required this.sensorId,
    this.temperatureC,
    this.airHumidityPercent,
    this.soilMoistureRawAdc,
    this.legacySoilHumidity,
    required this.readingTimestamp,
    this.clientEventId,
    this.syncStatus = 'synced',
  });

  final int id;
  final int sensorId;
  final double? temperatureC;
  final double? airHumidityPercent;
  /// Raw 12-bit ESP32 ADC integer (0–4095) from YL-69. Never converted to %.
  final int? soilMoistureRawAdc;
  final double? legacySoilHumidity;
  final DateTime readingTimestamp;
  final String? clientEventId;
  final String syncStatus;

  String formattedSummary(bool isArabic) {
    final parts = <String>[];
    if (temperatureC != null) {
      parts.add('${temperatureC!.toStringAsFixed(1)} °C');
    }
    if (airHumidityPercent != null) {
      parts.add('${airHumidityPercent!.toStringAsFixed(1)} %');
    }
    if (soilMoistureRawAdc != null) {
      parts.add(
        isArabic
            ? AppStrings.tr('$soilMoistureRawAdc ADC خام')
            : '$soilMoistureRawAdc raw ADC',
      );
    } else if (legacySoilHumidity != null) {
      parts.add('${legacySoilHumidity!.toStringAsFixed(1)} (legacy)');
    }
    return parts.isEmpty ? '—' : parts.join(' • ');
  }

  factory SensorReadingModel.fromJson(Map<String, dynamic> json) {
    final rawTemp = json['temperature_c'] ?? json['temperature'];
    final rawAir = json['air_humidity_percent'] ?? json['air_humidity'];
    final rawAdc = json['soil_moisture_raw_adc'];
    final rawLegacySoil = json['soil_humidity'];
    return SensorReadingModel(
      id: (json['reading_id'] as num?)?.toInt() ?? 0,
      sensorId: (json['sensor_id'] as num?)?.toInt() ?? 0,
      temperatureC: rawTemp is num
          ? rawTemp.toDouble()
          : double.tryParse(rawTemp?.toString() ?? ''),
      airHumidityPercent: rawAir is num
          ? rawAir.toDouble()
          : double.tryParse(rawAir?.toString() ?? ''),
      soilMoistureRawAdc: rawAdc is num
          ? rawAdc.toInt()
          : int.tryParse(rawAdc?.toString() ?? ''),
      legacySoilHumidity: rawLegacySoil is num
          ? rawLegacySoil.toDouble()
          : double.tryParse(rawLegacySoil?.toString() ?? ''),
      readingTimestamp:
          _parseDate(json['reading_timestamp']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      clientEventId: json['client_event_id']?.toString(),
      syncStatus: (json['sync_status'] ?? 'synced').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'reading_id': id,
    'sensor_id': sensorId,
    'temperature_c': temperatureC,
    'air_humidity_percent': airHumidityPercent,
    'soil_moisture_raw_adc': soilMoistureRawAdc,
    'soil_humidity': legacySoilHumidity,
    'reading_timestamp': readingTimestamp.toUtc().toIso8601String(),
    'client_event_id': clientEventId,
    'sync_status': syncStatus,
  };
}

class IoTSensorModel {
  const IoTSensorModel({
    required this.id,
    required this.fieldId,
    this.fieldName = '',
    this.farmId,
    this.farmName = '',
    required this.deviceId,
    this.deviceCode = '',
    this.deviceName = '',
    required this.serialNumber,
    required this.sensorType,
    this.description = '',
    required this.unitOfMeasure,
    this.status = 'active',
    this.effectiveConnectionState = 'not_connected',
    this.lastSeenAt,
    this.installationDate,
    this.latestReading,
  });

  final int id;
  final int fieldId;
  final String fieldName;
  final int? farmId;
  final String farmName;
  final int deviceId;
  final String deviceCode;
  final String deviceName;
  final String serialNumber;
  final String sensorType; // e.g., DHT22, YL-69
  final String description;
  final String unitOfMeasure;
  final String status; // active | inactive | maintenance | error
  final String effectiveConnectionState; // connected | disconnected | not_connected
  final DateTime? lastSeenAt;
  final String? installationDate;
  final SensorReadingModel? latestReading;

  bool get isConnected => effectiveConnectionState == 'connected';
  bool get isYl69 => sensorType.toUpperCase().replaceAll('-', '') == 'YL69';
  bool get isDht22 => sensorType.toUpperCase().contains('DHT22');

  String displayName(bool isArabic) {
    if (description.trim().isNotEmpty) return description.trim();
    if (isDht22) {
      return isArabic ? 'حساس الحرارة والرطوبة (DHT22)' : 'DHT22 Temp & Humidity';
    }
    if (isYl69) {
      return isArabic ? 'حساس رطوبة التربة الخام (YL-69)' : 'YL-69 Raw Soil ADC';
    }
    return '$sensorType ($serialNumber)';
  }

  String localizedConnectionState(bool isArabic) {
    return switch (effectiveConnectionState) {
      'connected' => isArabic ? 'متصل' : 'Connected',
      'disconnected' => isArabic ? 'منقطع الاتصال' : 'Disconnected',
      _ => isArabic ? 'غير متصل بعد' : 'Not Connected Yet',
    };
  }

  String localizedStatus(bool isArabic) {
    return switch (status) {
      'active' => isArabic ? 'نشط' : 'Active',
      'inactive' => isArabic ? 'غير نشط' : 'Inactive',
      'maintenance' => isArabic ? 'قيد الصيانة' : 'Maintenance',
      'error' => isArabic ? 'خطأ' : 'Error',
      _ => status,
    };
  }

  factory IoTSensorModel.fromJson(Map<String, dynamic> json) {
    final fieldMap = json['field'] is Map
        ? Map<String, dynamic>.from(json['field'] as Map)
        : const <String, dynamic>{};
    final farmMap = fieldMap['farm'] is Map
        ? Map<String, dynamic>.from(fieldMap['farm'] as Map)
        : const <String, dynamic>{};
    final deviceMap = json['device'] is Map
        ? Map<String, dynamic>.from(json['device'] as Map)
        : const <String, dynamic>{};
    final latestRaw = json['latest_reading'];
    final latest = latestRaw is Map
        ? SensorReadingModel.fromJson(Map<String, dynamic>.from(latestRaw))
        : null;

    return IoTSensorModel(
      id: (json['sensor_id'] as num?)?.toInt() ?? 0,
      fieldId: (json['field_id'] as num?)?.toInt() ??
          (fieldMap['field_id'] as num?)?.toInt() ??
          0,
      fieldName: (json['field_name'] ?? fieldMap['field_name'] ?? '').toString(),
      farmId: (json['farm_id'] as num?)?.toInt() ??
          (fieldMap['farm_id'] as num?)?.toInt() ??
          (farmMap['farm_id'] as num?)?.toInt(),
      farmName: (json['farm_name'] ?? farmMap['farm_name'] ?? '').toString(),
      deviceId: (json['device_id'] as num?)?.toInt() ??
          (deviceMap['device_id'] as num?)?.toInt() ??
          0,
      deviceCode: (json['device_code'] ?? deviceMap['device_code'] ?? '').toString(),
      deviceName: (deviceMap['device_name'] ?? '').toString(),
      serialNumber: (json['serial_number'] ?? '').toString(),
      sensorType: (json['sensor_type'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      unitOfMeasure: (json['unit_of_measure'] ?? '').toString(),
      status: (json['status'] ?? 'active').toString(),
      effectiveConnectionState:
          (json['effective_connection_state'] ??
                  json['connection_state'] ??
                  'not_connected')
              .toString(),
      lastSeenAt: _parseDate(json['last_seen_at']),
      installationDate: json['installation_date']?.toString(),
      latestReading: latest,
    );
  }

  Map<String, dynamic> toJson() => {
    'sensor_id': id,
    'field_id': fieldId,
    'field_name': fieldName,
    'farm_id': farmId,
    'farm_name': farmName,
    'device_id': deviceId,
    'device_code': deviceCode,
    'device': {'device_id': deviceId, 'device_code': deviceCode, 'device_name': deviceName},
    'serial_number': serialNumber,
    'sensor_type': sensorType,
    'description': description,
    'unit_of_measure': unitOfMeasure,
    'status': status,
    'effective_connection_state': effectiveConnectionState,
    'last_seen_at': lastSeenAt?.toUtc().toIso8601String(),
    'installation_date': installationDate,
    'latest_reading': latestReading?.toJson(),
  };
}

class PaginatedReadingsResult {
  const PaginatedReadingsResult({
    required this.readings,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    this.isFromCache = false,
    this.cachedAtUtc,
  });

  final List<SensorReadingModel> readings;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool isFromCache;
  final DateTime? cachedAtUtc;
}

class CachedIoTLoadResult<T> {
  const CachedIoTLoadResult({
    required this.data,
    required this.isFromCache,
    this.cachedAtUtc,
  });

  final T data;
  final bool isFromCache;
  final DateTime? cachedAtUtc;
}

DateTime? _parseDate(dynamic raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}
