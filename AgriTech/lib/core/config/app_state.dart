import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/auth_service.dart';
import '../../features/auth/data/social_auth_provider_client.dart';
import '../../models/admin_models.dart';
import '../../models/agritech_models.dart';
import '../../models/iot_models.dart';
import '../../models/reference_data_models.dart';
import '../../services/api/agritech_api_service.dart';
import '../../services/database/app_database.dart';
import '../../services/iot/esp32_connectivity_service.dart';
import '../../services/iot/iot_repository.dart';
import '../../services/network/api_client.dart';
import '../../services/notifications/fcm_notification_service.dart';
import '../../services/storage/secure_token_storage.dart';
import '../../services/sync/sync_engine.dart';
import '../auth/auth_user.dart';
import '../auth/demo_auth_service.dart';
import '../errors/api_exception.dart';
import 'admin_demo_repository.dart';

enum AuthStatus { initial, restoring, authenticated, unauthenticated }

/// Application state controller managing real Laravel Sanctum authentication,
/// session restoration, user profile, theme/locale preferences, and existing
/// feature collections.
class AppState extends ChangeNotifier {
  AppState({
    UserRole initialRole = UserRole.farmer,
    AuthRepository? authRepository,
    ApiClient? apiClient,
    TokenStorage? tokenStorage,
    SocialIdentityClient? socialIdentityClient,
    AppDatabase? database,
    IoTRepository? iotRepository,
    Esp32ConnectivityDriver? esp32ConnectivityDriver,
    SyncEngine? syncEngine,
    FcmNotificationService? fcmService,
  }) : _activeRole = initialRole {
    _db = database ?? AppDatabase.instance;
    final resolvedStorage = tokenStorage ?? FlutterSecureTokenStorage();
    _apiClient = apiClient ?? ApiClient(tokenStorage: resolvedStorage);
    _apiClient.setUnauthorizedHandler(handleSessionExpired);
    _domainApi = AgriTechApiService(apiClient: _apiClient);
    this.iotRepository =
        iotRepository ?? IoTRepository(apiClient: _apiClient, database: _db);
    esp32Connectivity =
        esp32ConnectivityDriver ?? Esp32ConnectivityService();
    this.syncEngine =
        syncEngine ??
        SyncEngine(
          apiClient: _apiClient,
          iotRepository: this.iotRepository,
          connectivityDriver: esp32Connectivity,
          database: _db,
          onStatusChanged: (status) {
            pendingSyncCount = status.totalUnsynced;
            notifyListeners();
          },
          onAuthExpired: () async {
            await handleSessionExpired();
          },
          onSyncBatchCompleted: () async {
            if (_currentUser != null) {
              await _syncFarmerData();
            }
          },
        );
    _authRepository =
        authRepository ??
        AuthRepository(
          authService: AuthService(apiClient: _apiClient),
          tokenStorage: resolvedStorage,
          socialIdentityClient:
              socialIdentityClient ?? FirebaseSocialIdentityClient(),
        );
    this.fcmService =
        fcmService ??
        FcmNotificationService(
          apiClient: _apiClient,
          isUserAuthenticated: () => isAuthenticated,
        );

    if (initialRole == UserRole.admin) {
      _applyAccountFields(DemoAuthService.adminAccount);
    }
  }

  late final AppDatabase _db;
  late final ApiClient _apiClient;
  late final AgriTechApiService _domainApi;
  late final AuthRepository _authRepository;
  late final IoTRepository iotRepository;
  late final Esp32ConnectivityDriver esp32Connectivity;
  late final SyncEngine syncEngine;
  late final FcmNotificationService fcmService;

  AppDatabase get database => _db;
  SyncEngineStatus get syncStatus => syncEngine.status;

  // Real database-driven IoT state (zero fabricated sensor readings or fake states)
  List<SensorTypeModel> iotSensorTypes = const [];
  List<Esp32DeviceModel> iotDevices = const [];
  List<IoTSensorModel> iotSensors = const [];
  bool isLoadingIoT = false;
  String? iotErrorMessage;
  bool iotDataFromCache = false;
  DateTime? iotLastSyncedUtc;

  bool isSyncingData = false;
  Map<String, dynamic> adminSummary = const {};
  Map<String, dynamic> adminReportsOverview = const {};

  // Database-driven bilingual reference catalog (governorates, districts, crops, varieties)
  ReferenceCatalog referenceCatalog = const ReferenceCatalog();
  bool isLoadingReferenceData = false;
  String? referenceDataError;
  int pendingSyncCount = 0;

  static const String _prefLanguageKey = 'agritech_language_code';
  static const String _prefThemeKey = 'agritech_theme_mode';
  static const String _referenceCacheKey = 'reference_catalog_v1';
  static const String _authUserEntityType = 'auth_user';
  static const String _authUserEntityId = 'current';

  AuthStatus _authStatus = AuthStatus.initial;
  AuthUser? _currentUser;
  bool _isOfflineRestoredSession = false;
  bool _isAuthLoading = false;
  String? _authErrorMessage;
  bool _sessionExpired = false;
  VoidCallback? onSessionExpiredRedirect;

  ThemeMode _themeMode = ThemeMode.light;
  String _languageCode = 'ar';
  bool _agriculturalNotifications = true;
  String _lastSyncText = 'اليوم، 10:30 ص';
  UserRole _activeRole;

  // User Profile (Screen 13 `agritech_13` & Admin Account)
  // Enforces business rule: accounts created via registration are 'مزارع' (Farmer);
  // administrator privileges cannot be self-granted without authorization.
  String userFullName = 'مستخدم جديد';
  String userEmail = 'user@agritech.ye';
  String userPhone = '+967 77X XXX XXX';
  String userRole = 'مزارع';
  String userGovernorate = 'صنعاء';
  String userDistrict = 'مديرية بني حشيش';

  int selectedFarmIndex = 0;
  int selectedSensorIndex = 0;
  String selectedAdminProductId = 'P116';

  // Plant Disease Diagnosis image state (Screen 7 `agritech_14`)
  String? capturedOriginalImagePath;
  String? preprocessedModelImagePath;
  String? diagnosisImageSource; // 'camera' | 'gallery'
  bool isDiagnosisImageConfirmed = false;

  // Temporary local mock support requests (Screen 14/15 Support Modal)
  final List<Map<String, String>> localSupportRequests = [];

  // --- Separated Admin Demo Data Collections ---
  final List<AdminFarmerModel> adminFarmers =
      AdminDemoRepository.createInitialFarmers();
  final List<AdminDiseaseModel> adminDiseases =
      AdminDemoRepository.createInitialDiseases();
  final List<AdminTreatmentModel> adminTreatments =
      AdminDemoRepository.createInitialTreatments();
  final List<AdminRuleModel> adminRules =
      AdminDemoRepository.createInitialRules();
  final List<AdminContentReferenceModel> adminContentReferences =
      AdminDemoRepository.createInitialContentReferences();
  final List<AdminDiagnosisLogModel> adminDiagnosisLogs =
      AdminDemoRepository.createInitialDiagnosisLogs();
  final List<AdminProductItemModel> adminProducts =
      AdminDemoRepository.createInitialAdminProducts();
  final List<AdminDeviceItemModel> adminDevices =
      AdminDemoRepository.createInitialAdminDevices();
  final List<AdminCustomReportModel> adminCustomReports = [];
  final AdminSystemSettingsModel adminSystemSettings =
      AdminSystemSettingsModel();

  ThemeMode get themeMode => _themeMode;
  String get languageCode => _languageCode;
  bool get isArabic => _languageCode == 'ar';
  TextDirection get textDirection =>
      isArabic ? TextDirection.rtl : TextDirection.ltr;
  bool get agriculturalNotifications => _agriculturalNotifications;
  String get lastSyncText => _lastSyncText;
  UserRole get activeRole => _activeRole;
  bool get isAdmin => _activeRole == UserRole.admin;
  bool get isFarmer => _activeRole == UserRole.farmer;
  bool get isBuyer => _activeRole == UserRole.buyer;

  ApiClient get apiClient => _apiClient;
  AuthRepository get authRepository => _authRepository;
  AuthStatus get authStatus => _authStatus;
  AuthUser? get currentUser => _currentUser;
  bool get isOfflineRestoredSession => _isOfflineRestoredSession;
  bool get isAuthenticated =>
      _authStatus == AuthStatus.authenticated && _currentUser != null;
  bool get isRestoringSession => _authStatus == AuthStatus.restoring;
  bool get isAuthLoading => _isAuthLoading;
  String? get authErrorMessage => _authErrorMessage;
  bool get sessionExpired => _sessionExpired;

  void clearAuthError() {
    if (_authErrorMessage != null) {
      _authErrorMessage = null;
      notifyListeners();
    }
  }

  void consumeSessionExpiredFlag() {
    if (_sessionExpired) {
      _sessionExpired = false;
      notifyListeners();
    }
  }

  Future<void> _cacheAuthenticatedUser(AuthUser user) async {
    // Persists ONLY non-sensitive user metadata; Sanctum tokens remain strictly
    // in secure TokenStorage.
    await _db.saveCachedEntity(
      entityType: _authUserEntityType,
      entityId: _authUserEntityId,
      payload: user.toJson(),
    );
  }

  Future<AuthUser?> _readCachedAuthenticatedUser() async {
    final cached = await _db.readCachedEntity(
      entityType: _authUserEntityType,
      entityId: _authUserEntityId,
    );
    if (cached == null) return null;
    try {
      final user = AuthUser.fromJson(cached.payload);
      return user.userId > 0 ? user : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearCachedAuthenticatedUser() async {
    await _db.deleteCachedEntity(
      entityType: _authUserEntityType,
      entityId: _authUserEntityId,
    );
  }

  bool _isServerIntId(String raw) {
    final parsed = int.tryParse(raw.trim());
    return parsed != null && parsed > 0;
  }

  void _applyAuthUser(AuthUser user, {bool offlineMode = false}) {
    _currentUser = user;
    _activeRole = user.role;
    _authStatus = AuthStatus.authenticated;
    _isOfflineRestoredSession = offlineMode;
    _authErrorMessage = null;
    _sessionExpired = false;
    userFullName = user.fullName;
    userEmail = user.email;
    userPhone = user.hasPhone ? user.phone! : 'غير مضاف بعد';
    userRole = user.role.labelAr;
    _clearDomainCollections();
    syncEngine.startAutoSyncMonitor();
    if (!offlineMode) {
      unawaited(_cacheAuthenticatedUser(user));
      final wasAuthPaused = syncEngine.status.authPaused;
      syncEngine.clearAuthPaused();
      unawaited(_postAuthSync(wasAuthPaused: wasAuthPaused));
      // تسجيل توكن الجهاز لإشعارات FCM بأمان بعد الدخول أو استعادة الجلسة
      unawaited(fcmService.registerCurrentDeviceToken());
    }
  }

  Future<void> _postAuthSync({required bool wasAuthPaused}) async {
    final summary = await _db.getSyncQueueSummary();
    if (wasAuthPaused || summary.pending + summary.failed > 0) {
      await syncPendingNow(ignoreBackoff: true);
    }
    await syncFromServer();
  }

  @override
  void dispose() {
    fcmService.dispose();
    syncEngine.stopAutoSyncMonitor();
    super.dispose();
  }

  void _clearDomainCollections() {
    farms.clear();
    sensors.clear();
    recommendations.clear();
    products.clear();
    diagnosisHistory.clear();
    adminFarmers.clear();
    adminDiseases.clear();
    adminTreatments.clear();
    adminRules.clear();
    adminContentReferences.clear();
    adminDiagnosisLogs.clear();
    adminProducts.clear();
    adminDevices.clear();
    adminSummary = const {};
    adminReportsOverview = const {};
    selectedFarmIndex = 0;
    selectedSensorIndex = 0;
  }

  /// Fetches live database records from Laravel for the authenticated user role.
  Future<void> syncFromServer() async {
    final user = _currentUser;
    if (user == null) return;
    isSyncingData = true;
    notifyListeners();

    try {
      await loadReferenceData();
      if (user.isFarmer) {
        await _syncFarmerData();
      } else if (user.isAdmin) {
        await _syncAdminData();
      }
      pendingSyncCount = await _db.countPendingSyncItems();
      final now = TimeOfDay.now();
      final hour = now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod;
      final min = now.minute.toString().padLeft(2, '0');
      final period = now.period == DayPeriod.am ? (isArabic ? 'ص' : 'AM') : (isArabic ? 'م' : 'PM');
      _lastSyncText = isArabic ? 'اليوم، $hour:$min $period' : 'Today, $hour:$min $period';
    } finally {
      isSyncingData = false;
      notifyListeners();
    }
  }

  /// Restores persisted language (`ar`/`en`) and theme preferences across sessions.
  Future<void> loadSavedPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLang = prefs.getString(_prefLanguageKey);
      if (savedLang == 'ar' || savedLang == 'en') {
        _languageCode = savedLang!;
      }
      final savedTheme = prefs.getString(_prefThemeKey);
      if (savedTheme == 'dark') {
        _themeMode = ThemeMode.dark;
      } else if (savedTheme == 'system') {
        _themeMode = ThemeMode.system;
      } else if (savedTheme == 'light') {
        _themeMode = ThemeMode.light;
      }
      notifyListeners();
    } catch (_) {
      // Ignore in test environments where platform preferences channel is unavailable.
    }
  }

  /// Loads bilingual reference data using SQLite offline cache first, then
  /// refreshes safely from Laravel `GET /api/v1/reference-data`.
  Future<void> loadReferenceData({bool forceRefresh = false}) async {
    if (isLoadingReferenceData && !forceRefresh) return;
    isLoadingReferenceData = true;
    referenceDataError = null;
    notifyListeners();

    try {
      if (referenceCatalog.isEmpty) {
        final cached = await _db.readReferenceCache(
          _referenceCacheKey,
        );
        if (cached != null) {
          referenceCatalog = ReferenceCatalog.fromJson(cached);
          notifyListeners();
        }
      }

      final fresh = await _domainApi.fetchReferenceData();
      if (!fresh.isEmpty) {
        referenceCatalog = fresh;
        await _db.saveReferenceCache(
          _referenceCacheKey,
          fresh.toJson(),
        );
      }
    } catch (e) {
      if (referenceCatalog.isEmpty) {
        referenceDataError = isArabic
            ? 'تعذر تحميل القوائم المرجعية من الخادم.'
            : 'Failed to load reference lists from server.';
      }
    } finally {
      isLoadingReferenceData = false;
      notifyListeners();
    }
  }

  Future<void> _syncFarmerData() async {
    try {
      final fetchedFarms = await _domainApi.fetchFarms();
      farms
        ..clear()
        ..addAll(fetchedFarms);
      if (selectedFarmIndex >= farms.length) selectedFarmIndex = 0;
      await _cacheFarmsSnapshot(fetchedFarms);
    } catch (_) {
      await _hydrateFarmsFromCacheIfEmpty();
    }

    final fetchedSensors = <SensorItemModel>[];
    final fetchedRecs = <RecommendationModel>[];
    for (final farm in farms) {
      try {
        final s = await _domainApi.fetchLatestReadingsByFarm(
          farm.id,
          farmName: farm.name,
          farmRegion: farm.location,
        );
        fetchedSensors.addAll(s);
      } catch (_) {}
      try {
        final r = await _domainApi.fetchRecommendationsByFarm(farm.id);
        fetchedRecs.addAll(r);
      } catch (_) {}
    }
    sensors
      ..clear()
      ..addAll(fetchedSensors);
    recommendations
      ..clear()
      ..addAll(fetchedRecs);
    if (selectedSensorIndex >= sensors.length) selectedSensorIndex = 0;

    try {
      final fetchedProducts = await _domainApi.fetchFarmerProducts();
      products
        ..clear()
        ..addAll(fetchedProducts);
    } catch (_) {}

    try {
      final fetchedDiagnoses = await _domainApi.fetchDiagnoses();
      diagnosisHistory
        ..clear()
        ..addAll(fetchedDiagnoses);
    } catch (_) {}

    await refreshIoTData();
    await syncEngine.refreshQueueMetrics();
  }

  Future<void> _cacheFarmsSnapshot(List<FarmModel> farmList) async {
    await _db.saveCachedEntity(
      entityType: 'farmer_farms',
      entityId: 'owned',
      payload: {
        'items': farmList
            .map(
              (f) => {
                'id': f.id,
                'name': f.name,
                'location': f.location,
                'regionSubtitle': f.regionSubtitle,
                'cropType': f.cropType,
                'areaHectares': f.areaHectares,
                'connectedSensors': f.connectedSensors,
                'featureBadge': f.featureBadge,
                'bannerAsset': f.bannerAsset,
                'governorateId': f.governorateId,
                'districtId': f.districtId,
                'fields': f.fields
                    .map(
                      (fld) => {
                        'id': fld.id,
                        'farmId': fld.farmId,
                        'name': fld.name,
                        'areaValue': fld.areaValue,
                        'areaUnit': fld.areaUnit,
                        'cropType': fld.cropType,
                        'cropId': fld.cropId,
                        'varietyId': fld.varietyId,
                        'notes': fld.notes,
                      },
                    )
                    .toList(),
              },
            )
            .toList(),
      },
    );
  }

  Future<void> _hydrateFarmsFromCacheIfEmpty() async {
    if (farms.isNotEmpty) return;
    final cached = await _db.readCachedEntity(
      entityType: 'farmer_farms',
      entityId: 'owned',
    );
    if (cached == null) return;
    final rawItems = cached.payload['items'];
    if (rawItems is! List) return;
    final restored = <FarmModel>[];
    for (final entry in rawItems.whereType<Map>()) {
      final m = Map<String, dynamic>.from(entry);
      final rawFields = m['fields'];
      final fieldList = rawFields is List
          ? rawFields.whereType<Map>().map((fm) {
              final fMap = Map<String, dynamic>.from(fm);
              return FieldModel(
                id: (fMap['id'] ?? '').toString(),
                farmId: (fMap['farmId'] ?? '').toString(),
                name: (fMap['name'] ?? '').toString(),
                areaValue: (fMap['areaValue'] as num?)?.toDouble(),
                areaUnit: (fMap['areaUnit'] ?? 'hectare').toString(),
                cropType: (fMap['cropType'] ?? '').toString(),
                cropId: (fMap['cropId'] as num?)?.toInt(),
                varietyId: (fMap['varietyId'] as num?)?.toInt(),
                notes: (fMap['notes'] ?? '').toString(),
              );
            }).toList()
          : <FieldModel>[];
      restored.add(
        FarmModel(
          id: (m['id'] ?? '').toString(),
          name: (m['name'] ?? '').toString(),
          location: (m['location'] ?? '').toString(),
          regionSubtitle: (m['regionSubtitle'] ?? '').toString(),
          cropType: (m['cropType'] ?? '').toString(),
          areaHectares: (m['areaHectares'] as num?)?.toDouble() ?? 0,
          connectedSensors: (m['connectedSensors'] as num?)?.toInt() ?? 0,
          featureBadge: (m['featureBadge'] ?? '').toString(),
          bannerAsset: (m['bannerAsset'] ?? 'lib/assets/images/farm_1.png')
              .toString(),
          governorateId: (m['governorateId'] as num?)?.toInt(),
          districtId: (m['districtId'] as num?)?.toInt(),
          fields: fieldList,
        ),
      );
    }
    if (restored.isNotEmpty) {
      farms
        ..clear()
        ..addAll(restored);
      notifyListeners();
    }
  }

  Future<void> _hydrateIoTFromCache() async {
    var anyCached = false;
    DateTime? latestTs;

    final cachedTypes = await _db.readCachedEntity(
      entityType: 'iot_sensor_types',
      entityId: 'all',
    );
    if (cachedTypes != null && cachedTypes.payload['items'] is List) {
      iotSensorTypes = (cachedTypes.payload['items'] as List)
          .whereType<Map>()
          .map((e) => SensorTypeModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
      anyCached = true;
      latestTs = DateTime.tryParse(cachedTypes.updatedAtUtc) ?? latestTs;
    }

    final cachedDevices = await _db.readCachedEntity(
      entityType: 'iot_devices',
      entityId: 'owned',
    );
    if (cachedDevices != null && cachedDevices.payload['items'] is List) {
      iotDevices = (cachedDevices.payload['items'] as List)
          .whereType<Map>()
          .map((e) => Esp32DeviceModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
      anyCached = true;
      latestTs = DateTime.tryParse(cachedDevices.updatedAtUtc) ?? latestTs;
    }

    final cachedSensors = await _db.readCachedEntity(
      entityType: 'iot_sensors',
      entityId: 'all',
    );
    if (cachedSensors != null && cachedSensors.payload['items'] is List) {
      iotSensors = (cachedSensors.payload['items'] as List)
          .whereType<Map>()
          .map((e) => IoTSensorModel.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
      anyCached = true;
      latestTs = DateTime.tryParse(cachedSensors.updatedAtUtc) ?? latestTs;
    }

    if (anyCached) {
      iotDataFromCache = true;
      iotLastSyncedUtc = latestTs;
    }
  }

  /// Hydrates cached farms, reference data, IoT devices/sensors, and pending
  /// sync queue metrics when the app restarts without internet connectivity.
  Future<void> hydrateOfflineState() async {
    await _hydrateFarmsFromCacheIfEmpty();
    await loadReferenceData();
    await _hydrateIoTFromCache();
    await syncEngine.refreshQueueMetrics();
    pendingSyncCount = syncStatus.totalUnsynced;
    notifyListeners();
  }

  /// Queues a supported offline mutation into SQLite `sync_queue` with a unique
  /// immutable UUIDv4 `client_event_id`.
  Future<SyncQueueItem> queueOfflineMutation({
    required String entityType,
    required String operation,
    required Map<String, dynamic> payload,
    String? clientEventId,
  }) async {
    final item = await syncEngine.enqueueOfflineOperation(
      entityType: entityType,
      operation: operation,
      payload: payload,
      clientEventId: clientEventId,
    );
    pendingSyncCount = syncStatus.totalUnsynced;
    return item;
  }

  Future<SyncRunResult> syncPendingNow({bool ignoreBackoff = true}) async {
    final result = await syncEngine.synchronizeNow(
      ignoreBackoff: ignoreBackoff,
    );
    pendingSyncCount = syncStatus.totalUnsynced;
    if (result.backendReachable && !result.authPaused) {
      _isOfflineRestoredSession = false;
      _lastSyncText = isArabic ? 'الآن (محدّث)' : 'Just now (Updated)';
    }
    notifyListeners();
    return result;
  }

  /// جلب سجلات المزامنة ذات الفشل الدائم (`retry_count >= 99`) لعرضها للمستخدم.
  Future<List<SyncQueueItem>> fetchPermanentFailedSyncItems() {
    return _db.fetchPermanentFailedSyncItems();
  }

  /// تجاهل وحذف سجل فشل دائم واحد فقط وتحديث عدّادات المزامنة فوراً.
  Future<int> dismissPermanentFailedSyncItem(int id) async {
    final deleted = await _db.dismissPermanentFailedSyncItem(id);
    if (deleted > 0) {
      await syncEngine.refreshQueueMetrics();
      pendingSyncCount = syncStatus.totalUnsynced;
      notifyListeners();
    }
    return deleted;
  }

  /// Loads real sensor types, ESP32 devices, and field sensors from Laravel
  /// (falling back to SQLite `cached_entities` only when backend is unreachable).
  Future<void> refreshIoTData() async {
    isLoadingIoT = true;
    iotErrorMessage = null;
    notifyListeners();

    var anyFromCache = false;
    DateTime? latestCacheTs;
    String? firstErr;

    try {
      final typesRes = await iotRepository.fetchSensorTypes();
      iotSensorTypes = typesRes.data;
      if (typesRes.isFromCache) anyFromCache = true;
      latestCacheTs = typesRes.cachedAtUtc ?? latestCacheTs;
    } on ApiException catch (e) {
      firstErr ??= e.localizedMessage(isArabic);
    } catch (_) {
      firstErr ??= isArabic
          ? 'تعذر تحميل أنواع الحساسات.'
          : 'Failed to load sensor types.';
    }

    if (_currentUser != null) {
      try {
        final devRes = await iotRepository.fetchDevices();
        iotDevices = devRes.data;
        if (devRes.isFromCache) anyFromCache = true;
        latestCacheTs = devRes.cachedAtUtc ?? latestCacheTs;
      } on ApiException catch (e) {
        firstErr ??= e.localizedMessage(isArabic);
      } catch (_) {
        firstErr ??= isArabic
            ? 'تعذر تحميل وحدات ESP32.'
            : 'Failed to load ESP32 devices.';
      }

      try {
        final sensRes = await iotRepository.fetchSensors();
        iotSensors = sensRes.data;
        if (sensRes.isFromCache) anyFromCache = true;
        latestCacheTs = sensRes.cachedAtUtc ?? latestCacheTs;
      } on ApiException catch (e) {
        firstErr ??= e.localizedMessage(isArabic);
      } catch (_) {
        firstErr ??= isArabic
            ? 'تعذر تحميل الحساسات من الخادم.'
            : 'Failed to load sensors from server.';
      }
    }

    iotDataFromCache = anyFromCache;
    iotLastSyncedUtc = latestCacheTs;
    iotErrorMessage =
        (iotSensors.isEmpty && iotDevices.isEmpty) ? firstErr : null;
    isLoadingIoT = false;
    notifyListeners();
  }

  Future<Esp32DeviceModel> registerEsp32Device({
    required String deviceCode,
    String? deviceName,
    String? firmwareVersion,
  }) async {
    final created = await iotRepository.registerDevice(
      deviceCode: deviceCode,
      deviceName: deviceName,
      firmwareVersion: firmwareVersion,
    );
    iotDevices = [...iotDevices, created];
    notifyListeners();
    return created;
  }

  /// Online-only: registering a hardware sensor requires live server validation
  /// of unique hardware `serial_number`, `device_id` ownership, `field_id`
  /// ownership, and server-assigned `sensor_id`.
  Future<IoTSensorModel> registerFieldSensor({
    required int fieldId,
    required int deviceId,
    required String serialNumber,
    required String sensorType,
    required String unitOfMeasure,
    String? description,
    String status = 'active',
  }) async {
    final created = await iotRepository.registerSensor(
      fieldId: fieldId,
      deviceId: deviceId,
      serialNumber: serialNumber,
      sensorType: sensorType,
      unitOfMeasure: unitOfMeasure,
      description: description,
      status: status,
    );
    iotSensors = [...iotSensors, created];
    notifyListeners();
    return created;
  }

  /// Updates an existing server-backed sensor (`PATCH /sensors/{id}`).
  /// Safely queues `sensor:update` offline on network failure because PATCH by
  /// numeric server ID is idempotent.
  Future<IoTSensorModel> updateFieldSensor({
    required int sensorId,
    int? fieldId,
    int? deviceId,
    String? description,
    String? status,
  }) async {
    try {
      final updated = await iotRepository.updateSensor(
        sensorId: sensorId,
        fieldId: fieldId,
        deviceId: deviceId,
        description: description,
        status: status,
      );
      iotSensors = iotSensors
          .map((s) => s.id == updated.id ? updated : s)
          .toList(growable: false);
      notifyListeners();
      return updated;
    } on ApiException catch (e) {
      if (e.statusCode != null || _currentUser == null || sensorId <= 0) {
        rethrow;
      }
      await queueOfflineMutation(
        entityType: 'sensor',
        operation: 'update',
        payload: {
          'sensor_id': sensorId,
          if (fieldId != null) 'field_id': fieldId,
          if (deviceId != null) 'device_id': deviceId,
          if (description != null) 'description': description.trim(),
          if (status != null) 'status': status,
        },
      );
      final idx = iotSensors.indexWhere((s) => s.id == sensorId);
      final existing = idx != -1 ? iotSensors[idx] : null;
      final optimistic = IoTSensorModel(
        id: sensorId,
        fieldId: fieldId ?? existing?.fieldId ?? 0,
        fieldName: existing?.fieldName ?? '',
        farmId: existing?.farmId,
        farmName: existing?.farmName ?? '',
        deviceId: deviceId ?? existing?.deviceId ?? 0,
        deviceCode: existing?.deviceCode ?? '',
        deviceName: existing?.deviceName ?? '',
        serialNumber: existing?.serialNumber ?? '',
        sensorType: existing?.sensorType ?? '',
        description: description?.trim() ?? existing?.description ?? '',
        unitOfMeasure: existing?.unitOfMeasure ?? '',
        status: status ?? existing?.status ?? 'active',
        effectiveConnectionState:
            existing?.effectiveConnectionState ?? 'not_connected',
        lastSeenAt: existing?.lastSeenAt,
        installationDate: existing?.installationDate,
        latestReading: existing?.latestReading,
      );
      if (idx != -1) {
        iotSensors = iotSensors
            .map((s) => s.id == sensorId ? optimistic : s)
            .toList(growable: false);
      }
      notifyListeners();
      return optimistic;
    }
  }

  Future<void> _syncAdminData() async {
    await Future.wait([
      () async {
        try {
          adminSummary = await _domainApi.fetchAdminDashboardSummary();
          notifyListeners();
        } catch (_) {}
      }(),
      () async {
        try {
          adminReportsOverview = await _domainApi.fetchAdminReportsOverview();
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _domainApi.fetchAdminFarmers();
          adminFarmers
            ..clear()
            ..addAll(list);
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _domainApi.fetchAdminProducts();
          adminProducts
            ..clear()
            ..addAll(list);
          if (adminProducts.isNotEmpty) {
            selectedAdminProductId = adminProducts.first.id;
          }
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _domainApi.fetchAdminDevices();
          adminDevices
            ..clear()
            ..addAll(list);
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _domainApi.fetchAdminDiseases();
          adminDiseases
            ..clear()
            ..addAll(list);
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _domainApi.fetchAdminTreatments();
          adminTreatments
            ..clear()
            ..addAll(list);
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _domainApi.fetchAdminRules();
          adminRules
            ..clear()
            ..addAll(list);
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _domainApi.fetchAdminReferences();
          adminContentReferences
            ..clear()
            ..addAll(list);
        } catch (_) {}
      }(),
      () async {
        try {
          final list = await _domainApi.fetchAdminDiagnoses();
          adminDiagnosisLogs
            ..clear()
            ..addAll(list);
        } catch (_) {}
      }(),
    ]);
  }

  /// Restores an existing Sanctum session on app startup.
  ///
  /// - Online valid token -> restores verified [AuthUser] and starts auto-sync.
  /// - Network error (`result.networkError == true`, NOT `tokenExpired`) with
  ///   cached [AuthUser] metadata + preserved token -> enters offline mode,
  ///   hydrates cached farms/reference/IoT/sync queue, and starts auto-sync.
  /// - Expired/revoked token (`401`/`403`) -> clears token & cached user while
  ///   preserving pending `sync_queue` rows safely until re-authentication.
  Future<SessionRestoreResult> restoreSession() async {
    _authStatus = AuthStatus.restoring;
    notifyListeners();

    final result = await _authRepository.restoreSession();
    if (result.user != null) {
      _applyAuthUser(result.user!, offlineMode: false);
      notifyListeners();
      return result;
    }

    if (result.networkError && !result.tokenExpired) {
      final cachedUser = await _readCachedAuthenticatedUser();
      if (cachedUser != null && cachedUser.isActive) {
        _applyAuthUser(cachedUser, offlineMode: true);
        await hydrateOfflineState();
        notifyListeners();
        return SessionRestoreResult(user: cachedUser, networkError: true);
      }
    }

    syncEngine.stopAutoSyncMonitor();
    _isOfflineRestoredSession = false;
    _currentUser = null;
    _authStatus = AuthStatus.unauthenticated;
    if (result.tokenExpired) {
      await _clearCachedAuthenticatedUser();
      _sessionExpired = true;
      _authErrorMessage =
          'انتهت صلاحية الجلسة السابقة. يرجى تسجيل الدخول مرة أخرى.';
    }
    notifyListeners();
    return result;
  }

  /// Authenticates with Laravel `POST /api/v1/auth/login`.
  Future<AuthUser> loginWithEmail({
    required String email,
    required String password,
  }) async {
    return _runAuthOperation(
      () => _authRepository.loginWithEmail(email: email, password: password),
    );
  }

  /// Registers a farmer or buyer via `POST /api/v1/auth/register`.
  Future<AuthUser> registerWithEmail({
    required String username,
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    String? phone,
    required UserRole role,
  }) async {
    return _runAuthOperation(
      () => _authRepository.registerWithEmail(
        username: username,
        firstName: firstName,
        lastName: lastName,
        email: email,
        password: password,
        phone: phone,
        role: role,
      ),
    );
  }

  /// Authenticates a buyer with Google -> Firebase -> Laravel `/auth/social`.
  Future<AuthUser> signInWithGoogle() async {
    return _runAuthOperation(() => _authRepository.signInWithGoogle());
  }

  /// Authenticates a buyer with Facebook -> Firebase -> Laravel `/auth/social`.
  Future<AuthUser> signInWithFacebook() async {
    return _runAuthOperation(() => _authRepository.signInWithFacebook());
  }

  /// Refreshes the authenticated user profile from `GET /api/v1/auth/me`.
  Future<AuthUser?> refreshCurrentUser() async {
    try {
      final user = await _authRepository.getCurrentUser();
      _applyAuthUser(user);
      notifyListeners();
      return user;
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await handleSessionExpired();
        return null;
      }
      rethrow;
    }
  }

  /// Revokes Sanctum token on server (best-effort) and clears local credentials.
  Future<void> logout() async {
    _isAuthLoading = true;
    notifyListeners();
    try {
      // تعطيل توكن FCM في الخادم قبل إلغاء جلسة Sanctum حتى يظل Bearer token صالحاً
      await fcmService.deactivateCurrentDeviceToken();
      await _authRepository.logout();
    } finally {
      await _clearCachedAuthenticatedUser();
      _isAuthLoading = false;
      signOutSession(clearCachedUser: false);
    }
  }

  /// Called automatically by [ApiClient] when a `401 Unauthorized` occurs on an
  /// authenticated request. Clears token & cached user metadata while keeping
  /// pending `sync_queue` items intact for resumption after re-authentication.
  Future<void> handleSessionExpired() async {
    syncEngine.stopAutoSyncMonitor();
    await _authRepository.clearLocalSession();
    await _clearCachedAuthenticatedUser();
    _isOfflineRestoredSession = false;
    _currentUser = null;
    _authStatus = AuthStatus.unauthenticated;
    _sessionExpired = true;
    _authErrorMessage = 'انتهت صلاحية الجلسة. يرجى تسجيل الدخول مجدداً.';
    _resetProfileFields();
    notifyListeners();
    onSessionExpiredRedirect?.call();
  }

  Future<AuthUser> _runAuthOperation(Future<AuthUser> Function() action) async {
    _isAuthLoading = true;
    _authErrorMessage = null;
    notifyListeners();
    try {
      final user = await action();
      _applyAuthUser(user);
      return user;
    } on ApiException catch (e) {
      _authErrorMessage = e.isCancelled ? null : e.userMessageAr;
      rethrow;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  void _resetProfileFields() {
    _activeRole = UserRole.farmer;
    userFullName = 'مستخدم جديد';
    userEmail = 'user@agritech.ye';
    userPhone = '+967 77X XXX XXX';
    userRole = 'مزارع';
    userGovernorate = 'صنعاء';
    userDistrict = 'مديرية بني حشيش';
  }

  void _applyAccountFields(DemoUserAccount account) {
    _activeRole = account.role;
    userFullName = account.fullName;
    userEmail = account.email;
    userPhone = account.phone;
    userRole = account.roleLabelAr;
    userGovernorate = account.governorate;
    userDistrict = account.district;
  }

  /// Applies an authenticated [DemoUserAccount] session and updates role state.
  void applyDemoAccount(DemoUserAccount account) {
    _applyAccountFields(account);
    notifyListeners();
  }

  /// Signs out the current user locally and resets session state.
  void signOutSession({bool clearCachedUser = true}) {
    syncEngine.stopAutoSyncMonitor();
    _isOfflineRestoredSession = false;
    _currentUser = null;
    _authStatus = AuthStatus.unauthenticated;
    _authErrorMessage = null;
    _sessionExpired = false;
    _resetProfileFields();
    if (clearCachedUser) {
      unawaited(_clearCachedAuthenticatedUser());
    }
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode != mode) {
      _themeMode = mode;
      notifyListeners();
      unawaited(_persistThemeMode(mode));
    }
  }

  void toggleThemeMode() {
    setThemeMode(
      _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  void setLanguageCode(String code) {
    if (_languageCode != code && (code == 'ar' || code == 'en')) {
      _languageCode = code;
      notifyListeners();
      unawaited(_persistLanguageCode(code));
    }
  }

  Future<void> _persistLanguageCode(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefLanguageKey, code);
    } catch (_) {}
  }

  Future<void> _persistThemeMode(ThemeMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = switch (mode) {
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
      };
      await prefs.setString(_prefThemeKey, encoded);
    } catch (_) {}
  }

  void setAgriculturalNotifications(bool enabled) {
    _agriculturalNotifications = enabled;
    notifyListeners();
  }

  void triggerManualSync() {
    if (_currentUser != null) {
      unawaited(syncPendingNow(ignoreBackoff: true));
      return;
    }
    unawaited(syncEngine.checkConnectivityAndReachability());
    _lastSyncText = isArabic ? 'الآن (محدّث)' : 'Just now (Updated)';
    notifyListeners();
  }

  void submitLocalSupportRequest({
    required String requestType,
    required String title,
    required String description,
    required String contactMethod,
    required String contactValue,
  }) {
    localSupportRequests.insert(0, {
      'type': requestType,
      'title': title,
      'description': description,
      'contactMethod': contactMethod,
      'contactValue': contactValue,
      'createdAt': DateTime.now().toIso8601String(),
    });
    if (_currentUser != null) {
      final mappedType = switch (requestType) {
        'technical' ||
        'account' ||
        'sensor' ||
        'farm_management' ||
        'marketplace' ||
        'product' ||
        'reservation_order' => requestType,
        'sensors' => 'sensor',
        _ => 'other',
      };
      final details = '$title: $description ($contactMethod: $contactValue)';
      unawaited(() async {
        try {
          await _domainApi.submitSupportTicket(
            issueType: mappedType,
            issueDetails: details,
          );
        } on ApiException catch (e) {
          if (e.statusCode == null) {
            await queueOfflineMutation(
              entityType: 'support_ticket',
              operation: 'create',
              payload: {
                'issue_type': mappedType,
                'issue_details': details,
              },
            );
          }
        } catch (_) {}
      }());
    }
    notifyListeners();
  }

  /// Submits a plant disease diagnosis with an immutable UUIDv4
  /// `client_event_id` (matching Laravel `POST /api/v1/diagnoses` idempotency
  /// and `409` payload-conflict detection). On network failure, queues
  /// `diagnosis:create` into `sync_queue` with the exact same `client_event_id`.
  Future<({bool queuedOffline, String clientEventId, Map<String, dynamic>? data})>
  submitDiagnosisOfflineSafe({
    required int farmId,
    int? diseaseId,
    required double confidenceScore,
    String? predictedLabel,
    String? modelVersion,
    DateTime? detectedAtUtc,
    String? clientEventId,
  }) async {
    if (farmId <= 0) {
      throw const ApiException(
        type: ApiErrorType.validation,
        userMessageAr: 'يجب اختيار مزرعة متزامنة قبل حفظ التشخيص.',
        serverMessage: 'A synced numeric farm_id is required.',
        statusCode: 422,
      );
    }

    final eventId =
        (clientEventId != null && clientEventId.trim().isNotEmpty)
            ? clientEventId.trim()
            : AppDatabase.generateClientEventId();
    final detectedIso = (detectedAtUtc ?? DateTime.now()).toUtc().toIso8601String();
    final payload = <String, dynamic>{
      'farm_id': farmId,
      if (diseaseId != null) 'disease_id': diseaseId,
      'confidence_score': confidenceScore,
      if (predictedLabel != null && predictedLabel.trim().isNotEmpty)
        'predicted_label': predictedLabel.trim(),
      if (modelVersion != null && modelVersion.trim().isNotEmpty)
        'model_version': modelVersion.trim(),
      'detected_at': detectedIso,
      'client_event_id': eventId,
    };

    try {
      final res = await _apiClient.post('/diagnoses', data: payload);
      final rawData = res['data'];
      return (
        queuedOffline: false,
        clientEventId: eventId,
        data: rawData is Map ? Map<String, dynamic>.from(rawData) : null,
      );
    } on ApiException catch (e) {
      if (e.statusCode != null || _currentUser == null) rethrow;
      await queueOfflineMutation(
        entityType: 'diagnosis',
        operation: 'create',
        payload: payload,
        clientEventId: eventId,
      );
      return (queuedOffline: true, clientEventId: eventId, data: null);
    }
  }

  void setDiagnosisCapturedImage({
    required String originalPath,
    String? preprocessedPath,
    required String source,
    bool confirmed = false,
  }) {
    capturedOriginalImagePath = originalPath;
    preprocessedModelImagePath = preprocessedPath ?? originalPath;
    diagnosisImageSource = source;
    isDiagnosisImageConfirmed = confirmed;
    notifyListeners();
  }

  void confirmDiagnosisImage() {
    if (capturedOriginalImagePath != null) {
      isDiagnosisImageConfirmed = true;
      notifyListeners();
    }
  }

  void clearDiagnosisImage() {
    capturedOriginalImagePath = null;
    preprocessedModelImagePath = null;
    diagnosisImageSource = null;
    isDiagnosisImageConfirmed = false;
    notifyListeners();
  }

  Future<AuthUser?> updateProfile({
    required String fullName,
    required String email,
    required String phone,
    required String governorate,
    required String district,
  }) async {
    if (_currentUser != null) {
      final updated = await _authRepository.updateProfile(
        role: _currentUser!.role,
        fullName: fullName,
        phone: phone,
      );
      _applyAuthUser(updated);
      userGovernorate = governorate;
      userDistrict = district;
      notifyListeners();
      return updated;
    }

    userFullName = fullName;
    userEmail = email;
    userPhone = phone;
    userGovernorate = governorate;
    userDistrict = district;
    notifyListeners();
    return null;
  }

  void selectFarm(int index) {
    if (index >= 0 && index < farms.length) {
      selectedFarmIndex = index;
      notifyListeners();
    }
  }

  void selectSensor(int index) {
    if (index >= 0 && index < sensors.length) {
      selectedSensorIndex = index;
      notifyListeners();
    }
  }

  void updateSensorReadingValue(int index, String newValue) {
    if (index >= 0 && index < sensors.length) {
      sensors[index].currentValue = newValue;
      notifyListeners();
    }
  }

  // --- Temporary Mock Farms (Screen 11 `agritech_12`) ---
  final List<FarmModel> farms = [
    FarmModel(
      id: 'farm_1',
      name: 'مزرعة البن الرئيسية',
      location: 'حرض الغربية',
      regionSubtitle: 'المرتفعات الغربية - حرض',
      areaHectares: 2.2,
      cropType: 'بن يمني أصيل',
      featureBadge: 'بن يمني أصيل',
      connectedSensors: 8,
      bannerAsset: 'lib/assets/images/farm_banner_1.png',
      notes: 'مدرجات زراعية مجهزة بحساسات رطوبة التربة والمناخ.',
      registeredSensors: const [
        FarmSensorSummaryModel(
          name: 'مجس رطوبة التربة (YL-69 - حقل 1)',
          type: 'soil',
          statusLabel: 'متصل',
        ),
        FarmSensorSummaryModel(
          name: 'حساس درجة حرارة الهواء والرطوبة (DHT22)',
          type: 'temp',
          statusLabel: 'متصل',
        ),
        FarmSensorSummaryModel(
          name: 'وحدة الإرسال اللاسلكي (ESP32 DevKit)',
          type: 'humidity',
          statusLabel: 'متصل',
        ),
      ],
    ),
    FarmModel(
      id: 'farm_2',
      name: 'مزرعة حقل البن الشرقي',
      location: 'مناخة',
      regionSubtitle: 'مناخة - جبال حراز',
      areaHectares: 1.5,
      cropType: 'بن يمني دوائري',
      featureBadge: 'مدرجات جبلية',
      connectedSensors: 6,
      bannerAsset: 'lib/assets/images/farm_banner_2.png',
      notes: 'مدرجات مرتفعة تعتمد على الري بالتنقيط الذكي.',
      registeredSensors: const [
        FarmSensorSummaryModel(
          name: 'مجس رطوبة التربة (YL-69 - القطاع الشرقي)',
          type: 'soil',
          statusLabel: 'متصل',
        ),
        FarmSensorSummaryModel(
          name: 'حساس الحرارة والرطوبة النسبية (DHT22)',
          type: 'temp',
          statusLabel: 'متصل',
        ),
      ],
    ),
    FarmModel(
      id: 'farm_3',
      name: 'مزرعة وادي بني مطر',
      location: 'بني مطر',
      regionSubtitle: 'بني مطر - صنعاء',
      areaHectares: 0.8,
      cropType: 'بن يمني مطري',
      featureBadge: 'ري بالوديان',
      connectedSensors: 4,
      bannerAsset: 'lib/assets/images/farm_banner_3.png',
      notes: 'مزرعة وادي خصبة لإنتاج البن المطري المختص.',
      registeredSensors: const [
        FarmSensorSummaryModel(
          name: 'مجس رطوبة التربة (YL-69 - الوادي)',
          type: 'soil',
          statusLabel: 'متصل',
        ),
        FarmSensorSummaryModel(
          name: 'حساس مناخ المدرجات (DHT22)',
          type: 'temp',
          statusLabel: 'متصل',
        ),
      ],
    ),
  ];

  Future<void> addFarm({
    required String name,
    required String location,
    int? governorateId,
    int? districtId,
    String address = '',
    double areaHectares = 0.0,
    String cropType = 'لم تُحدد حقول بعد',
    String notes = '',
    String? imagePath,
  }) async {
    final govRef = referenceCatalog.findGovernorateById(governorateId);
    final distRef = referenceCatalog.findDistrictById(districtId);
    final parts = location.split('-').map((e) => e.trim()).toList();
    final gov = govRef?.nameAr ??
        (parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : '');
    final dist = distRef?.nameAr ??
        (parts.length > 1 && parts[1].isNotEmpty ? parts[1] : gov);
    final resolvedLocation = (gov.isNotEmpty && dist.isNotEmpty)
        ? '$gov - $dist'
        : location;

    if (_currentUser != null) {
      try {
        final created = await _domainApi.createFarm(
          farmName: name,
          governorate: gov,
          district: dist,
          governorateId: governorateId,
          districtId: districtId,
          address: address,
          imagePath: imagePath,
        );
        farms.insert(0, created);
        await _cacheFarmsSnapshot(farms);
        notifyListeners();
        return;
      } on ApiException catch (e) {
        if (e.statusCode != null) rethrow;
        // Multipart image uploads cannot be queued as JSON offline; require live upload.
        if (imagePath != null && imagePath.trim().isNotEmpty) rethrow;
        await queueOfflineMutation(
          entityType: 'farm',
          operation: 'create',
          payload: {
            'farm_name': name.trim(),
            'governorate': gov,
            'district': dist,
            if (governorateId != null) 'governorate_id': governorateId,
            if (districtId != null) 'district_id': districtId,
            if (address.trim().isNotEmpty) 'address': address.trim(),
          },
        );
      }
    }

    farms.insert(
      0,
      FarmModel(
        id: _currentUser != null
            ? 'local_farm_${DateTime.now().millisecondsSinceEpoch}'
            : 'farm_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        location: resolvedLocation,
        regionSubtitle: address.isNotEmpty ? address : resolvedLocation,
        areaHectares: areaHectares,
        cropType: cropType,
        featureBadge: 'مزرعة موثقة',
        connectedSensors: 0,
        bannerAsset: 'lib/assets/images/farm_banner_1.png',
        governorateId: governorateId,
        districtId: districtId,
        governorateName: gov,
        districtName: dist,
        governorateRef: govRef,
        districtRef: distRef,
        imageUrl: imagePath,
        notes: notes,
        registeredSensors: const [],
      ),
    );
    if (_currentUser != null) {
      await _cacheFarmsSnapshot(farms);
    }
    notifyListeners();
  }

  Future<void> updateFarm(
    String id, {
    required String name,
    required String location,
    int? governorateId,
    int? districtId,
    String address = '',
    double areaHectares = 0.0,
    String cropType = '',
    String notes = '',
    String? imagePath,
    bool removeImage = false,
  }) async {
    final govRef = referenceCatalog.findGovernorateById(governorateId);
    final distRef = referenceCatalog.findDistrictById(districtId);
    final parts = location.split('-').map((e) => e.trim()).toList();
    final gov = govRef?.nameAr ??
        (parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : '');
    final dist = distRef?.nameAr ??
        (parts.length > 1 && parts[1].isNotEmpty ? parts[1] : gov);
    final resolvedLocation = (gov.isNotEmpty && dist.isNotEmpty)
        ? '$gov - $dist'
        : location;

    if (_currentUser != null) {
      try {
        final refreshed = await _domainApi.updateFarm(
          farmId: id,
          farmName: name,
          governorate: gov,
          district: dist,
          governorateId: governorateId,
          districtId: districtId,
          address: address,
          imagePath: imagePath,
          removeImage: removeImage,
        );
        final i = farms.indexWhere((f) => f.id == id);
        if (i != -1) {
          farms[i] = refreshed;
          await _cacheFarmsSnapshot(farms);
          notifyListeners();
        }
        return;
      } on ApiException catch (e) {
        final hasImageMutation =
            (imagePath != null && imagePath.trim().isNotEmpty) || removeImage;
        if (e.statusCode != null || !_isServerIntId(id) || hasImageMutation) {
          rethrow;
        }
        await queueOfflineMutation(
          entityType: 'farm',
          operation: 'update',
          payload: {
            'farm_id': int.parse(id.trim()),
            'farm_name': name.trim(),
            if (governorateId != null) 'governorate_id': governorateId,
            if (districtId != null) 'district_id': districtId,
            if (gov.trim().isNotEmpty) 'governorate': gov.trim(),
            if (dist.trim().isNotEmpty) 'district': dist.trim(),
            'address': address.trim().isEmpty ? null : address.trim(),
          },
        );
      }
    }

    final idx = farms.indexWhere((f) => f.id == id);
    if (idx != -1) {
      farms[idx]
        ..name = name
        ..location = resolvedLocation
        ..regionSubtitle = address.isNotEmpty ? address : resolvedLocation
        ..governorateId = governorateId ?? farms[idx].governorateId
        ..districtId = districtId ?? farms[idx].districtId
        ..governorateName = gov.isNotEmpty ? gov : farms[idx].governorateName
        ..districtName = dist.isNotEmpty ? dist : farms[idx].districtName
        ..governorateRef = govRef ?? farms[idx].governorateRef
        ..districtRef = distRef ?? farms[idx].districtRef;
      if (removeImage) {
        farms[idx].imageUrl = null;
      }
      if (_currentUser != null) {
        await _cacheFarmsSnapshot(farms);
      }
      notifyListeners();
    }
  }

  Future<FieldModel> addFieldToFarm({
    required String farmId,
    required String fieldName,
    double? areaValue,
    String areaUnit = 'hectare',
    int? cropId,
    int? varietyId,
    String? cropType,
    String? notes,
  }) async {
    final cropRef = referenceCatalog.findCropById(cropId);
    final varietyRef = referenceCatalog.findVarietyById(varietyId);
    final resolvedCropType = (cropType != null && cropType.trim().isNotEmpty)
        ? cropType.trim()
        : (varietyRef?.nameAr ?? cropRef?.nameAr ?? '');

    final FieldModel created;
    if (_currentUser != null) {
      FieldModel? remoteCreated;
      try {
        remoteCreated = await _domainApi.createField(
          farmId: farmId,
          fieldName: fieldName,
          areaValue: areaValue,
          areaUnit: areaUnit,
          cropId: cropId,
          varietyId: varietyId,
          cropType: resolvedCropType,
          notes: notes,
        );
      } on ApiException catch (e) {
        // Guardrail: never queue field:create against an unsynced local temp farm ID.
        if (e.statusCode != null || !_isServerIntId(farmId)) rethrow;
        await queueOfflineMutation(
          entityType: 'field',
          operation: 'create',
          payload: {
            'farm_id': int.parse(farmId.trim()),
            'field_name': fieldName.trim(),
            if (areaValue != null && areaValue > 0) ...{
              'area_value': areaValue,
              'area_unit': areaUnit,
            },
            if (cropId != null) 'crop_id': cropId,
            if (varietyId != null) 'variety_id': varietyId,
            if (resolvedCropType.isNotEmpty) 'crop_type': resolvedCropType,
            if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          },
        );
      }
      created =
          remoteCreated ??
          FieldModel(
            id: 'local_fld_${DateTime.now().millisecondsSinceEpoch}',
            farmId: farmId,
            name: fieldName.trim(),
            areaValue: (areaValue != null && areaValue > 0) ? areaValue : null,
            areaUnit: areaUnit,
            cropType: resolvedCropType,
            cropId: cropId,
            varietyId: varietyId,
            cropRef: cropRef,
            varietyRef: varietyRef,
            notes: notes?.trim() ?? '',
          );
    } else {
      created = FieldModel(
        id: 'fld_${DateTime.now().millisecondsSinceEpoch}',
        farmId: farmId,
        name: fieldName.trim(),
        areaValue: (areaValue != null && areaValue > 0) ? areaValue : null,
        areaUnit: areaUnit,
        cropType: resolvedCropType,
        cropId: cropId,
        varietyId: varietyId,
        cropRef: cropRef,
        varietyRef: varietyRef,
        notes: notes?.trim() ?? '',
      );
    }

    final idx = farms.indexWhere((f) => f.id == farmId);
    if (idx != -1) {
      farms[idx].fields.add(created);
      farms[idx].recalculateAreaFromFields();
      final fieldCrops = farms[idx]
          .fields
          .map((f) => f.localizedCropLabel(isArabic, catalog: referenceCatalog))
          .where((c) => c.trim().isNotEmpty)
          .toSet()
          .join('، ');
      if (fieldCrops.isNotEmpty) {
        farms[idx].cropType = fieldCrops;
      }
      final fieldNotes = farms[idx]
          .fields
          .map((f) => f.notes.trim())
          .where((n) => n.isNotEmpty)
          .toList();
      if (fieldNotes.isNotEmpty) {
        farms[idx].notes = fieldNotes.join(' • ');
      }
      if (_currentUser != null) {
        await _cacheFarmsSnapshot(farms);
      }
      notifyListeners();
    }
    return created;
  }

  Future<FieldModel> updateFieldInFarm({
    required String farmId,
    required String fieldId,
    required String fieldName,
    double? areaValue,
    String areaUnit = 'hectare',
    int? cropId,
    int? varietyId,
    String? cropType,
    String? notes,
  }) async {
    final cropRef = referenceCatalog.findCropById(cropId);
    final varietyRef = referenceCatalog.findVarietyById(varietyId);
    final resolvedCropType = (cropType != null && cropType.trim().isNotEmpty)
        ? cropType.trim()
        : (varietyRef?.nameAr ?? cropRef?.nameAr ?? '');

    final FieldModel updated;
    if (_currentUser != null) {
      FieldModel? remoteUpdated;
      try {
        remoteUpdated = await _domainApi.updateField(
          fieldId: fieldId,
          fieldName: fieldName,
          areaValue: areaValue,
          areaUnit: areaUnit,
          cropId: cropId,
          varietyId: varietyId,
          cropType: resolvedCropType,
          notes: notes,
        );
      } on ApiException catch (e) {
        if (e.statusCode != null || !_isServerIntId(fieldId)) rethrow;
        final hasArea = areaValue != null && areaValue > 0;
        final trimmedNotes = notes?.trim();
        await queueOfflineMutation(
          entityType: 'field',
          operation: 'update',
          payload: {
            'field_id': int.parse(fieldId.trim()),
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
            'crop_type': resolvedCropType.isEmpty ? null : resolvedCropType,
            'notes': (trimmedNotes == null || trimmedNotes.isEmpty)
                ? null
                : trimmedNotes,
          },
        );
      }
      updated =
          remoteUpdated ??
          FieldModel(
            id: fieldId,
            farmId: farmId,
            name: fieldName.trim(),
            areaValue: (areaValue != null && areaValue > 0) ? areaValue : null,
            areaUnit: areaUnit,
            cropType: resolvedCropType,
            cropId: cropId,
            varietyId: varietyId,
            cropRef: cropRef,
            varietyRef: varietyRef,
            notes: notes?.trim() ?? '',
          );
    } else {
      updated = FieldModel(
        id: fieldId,
        farmId: farmId,
        name: fieldName.trim(),
        areaValue: (areaValue != null && areaValue > 0) ? areaValue : null,
        areaUnit: areaUnit,
        cropType: resolvedCropType,
        cropId: cropId,
        varietyId: varietyId,
        cropRef: cropRef,
        varietyRef: varietyRef,
        notes: notes?.trim() ?? '',
      );
    }

    final farmIdx = farms.indexWhere((f) => f.id == farmId);
    if (farmIdx != -1) {
      final fIdx = farms[farmIdx].fields.indexWhere((f) => f.id == fieldId);
      if (fIdx != -1) {
        farms[farmIdx].fields[fIdx] = updated;
      }
      farms[farmIdx].recalculateAreaFromFields();
      final fieldCrops = farms[farmIdx]
          .fields
          .map((f) => f.localizedCropLabel(isArabic, catalog: referenceCatalog))
          .where((c) => c.trim().isNotEmpty)
          .toSet()
          .join('، ');
      if (fieldCrops.isNotEmpty) {
        farms[farmIdx].cropType = fieldCrops;
      }
      farms[farmIdx].notes = farms[farmIdx]
          .fields
          .map((f) => f.notes.trim())
          .where((n) => n.isNotEmpty)
          .join(' • ');
      if (_currentUser != null) {
        await _cacheFarmsSnapshot(farms);
      }
      notifyListeners();
    }
    return updated;
  }

  Future<void> deleteFieldFromFarm({
    required String farmId,
    required String fieldId,
  }) async {
    if (_currentUser != null) {
      try {
        await _domainApi.deleteField(fieldId);
      } on ApiException catch (e) {
        if (e.statusCode != null || !_isServerIntId(fieldId)) rethrow;
        await queueOfflineMutation(
          entityType: 'field',
          operation: 'delete',
          payload: {'field_id': int.parse(fieldId.trim())},
        );
      }
    }
    final farmIdx = farms.indexWhere((f) => f.id == farmId);
    if (farmIdx != -1) {
      farms[farmIdx].fields.removeWhere((f) => f.id == fieldId);
      if (farms[farmIdx].fields.isEmpty) {
        farms[farmIdx].areaHectares = 0.0;
        farms[farmIdx].notes = '';
      } else {
        farms[farmIdx].recalculateAreaFromFields();
        farms[farmIdx].notes = farms[farmIdx]
            .fields
            .map((f) => f.notes.trim())
            .where((n) => n.isNotEmpty)
            .join(' • ');
      }
      if (_currentUser != null) {
        await _cacheFarmsSnapshot(farms);
      }
      notifyListeners();
    }
  }

  // --- Temporary Mock Sensors (Screen 6 `agritech_9`) ---
  // Configured with explicit minThreshold / maxThreshold and agricultural rules.
  final List<SensorItemModel> sensors = [
    SensorItemModel(
      id: 'SEN-TMP-204',
      name: 'حساس درجة الحرارة (القطاع 1 - حقل البن الجنوبي)',
      shortName: 'حساس درجة الحرارة (حقل البن الجنوبي)',
      measurementType: 'درجة الحرارة الجوية (°C)',
      currentValue: '24.5',
      unit: '°C',
      idealRangeText: 'ضمن النطاق الموصى به (20°C - 27°C)',
      statusText: 'متصل ومستقر',
      isOnline: true,
      farmName: 'مزرعة البن الرئيسية',
      farmRegion: 'المرتفعات الغربية',
      lastUpdated: 'منذ 5 دقائق',
      protocol: 'LoRaWAN v1.2',
      updateInterval: 'كل 15 دقيقة',
      iconType: 'temp',
      minThreshold: 20.0,
      maxThreshold: 27.0,
      optimalRangeLabel: 'النطاق المثالي لأشجار البن (20° - 27°)',
      recentReadings: const [
        SensorReadingLogEntry(
          value: '24.5',
          unit: '°C',
          timeText: 'اليوم - 10:45 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
        SensorReadingLogEntry(
          value: '23.8',
          unit: '°C',
          timeText: 'اليوم - 09:45 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
        SensorReadingLogEntry(
          value: '21.2',
          unit: '°C',
          timeText: 'اليوم - 08:45 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
        SensorReadingLogEntry(
          value: '19.5',
          unit: '°C',
          timeText: 'اليوم - 07:45 ص',
          statusLabel: 'منخفض طفيف',
          isWarning: true,
        ),
      ],
    ),
    SensorItemModel(
      id: 'SEN-HUM-108',
      name: 'حساس رطوبة الهواء (القطاع 1 - حقل البن الجنوبي)',
      shortName: 'حساس رطوبة الهواء (حقل البن الجنوبي)',
      measurementType: 'الرطوبة النسبية للجو (%)',
      currentValue: '68',
      unit: '%',
      idealRangeText: 'ضمن النطاق الموصى به (50% - 70%)',
      statusText: 'متصل ومستقر',
      isOnline: true,
      farmName: 'مزرعة البن الرئيسية',
      farmRegion: 'المرتفعات الغربية',
      lastUpdated: 'منذ 8 دقائق',
      protocol: 'LoRaWAN v1.2',
      updateInterval: 'كل 15 دقيقة',
      iconType: 'humidity',
      minThreshold: 50.0,
      maxThreshold: 70.0,
      optimalRangeLabel: 'النطاق المثالي لرطوبة الجو (50% - 70%)',
      recentReadings: const [
        SensorReadingLogEntry(
          value: '68',
          unit: '%',
          timeText: 'اليوم - 10:45 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
        SensorReadingLogEntry(
          value: '70',
          unit: '%',
          timeText: 'اليوم - 09:45 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
        SensorReadingLogEntry(
          value: '73',
          unit: '%',
          timeText: 'اليوم - 08:45 ص',
          statusLabel: 'مرتفع نسبياً',
          isWarning: true,
        ),
        SensorReadingLogEntry(
          value: '65',
          unit: '%',
          timeText: 'اليوم - 07:45 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
      ],
    ),
    SensorItemModel(
      id: 'SEN-SOIL-312',
      name: 'حساس رطوبة التربة (القطاع 2 - حقل البن الشرقي)',
      shortName: 'حساس رطوبة التربة (حقل البن الشرقي)',
      measurementType: 'رطوبة التربة الحجمية (%)',
      currentValue: '24',
      unit: '%',
      idealRangeText: 'انخفاض عن النطاق الموصى به (30% - 50%)',
      statusText: 'متصل ومستقر',
      isOnline: true,
      farmName: 'مزرعة البن الرئيسية',
      farmRegion: 'المرتفعات الغربية',
      lastUpdated: 'منذ 12 دقيقة',
      protocol: 'LoRaWAN v1.2',
      updateInterval: 'كل 15 دقيقة',
      iconType: 'soil',
      minThreshold: 30.0,
      maxThreshold: 50.0,
      optimalRangeLabel: 'النطاق المطلوب لجذور البن (30% - 50%)',
      recentReadings: const [
        SensorReadingLogEntry(
          value: '24',
          unit: '%',
          timeText: 'اليوم - 10:30 ص',
          statusLabel: 'منخفض - يحتاج ري',
          isWarning: true,
        ),
        SensorReadingLogEntry(
          value: '27',
          unit: '%',
          timeText: 'اليوم - 10:00 ص',
          statusLabel: 'منخفض طفيف',
          isWarning: true,
        ),
        SensorReadingLogEntry(
          value: '32',
          unit: '%',
          timeText: 'اليوم - 09:30 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
        SensorReadingLogEntry(
          value: '35',
          unit: '%',
          timeText: 'اليوم - 09:00 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
      ],
    ),
    SensorItemModel(
      id: 'SEN-VLV-401',
      name: 'حساس تدفق شبكة الري (القطاع الغربي)',
      shortName: 'حساس تدفق شبكة الري (القطاع الغربي)',
      measurementType: 'معدل تدفق المياه (L/min)',
      currentValue: '0.0',
      unit: 'L/min',
      idealRangeText: 'المحبس مغلق / انقطاع إشارة',
      statusText: 'غير متصل',
      isOnline: false,
      farmName: 'مزرعة البن الرئيسية',
      farmRegion: 'المرتفعات الغربية',
      lastUpdated: 'منذ 30 دقيقة',
      protocol: 'LoRaWAN v1.2',
      updateInterval: 'كل 15 دقيقة',
      iconType: 'valve',
      minThreshold: 15.0,
      maxThreshold: 35.0,
      optimalRangeLabel: 'معدل التدفق القياسي لخط الري (15 - 35 L/min)',
      recentReadings: const [
        SensorReadingLogEntry(
          value: '0.0',
          unit: 'L/min',
          timeText: 'اليوم - 07:45 ص',
          statusLabel: 'انقطاع إشارة',
          isWarning: true,
        ),
        SensorReadingLogEntry(
          value: '22.4',
          unit: 'L/min',
          timeText: 'أمس - 06:00 م',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
        SensorReadingLogEntry(
          value: '23.1',
          unit: 'L/min',
          timeText: 'أمس - 12:00 م',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
        SensorReadingLogEntry(
          value: '21.8',
          unit: 'L/min',
          timeText: 'أمس - 06:00 ص',
          statusLabel: 'طبيعي',
          isWarning: false,
        ),
      ],
    ),
  ];

  // --- Temporary Mock Diagnosis History (Screens 8 & 9 `agritech_6`, `agritech_4`) ---
  final List<DiagnosisRecordModel> diagnosisHistory = [
    DiagnosisRecordModel(
      id: 'diag_1',
      diseaseName: 'صدأ أوراق البن',
      scientificName: 'Coffee Leaf Rust (Hemileia vastatrix)',
      statusLabel: 'إصابة مؤكدة',
      statusType: 'confirmed',
      farmName: 'مزرعة البن الرئيسية',
      timestamp: 'اليوم، 11:20 ص',
      confidencePercent: 94,
      actionSummary: 'إجراءات مقترحة (3)',
      badgeLabel: 'ميداني',
      thumbnailAsset: 'lib/assets/images/diag_thumb_rust.png',
      description:
          'فطر يصيب أوراق البن ويظهر على شكل بقع صفراء برتقالية مسحوقية على السطح السفلي للأوراق، ويؤدي إلى تساقطها وضعف المحصول. يعتبر من أخطر التحديات التي تهدد جودة حبوب القهوة وإنتاجية المصاطب الجبلية إذا لم يتم التدخل السريع.',
      severityLabel: 'متوسط إلى حاد',
      incubationLabel: '10 - 14 يوماً',
    ),
    DiagnosisRecordModel(
      id: 'diag_2',
      diseaseName: 'التبقع البني (Cercospora)',
      scientificName: 'Cercospora coffeicola',
      statusLabel: 'قيد المتابعة',
      statusType: 'followup',
      farmName: 'مزرعة المرتفعات',
      timestamp: 'أمس، 04:15 م',
      confidencePercent: 88,
      actionSummary: 'تسميد مقترح',
      badgeLabel: 'ميداني',
      thumbnailAsset: 'lib/assets/images/diag_thumb_cercospora.png',
      description:
          'بقع دائرية بنية ذات مركز فاتح وحواف داكنة تظهر على الأوراق نتيجة نقص التغذية النيتروجينية أو الإجهاد المائي الموضعي.',
      severityLabel: 'متوسط',
      incubationLabel: '7 - 10 أيام',
    ),
    DiagnosisRecordModel(
      id: 'diag_3',
      diseaseName: 'أوراق سليمة - لا توجد إصابة',
      scientificName: 'Coffea arabica (Healthy Foliage)',
      statusLabel: 'سليمة',
      statusType: 'healthy',
      farmName: 'حقل البن الشرقي',
      timestamp: '22 أكتوبر',
      confidencePercent: 96,
      actionSummary: 'محصول واعد',
      badgeLabel: 'سليم',
      thumbnailAsset: 'lib/assets/images/diag_thumb_healthy.png',
      description:
          'الأوراق تتمتع بحيوية عالية ولون أخضر داكن متجانس مع خلوّها من أي مؤشرات فطرية أو حشرية.',
      severityLabel: 'لا يوجد خطر',
      incubationLabel: '-',
    ),
  ];

  // --- Temporary Mock Agricultural Recommendations (Screen 10 `agritech_7`) ---
  final List<RecommendationModel> recommendations = [
    RecommendationModel(
      id: 'rec_1',
      title: 'توصية ري عاجلة - قطاع النخيل الغربي',
      sectorAndTime: 'قطاع A2 • منذ 25 دقيقة',
      priority: 'عاجلة',
      metricTitle: 'رطوبة التربة الحالية:',
      metricValue: '18% VWC',
      metricTarget: '(الهدف: 32%)',
      diagnosisText:
          'انخفاض رطوبة التربة عن الحد الأدنى المسموح به للنخيل المثمر بسبب ارتفاع التبخر الميداني. هناك خطر حدوث إجهاد مائي يؤثر على عقد الثمار.',
      actionText:
          'تشغيل نظام الري بالتنقيط للقطاع الغربي لمدة 45 دقيقة فوراً (معدل تدفق 120 لتر/شجرة) قبل اشتداد حرارة الظهيرة.',
      actionButtonLabel: 'تنفيذ الري وتوثيق الإجراء',
      categoryType: 'water',
    ),
    RecommendationModel(
      id: 'rec_2',
      title: 'تعديل جدول التسميد - حقل البن الجنوبي',
      sectorAndTime: 'قطاع C1 • منذ ساعة واحدة',
      priority: 'متوسطة',
      metricTitle: 'درجة حرارة الحقل:',
      metricValue: '28.5°C',
      metricTarget: '(النيتروجين: منخفض)',
      diagnosisText:
          'تحليل العناصر المغذية أظهر انخفاضاً تدريجياً في مستوى النيتروجين المتاح في منطقة الجذور مع بدء مرحلة تكوين حبوب البن.',
      actionText:
          'إضافة محلول نترات البوتاسيوم بتركيز 2.5 جم/لتر مع ري المساء لتفادي تبخر الأسمدة وتعزيز الامتصاص.',
      actionButtonLabel: 'تأكيد جدولة التسميد',
      categoryType: 'fertilizer',
    ),
    RecommendationModel(
      id: 'rec_3',
      title: 'متابعة رطوبة الهواء - حقل البن الجنوبي',
      sectorAndTime: 'القطاع 1 • منذ ساعتين',
      priority: 'عاجلة',
      metricTitle: 'رطوبة الهواء النسبية:',
      metricValue: '74% RH',
      metricTarget: '(النطاق الموصى به: 50% - 70%)',
      diagnosisText:
          'ارتفاع رطوبة الهواء المحيطة بأشجار البن عن النطاق المثالي، مما يستدعي مراقبة التهوية الطبيعية بين المدرجات لتفادي نشاط الفطريات.',
      actionText:
          'تفقد تصريف الهواء الطبيعي والتحقق من حالة رطوبة أوراق البن واتباع الإجراءات الوقائية المعتمدة.',
      actionButtonLabel: 'تأكيد المراجعة الحقلية',
      categoryType: 'air',
    ),
  ];

  void completeRecommendation(String id) {
    final idx = recommendations.indexWhere((r) => r.id == id);
    if (idx != -1) {
      recommendations[idx].isCompleted = true;
      notifyListeners();
    }
  }

  // --- Temporary Mock Products (Screen 12 `agritech_5`) ---
  final List<ProductModel> products = [
    ProductModel(
      id: 'prod_1',
      name: 'بن حرازي مجفف طبيعي',
      category: 'بن مختص',
      originBadge: 'حرازي',
      description:
          'محصول حرازي غني بالنكهات الفاكهية والشوكولاتة من مرتفعات حراز.',
      quantity: 80,
      unit: 'كجم',
      price: 50,
      currency: '\$',
      farmName: 'مزرعة حقل البن الشرقي - مناخة',
      location: 'مناخة، صنعاء، اليمن',
      addedDate: '15 أكتوبر 2024',
      status: 'منشور',
      imageAsset: 'lib/assets/images/product_thumb_harazi.png',
      galleryAssets: const [
        'lib/assets/images/product_thumb_harazi.png',
        'lib/assets/images/product_thumb_yafei.png',
        'lib/assets/images/farm_banner_2.png',
      ],
      reservations: const [
        ProductReservationModel(
          buyerName: 'مقهى السحاب - الرياض',
          quantityLabel: 'كمية الحجز: 50 كجم',
          status: 'قيد المعالجة',
          isConfirmed: false,
        ),
        ProductReservationModel(
          buyerName: 'محمصة الأصالة - صنعاء',
          quantityLabel: 'كمية الحجز: 25 كجم',
          status: 'مؤكد',
          isConfirmed: true,
        ),
      ],
    ),
    ProductModel(
      id: 'prod_2',
      name: 'بن مطري محمص خفيف',
      category: 'بن محمص',
      originBadge: 'مطري',
      description:
          'تحميص مخصص للفلتر والإسبريسو، قوام متوازن وحمضية فاكهية لطيفة.',
      quantity: 40,
      unit: 'كجم',
      price: 38,
      currency: '\$',
      farmName: 'مزرعة وادي بني مطر',
      location: 'بني مطر، صنعاء، اليمن',
      addedDate: '18 أكتوبر 2024',
      status: 'بانتظار المراجعة',
      imageAsset: 'lib/assets/images/product_thumb_harazi.png',
      galleryAssets: const [
        'lib/assets/images/product_thumb_harazi.png',
        'lib/assets/images/farm_banner_3.png',
      ],
      reservations: const [],
    ),
    ProductModel(
      id: 'prod_3',
      name: 'بن يافعي درجة أولى',
      category: 'بن أخضر مجفف',
      originBadge: 'يافعي',
      description:
          'حبوب بن يافعي أصيلة مختارة يدوياً من أعالي المدرجات الجبلية.',
      quantity: 120,
      unit: 'كجم',
      price: 60,
      currency: '\$',
      farmName: 'مزرعة البن الرئيسية - المرتفعات الغربية (حرض)',
      location: 'المرتفعات الغربية، حرض، اليمن',
      addedDate: '20 أكتوبر 2024',
      status: 'منشور',
      imageAsset: 'lib/assets/images/product_thumb_yafei.png',
      galleryAssets: const [
        'lib/assets/images/product_thumb_yafei.png',
        'lib/assets/images/product_thumb_harazi.png',
        'lib/assets/images/farm_banner_1.png',
      ],
      reservations: const [
        ProductReservationModel(
          buyerName: 'شركة القهوة المختصة - جدة',
          quantityLabel: 'كمية الحجز: 60 كجم',
          status: 'مؤكد',
          isConfirmed: true,
        ),
        ProductReservationModel(
          buyerName: 'محمصة القمة - عدن',
          quantityLabel: 'كمية الحجز: 30 كجم',
          status: 'قيد المعالجة',
          isConfirmed: false,
        ),
      ],
    ),
  ];

  /// Online-only for authenticated farmers: marketplace `POST /products` lacks
  /// server-side `client_event_id` deduplication, requires server-authoritative
  /// moderation initialization (`publication_status = 'pending'`), and pairs
  /// with multipart image uploads.
  void addProduct(ProductModel product) {
    if (_currentUser != null && farms.isNotEmpty) {
      final matchingFarm = farms.firstWhere(
        (f) => f.name == product.farmName,
        orElse: () => farms.first,
      );
      unawaited(() async {
        try {
          final created = await _domainApi.createProduct(
            farmId: matchingFarm.id,
            product: product,
          );
          products.insert(0, created);
          notifyListeners();
        } catch (_) {}
      }());
      return;
    }

    products.insert(0, product);
    // Sync farmer-submitted product into the Admin review queue as 'pending'
    adminProducts.insert(
      0,
      AdminProductItemModel(
        id: product.id,
        code: '#PR${117 + adminProducts.length}',
        name: product.name,
        category: product.category,
        shortDescription: product.description,
        fullDescription: product.description,
        farmerName: userFullName,
        farmName: product.farmName,
        farmLocation: product.location,
        farmArea: '2.5 هكتار',
        farmCropType: product.originBadge,
        addedDate: product.addedDate,
        publishedDate: '-',
        priceLabel: '${product.price.toInt()} ${product.currency}',
        quantityLabel: '${product.quantity.toInt()} ${product.unit}',
        viewsCount: 0,
        reviewStatus: 'pending',
        isPublishedOnPlatform: false,
        imageAsset:
            product.imageAsset ?? 'lib/assets/images/product_thumb_harazi.png',
        galleryAssets: product.allImages.isNotEmpty
            ? product.allImages
            : const ['lib/assets/images/product_thumb_harazi.png'],
        farmImageAsset: 'lib/assets/images/farm_banner_1.png',
      ),
    );
    notifyListeners();
  }

  Map<String, dynamic> _buildOfflineProductUpdatePayload(
    int productId,
    ProductModel product,
  ) {
    final unit = switch (product.unit.trim()) {
      'كجم' || 'kg' => 'kg',
      'جم' || 'g' => 'g',
      'لتر' || 'liter' => 'liter',
      'صندوق' || 'box' => 'box',
      _ => 'unit',
    };
    return {
      'product_id': productId,
      'product_name': product.name,
      'description': product.description,
      'price': (product.price * 100).round(),
      'currency': product.currency == 'USD' ? 'USD' : 'YER',
      'available_quantity': AgriTechApiService.toScaledQuantity(
        product.quantity,
      ),
      'unit_of_measure': unit,
      'processing_method': product.category,
      'agricultural_region': product.location,
    };
  }

  /// Updates an existing server-backed product (`PATCH /products/{id}`).
  /// Safely queues `product:update` offline on network loss; Laravel's model
  /// hook enforces `approved -> pending` re-moderation authoritatively on sync.
  void updateProduct(String id, ProductModel updated) {
    final idx = products.indexWhere((p) => p.id == id);
    if (idx != -1) {
      products[idx] = updated;
      notifyListeners();
    }
    if (_currentUser != null && _isServerIntId(id)) {
      unawaited(() async {
        try {
          final remote = await _domainApi.updateProduct(
            productId: id,
            product: updated,
          );
          final i = products.indexWhere((p) => p.id == id);
          if (i != -1) {
            products[i] = remote;
            notifyListeners();
          }
        } on ApiException catch (e) {
          if (e.statusCode == null) {
            await queueOfflineMutation(
              entityType: 'product',
              operation: 'update',
              payload: _buildOfflineProductUpdatePayload(
                int.parse(id.trim()),
                updated,
              ),
            );
          }
        } catch (_) {}
      }());
    }
  }

  // --- Admin Management & Product Moderation Operations ---

  AdminProductItemModel get selectedAdminProduct {
    final idx = adminProducts.indexWhere((p) => p.id == selectedAdminProductId);
    if (idx != -1) return adminProducts[idx];
    if (adminProducts.isNotEmpty) return adminProducts.first;
    return AdminProductItemModel(
      id: '0',
      code: '-',
      name: 'لا يوجد منتج محدد',
      category: '-',
      shortDescription: '-',
      fullDescription: '-',
      farmerName: '-',
      farmName: '-',
      farmLocation: '-',
      farmArea: '-',
      farmCropType: '-',
      addedDate: '-',
      publishedDate: '-',
      priceLabel: '0',
      quantityLabel: '0',
      viewsCount: 0,
      reviewStatus: 'pending',
      isPublishedOnPlatform: false,
      imageAsset: 'lib/assets/images/product_thumb_harazi.png',
      galleryAssets: const [],
      farmImageAsset: 'lib/assets/images/farm_banner_1.png',
    );
  }

  void selectAdminProduct(String productId) {
    selectedAdminProductId = productId;
    notifyListeners();
  }

  void approveAdminProduct(String productId) {
    final idx = adminProducts.indexWhere((p) => p.id == productId);
    if (idx != -1) {
      adminProducts[idx]
        ..reviewStatus = 'approved'
        ..isPublishedOnPlatform = true;
      notifyListeners();
    }
    if (_currentUser != null) {
      unawaited(
        _domainApi
            .moderateAdminProduct(
              productId: productId,
              publicationStatus: 'approved',
            )
            .catchError((_) {}),
      );
    }
  }

  void rejectAdminProduct(String productId) {
    final idx = adminProducts.indexWhere((p) => p.id == productId);
    if (idx != -1) {
      adminProducts[idx]
        ..reviewStatus = 'rejected'
        ..isPublishedOnPlatform = false;
      notifyListeners();
    }
    if (_currentUser != null) {
      unawaited(
        _domainApi
            .moderateAdminProduct(
              productId: productId,
              publicationStatus: 'rejected',
            )
            .catchError((_) {}),
      );
    }
  }

  void toggleAdminProductPublication(String productId) {
    final idx = adminProducts.indexWhere((p) => p.id == productId);
    if (idx != -1) {
      final item = adminProducts[idx];
      item.isPublishedOnPlatform = !item.isPublishedOnPlatform;
      if (item.isPublishedOnPlatform && item.reviewStatus == 'pending') {
        item.reviewStatus = 'approved';
      }
      notifyListeners();
      if (_currentUser != null) {
        unawaited(
          _domainApi
              .moderateAdminProduct(
                productId: productId,
                publicationStatus:
                    item.isPublishedOnPlatform ? 'approved' : 'suspended',
              )
              .catchError((_) {}),
        );
      }
    }
  }

  void updateAdminProductDetails(
    String productId, {
    required String name,
    required String priceLabel,
    required String quantityLabel,
    required String category,
    required String description,
  }) {
    final idx = adminProducts.indexWhere((p) => p.id == productId);
    if (idx != -1) {
      adminProducts[idx]
        ..name = name
        ..priceLabel = priceLabel
        ..quantityLabel = quantityLabel
        ..category = category
        ..shortDescription = description
        ..fullDescription = description;
      notifyListeners();
    }
  }

  void deleteAdminProduct(String productId) {
    adminProducts.removeWhere((p) => p.id == productId);
    if (adminProducts.isNotEmpty &&
        !adminProducts.any((p) => p.id == selectedAdminProductId)) {
      selectedAdminProductId = adminProducts.first.id;
    }
    notifyListeners();
    if (_currentUser != null) {
      unawaited(_domainApi.deleteAdminProduct(productId).catchError((_) {}));
    }
  }

  void addAdminDevice({
    required String id,
    required String title,
    required String technicalDescription,
    required String deviceType,
    required String farmName,
  }) {
    if (_currentUser != null) {
      unawaited(() async {
        try {
          final created = await _domainApi.createAdminDevice(
            deviceCode: id.replaceAll('#', ''),
            deviceName: title,
          );
          adminDevices.insert(0, created);
          notifyListeners();
        } catch (_) {}
      }());
      return;
    }
    adminDevices.insert(
      0,
      AdminDeviceItemModel(
        id: id.startsWith('#') ? id : '#$id',
        title: title,
        technicalDescription: technicalDescription,
        deviceType: deviceType,
        farmName: farmName,
        lastSyncDate: '2026-11-28',
        status: 'connected',
        batteryPercent: 100,
        imageAsset: deviceType == 'sensor'
            ? 'lib/assets/images/diag_thumb_healthy.png'
            : 'lib/assets/images/farm_banner_1.png',
      ),
    );
    notifyListeners();
  }

  void updateAdminDeviceStatus(String id, String newStatus) {
    final idx = adminDevices.indexWhere((d) => d.id == id);
    if (idx != -1) {
      adminDevices[idx].status = newStatus;
      notifyListeners();
    }
    if (_currentUser != null) {
      final apiStatus = switch (newStatus) {
        'connected' => 'active',
        'maintenance' => 'maintenance',
        _ => 'inactive',
      };
      unawaited(
        _domainApi
            .updateAdminDeviceStatus(deviceId: id, status: apiStatus)
            .catchError((_) {}),
      );
    }
  }

  void updateAdminFarmerStatus(String farmerId, String newStatus) {
    final idx = adminFarmers.indexWhere((f) => f.id == farmerId);
    if (idx != -1) {
      adminFarmers[idx].status = newStatus;
      notifyListeners();
    }
    if (_currentUser != null) {
      final apiStatus = newStatus == 'active' ? 'active' : 'suspended';
      unawaited(
        _domainApi
            .updateUserAccountStatus(userId: farmerId, accountStatus: apiStatus)
            .catchError((_) {}),
      );
    }
  }

  void addAdminDisease({
    required String nameAr,
    required String scientificName,
    required String category,
    required String severity,
    required String symptoms,
    required String incubationPeriod,
  }) {
    if (_currentUser != null) {
      unawaited(() async {
        try {
          final created = await _domainApi.createAdminDisease(
            nameAr: nameAr,
            nameEn: scientificName,
            scientificName: scientificName,
            description: symptoms,
          );
          adminDiseases.insert(0, created);
          notifyListeners();
        } catch (_) {}
      }());
      return;
    }
    adminDiseases.insert(
      0,
      AdminDiseaseModel(
        id: 'DIS-0${adminDiseases.length + 1}',
        nameAr: nameAr,
        scientificName: scientificName,
        category: category,
        severity: severity,
        symptoms: symptoms,
        incubationPeriod: incubationPeriod,
        linkedTreatmentsCount: 1,
        thumbnailAsset: 'lib/assets/images/diag_thumb_rust.png',
      ),
    );
    notifyListeners();
  }

  void deleteAdminDisease(String id) {
    adminDiseases.removeWhere((d) => d.id == id);
    notifyListeners();
    if (_currentUser != null) {
      unawaited(_domainApi.deleteAdminDisease(id).catchError((_) {}));
    }
  }

  void addAdminTreatment({
    required String title,
    required String targetDiseaseName,
    required String type,
    required String dosage,
    required String applicationMethod,
    required String safetyInterval,
  }) {
    if (_currentUser != null) {
      final apiType = type.contains('كيميائي')
          ? 'chemical'
          : (type.contains('وقائي') ? 'preventive' : 'organic');
      unawaited(() async {
        try {
          final created = await _domainApi.createAdminTreatment(
            treatmentName: title,
            treatmentType: apiType,
          );
          adminTreatments.insert(0, created);
          notifyListeners();
        } catch (_) {}
      }());
      return;
    }
    adminTreatments.insert(
      0,
      AdminTreatmentModel(
        id: 'TRT-0${adminTreatments.length + 1}',
        title: title,
        targetDiseaseName: targetDiseaseName,
        type: type,
        dosage: dosage,
        applicationMethod: applicationMethod,
        safetyInterval: safetyInterval,
      ),
    );
    notifyListeners();
  }

  void deleteAdminTreatment(String id) {
    adminTreatments.removeWhere((t) => t.id == id);
    notifyListeners();
    if (_currentUser != null) {
      unawaited(_domainApi.deleteAdminTreatment(id).catchError((_) {}));
    }
  }

  void addAdminRule({
    required String title,
    required String sensorCategory,
    required String parameterName,
    required double minThreshold,
    required double maxThreshold,
    required String unit,
    required String priority,
    required String recommendationText,
  }) {
    if (_currentUser != null) {
      unawaited(() async {
        try {
          final created = await _domainApi.createAdminRule(
            ruleName: title,
            metricType: parameterName,
            minThreshold: minThreshold,
            maxThreshold: maxThreshold,
          );
          adminRules.insert(0, created);
          notifyListeners();
        } catch (_) {}
      }());
      return;
    }
    final nextNum = 14 + adminRules.length;
    adminRules.insert(
      0,
      AdminRuleModel(
        id: 'RULE-$nextNum',
        code: '#R0$nextNum',
        title: title,
        sensorCategory: sensorCategory,
        parameterName: parameterName,
        minThreshold: minThreshold,
        maxThreshold: maxThreshold,
        unit: unit,
        priority: priority,
        recommendationText: recommendationText,
      ),
    );
    notifyListeners();
  }

  void toggleAdminRuleActive(String id) {
    final idx = adminRules.indexWhere((r) => r.id == id);
    if (idx != -1) {
      adminRules[idx].isActive = !adminRules[idx].isActive;
      notifyListeners();
    }
  }

  void deleteAdminRule(String id) {
    adminRules.removeWhere((r) => r.id == id);
    notifyListeners();
    if (_currentUser != null) {
      unawaited(_domainApi.deleteAdminRule(id).catchError((_) {}));
    }
  }

  void addAdminContentReference({
    required String title,
    required String category,
    required String authorOrSource,
    required String summary,
  }) {
    if (_currentUser != null) {
      final refType = category.contains('مرض')
          ? 'disease'
          : (category.contains('علاج') ? 'treatment' : 'general');
      unawaited(() async {
        try {
          final created = await _domainApi.createAdminReference(
            title: title,
            publisher: authorOrSource,
            referenceType: refType,
            notes: summary,
          );
          adminContentReferences.insert(0, created);
          notifyListeners();
        } catch (_) {}
      }());
      return;
    }
    adminContentReferences.insert(
      0,
      AdminContentReferenceModel(
        id: 'CNT-0${adminContentReferences.length + 1}',
        title: title,
        category: category,
        authorOrSource: authorOrSource,
        summary: summary,
        publishedDate: '2026-11-28',
        viewsCount: 1,
      ),
    );
    notifyListeners();
  }

  void toggleAdminContentPublished(String id) {
    final idx = adminContentReferences.indexWhere((c) => c.id == id);
    if (idx != -1) {
      final nextVal = !adminContentReferences[idx].isPublished;
      adminContentReferences[idx].isPublished = nextVal;
      notifyListeners();
      if (_currentUser != null) {
        unawaited(
          _domainApi
              .updateAdminReferenceActive(referenceId: id, isActive: nextVal)
              .catchError((_) {}),
        );
      }
    }
  }

  void deleteAdminContentReference(String id) {
    adminContentReferences.removeWhere((c) => c.id == id);
    notifyListeners();
    if (_currentUser != null) {
      unawaited(_domainApi.deleteAdminReference(id).catchError((_) {}));
    }
  }

  void verifyAdminDiagnosisLog(String id, {String? adminNote}) {
    final idx = adminDiagnosisLogs.indexWhere((d) => d.id == id);
    if (idx != -1) {
      adminDiagnosisLogs[idx].isVerifiedByAdmin = true;
      adminDiagnosisLogs[idx].statusLabel = 'موثق';
      if (adminNote != null && adminNote.trim().isNotEmpty) {
        adminDiagnosisLogs[idx].adminNote = adminNote.trim();
      }
      notifyListeners();
      if (_currentUser != null) {
        unawaited(
          _domainApi
              .verifyAdminDiagnosis(
                caseId: id,
                verificationStatus: 'verified',
                note: adminNote,
              )
              .catchError((_) {}),
        );
      }
    }
  }

  void createAdminCustomReport({
    required String title,
    required String scope,
    required String periodLabel,
  }) {
    adminCustomReports.insert(
      0,
      AdminCustomReportModel(
        id: 'REP-0${adminCustomReports.length + 1}',
        title: title,
        scope: scope,
        periodLabel: periodLabel,
        createdAt: '2026-11-28',
      ),
    );
    notifyListeners();
  }

  void updateAdminSystemSettings({
    int? minConfidenceThreshold,
    bool? autoFlagLowConfidence,
    int? sensorSyncIntervalMinutes,
    int? offlineAlertThresholdMinutes,
    bool? requireProductApprovalBeforePublish,
    bool? notifyFarmerOnProductReview,
  }) {
    if (minConfidenceThreshold != null) {
      adminSystemSettings.minConfidenceThreshold = minConfidenceThreshold;
    }
    if (autoFlagLowConfidence != null) {
      adminSystemSettings.autoFlagLowConfidence = autoFlagLowConfidence;
    }
    if (sensorSyncIntervalMinutes != null) {
      adminSystemSettings.sensorSyncIntervalMinutes = sensorSyncIntervalMinutes;
    }
    if (offlineAlertThresholdMinutes != null) {
      adminSystemSettings.offlineAlertThresholdMinutes =
          offlineAlertThresholdMinutes;
    }
    if (requireProductApprovalBeforePublish != null) {
      adminSystemSettings.requireProductApprovalBeforePublish =
          requireProductApprovalBeforePublish;
    }
    if (notifyFarmerOnProductReview != null) {
      adminSystemSettings.notifyFarmerOnProductReview =
          notifyFarmerOnProductReview;
    }
    notifyListeners();
  }
}

/// InheritedNotifier providing [AppState] across the widget tree.
class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required super.notifier,
    required super.child,
  });

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null && scope.notifier != null, 'AppStateScope not found');
    return scope!.notifier!;
  }

  static AppState? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppStateScope>()
        ?.notifier;
  }
}
