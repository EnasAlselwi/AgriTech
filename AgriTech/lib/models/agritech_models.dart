import '../core/localization/app_strings.dart';

// Data models for the AgriTech mobile application.
// Currently populated with clearly identified temporary mock data to
// demonstrate the 15 approved Google Stitch interfaces, ready for future
// Firebase / local database / sensor integration.
//
// NOTE ON ADMINISTRATOR INTERFACES:
// Administrator management interfaces (managing plant diseases, treatments,
// agricultural rules, and recommendations) are not part of the current 15
// approved Stitch screens and are reserved for a future approved design phase.

class FarmSensorSummaryModel {
  const FarmSensorSummaryModel({
    required this.name,
    required this.type, // 'soil', 'temp', 'humidity', 'valve', 'sensor'
    required this.statusLabel,
    this.isConnected = true,
    this.sensorId,
    this.fieldId = '',
    this.fieldName = '',
    this.serialNumber = '',
    this.sensorType = '',
    this.latestReadingText = '',
  });

  final String name;
  final String type;
  final String statusLabel;
  final bool isConnected;
  final int? sensorId;
  final String fieldId;
  final String fieldName;
  final String serialNumber;
  final String sensorType;
  final String latestReadingText;
}

class FieldModel {
  FieldModel({
    required this.id,
    required this.farmId,
    required this.name,
    this.areaValue,
    this.areaUnit = 'hectare',
    this.cropType = '',
    this.notes = '',
  });

  final String id;
  final String farmId;
  String name;
  double? areaValue;
  String areaUnit; // 'hectare' | 'm2' | 'acre'
  String cropType;
  String notes;

  double get areaInHectares {
    final val = areaValue ?? 0.0;
    if (val <= 0) return 0.0;
    return switch (areaUnit) {
      'm2' => val / 10000.0,
      'acre' => val * 0.404686,
      _ => val,
    };
  }

  String get areaUnitLabelAr {
    return switch (areaUnit) {
      'm2' => 'م²',
      'acre' => 'فدان',
      _ => AppStrings.tr('هكتار'),
    };
  }

  String get areaDisplayLabel {
    final val = areaValue;
    if (val == null || val <= 0) return AppStrings.tr('غير محددة');
    final formatted = val == val.truncateToDouble()
        ? val.toInt().toString()
        : val.toStringAsFixed(1);
    return '$formatted $areaUnitLabelAr';
  }
}

class FarmModel {
  FarmModel({
    required this.id,
    required this.name,
    required this.location,
    required this.regionSubtitle,
    required this.areaHectares,
    required this.cropType,
    required this.featureBadge,
    required this.connectedSensors,
    required this.bannerAsset,
    this.imageUrl,
    this.isActive = true,
    this.notes = '',
    this.registeredSensors = const [],
    List<FieldModel>? fields,
  }) : fields = fields ?? [];

  final String id;
  String name;
  String location;
  String regionSubtitle;
  double areaHectares;
  String cropType;
  String featureBadge;
  int connectedSensors;
  final String bannerAsset;
  String? imageUrl;
  bool isActive;
  String notes;
  List<FarmSensorSummaryModel> registeredSensors;
  List<FieldModel> fields;

  void recalculateAreaFromFields() {
    if (fields.isEmpty) return;
    areaHectares = fields.fold<double>(
      0.0,
      (sum, f) => sum + f.areaInHectares,
    );
  }
}

class ProductReservationModel {
  const ProductReservationModel({
    required this.buyerName,
    required this.quantityLabel,
    required this.status,
    required this.isConfirmed,
    this.orderDetailId,
    this.productId,
    this.rawStatus = 'pending',
  });

  final String buyerName;
  final String quantityLabel;
  final String status;
  final bool isConfirmed;
  final String? orderDetailId;
  final String? productId;
  final String rawStatus;
}

class ProductModel {
  ProductModel({
    required this.id,
    required this.name,
    required this.category,
    required this.originBadge,
    required this.description,
    required this.quantity,
    required this.unit,
    required this.price,
    required this.currency,
    required this.farmName,
    required this.location,
    required this.addedDate,
    required this.status, // AppStrings.tr('منشور'), AppStrings.tr('بانتظار المراجعة'), AppStrings.tr('مسودة')
    this.imageAsset,
    this.galleryAssets = const [],
    this.imageUrl,
    this.galleryUrls = const [],
    this.reservations = const [],
  });

  final String id;
  String name;
  String category;
  String originBadge;
  String description;
  double quantity;
  String unit;
  double price;
  String currency;
  String farmName;
  String location;
  final String addedDate;
  String status;
  String? imageAsset;
  List<String> galleryAssets;
  String? imageUrl;
  List<String> galleryUrls;
  List<ProductReservationModel> reservations;

  List<String> get allImages {
    final result = <String>[];
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      result.add(imageUrl!);
    }
    for (final url in galleryUrls) {
      if (url.isNotEmpty && !result.contains(url)) {
        result.add(url);
      }
    }
    if (result.isNotEmpty) return result;
    if (imageAsset != null && imageAsset!.isNotEmpty) {
      result.add(imageAsset!);
    }
    for (final img in galleryAssets) {
      if (!result.contains(img)) {
        result.add(img);
      }
    }
    return result;
  }
}

class SensorChartPointModel {
  const SensorChartPointModel({
    required this.label,
    required this.timestamp,
    required this.value,
  });

  final String label;
  final String timestamp;
  final double value;
}

class DiagnosisRecordModel {
  const DiagnosisRecordModel({
    required this.id,
    required this.diseaseName,
    required this.scientificName,
    required this.statusLabel,
    required this.statusType, // 'confirmed', 'followup', 'healthy'
    required this.farmName,
    required this.timestamp,
    required this.confidencePercent,
    required this.actionSummary,
    required this.badgeLabel,
    required this.thumbnailAsset,
    required this.description,
    required this.severityLabel,
    required this.incubationLabel,
    this.imageUrl,
    this.localImagePath,
    this.diseaseId,
    this.predictedLabel,
    this.modelVersion,
    this.gatekeeperScore,
    this.treatments = const [],
    this.isSynced = true,
    this.syncErrorType,
    this.syncErrorMessage,
  });

  final String id;
  final String diseaseName;
  final String scientificName;
  final String statusLabel;
  final String statusType;
  final String farmName;
  final String timestamp;
  final int confidencePercent;
  final String actionSummary;
  final String badgeLabel;
  final String thumbnailAsset;
  final String description;
  final String severityLabel;
  final String incubationLabel;
  final String? imageUrl;
  final String? localImagePath;
  final String? diseaseId;
  final String? predictedLabel;
  final String? modelVersion;
  final double? gatekeeperScore;
  final List<DiagnosisTreatmentModel> treatments;
  final bool isSynced;
  final String? syncErrorType;
  final String? syncErrorMessage;
}

class DiagnosisTreatmentModel {
  const DiagnosisTreatmentModel({
    required this.id,
    required this.name,
    required this.type,
  });

  final String id;
  final String name;
  final String type;

  String get typeLabelAr {
    return switch (type) {
      'organic' => 'عضوي',
      'biological' => 'حيوي',
      'preventive' => 'وقائي',
      'cultural' => 'خدمة حقلية',
      'chemical' => 'كيميائي مرخص',
      _ => type,
    };
  }
}

class RecommendationModel {
  RecommendationModel({
    required this.id,
    required this.title,
    required this.sectorAndTime,
    required this.priority, // AppStrings.tr('عاجلة'), AppStrings.tr('متوسطة'), AppStrings.tr('منخفضة')
    required this.metricTitle,
    required this.metricValue,
    required this.metricTarget,
    this.diagnosisText = '',
    required this.actionText,
    required this.actionButtonLabel,
    required this.categoryType, // 'water', 'fertilizer', 'air'
    this.isCompleted = false,
    this.farmId = '',
    this.sensorSerial = '',
    this.conditionLabel = '',
    this.fieldName = '',
    this.readingTimestamp = '',
    this.sourceLabel = '',
    this.validationStatus = '',
    this.ruleCode = '',
  });

  final String id;
  final String title;
  final String sectorAndTime;
  final String priority;
  final String metricTitle;
  final String metricValue;
  final String metricTarget;
  final String diagnosisText;
  final String actionText;
  final String actionButtonLabel;
  final String categoryType;
  bool isCompleted;
  final String farmId;
  final String sensorSerial;
  final String conditionLabel;
  final String fieldName;
  final String readingTimestamp;
  final String sourceLabel;
  final String validationStatus;
  final String ruleCode;
}

class SensorReadingLogEntry {
  const SensorReadingLogEntry({
    required this.value,
    required this.unit,
    required this.timeText,
    required this.statusLabel,
    required this.isWarning,
  });

  final String value;
  final String unit;
  final String timeText;
  final String statusLabel;
  final bool isWarning;
}

/// Result of evaluating a sensor reading against its configured agricultural
/// thresholds (temporary mock agricultural rules for Coffea arabica).
class SensorRuleEvaluation {
  const SensorRuleEvaluation({
    required this.state, // 'normal', 'low', 'high', 'disconnected'
    required this.badgeText,
    required this.directionLabel,
    required this.recommendationTitle,
    required this.diagnosisText,
    required this.recommendedAction,
    required this.chartFooterStatus,
  });

  final String state;
  final String badgeText;
  final String directionLabel;
  final String recommendationTitle;
  final String diagnosisText;
  final String recommendedAction;
  final String chartFooterStatus;

  bool get isOutOfRange => state == 'low' || state == 'high';
  bool get isNormal => state == 'normal';
  bool get isDisconnected => state == 'disconnected';
}

class SensorItemModel {
  SensorItemModel({
    required this.id,
    required this.name,
    required this.shortName,
    required this.measurementType,
    required this.currentValue,
    required this.unit,
    required this.idealRangeText,
    required this.statusText,
    required this.isOnline,
    required this.farmName,
    required this.farmRegion,
    required this.lastUpdated,
    required this.protocol,
    required this.updateInterval,
    required this.iconType, // 'temp', 'humidity', 'soil', 'valve'
    required this.minThreshold,
    required this.maxThreshold,
    required this.optimalRangeLabel,
    required this.recentReadings,
    this.farmId = '',
    this.sensorId,
    this.hasConfiguredRule = true,
  });

  final String id;
  final String name;
  final String shortName;
  final String measurementType;
  String currentValue;
  final String unit;
  final String idealRangeText;
  final String statusText;
  final bool isOnline;
  final String farmName;
  final String farmRegion;
  final String lastUpdated;
  final String protocol;
  final String updateInterval;
  final String iconType;
  final double minThreshold;
  final double maxThreshold;
  final String optimalRangeLabel;
  final List<SensorReadingLogEntry> recentReadings;
  final String farmId;
  final int? sensorId;
  final bool hasConfiguredRule;

  /// Evaluates [currentValue] against [minThreshold] and [maxThreshold] when a
  /// server-configured agricultural rule is active. Never invents thresholds.
  SensorRuleEvaluation evaluateReading() {
    if (!isOnline) {
      return SensorRuleEvaluation(
        state: 'disconnected',
        badgeText: AppStrings.tr('انقطاع الاتصال - القراءة خارج النطاق التشغيلي'),
        directionLabel: AppStrings.tr('انقطاع إشارة الحساس'),
        recommendationTitle: AppStrings.tr('تنبيه تشغيلي عاجل — انقطاع الاتصال'),
        diagnosisText:
            AppStrings.tr('الحساس غير متصل بالشبكة حالياً ولا تصل قراءات لحظية.'),
        recommendedAction:
            AppStrings.tr('فحص مزود الطاقة لبطارية الحساس أو وحدة ESP32 والاتصال بالشبكة.'),
        chartFooterStatus: AppStrings.tr('انقطاع إشارة الحساس'),
      );
    }

    if (!hasConfiguredRule) {
      return SensorRuleEvaluation(
        state: 'normal',
        badgeText: AppStrings.tr('لا توجد قاعدة زراعية نشطة'),
        directionLabel: AppStrings.tr('قراءة حية دون قاعدة تقييم مفعّلة'),
        recommendationTitle: AppStrings.tr('لا توجد قاعدة مفعّلة'),
        diagnosisText:
            AppStrings.tr('تم استلام القراءة بنجاح، ولا توجد قاعدة زراعية نشطة مفعّلة لتقييمها حالياً.'),
        recommendedAction:
            AppStrings.tr('فعّل قواعد القياس من إعدادات المشرف لتوليد توصيات تلقائية عند تجاوز الحدود.'),
        chartFooterStatus: AppStrings.tr('بانتظار تفعيل قاعدة زراعية'),
      );
    }

    final val = double.tryParse(currentValue) ?? minThreshold;
    final rangeStr =
        '${minThreshold.toStringAsFixed(minThreshold.truncateToDouble() == minThreshold ? 0 : 1)}$unit - '
        '${maxThreshold.toStringAsFixed(maxThreshold.truncateToDouble() == maxThreshold ? 0 : 1)}$unit';

    if (val < minThreshold) {
      switch (iconType) {
        case 'soil':
          return SensorRuleEvaluation(
            state: 'low',
            badgeText: AppStrings.tr('خارج النطاق (منخفض عن الحد الأدنى $rangeStr)'),
            directionLabel:
                AppStrings.tr('القراءة منخفضة جداً ($currentValue$unit < ${minThreshold.toInt()}$unit)'),
            recommendationTitle: AppStrings.tr('تنبيه: انخفاض رطوبة التربة — يوصى بالري'),
            diagnosisText:
                AppStrings.tr('انخفضت رطوبة التربة الحالية ($currentValue$unit) عن الحد الأدنى الموصى به لأشجار البن (${minThreshold.toInt()}% - ${maxThreshold.toInt()}%)، مما يعرض الجذور للإجهاد المائي.'),
            recommendedAction:
                AppStrings.tr('تشغيل نظام الري بالتنقيط فوراً لمدة 35 - 45 دقيقة لرفع رطوبة التربة إلى النطاق المثالي (${minThreshold.toInt()}% - ${maxThreshold.toInt()}%).'),
            chartFooterStatus: AppStrings.tr('انخفاض رطوبة التربة — يتطلب ري'),
          );
        case 'temp':
          return SensorRuleEvaluation(
            state: 'low',
            badgeText: AppStrings.tr('خارج النطاق (منخفض عن الحد الأدنى $rangeStr)'),
            directionLabel:
                AppStrings.tr('درجة الحرارة منخفضة ($currentValue$unit < ${minThreshold.toInt()}$unit)'),
            recommendationTitle:
                AppStrings.tr('تنبيه: انخفاض درجة الحرارة عن النطاق الموصى به'),
            diagnosisText:
                AppStrings.tr('درجة الحرارة الحالية ($currentValue$unit) أقل من الحد الأدنى الملائم لنشاط نمو أشجار البن (${minThreshold.toInt()}°C - ${maxThreshold.toInt()}°C).'),
            recommendedAction:
                AppStrings.tr('مراقبة احتمالية البرودة الليلية في المدرجات وتجنب الرش الورقي أو الري الغزير في ساعات المساء المتأخرة.'),
            chartFooterStatus: AppStrings.tr('انخفاض حراري يحتاج متابعة'),
          );
        case 'humidity':
        default:
          return SensorRuleEvaluation(
            state: 'low',
            badgeText: AppStrings.tr('خارج النطاق (منخفض عن الحد الأدنى $rangeStr)'),
            directionLabel:
                AppStrings.tr('رطوبة الهواء منخفضة ($currentValue$unit < ${minThreshold.toInt()}$unit)'),
            recommendationTitle: AppStrings.tr('تنبيه: جفاف نسبي في الهواء المحيط بالمحصول'),
            diagnosisText:
                AppStrings.tr('انخفضت الرطوبة النسبية للهواء ($currentValue$unit) عن النطاق الموصى به (${minThreshold.toInt()}% - ${maxThreshold.toInt()}%) مما يزيد من معدل النتح.'),
            recommendedAction:
                AppStrings.tr('فحص مستوى رطوبة التربة وتعويض الفاقد المائي عبر ري تنقيط خفيف لتقليل إجهاد الأوراق.'),
            chartFooterStatus: AppStrings.tr('انخفاض في الرطوبة الجوية'),
          );
      }
    }

    if (val > maxThreshold) {
      switch (iconType) {
        case 'soil':
          return SensorRuleEvaluation(
            state: 'high',
            badgeText: AppStrings.tr('خارج النطاق (مرتفع عن الحد الأعلى $rangeStr)'),
            directionLabel:
                AppStrings.tr('القراءة مرتفعة جداً ($currentValue$unit > ${maxThreshold.toInt()}$unit)'),
            recommendationTitle: AppStrings.tr('تنبيه: ارتفاع رطوبة التربة — فحص حالة الري'),
            diagnosisText:
                AppStrings.tr('تجاوزت رطوبة التربة ($currentValue$unit) الحد الأعلى المسموح به (${maxThreshold.toInt()}%)، مما قد يقلل تهوية الجذور ويزيد خطر أعفان الجذور.'),
            recommendedAction:
                AppStrings.tr('إيقاف دورة الري الحالية والتحقق من عدم وجود تسريب في أنابيب التنقيط والتأكد من سلامة تصريف المياه في المدرج.'),
            chartFooterStatus: AppStrings.tr('تشبع مائي — يرجى فحص شبكة الري'),
          );
        case 'temp':
          return SensorRuleEvaluation(
            state: 'high',
            badgeText: AppStrings.tr('خارج النطاق (مرتفع عن الحد الأعلى $rangeStr)'),
            directionLabel:
                AppStrings.tr('درجة الحرارة مرتفعة ($currentValue$unit > ${maxThreshold.toInt()}$unit)'),
            recommendationTitle:
                AppStrings.tr('تنبيه: ارتفاع درجة الحرارة عن النطاق الموصى به'),
            diagnosisText:
                AppStrings.tr('تجاوزت درجة حرارة الحقل ($currentValue$unit) الحد الأعلى الموصى به (${maxThreshold.toInt()}°C)، مما يرفع معدلات التبخر والإجهاد الحراري لأشجار البن.'),
            recommendedAction:
                AppStrings.tr('جدولة رية تكميلية خفيفة قبل ذروة الظهيرة وتأجيل أي عمليات تسميد أو رش ورقي حتى اعتدال الحرارة مساءً.'),
            chartFooterStatus: AppStrings.tr('ارتفاع حراري يتطلب تبريد/ري وقائي'),
          );
        case 'humidity':
        default:
          return SensorRuleEvaluation(
            state: 'high',
            badgeText: AppStrings.tr('خارج النطاق (مرتفع عن الحد الأعلى $rangeStr)'),
            directionLabel:
                AppStrings.tr('رطوبة الهواء مرتفعة ($currentValue$unit > ${maxThreshold.toInt()}$unit)'),
            recommendationTitle: AppStrings.tr('تنبيه: ارتفاع رطوبة الهواء — خطر نشاط فطري'),
            diagnosisText:
                AppStrings.tr('ارتفعت رطوبة الهواء النسبية ($currentValue$unit) فوق النطاق الموصى به (${minThreshold.toInt()}% - ${maxThreshold.toInt()}%)، وهي بيئة محفزة لانتشار فطر صدأ أوراق البن.'),
            recommendedAction:
                AppStrings.tr('تفقد التهوية الطبيعية بين أشجار البن وفحص السطح السفلي للأوراق لرصد أي بقع مبكرة لصدأ الأوراق.'),
            chartFooterStatus: AppStrings.tr('رطوبة مرتفعة — يوصى بفحص التهوية'),
          );
      }
    }

    // Within acceptable range
    switch (iconType) {
      case 'soil':
        return SensorRuleEvaluation(
          state: 'normal',
          badgeText: AppStrings.tr('ضمن النطاق الموصى به ($rangeStr)'),
          directionLabel: AppStrings.tr('ضمن المعدل الطبيعي ($currentValue$unit)'),
          recommendationTitle: AppStrings.tr('توصية زراعية لحظية — حالة طبيعية'),
          diagnosisText:
              AppStrings.tr('نسبة رطوبة التربة الحالية ($currentValue$unit) مثالية لجذور أشجار البن وتقع ضمن النطاق المعتمد ($rangeStr).'),
          recommendedAction:
              AppStrings.tr('الاستمرار على جدول الري المعتاد دون الحاجة لري إضافي حالياً (دورة الري القادمة مجدولة بعد 6 ساعات).'),
          chartFooterStatus: AppStrings.tr('ري كافٍ ورطوبة مثالية'),
        );
      case 'humidity':
        return SensorRuleEvaluation(
          state: 'normal',
          badgeText: AppStrings.tr('ضمن النطاق الموصى به ($rangeStr)'),
          directionLabel: AppStrings.tr('ضمن المعدل الطبيعي ($currentValue$unit)'),
          recommendationTitle: AppStrings.tr('توصية زراعية لحظية — حالة طبيعية'),
          diagnosisText:
              AppStrings.tr('معدل رطوبة الهواء النسبية ($currentValue$unit) متوازن وملائم لمرحلة النمو الحالية ويحد من تكاثر الفطريات الورقية.'),
          recommendedAction:
              AppStrings.tr('الحفاظ على مستوى التهوية الحالي بين المدرجات ومتابعة القراءات الدورية.'),
          chartFooterStatus: AppStrings.tr('رطوبة متوازنة ومعتدلة'),
        );
      case 'temp':
      default:
        return SensorRuleEvaluation(
          state: 'normal',
          badgeText: AppStrings.tr('ضمن النطاق الموصى به ($rangeStr)'),
          directionLabel: AppStrings.tr('ضمن المعدل الطبيعي ($currentValue$unit)'),
          recommendationTitle: AppStrings.tr('توصية زراعية لحظية — حالة طبيعية'),
          diagnosisText:
              AppStrings.tr('درجات الحرارة الحالية ($currentValue$unit) مثالية لامتصاص المغذيات في $farmName وتقع ضمن النطاق الموصى به ($rangeStr).'),
          recommendedAction:
              AppStrings.tr('الالتزام بجدول الري والتسميد الورقي المعتاد مع متابعة القراءات الدورية.'),
          chartFooterStatus: AppStrings.tr('استقرار حراري ملائم'),
        );
    }
  }
}
