import 'dart:convert';

import 'package:flutter/services.dart';

/// Official Yemen first-level administrative unit (21 governorates + Amanat Al-Asimah).
class YemenGovernorate {
  const YemenGovernorate({
    required this.id,
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.adminType,
    required this.isoCode,
    required this.pcode,
  });

  final int id;
  final String code;
  final String nameAr;
  final String nameEn;
  final String adminType;
  final String isoCode;
  final String pcode;

  String displayName(bool isArabic) => isArabic ? nameAr : nameEn;

  factory YemenGovernorate.fromJson(Map<String, dynamic> json) {
    return YemenGovernorate(
      id: (json['id'] as num).toInt(),
      code: (json['code'] ?? '').toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      nameEn: (json['name_en'] ?? '').toString(),
      adminType: (json['admin_type'] ?? 'governorate').toString(),
      isoCode: (json['iso_code'] ?? '').toString(),
      pcode: (json['pcode'] ?? '').toString(),
    );
  }
}

/// Official Yemen second-level administrative unit (333 districts).
class YemenDistrict {
  const YemenDistrict({
    required this.id,
    required this.governorateId,
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.pcode,
  });

  final int id;
  final int governorateId;
  final String code;
  final String nameAr;
  final String nameEn;
  final String pcode;

  String displayName(bool isArabic) => isArabic ? nameAr : nameEn;

  factory YemenDistrict.fromJson(Map<String, dynamic> json) {
    return YemenDistrict(
      id: (json['id'] as num).toInt(),
      governorateId: (json['governorate_id'] as num).toInt(),
      code: (json['code'] ?? '').toString(),
      nameAr: (json['name_ar'] ?? '').toString(),
      nameEn: (json['name_en'] ?? '').toString(),
      pcode: (json['pcode'] ?? '').toString(),
    );
  }
}

/// Offline-first loader and lookup helper for Yemen's 22 governorates and 333
/// official districts bundled in `assets/data/yemen_admin_divisions.json`.
class YemenLocationService {
  static const String assetPath = 'assets/data/yemen_admin_divisions.json';

  static YemenLocationService? _cachedInstance;

  /// Returns the already-loaded in-memory dataset, if initialized.
  static YemenLocationService? get cachedInstance => _cachedInstance;

  /// Seeds the in-memory dataset cache (e.g., for deterministic widget tests).
  static void setCachedInstanceForTesting(YemenLocationService? instance) {
    _cachedInstance = instance;
  }

  final List<YemenGovernorate> governorates = [];
  final List<YemenDistrict> districts = [];
  final Map<int, List<YemenDistrict>> _districtsByGovId = {};

  YemenLocationService._fromData({
    required List<YemenGovernorate> governorates,
    required List<YemenDistrict> districts,
  }) {
    this.governorates.addAll(governorates);
    this.districts.addAll(districts);
    for (final dist in districts) {
      _districtsByGovId.putIfAbsent(dist.governorateId, () => []).add(dist);
    }
  }

  /// Parses JSON string directly (useful for unit tests and asset loading).
  factory YemenLocationService.fromJsonString(String rawJson) {
    final map = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawGovs = (map['governorates'] as List<dynamic>? ?? const []);
    final rawDists = (map['districts'] as List<dynamic>? ?? const []);
    return YemenLocationService._fromData(
      governorates: rawGovs
          .whereType<Map<String, dynamic>>()
          .map(YemenGovernorate.fromJson)
          .toList(),
      districts: rawDists
          .whereType<Map<String, dynamic>>()
          .map(YemenDistrict.fromJson)
          .toList(),
    );
  }

  /// Loads and caches the bundled Yemen administrative divisions offline.
  static Future<YemenLocationService> load({AssetBundle? bundle}) async {
    if (_cachedInstance != null && bundle == null) {
      return _cachedInstance!;
    }
    final raw = await (bundle ?? rootBundle).loadString(assetPath);
    final instance = YemenLocationService.fromJsonString(raw);
    if (bundle == null) {
      _cachedInstance = instance;
    }
    return instance;
  }

  /// Strictly returns only the official districts belonging to [governorateId].
  List<YemenDistrict> districtsForGovernorate(int? governorateId) {
    if (governorateId == null) return const [];
    return List.unmodifiable(_districtsByGovId[governorateId] ?? const []);
  }

  /// Normalizes Arabic/English administrative names for tolerant matching against
  /// legacy free-text values (e.g. "محافظة صنعاء", "مديرية بني حشيش", "مناخة").
  static String normalize(String input) {
    var s = input.trim().toLowerCase();
    s = s.replaceAll(RegExp(r'^محافظة\s+'), '');
    s = s.replaceAll(RegExp(r'^مديرية\s+'), '');
    s = s.replaceAll(RegExp(r'\s+district$'), '');
    s = s.replaceAll(RegExp(r'\s+governorate$'), '');
    s = s
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[\u064B-\u065F]'), '') // diacritics
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return s;
  }

  YemenGovernorate? findGovernorateByName(String? rawName) {
    if (rawName == null || rawName.trim().isEmpty) return null;
    final norm = normalize(rawName);
    for (final g in governorates) {
      if (g.nameAr == rawName.trim() ||
          g.nameEn.toLowerCase() == rawName.trim().toLowerCase() ||
          g.code.toLowerCase() == norm ||
          normalize(g.nameAr) == norm ||
          normalize(g.nameEn) == norm) {
        return g;
      }
    }
    return null;
  }

  YemenDistrict? findDistrictByName({
    required int? governorateId,
    required String? rawName,
  }) {
    if (governorateId == null || rawName == null || rawName.trim().isEmpty) {
      return null;
    }
    final norm = normalize(rawName);
    final candidates = districtsForGovernorate(governorateId);
    for (final d in candidates) {
      if (d.nameAr == rawName.trim() ||
          d.nameEn.toLowerCase() == rawName.trim().toLowerCase() ||
          d.code.toLowerCase() == norm ||
          normalize(d.nameAr) == norm ||
          normalize(d.nameEn) == norm) {
        return d;
      }
    }
    return null;
  }

  /// Searches governorates by Arabic name, English name, code, or ISO/P-code.
  List<YemenGovernorate> searchGovernorates(String query) {
    final q = normalize(query);
    if (q.isEmpty) return governorates;
    return governorates.where((g) {
      return normalize(g.nameAr).contains(q) ||
          normalize(g.nameEn).contains(q) ||
          g.code.toLowerCase().contains(q) ||
          g.pcode.toLowerCase().contains(q) ||
          g.isoCode.toLowerCase().contains(q);
    }).toList();
  }

  /// Searches districts strictly within [governorateId].
  List<YemenDistrict> searchDistricts({
    required int governorateId,
    required String query,
  }) {
    final scoped = districtsForGovernorate(governorateId);
    final q = normalize(query);
    if (q.isEmpty) return scoped;
    return scoped.where((d) {
      return normalize(d.nameAr).contains(q) ||
          normalize(d.nameEn).contains(q) ||
          d.code.toLowerCase().contains(q) ||
          d.pcode.toLowerCase().contains(q);
    }).toList();
  }
}
