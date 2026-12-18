/// Bilingual database-driven reference catalog models loaded from
/// `GET /api/v1/reference-data` and cached locally in SQLite for offline use.
class DistrictRef {
  const DistrictRef({
    required this.id,
    required this.governorateId,
    required this.code,
    this.pcode,
    required this.nameAr,
    required this.nameEn,
  });

  final int id;
  final int governorateId;
  final String code;
  final String? pcode;
  final String nameAr;
  final String nameEn;

  String localizedName(bool isArabic) =>
      isArabic ? nameAr : (nameEn.isNotEmpty ? nameEn : nameAr);

  factory DistrictRef.fromJson(Map<String, dynamic> json) {
    return DistrictRef(
      id: (json['district_id'] as num?)?.toInt() ?? 0,
      governorateId: (json['governorate_id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      pcode: json['pcode']?.toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      nameEn: (json['name_en'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'district_id': id,
    'governorate_id': governorateId,
    'code': code,
    if (pcode != null) 'pcode': pcode,
    'name_ar': nameAr,
    'name_en': nameEn,
  };
}

class GovernorateRef {
  const GovernorateRef({
    required this.id,
    required this.code,
    this.adminType = 'governorate',
    this.isoCode,
    this.pcode,
    required this.nameAr,
    required this.nameEn,
    this.districts = const [],
  });

  final int id;
  final String code;
  final String adminType; // 'governorate' | 'capital_municipality'
  final String? isoCode;
  final String? pcode;
  final String nameAr;
  final String nameEn;
  final List<DistrictRef> districts;

  bool get isCapitalMunicipality => adminType == 'capital_municipality';

  String localizedName(bool isArabic) =>
      isArabic ? nameAr : (nameEn.isNotEmpty ? nameEn : nameAr);

  factory GovernorateRef.fromJson(Map<String, dynamic> json) {
    final rawDistricts = json['districts'] ?? json['active_districts'];
    final list = rawDistricts is List
        ? rawDistricts
              .whereType<Map>()
              .map((d) => DistrictRef.fromJson(Map<String, dynamic>.from(d)))
              .toList()
        : const <DistrictRef>[];
    return GovernorateRef(
      id: (json['governorate_id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      adminType: (json['admin_type'] ?? 'governorate').toString(),
      isoCode: json['iso_code']?.toString(),
      pcode: json['pcode']?.toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      nameEn: (json['name_en'] ?? '').toString(),
      districts: list,
    );
  }

  Map<String, dynamic> toJson() => {
    'governorate_id': id,
    'code': code,
    'admin_type': adminType,
    if (isoCode != null) 'iso_code': isoCode,
    if (pcode != null) 'pcode': pcode,
    'name_ar': nameAr,
    'name_en': nameEn,
    'districts': districts.map((d) => d.toJson()).toList(),
  };
}

class CropCategoryRef {
  const CropCategoryRef({
    required this.id,
    required this.code,
    required this.nameAr,
    required this.nameEn,
  });

  final int id;
  final String code;
  final String nameAr;
  final String nameEn;

  String localizedName(bool isArabic) =>
      isArabic ? nameAr : (nameEn.isNotEmpty ? nameEn : nameAr);

  factory CropCategoryRef.fromJson(Map<String, dynamic> json) {
    return CropCategoryRef(
      id: (json['category_id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      nameEn: (json['name_en'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'category_id': id,
    'code': code,
    'name_ar': nameAr,
    'name_en': nameEn,
  };
}

class CropVarietyRef {
  const CropVarietyRef({
    required this.id,
    required this.cropId,
    required this.code,
    required this.nameAr,
    required this.nameEn,
  });

  final int id;
  final int cropId;
  final String code;
  final String nameAr;
  final String nameEn;

  String localizedName(bool isArabic) =>
      isArabic ? nameAr : (nameEn.isNotEmpty ? nameEn : nameAr);

  factory CropVarietyRef.fromJson(Map<String, dynamic> json) {
    return CropVarietyRef(
      id: (json['variety_id'] as num?)?.toInt() ?? 0,
      cropId: (json['crop_id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      nameEn: (json['name_en'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'variety_id': id,
    'crop_id': cropId,
    'code': code,
    'name_ar': nameAr,
    'name_en': nameEn,
  };
}

class CropRef {
  const CropRef({
    required this.id,
    required this.categoryId,
    required this.code,
    required this.nameAr,
    required this.nameEn,
    this.varieties = const [],
  });

  final int id;
  final int categoryId;
  final String code;
  final String nameAr;
  final String nameEn;
  final List<CropVarietyRef> varieties;

  String localizedName(bool isArabic) =>
      isArabic ? nameAr : (nameEn.isNotEmpty ? nameEn : nameAr);

  factory CropRef.fromJson(Map<String, dynamic> json) {
    final rawVars = json['varieties'] ?? json['active_varieties'];
    final list = rawVars is List
        ? rawVars
              .whereType<Map>()
              .map((v) => CropVarietyRef.fromJson(Map<String, dynamic>.from(v)))
              .toList()
        : const <CropVarietyRef>[];
    return CropRef(
      id: (json['crop_id'] as num?)?.toInt() ?? 0,
      categoryId: (json['category_id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      nameEn: (json['name_en'] ?? '').toString(),
      varieties: list,
    );
  }

  Map<String, dynamic> toJson() => {
    'crop_id': id,
    'category_id': categoryId,
    'code': code,
    'name_ar': nameAr,
    'name_en': nameEn,
    'varieties': varieties.map((v) => v.toJson()).toList(),
  };
}

class ReferenceCatalog {
  const ReferenceCatalog({
    this.governorates = const [],
    this.cropCategories = const [],
    this.crops = const [],
  });

  final List<GovernorateRef> governorates;
  final List<CropCategoryRef> cropCategories;
  final List<CropRef> crops;

  bool get isEmpty =>
      governorates.isEmpty && cropCategories.isEmpty && crops.isEmpty;

  List<CropVarietyRef> get allVarieties =>
      crops.expand((crop) => crop.varieties).toList(growable: false);

  GovernorateRef? findGovernorateById(int? id) {
    if (id == null) return null;
    for (final g in governorates) {
      if (g.id == id) return g;
    }
    return null;
  }

  GovernorateRef? findGovernorateByNameOrCode(String? nameOrCode) {
    final q = (nameOrCode ?? '').trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final g in governorates) {
      if (g.code.toLowerCase() == q ||
          g.nameAr.toLowerCase() == q ||
          g.nameEn.toLowerCase() == q) {
        return g;
      }
    }
    return null;
  }

  DistrictRef? findDistrictById(int? id) {
    if (id == null) return null;
    for (final g in governorates) {
      for (final d in g.districts) {
        if (d.id == id) return d;
      }
    }
    return null;
  }

  DistrictRef? findDistrictByNameOrCode(
    String? nameOrCode, {
    int? governorateId,
  }) {
    final q = (nameOrCode ?? '').trim().toLowerCase();
    if (q.isEmpty) return null;
    final candidates = governorateId != null
        ? districtsForGovernorateId(governorateId)
        : governorates.expand((g) => g.districts);
    for (final d in candidates) {
      if (d.code.toLowerCase() == q ||
          d.nameAr.toLowerCase() == q ||
          d.nameEn.toLowerCase() == q) {
        return d;
      }
    }
    return null;
  }

  /// Strict parent-filtered districts for a specific [governorateId].
  /// Never returns districts belonging to a different governorate.
  List<DistrictRef> districtsForGovernorateId(int? governorateId) {
    if (governorateId == null) return const [];
    final gov = findGovernorateById(governorateId);
    if (gov == null) return const [];
    return gov.districts
        .where((d) => d.governorateId == governorateId)
        .toList(growable: false);
  }

  List<DistrictRef> districtsForGovernorate(String? nameOrCode) {
    if (governorates.isEmpty) return const [];
    final gov = findGovernorateByNameOrCode(nameOrCode);
    if (gov != null) {
      return gov.districts
          .where((d) => d.governorateId == gov.id)
          .toList(growable: false);
    }
    return const [];
  }

  CropRef? findCropById(int? id) {
    if (id == null) return null;
    for (final c in crops) {
      if (c.id == id) return c;
    }
    return null;
  }

  CropRef? findCropByNameOrCode(String? nameOrCode) {
    final q = (nameOrCode ?? '').trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final c in crops) {
      if (c.code.toLowerCase() == q ||
          c.nameAr.toLowerCase() == q ||
          c.nameEn.toLowerCase() == q) {
        return c;
      }
    }
    return null;
  }

  CropVarietyRef? findVarietyById(int? id) {
    if (id == null) return null;
    for (final c in crops) {
      for (final v in c.varieties) {
        if (v.id == id) return v;
      }
    }
    return null;
  }

  CropVarietyRef? findVarietyByNameOrCode(
    String? nameOrCode, {
    int? cropId,
  }) {
    final q = (nameOrCode ?? '').trim().toLowerCase();
    if (q.isEmpty) return null;
    final candidates = cropId != null
        ? varietiesForCropId(cropId)
        : allVarieties;
    for (final v in candidates) {
      if (v.code.toLowerCase() == q ||
          v.nameAr.toLowerCase() == q ||
          v.nameEn.toLowerCase() == q) {
        return v;
      }
    }
    return null;
  }

  /// Strict parent-filtered varieties for a specific [cropId].
  /// Never returns varieties belonging to a different crop.
  List<CropVarietyRef> varietiesForCropId(int? cropId) {
    if (cropId == null) return const [];
    final crop = findCropById(cropId);
    if (crop == null) return const [];
    return crop.varieties
        .where((v) => v.cropId == cropId)
        .toList(growable: false);
  }

  factory ReferenceCatalog.fromJson(Map<String, dynamic> json) {
    final govs = (json['governorates'] is List)
        ? (json['governorates'] as List)
              .whereType<Map>()
              .map(
                (e) => GovernorateRef.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <GovernorateRef>[];
    final cats = (json['crop_categories'] is List)
        ? (json['crop_categories'] as List)
              .whereType<Map>()
              .map(
                (e) => CropCategoryRef.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <CropCategoryRef>[];
    final crops = (json['crops'] is List)
        ? (json['crops'] as List)
              .whereType<Map>()
              .map((e) => CropRef.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <CropRef>[];
    return ReferenceCatalog(
      governorates: govs,
      cropCategories: cats,
      crops: crops,
    );
  }

  Map<String, dynamic> toJson() => {
    'governorates': governorates.map((g) => g.toJson()).toList(),
    'crop_categories': cropCategories.map((c) => c.toJson()).toList(),
    'crops': crops.map((c) => c.toJson()).toList(),
  };
}
