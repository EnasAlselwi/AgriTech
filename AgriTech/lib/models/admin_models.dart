import '../core/localization/app_strings.dart';

// Strongly-typed data models for the AgriTech Administrator interfaces.
// Separated from UI widgets to support future Firebase / REST API integration.

class AdminFarmerModel {
  AdminFarmerModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.governorate,
    required this.district,
    required this.farmsCount,
    required this.connectedDevicesCount,
    required this.publishedProductsCount,
    required this.registrationDate,
    required this.status, // 'active' | 'pending' | 'suspended'
    this.notes = '',
  });

  final String id;
  String name;
  String email;
  String phone;
  String governorate;
  String district;
  int farmsCount;
  int connectedDevicesCount;
  int publishedProductsCount;
  final String registrationDate;
  String status;
  String notes;

  String get statusLabelAr {
    switch (status) {
      case 'active':
        return AppStrings.tr('نشط');
      case 'pending':
        return AppStrings.tr('بانتظار التفعيل');
      case 'suspended':
      default:
        return AppStrings.tr('موقوف');
    }
  }
}

class AdminDiseaseModel {
  AdminDiseaseModel({
    required this.id,
    required this.nameAr,
    required this.scientificName,
    required this.category, // AppStrings.tr('فطري') | AppStrings.tr('حشري') | AppStrings.tr('نقص عناصر')
    required this.severity, // AppStrings.tr('عالي الخطورة') | AppStrings.tr('متوسط') | AppStrings.tr('منخفض')
    required this.symptoms,
    required this.incubationPeriod,
    required this.linkedTreatmentsCount,
    required this.thumbnailAsset,
  });

  final String id;
  String nameAr;
  String scientificName;
  String category;
  String severity;
  String symptoms;
  String incubationPeriod;
  int linkedTreatmentsCount;
  final String thumbnailAsset;
}

class AdminTreatmentModel {
  AdminTreatmentModel({
    required this.id,
    required this.title,
    required this.targetDiseaseName,
    required this.type, // AppStrings.tr('عضوي / حيوي') | AppStrings.tr('وقائي') | AppStrings.tr('كيميائي مرخص')
    required this.dosage,
    required this.applicationMethod,
    required this.safetyInterval,
    this.isApproved = true,
  });

  final String id;
  String title;
  String targetDiseaseName;
  String type;
  String dosage;
  String applicationMethod;
  String safetyInterval;
  bool isApproved;
}

class AdminRuleModel {
  AdminRuleModel({
    required this.id,
    required this.code,
    required this.title,
    required this.sensorCategory, // AppStrings.tr('الري والرطوبة') | AppStrings.tr('المناخ والحرارة') | AppStrings.tr('التسميد والوقاية')
    required this.parameterName,
    required this.minThreshold,
    required this.maxThreshold,
    required this.unit,
    required this.priority, // AppStrings.tr('عاجلة') | AppStrings.tr('متوسطة') | AppStrings.tr('وقائية')
    required this.recommendationText,
    this.isActive = true,
  });

  final String id;
  final String code;
  String title;
  String sensorCategory;
  String parameterName;
  double minThreshold;
  double maxThreshold;
  String unit;
  String priority;
  String recommendationText;
  bool isActive;

  String get rangeLabel =>
      '${minThreshold.toStringAsFixed(minThreshold.truncateToDouble() == minThreshold ? 0 : 1)}$unit - '
      '${maxThreshold.toStringAsFixed(maxThreshold.truncateToDouble() == maxThreshold ? 0 : 1)}$unit';
}

class AdminContentReferenceModel {
  AdminContentReferenceModel({
    required this.id,
    required this.title,
    required this.category, // AppStrings.tr('دليل زراعي') | AppStrings.tr('مرجع علمي') | AppStrings.tr('نشرة موسمية')
    required this.authorOrSource,
    required this.summary,
    required this.publishedDate,
    required this.viewsCount,
    this.isPublished = true,
  });

  final String id;
  String title;
  String category;
  String authorOrSource;
  String summary;
  final String publishedDate;
  int viewsCount;
  bool isPublished;
}

class AdminDiagnosisLogModel {
  AdminDiagnosisLogModel({
    required this.id,
    required this.code,
    required this.diseaseName,
    required this.scientificName,
    required this.farmerName,
    required this.farmName,
    required this.governorate,
    required this.confidencePercent,
    required this.statusType, // 'healthy' | 'confirmed' | 'followup'
    required this.statusLabel,
    required this.dateText,
    required this.thumbnailAsset,
    this.adminNote = '',
    this.isVerifiedByAdmin = false,
  });

  final String id;
  final String code;
  final String diseaseName;
  final String scientificName;
  final String farmerName;
  final String farmName;
  final String governorate;
  final int confidencePercent;
  String statusType;
  String statusLabel;
  final String dateText;
  final String thumbnailAsset;
  String adminNote;
  bool isVerifiedByAdmin;
}

class AdminProductItemModel {
  AdminProductItemModel({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
    required this.shortDescription,
    required this.fullDescription,
    required this.farmerName,
    required this.farmName,
    required this.farmLocation,
    required this.farmArea,
    required this.farmCropType,
    required this.addedDate,
    required this.publishedDate,
    required this.priceLabel,
    required this.quantityLabel,
    required this.viewsCount,
    required this.reviewStatus, // 'approved' | 'pending' | 'rejected'
    required this.isPublishedOnPlatform,
    required this.imageAsset,
    required this.galleryAssets,
    required this.farmImageAsset,
    this.imageUrl,
    this.galleryUrls = const [],
    this.farmImageUrl,
  });

  final String id;
  final String code;
  String name;
  String category;
  String shortDescription;
  String fullDescription;
  final String farmerName;
  final String farmName;
  final String farmLocation;
  final String farmArea;
  final String farmCropType;
  final String addedDate;
  final String publishedDate;
  String priceLabel;
  String quantityLabel;
  final int viewsCount;
  String reviewStatus;
  bool isPublishedOnPlatform;
  final String imageAsset;
  final List<String> galleryAssets;
  final String farmImageAsset;
  final String? imageUrl;
  final List<String> galleryUrls;
  final String? farmImageUrl;

  String get reviewStatusLabelAr {
    switch (reviewStatus) {
      case 'approved':
        return AppStrings.tr('معتمد');
      case 'pending':
        return AppStrings.tr('بانتظار المراجعة');
      case 'suspended':
        return AppStrings.tr('موقوف');
      case 'rejected':
      default:
        return AppStrings.tr('مرفوض');
    }
  }
}

class AdminDeviceItemModel {
  AdminDeviceItemModel({
    required this.id,
    required this.title,
    required this.technicalDescription,
    required this.deviceType, // 'device' | 'sensor'
    required this.farmName,
    required this.lastSyncDate,
    required this.status, // 'connected' | 'disconnected' | 'maintenance'
    required this.batteryPercent,
    required this.imageAsset,
  });

  final String id;
  String title;
  String technicalDescription;
  String deviceType;
  String farmName;
  String lastSyncDate;
  String status;
  int batteryPercent;
  final String imageAsset;

  String get statusLabelAr {
    switch (status) {
      case 'connected':
        return AppStrings.tr('متصل');
      case 'disconnected':
        return AppStrings.tr('غير متصل');
      case 'maintenance':
      default:
        return AppStrings.tr('بحاجة لصيانة');
    }
  }
}

class AdminCustomReportModel {
  const AdminCustomReportModel({
    required this.id,
    required this.title,
    required this.scope,
    required this.periodLabel,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String scope;
  final String periodLabel;
  final String createdAt;
}

class AdminSystemSettingsModel {
  AdminSystemSettingsModel({
    this.aiModelVersion = 'AgriTech-CoffeeNet v2.4',
    this.minConfidenceThreshold = 75,
    this.autoFlagLowConfidence = true,
    this.sensorSyncIntervalMinutes = 15,
    this.offlineAlertThresholdMinutes = 30,
    this.requireProductApprovalBeforePublish = true,
    this.notifyFarmerOnProductReview = true,
  });

  String aiModelVersion;
  int minConfidenceThreshold;
  bool autoFlagLowConfidence;
  int sensorSyncIntervalMinutes;
  int offlineAlertThresholdMinutes;
  bool requireProductApprovalBeforePublish;
  bool notifyFarmerOnProductReview;
}
