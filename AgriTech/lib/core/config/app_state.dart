import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/auth_service.dart';
import '../../features/auth/data/social_auth_provider_client.dart';
import '../../models/admin_models.dart';
import '../../models/agritech_models.dart';
import '../../models/iot_models.dart';
import '../../routes/app_routes.dart';
import '../../services/ai/coffee_classifier_service.dart';
import '../../services/api/agritech_api_service.dart';
import '../../services/api/support_api_service.dart';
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
import '../localization/app_strings.dart';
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
    AppDatabase? appDatabase,
    Esp32ConnectivityDriver? esp32ConnectivityDriver,
    SyncEngine? syncEngine,
    FcmNotificationService? fcmService,
  }) : _activeRole = initialRole,
       _useSecurePrefs = tokenStorage == null {
    final resolvedStorage = tokenStorage ?? FlutterSecureTokenStorage();
    _apiClient = apiClient ?? ApiClient(tokenStorage: resolvedStorage);
    _apiClient.setUnauthorizedHandler(handleSessionExpired);
    _domainApi = AgriTechApiService(apiClient: _apiClient);
    supportApi = SupportApiService(apiClient: _apiClient);
    _appDb = appDatabase ?? AppDatabase.instance;
    esp32Connectivity = esp32ConnectivityDriver ?? Esp32ConnectivityService();
    iotRepository = IoTRepository(apiClient: _apiClient, database: _appDb);
    this.syncEngine =
        syncEngine ??
        SyncEngine(
          database: _appDb,
          apiClient: _apiClient,
          connectivityDriver: esp32Connectivity,
          iotRepository: iotRepository,
          onStatusChanged: _handleSyncStatusChanged,
          onAuthExpired: handleSessionExpired,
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

  late final ApiClient _apiClient;
  late final AgriTechApiService _domainApi;
  late final SupportApiService supportApi;
  late final AuthRepository _authRepository;
  late final AppDatabase _appDb;
  late final IoTRepository iotRepository;
  late final Esp32ConnectivityDriver esp32Connectivity;
  late final SyncEngine syncEngine;
  late final FcmNotificationService fcmService;

  AppDatabase get database => _appDb;
  SyncEngineStatus get syncStatus => syncEngine.status;
  int pendingSyncCount = 0;

  void _handleSyncStatusChanged(SyncEngineStatus status) {
    pendingSyncCount = status.totalUnsynced;
    notifyListeners();
  }

  Future<SyncRunResult> syncPendingNow({bool ignoreBackoff = false}) async {
    final result = await syncEngine.synchronizeNow(
      ignoreBackoff: ignoreBackoff,
    );
    pendingSyncCount = syncStatus.totalUnsynced;
    notifyListeners();
    return result;
  }

  /// Fetches permanently failed sync items (`retry_count >= 99`) for user inspection.
  Future<List<SyncQueueItem>> fetchPermanentFailedSyncItems() {
    return _appDb.fetchPermanentFailedSyncItems();
  }

  /// Dismisses a single permanently failed sync item and refreshes queue counters.
  Future<int> dismissPermanentFailedSyncItem(int id) async {
    final deleted = await _appDb.dismissPermanentFailedSyncItem(id);
    if (deleted > 0) {
      await syncEngine.refreshQueueMetrics();
      pendingSyncCount = syncStatus.totalUnsynced;
      notifyListeners();
    }
    return deleted;
  }

  @override
  void dispose() {
    fcmService.dispose();
    syncEngine.stopAutoSyncMonitor();
    super.dispose();
  }

  List<SensorTypeModel> iotSensorTypes = [];
  List<Esp32DeviceModel> iotDevices = [];
  List<IoTSensorModel> iotSensors = [];
  int activeAgriculturalRulesCount = 0;
  bool agriculturalRulesLoaded = false;
  bool isLoadingIoT = false;
  String? iotErrorMessage;
  bool iotDataFromCache = false;
  DateTime? iotLastSyncedUtc;

  late final bool _useSecurePrefs;
  bool isSyncingData = false;
  bool isServerReachable = true;
  static const String appVersionLabel = '1.0.0+1';
  static const String privacyPolicyVersion = '1.0-draft';
  static const String termsOfUseVersion = '1.0-draft';
  static const String _consentKeyPrefix = 'privacy_terms_consent_user_';
  static const _prefsStorage = FlutterSecureStorage();
  final Map<int, ({String privacyVersion, String termsVersion})>
      _consentCacheByUserId = {};
  Map<String, dynamic> adminSummary = const {};
  Map<String, dynamic> adminReportsOverview = const {};

  AuthStatus _authStatus = AuthStatus.initial;
  AuthUser? _currentUser;
  bool _isAuthLoading = false;
  String? _authErrorMessage;
  bool _sessionExpired = false;
  VoidCallback? onSessionExpiredRedirect;

  ThemeMode _themeMode = ThemeMode.light;
  String _languageCode = 'ar';
  bool _hasExplicitLocalLanguage = false;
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

  // Plant Disease Diagnosis image & inference state (Screen 7 `agritech_14`)
  String? capturedOriginalImagePath;
  String? preprocessedModelImagePath;
  int? capturedCropSizePx;
  String? diagnosisImageSource; // 'camera' | 'gallery'
  bool isDiagnosisImageConfirmed = false;
  bool isRunningDiagnosis = false;
  DiagnosisRecordModel? activeDiagnosisResult;
  final CoffeeClassifierService _classifier = CoffeeClassifierService();

  // Temporary local mock support requests (Screen 14/15 Support Modal)
  final List<Map<String, String>> localSupportRequests = [];
  final List<Map<String, dynamic>> notifications = [];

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

  void _applyAuthUser(AuthUser user) {
    _currentUser = user;
    _activeRole = user.role;
    _authStatus = AuthStatus.authenticated;
    _authErrorMessage = null;
    _sessionExpired = false;
    userFullName = user.fullName;
    userEmail = user.email;
    userPhone = user.hasPhone ? user.phone! : '';
    userRole = user.role.labelAr;
    if (user.farmerProfile?.governorate != null &&
        user.farmerProfile!.governorate!.trim().isNotEmpty) {
      userGovernorate = user.farmerProfile!.governorate!.trim();
    }
    if (user.farmerProfile?.district != null &&
        user.farmerProfile!.district!.trim().isNotEmpty) {
      userDistrict = user.farmerProfile!.district!.trim();
    }
    if (user.role == UserRole.admin) {
      unawaited(_loadAdminSavedLocation(user.userId));
    }
    if (!_hasExplicitLocalLanguage &&
        (user.preferredLanguage == 'ar' || user.preferredLanguage == 'en')) {
      _languageCode = user.preferredLanguage;
      AppStrings.activeLanguageCode = _languageCode;
    } else if (_hasExplicitLocalLanguage &&
        user.preferredLanguage != _languageCode) {
      unawaited(
        _authRepository
            .updatePreferences(preferredLanguage: _languageCode)
            .then<void>((u) {
              _currentUser = u;
            })
            .catchError((_) {}),
      );
    }
    _agriculturalNotifications = user.notificationsEnabled;
    _clearDomainCollections();
    syncEngine.clearAuthPaused();
    syncEngine.startAutoSyncMonitor();
    unawaited(syncEngine.refreshQueueMetrics());
    unawaited(syncFromServer());
    // Safely register device FCM token after login or session restoration.
    unawaited(fcmService.registerCurrentDeviceToken());
  }

  void _clearDomainCollections() {
    farms.clear();
    sensors.clear();
    recommendations.clear();
    products.clear();
    diagnosisHistory.clear();
    notifications.clear();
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
    iotSensorTypes = [];
    iotDevices = [];
    iotSensors = [];
    iotErrorMessage = null;
    iotDataFromCache = false;
    iotLastSyncedUtc = null;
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
      if (user.isFarmer) {
        await _syncFarmerData();
      } else if (user.isAdmin) {
        await _syncAdminData();
      }
      final now = TimeOfDay.now();
      final hour = now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod;
      final min = now.minute.toString().padLeft(2, '0');
      final period = now.period == DayPeriod.am ? 'ص' : 'م';
      _lastSyncText = 'اليوم، $hour:$min $period';
    } finally {
      isSyncingData = false;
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
    } catch (_) {}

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
      activeAgriculturalRulesCount =
          await _domainApi.fetchActiveAgriculturalRulesCount();
      agriculturalRulesLoaded = true;
    } catch (_) {}

    try {
      final fetchedProducts = await _domainApi.fetchFarmerProducts();
      final reservationsByProduct = <String, List<ProductReservationModel>>{};
      try {
        final orderDetails = await _domainApi.fetchFarmerOrderDetails();
        for (final row in orderDetails) {
          final prodId = (row['product_id'] ?? '').toString();
          if (prodId.isEmpty) continue;
          final order = row['reservation_order'] is Map
              ? Map<String, dynamic>.from(row['reservation_order'] as Map)
              : <String, dynamic>{};
          final buyer = order['buyer'] is Map
              ? Map<String, dynamic>.from(order['buyer'] as Map)
              : <String, dynamic>{};
          final buyerName = (buyer['full_name'] ?? 'مشتري').toString();
          final rawStatus = (row['item_status'] ?? 'pending').toString();
          final statusAr = switch (rawStatus) {
            'confirmed' => 'مؤكد',
            'completed' => 'مكتمل',
            'cancelled' => 'ملغي',
            'expired' => 'منتهي',
            _ => 'بانتظار التأكيد',
          };
          final qty = row['requested_quantity'] ?? 0;
          reservationsByProduct
              .putIfAbsent(prodId, () => [])
              .add(
                ProductReservationModel(
                  buyerName: buyerName,
                  quantityLabel: '$qty',
                  status: statusAr,
                  isConfirmed:
                      rawStatus == 'confirmed' || rawStatus == 'completed',
                  orderDetailId: (row['order_detail_id'] ?? '').toString(),
                  productId: prodId,
                  rawStatus: rawStatus,
                ),
              );
        }
      } catch (_) {}
      for (final p in fetchedProducts) {
        p.reservations = reservationsByProduct[p.id] ?? const [];
      }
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

    try {
      final fetchedNotifications = await _domainApi.fetchNotifications();
      notifications
        ..clear()
        ..addAll(fetchedNotifications);
    } catch (_) {}
  }

  bool isLoadingAdminProducts = false;
  String? adminProductsError;

  Future<void> refreshAdminProducts({bool silent = false}) async {
    if (_currentUser == null) return;
    if (!silent) {
      isLoadingAdminProducts = true;
      adminProductsError = null;
      notifyListeners();
    }
    try {
      final list = await _domainApi.fetchAdminProducts();
      adminProducts
        ..clear()
        ..addAll(list);
      adminProductsError = null;
      if (adminProducts.isNotEmpty &&
          !adminProducts.any((p) => p.id == selectedAdminProductId)) {
        selectedAdminProductId = adminProducts.first.id;
      }
    } on ApiException catch (e) {
      adminProductsError = e.userMessageAr;
    } catch (e) {
      debugPrint('Failed to fetch admin products: $e');
      adminProductsError =
          'تعذر تحميل قائمة المنتجات من الخادم. يرجى المحاولة مجدداً.';
    } finally {
      isLoadingAdminProducts = false;
      notifyListeners();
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
      refreshAdminProducts(silent: true),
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
      () async {
        try {
          final fetchedNotifications = await _domainApi.fetchNotifications();
          notifications
            ..clear()
            ..addAll(fetchedNotifications);
        } catch (_) {}
      }(),
    ]);
  }

  int get unreadNotificationCount =>
      notifications.where((n) => n['read_status'] == 'unread').length;

  Future<void> refreshNotifications() async {
    if (_currentUser == null) return;
    try {
      final fetched = await _domainApi.fetchNotifications();
      notifications
        ..clear()
        ..addAll(fetched);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markNotificationRead(int notificationId) async {
    if (_currentUser == null) return;
    await _domainApi.markNotificationRead(notificationId);
    for (final n in notifications) {
      final id = (n['notification_id'] as num?)?.toInt() ??
          int.tryParse('${n['notification_id'] ?? ''}');
      if (id == notificationId) {
        n['read_status'] = 'read';
        break;
      }
    }
    notifyListeners();
  }

  Future<void> markAllNotificationsRead() async {
    if (_currentUser == null) return;
    await _domainApi.markAllNotificationsRead();
    for (final n in notifications) {
      n['read_status'] = 'read';
    }
    notifyListeners();
  }

  bool _isConnectivityFailure(ApiException e) {
    return e.type == ApiErrorType.network || e.type == ApiErrorType.timeout;
  }

  /// Checks offline-safe versioned Privacy Policy & Terms of Use acceptance
  /// for [user]. Returns `true` only when BOTH document versions match the
  /// currently required versions.
  Future<bool> hasAcceptedCurrentConsent(AuthUser user) async {
    if (user.role != UserRole.farmer) return true;
    final cached = _consentCacheByUserId[user.userId];
    if (cached != null &&
        cached.privacyVersion == privacyPolicyVersion &&
        cached.termsVersion == termsOfUseVersion) {
      return true;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_consentKeyPrefix${user.userId}');
      if (raw == null || raw.isEmpty) return false;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return false;
      final pv = (decoded['privacy_version'] ?? '').toString();
      final tv = (decoded['terms_version'] ?? '').toString();
      _consentCacheByUserId[user.userId] = (
        privacyVersion: pv,
        termsVersion: tv,
      );
      return pv == privacyPolicyVersion && tv == termsOfUseVersion;
    } catch (_) {
      return false;
    }
  }

  /// Resolves the destination route after authentication / session restore,
  /// enforcing the farmer Privacy Policy & Terms consent gate.
  Future<String> resolvePostAuthRoute(AuthUser user) async {
    if (user.role == UserRole.farmer) {
      final accepted = await hasAcceptedCurrentConsent(user);
      if (!accepted) return AppRoutes.consent;
    }
    return AppRoutes.homeRouteForRole(user.role);
  }

  /// Persists the current Privacy Policy and Terms of Use versions offline-safely
  /// for the authenticated farmer. Survives logout/login and re-prompts on bump.
  Future<void> acceptCurrentConsent() async {
    final user = _currentUser;
    if (user == null) {
      throw StateError('Cannot save consent without an authenticated user.');
    }
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode({
      'user_id': user.userId,
      'privacy_version': privacyPolicyVersion,
      'terms_version': termsOfUseVersion,
      'accepted_at': DateTime.now().toUtc().toIso8601String(),
    });
    final saved = await prefs.setString(
      '$_consentKeyPrefix${user.userId}',
      payload,
    );
    if (!saved) {
      throw StateError('SharedPreferences failed to persist consent record.');
    }
    _consentCacheByUserId[user.userId] = (
      privacyVersion: privacyPolicyVersion,
      termsVersion: termsOfUseVersion,
    );
    notifyListeners();
  }

  /// Restores saved language/theme/notification preferences immediately.
  Future<void> loadLocalPreferences() => _loadLocalPreferences();

  /// Restores an existing Sanctum session on app startup.
  Future<SessionRestoreResult> restoreSession() async {
    _authStatus = AuthStatus.restoring;
    notifyListeners();

    await _loadLocalPreferences();

    final result = await _authRepository.restoreSession();
    if (result.user != null) {
      _applyAuthUser(result.user!);
    } else {
      _currentUser = null;
      _authStatus = AuthStatus.unauthenticated;
      if (result.tokenExpired) {
        _sessionExpired = true;
        _authErrorMessage =
            'انتهت صلاحية الجلسة السابقة. يرجى تسجيل الدخول مرة أخرى.';
      }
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
      // Deactivate FCM device token while Bearer token is still valid.
      await fcmService.deactivateCurrentDeviceToken();
      syncEngine.stopAutoSyncMonitor();
      await _authRepository.logout();
    } finally {
      _isAuthLoading = false;
      signOutSession();
    }
  }

  /// Called automatically by [ApiClient] when a `401 Unauthorized` occurs on an
  /// authenticated request.
  Future<void> handleSessionExpired() async {
    await _authRepository.clearLocalSession();
    _currentUser = null;
    _authStatus = AuthStatus.unauthenticated;
    _sessionExpired = true;
    _authErrorMessage = AppStrings.tr('انتهت صلاحية الجلسة. يرجى تسجيل الدخول مجدداً.');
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
  void signOutSession() {
    _currentUser = null;
    _authStatus = AuthStatus.unauthenticated;
    _authErrorMessage = null;
    _sessionExpired = false;
    _clearDomainCollections();
    _resetProfileFields();
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode != mode) {
      _themeMode = mode;
      notifyListeners();
    }
  }

  void toggleThemeMode() {
    _themeMode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    unawaited(_saveLocalPreferences());
    notifyListeners();
  }

  void setLanguageCode(String code) {
    _hasExplicitLocalLanguage = true;
    AppStrings.activeLanguageCode = code;
    if (_languageCode != code) {
      _languageCode = code;
      unawaited(_saveLocalPreferences());
      if (_currentUser != null) {
        unawaited(
          _authRepository
              .updatePreferences(preferredLanguage: code)
              .then<void>((u) {
                _currentUser = u;
              })
              .catchError((_) {}),
        );
      }
      notifyListeners();
    }
  }

  void setAgriculturalNotifications(bool enabled) {
    _agriculturalNotifications = enabled;
    unawaited(_saveLocalPreferences());
    if (_currentUser != null) {
      unawaited(
        _authRepository
            .updatePreferences(notificationsEnabled: enabled)
            .then<void>((u) {
              _currentUser = u;
            })
            .catchError((_) {}),
      );
    }
    notifyListeners();
  }

  Future<void> _loadLocalPreferences() async {
    if (!_useSecurePrefs) return;
    try {
      final theme = await _prefsStorage.read(key: 'pref_theme_mode');
      final lang = await _prefsStorage.read(key: 'pref_language_code');
      final notif = await _prefsStorage.read(key: 'pref_notifications');
      if (theme == 'dark') _themeMode = ThemeMode.dark;
      if (theme == 'light') _themeMode = ThemeMode.light;
      if (lang == 'ar' || lang == 'en') {
        _languageCode = lang!;
        AppStrings.activeLanguageCode = _languageCode;
        _hasExplicitLocalLanguage = true;
      }
      if (notif == 'true') _agriculturalNotifications = true;
      if (notif == 'false') _agriculturalNotifications = false;
    } catch (_) {}
  }

  Future<void> _saveLocalPreferences() async {
    if (!_useSecurePrefs) return;
    try {
      await _prefsStorage.write(
        key: 'pref_theme_mode',
        value: _themeMode == ThemeMode.dark ? 'dark' : 'light',
      );
      await _prefsStorage.write(key: 'pref_language_code', value: _languageCode);
      await _prefsStorage.write(
        key: 'pref_notifications',
        value: _agriculturalNotifications ? 'true' : 'false',
      );
    } catch (_) {}
  }

  Future<bool> checkServerHealth() async {
    try {
      await _apiClient.get('/settings/exchange-rate', requiresAuth: false);
      isServerReachable = true;
    } catch (_) {
      isServerReachable = false;
    }
    notifyListeners();
    return isServerReachable;
  }

  Future<void> forgotPassword({required String email}) =>
      _authRepository.forgotPassword(email: email);

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
    required String passwordConfirmation,
  }) => _authRepository.resetPassword(
    email: email,
    code: code,
    password: password,
    passwordConfirmation: passwordConfirmation,
  );

  bool get lastVerificationEmailSent =>
      _authRepository.lastVerificationEmailSent;
  String? get lastVerificationMailDelivery =>
      _authRepository.lastVerificationMailDelivery;

  Future<String?> sendEmailVerificationCode() =>
      _authRepository.sendEmailVerificationCode();

  Future<AuthUser> verifyEmailCode({required String code}) async {
    final updated = await _authRepository.verifyEmailCode(code: code);
    _currentUser = updated;
    notifyListeners();
    return updated;
  }

  Future<void> changePassword({
    String? currentPassword,
    required String password,
    required String passwordConfirmation,
  }) => _authRepository.changePassword(
    currentPassword: currentPassword,
    password: password,
    passwordConfirmation: passwordConfirmation,
  );

  Future<void> logoutAll() async {
    await fcmService.deactivateCurrentDeviceToken();
    syncEngine.stopAutoSyncMonitor();
    await _authRepository.logoutAll();
    _currentUser = null;
    _authStatus = AuthStatus.unauthenticated;
    _authErrorMessage = null;
    _sessionExpired = false;
    _clearDomainCollections();
    notifyListeners();
  }

  Future<void> deleteAccount({String? password}) async {
    await _authRepository.deleteAccount(password: password);
    _currentUser = null;
    _authStatus = AuthStatus.unauthenticated;
    _authErrorMessage = null;
    _sessionExpired = false;
    _clearDomainCollections();
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> fetchSupportTickets() async {
    if (_currentUser == null) return localSupportRequests;
    try {
      final res = await _apiClient.get('/support-tickets', requiresAuth: true);
      final data = res['data'];
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return localSupportRequests;
  }

  void triggerManualSync() {
    unawaited(triggerManualSyncAsync());
  }

  Future<SyncRunResult> triggerManualSyncAsync() async {
    if (_currentUser != null) {
      final result = await syncEngine.synchronizeNow(ignoreBackoff: true);
      if (result.backendReachable && !result.authPaused) {
        await syncFromServer();
      }
      return result;
    }
    _lastSyncText = 'الآن (محدّث)';
    notifyListeners();
    return const SyncRunResult(
      backendReachable: false,
      syncedCount: 0,
      failedCount: 0,
      conflictCount: 0,
      authPaused: false,
    );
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
        _ => 'other',
      };
      unawaited(
        _domainApi
            .submitSupportTicket(
              issueType: mappedType,
              issueDetails: '$title: $description ($contactMethod: $contactValue)',
            )
            .catchError((_) {}),
      );
    }
    notifyListeners();
  }

  void setDiagnosisCapturedImage({
    required String originalPath,
    String? preprocessedPath,
    int? cropSizePx,
    required String source,
    bool confirmed = false,
  }) {
    capturedOriginalImagePath = originalPath;
    preprocessedModelImagePath = preprocessedPath ?? originalPath;
    capturedCropSizePx = cropSizePx;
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
    capturedCropSizePx = null;
    diagnosisImageSource = null;
    isDiagnosisImageConfirmed = false;
    notifyListeners();
  }

  void selectDiagnosisResult(DiagnosisRecordModel record) {
    activeDiagnosisResult = record;
    notifyListeners();
  }

  /// Runs two-stage on-device TFLite inference and syncs accepted results to Laravel.
  Future<CoffeePredictionResult> runAndSyncDiagnosis({
    required FarmModel farm,
  }) async {
    final imagePath = preprocessedModelImagePath ?? capturedOriginalImagePath;
    if (imagePath == null || imagePath.isEmpty) {
      throw StateError(AppStrings.tr('يرجى التقاط صورة أو اختيارها من المعرض أولاً.'));
    }

    isRunningDiagnosis = true;
    notifyListeners();

    try {
      final prediction = await _classifier.predict(File(imagePath));
      if (!prediction.isAccepted) {
        return prediction;
      }

      final isHealthy = prediction.decision == 'Healthy';
      final confPercent = (prediction.confidence * 100).round();
      final clientEventId = const Uuid().v4();
      final nowIso = DateTime.now().toIso8601String();

      DiagnosisRecordModel record;
      if (_currentUser != null) {
        try {
          // Keep the lossless PNG strictly for on-device inference and local display.
          // PHP's default upload_max_filesize can be 2 MB, so fall back to the
          // smaller upright JPEG original for server upload only when the PNG exceeds 1.9 MB.
          String uploadImagePath = imagePath;
          const int safeUploadBytes = 1900000;
          final int inferredBytes = File(imagePath).existsSync()
              ? File(imagePath).lengthSync()
              : 0;
          final String? origPath = capturedOriginalImagePath;
          if (inferredBytes > safeUploadBytes &&
              origPath != null &&
              origPath.isNotEmpty &&
              File(origPath).existsSync() &&
              File(origPath).lengthSync() < inferredBytes) {
            uploadImagePath = origPath;
          }

          final uploaded = await _domainApi.createDiagnosis(
            farmId: farm.id,
            predictedLabel: prediction.decision,
            confidenceScore: prediction.confidence,
            modelVersion: prediction.modelVersion,
            clientEventId: clientEventId,
            gatekeeperScore: prediction.gatekeeperScore,
            probabilities: prediction.probabilities,
            imagePath: uploadImagePath,
            detectedAt: nowIso,
          );
          record = DiagnosisRecordModel(
            id: uploaded.id,
            diseaseName: uploaded.diseaseName,
            scientificName: uploaded.scientificName,
            statusLabel: uploaded.statusLabel,
            statusType: uploaded.statusType,
            farmName: uploaded.farmName,
            timestamp: uploaded.timestamp,
            confidencePercent: uploaded.confidencePercent,
            actionSummary: uploaded.actionSummary,
            badgeLabel: uploaded.badgeLabel,
            thumbnailAsset: uploaded.thumbnailAsset,
            imageUrl: uploaded.imageUrl,
            localImagePath: imagePath,
            diseaseId: uploaded.diseaseId,
            predictedLabel: uploaded.predictedLabel ?? prediction.decision,
            modelVersion: uploaded.modelVersion ?? prediction.modelVersion,
            gatekeeperScore: prediction.gatekeeperScore,
            treatments: uploaded.treatments,
            description: uploaded.description,
            severityLabel: uploaded.severityLabel,
            incubationLabel: uploaded.incubationLabel,
            isSynced: true,
          );
        } on ApiException catch (e) {
          final errType = switch (e.type) {
            ApiErrorType.timeout => 'timeout',
            ApiErrorType.network => 'network',
            ApiErrorType.unauthorized => 'auth',
            ApiErrorType.serverError => 'server',
            _ => 'invalid_response',
          };
          // Offline or transient upload failure: still present the on-device result
          // with the exact sync error reason clearly distinguished.
          record = _buildLocalDiagnosisRecord(
            prediction: prediction,
            farm: farm,
            imagePath: imagePath,
            isHealthy: isHealthy,
            confPercent: confPercent,
            isSynced: false,
            syncErrorType: errType,
            syncErrorMessage: e.userMessageAr,
          );
        } catch (_) {
          record = _buildLocalDiagnosisRecord(
            prediction: prediction,
            farm: farm,
            imagePath: imagePath,
            isHealthy: isHealthy,
            confPercent: confPercent,
            isSynced: false,
            syncErrorType: 'invalid_response',
            syncErrorMessage: AppStrings.tr(
              'تعذر حفظ نتيجة التشخيص أو جلب خطة العلاج من الخادم.',
            ),
          );
        }
      } else {
        record = _buildLocalDiagnosisRecord(
          prediction: prediction,
          farm: farm,
          imagePath: imagePath,
          isHealthy: isHealthy,
          confPercent: confPercent,
          isSynced: false,
          syncErrorType: 'auth',
          syncErrorMessage: AppStrings.tr(
            'أنت غير مسجل الدخول؛ يرجى تسجيل الدخول لمزامنة التوصيات المعتمدة من الخادم.',
          ),
        );
      }

      activeDiagnosisResult = record;
      diagnosisHistory.insert(0, record);
      return prediction;
    } finally {
      isRunningDiagnosis = false;
      notifyListeners();
    }
  }

  DiagnosisRecordModel _buildLocalDiagnosisRecord({
    required CoffeePredictionResult prediction,
    required FarmModel farm,
    required String imagePath,
    required bool isHealthy,
    required int confPercent,
    required bool isSynced,
    String? syncErrorType,
    String? syncErrorMessage,
  }) {
    final (nameAr, sciName, desc, treatments) = switch (prediction.decision) {
      'Fungal_Disease' => (
        'أمراض فطرية (صدأ وتبقع الأوراق)',
        'Hemileia vastatrix / Cercospora',
        'عدوى فطرية تصيب أوراق البن وتظهر على شكل بقع صدأ برتقالية أو تبقعات بنية.',
        const [
          DiagnosisTreatmentModel(
            id: 'local-1',
            name: 'رش وقائي بأكسيد النحاس الميكروني وتقليل الرطوبة حول الشجرة',
            type: 'chemical',
          ),
        ],
      ),
      'Miner' => (
        'حفار أوراق البن',
        'Leucoptera coffeella',
        'يرقات تحفر أنفاقاً داخل أنسجة الورقة مما يضعف عملية التمثيل الضوئي.',
        const [
          DiagnosisTreatmentModel(
            id: 'local-2',
            name: 'تقليم الأوراق المصابة واستخدام مصائد فرومونية أو مبيد حيوي معتمد',
            type: 'biological',
          ),
        ],
      ),
      'Phoma' => (
        'تبقع الفوما',
        'Phoma costarricensis',
        'مرض فطري يظهر في المناطق الباردة والرطبة مسبباً نخر أطراف الأوراق.',
        const [
          DiagnosisTreatmentModel(
            id: 'local-3',
            name: 'تحسين التهوية وتقليم الأغصان المتشابكة وتطبيق رش وقائي نحاسي',
            type: 'preventive',
          ),
        ],
      ),
      _ => (
        'أوراق سليمة',
        'Coffea arabica (Healthy)',
        'لم يتم رصد أي أعراض مرضية أو آفات على الورقة المفحوصة.',
        const <DiagnosisTreatmentModel>[],
      ),
    };

    return DiagnosisRecordModel(
      id: 'local-${DateTime.now().millisecondsSinceEpoch}',
      diseaseName: nameAr,
      scientificName: sciName,
      statusLabel: isHealthy ? 'سليم' : 'فحص محلي',
      statusType: isHealthy ? 'healthy' : 'followup',
      farmName: farm.name,
      timestamp: DateTime.now().toString().substring(0, 16),
      confidencePercent: confPercent,
      actionSummary: isHealthy
          ? 'لا توجد إصابة مرئية، استمر في المتابعة الدورية.'
          : treatments.first.name,
      badgeLabel: isHealthy ? 'سليم' : 'فحص AI',
      thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
      localImagePath: imagePath,
      diseaseId: isHealthy ? null : 'local-${prediction.decision}',
      predictedLabel: prediction.decision,
      modelVersion: prediction.modelVersion,
      gatekeeperScore: prediction.gatekeeperScore,
      treatments: treatments,
      description: desc,
      severityLabel: isHealthy ? 'سليم' : 'يتطلب متابعة',
      incubationLabel: isHealthy ? '-' : '10 - 14 يوماً',
      isSynced: isSynced,
      syncErrorType: syncErrorType,
      syncErrorMessage: syncErrorMessage,
    );
  }

  Future<void> _loadAdminSavedLocation(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('admin_location_$userId');
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final gov = (decoded['governorate'] ?? '').toString().trim();
      final dist = (decoded['district'] ?? '').toString().trim();
      if (gov.isNotEmpty) userGovernorate = gov;
      userDistrict = dist;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveAdminLocation(
    int userId,
    String governorate,
    String district,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'admin_location_$userId',
        jsonEncode({
          'governorate': governorate.trim(),
          'district': district.trim(),
        }),
      );
    } catch (_) {}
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
        governorate: governorate,
        district: district,
      );
      _applyAuthUser(updated);
      userGovernorate = governorate;
      userDistrict = district;
      if (updated.role == UserRole.admin) {
        await _saveAdminLocation(updated.userId, governorate, district);
      }
      notifyListeners();
      return updated;
    }

    userFullName = fullName;
    userEmail = email;
    userPhone = phone;
    userGovernorate = governorate;
    userDistrict = district;
    if (_activeRole == UserRole.admin) {
      await _saveAdminLocation(0, governorate, district);
    }
    notifyListeners();
    return null;
  }

  /// Refreshes farms, linked IoT sensors, latest readings, recommendations,
  /// and active agricultural rule count so Monitoring, Farm Details, Farm Fields,
  /// and Recommendations always stay consistent with Field Sensor Management.
  Future<void> refreshFarmMonitoring({String? farmId}) async {
    if (_currentUser == null || !_currentUser!.isFarmer) return;
    isSyncingData = true;
    notifyListeners();
    try {
      try {
        final fetchedFarms = await _domainApi.fetchFarms();
        farms
          ..clear()
          ..addAll(fetchedFarms);
        if (selectedFarmIndex >= farms.length) selectedFarmIndex = 0;
      } catch (_) {}

      await refreshIoTData();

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
        activeAgriculturalRulesCount =
            await _domainApi.fetchActiveAgriculturalRulesCount();
        agriculturalRulesLoaded = true;
      } catch (_) {}
    } finally {
      isSyncingData = false;
      notifyListeners();
    }
  }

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
            ? 'تعذر تحميل الحساسات.'
            : 'Failed to load sensors.';
      }
    }

    iotDataFromCache = anyFromCache;
    iotLastSyncedUtc = latestCacheTs ?? (firstErr == null ? DateTime.now().toUtc() : iotLastSyncedUtc);
    iotErrorMessage = firstErr;
    isLoadingIoT = false;
    notifyListeners();
  }

  Future<Esp32DeviceModel> registerEsp32Device({
    String? deviceCode,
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

  Future<IoTSensorModel> registerFieldSensor({
    required int fieldId,
    required int deviceId,
    String? serialNumber,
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
    // Keep farms, monitoring readings, and recommendations aligned immediately.
    refreshFarmMonitoring();
    return created;
  }

  Future<IoTSensorModel> updateFieldSensor({
    required int sensorId,
    int? fieldId,
    int? deviceId,
    String? description,
    String? status,
  }) async {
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
    refreshFarmMonitoring();
    return updated;
  }

  Future<String> provisionDeviceKey({
    required int deviceId,
    bool revokePrevious = true,
  }) => iotRepository.provisionDeviceKey(
    deviceId: deviceId,
    revokePrevious: revokePrevious,
  );

  Future<String> exportReadingsCsv({
    int? sensorId,
    int? farmId,
    DateTime? from,
    DateTime? to,
  }) {
    final query = <String, dynamic>{
      if (sensorId != null) 'sensor_id': sensorId,
      if (farmId != null) 'farm_id': farmId,
      if (from != null) 'from': from.toIso8601String(),
      if (to != null) 'to': to.toIso8601String(),
    };
    return _apiClient.getText(
      '/sensors/readings/export',
      queryParameters: query.isEmpty ? null : query,
      requiresAuth: true,
    );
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
    String address = '',
    double areaHectares = 0.0,
    String cropType = 'لم تُحدد حقول بعد',
    String notes = '',
    String? imagePath,
  }) async {
    final parts = location.split('-').map((e) => e.trim()).toList();
    final gov = parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : 'صنعاء';
    final dist = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : gov;

    if (_currentUser != null) {
      final eventId = AppDatabase.generateClientEventId();
      try {
        final created = await _domainApi.createFarm(
          farmName: name,
          governorate: gov,
          district: dist,
          address: address,
          imagePath: imagePath,
          clientEventId: eventId,
        );
        farms.insert(0, created);
        notifyListeners();
        return;
      } on ApiException catch (e) {
        if (!_isConnectivityFailure(e) ||
            (imagePath != null && imagePath.trim().isNotEmpty)) {
          rethrow;
        }
        await syncEngine.enqueueOfflineOperation(
          entityType: 'farm',
          operation: 'create',
          clientEventId: eventId,
          payload: {
            'farm_name': name,
            'governorate': gov,
            'district': dist,
            if (address.trim().isNotEmpty) 'address': address.trim(),
          },
        );
        farms.insert(
          0,
          FarmModel(
            id: 'pending_$eventId',
            name: name,
            location: location,
            regionSubtitle: address.isNotEmpty ? address : location,
            areaHectares: areaHectares,
            cropType: cropType,
            featureBadge: isArabic ? 'بانتظار المزامنة' : 'Pending Sync',
            connectedSensors: 0,
            bannerAsset: 'lib/assets/images/farm_banner_1.png',
            notes: notes,
            registeredSensors: const [],
          ),
        );
        notifyListeners();
        return;
      }
    }

    farms.insert(
      0,
      FarmModel(
        id: 'farm_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        location: location,
        regionSubtitle: address.isNotEmpty ? address : location,
        areaHectares: areaHectares,
        cropType: cropType,
        featureBadge: 'مزرعة موثقة',
        connectedSensors: 0,
        bannerAsset: 'lib/assets/images/farm_banner_1.png',
        imageUrl: imagePath,
        notes: notes,
        registeredSensors: const [],
      ),
    );
    notifyListeners();
  }

  Future<void> updateFarm(
    String id, {
    required String name,
    required String location,
    String address = '',
    double areaHectares = 0.0,
    String cropType = '',
    String notes = '',
    String? imagePath,
    bool removeImage = false,
  }) async {
    final idx = farms.indexWhere((f) => f.id == id);
    if (idx != -1) {
      farms[idx]
        ..name = name
        ..location = location
        ..regionSubtitle = address.isNotEmpty ? address : location;
      if (removeImage) {
        farms[idx].imageUrl = null;
      }
      notifyListeners();
    }
    if (_currentUser != null) {
      final parts = location.split('-').map((e) => e.trim()).toList();
      final gov = parts.isNotEmpty && parts.first.isNotEmpty ? parts.first : 'صنعاء';
      final dist = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : gov;
      try {
        final refreshed = await _domainApi.updateFarm(
          farmId: id,
          farmName: name,
          governorate: gov,
          district: dist,
          address: address,
          imagePath: imagePath,
          removeImage: removeImage,
        );
        final i = farms.indexWhere((f) => f.id == id);
        if (i != -1) {
          farms[i] = refreshed;
          notifyListeners();
        }
      } on ApiException catch (e) {
        final isServerId = int.tryParse(id) != null;
        final hasLocalImage = imagePath != null && imagePath.trim().isNotEmpty;
        if (!_isConnectivityFailure(e) || !isServerId || hasLocalImage || removeImage) {
          rethrow;
        }
        await syncEngine.enqueueOfflineOperation(
          entityType: 'farm',
          operation: 'update',
          payload: {
            'farm_id': int.parse(id),
            'farm_name': name,
            'governorate': gov,
            'district': dist,
            if (address.trim().isNotEmpty) 'address': address.trim(),
          },
        );
      }
    }
  }

  Future<FieldModel> addFieldToFarm({
    required String farmId,
    required String fieldName,
    double? areaValue,
    String areaUnit = 'hectare',
    String? cropType,
    String? notes,
  }) async {
    FieldModel created;
    if (_currentUser != null) {
      final eventId = AppDatabase.generateClientEventId();
      try {
        created = await _domainApi.createField(
          farmId: farmId,
          fieldName: fieldName,
          areaValue: areaValue,
          areaUnit: areaUnit,
          cropType: cropType,
          notes: notes,
          clientEventId: eventId,
        );
      } on ApiException catch (e) {
        final serverFarmId = int.tryParse(farmId);
        if (!_isConnectivityFailure(e) || serverFarmId == null) {
          rethrow;
        }
        await syncEngine.enqueueOfflineOperation(
          entityType: 'field',
          operation: 'create',
          clientEventId: eventId,
          payload: {
            'farm_id': serverFarmId,
            'field_name': fieldName.trim(),
            if (areaValue != null && areaValue > 0) ...{
              'area_value': areaValue,
              'area_unit': areaUnit,
            },
            if (cropType != null && cropType.trim().isNotEmpty)
              'crop_type': cropType.trim(),
            if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          },
        );
        created = FieldModel(
          id: 'pending_$eventId',
          farmId: farmId,
          name: fieldName.trim(),
          areaValue: (areaValue != null && areaValue > 0) ? areaValue : null,
          areaUnit: areaUnit,
          cropType: cropType?.trim() ?? '',
          notes: notes?.trim() ?? '',
        );
      }
    } else {
      created = FieldModel(
        id: 'fld_${DateTime.now().millisecondsSinceEpoch}',
        farmId: farmId,
        name: fieldName.trim(),
        areaValue: (areaValue != null && areaValue > 0) ? areaValue : null,
        areaUnit: areaUnit,
        cropType: cropType?.trim() ?? '',
        notes: notes?.trim() ?? '',
      );
    }

    final idx = farms.indexWhere((f) => f.id == farmId);
    if (idx != -1) {
      farms[idx].fields.add(created);
      farms[idx].recalculateAreaFromFields();
      final fieldNotes = farms[idx]
          .fields
          .map((f) => f.notes.trim())
          .where((n) => n.isNotEmpty)
          .toList();
      if (fieldNotes.isNotEmpty) {
        farms[idx].notes = fieldNotes.join(' • ');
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
    String? cropType,
    String? notes,
  }) async {
    FieldModel updated;
    if (_currentUser != null) {
      try {
        updated = await _domainApi.updateField(
          fieldId: fieldId,
          fieldName: fieldName,
          areaValue: areaValue,
          areaUnit: areaUnit,
          cropType: cropType,
          notes: notes,
        );
      } on ApiException catch (e) {
        final serverFieldId = int.tryParse(fieldId);
        if (!_isConnectivityFailure(e) || serverFieldId == null) {
          rethrow;
        }
        await syncEngine.enqueueOfflineOperation(
          entityType: 'field',
          operation: 'update',
          payload: {
            'field_id': serverFieldId,
            'field_name': fieldName.trim(),
            if (areaValue != null && areaValue > 0) ...{
              'area_value': areaValue,
              'area_unit': areaUnit,
            },
            if (cropType != null && cropType.trim().isNotEmpty)
              'crop_type': cropType.trim(),
            if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          },
        );
        updated = FieldModel(
          id: fieldId,
          farmId: farmId,
          name: fieldName.trim(),
          areaValue: (areaValue != null && areaValue > 0) ? areaValue : null,
          areaUnit: areaUnit,
          cropType: cropType?.trim() ?? '',
          notes: notes?.trim() ?? '',
        );
      }
    } else {
      updated = FieldModel(
        id: fieldId,
        farmId: farmId,
        name: fieldName.trim(),
        areaValue: (areaValue != null && areaValue > 0) ? areaValue : null,
        areaUnit: areaUnit,
        cropType: cropType?.trim() ?? '',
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
      farms[farmIdx].notes = farms[farmIdx]
          .fields
          .map((f) => f.notes.trim())
          .where((n) => n.isNotEmpty)
          .join(' • ');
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
        final serverFieldId = int.tryParse(fieldId);
        if (!_isConnectivityFailure(e) || serverFieldId == null) {
          rethrow;
        }
        await syncEngine.enqueueOfflineOperation(
          entityType: 'field',
          operation: 'delete',
          payload: {'field_id': serverFieldId},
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

  // Agricultural recommendations are loaded exclusively from the Laravel API.
  final List<RecommendationModel> recommendations = [];

  Future<
    ({
      List<SensorChartPointModel> points,
      List<SensorReadingLogEntry> history,
    })
  >
  fetchSensorDetailsData(
    SensorItemModel sensor, {
    String range = '24h',
  }) async {
    if (_currentUser == null) {
      return (points: const <SensorChartPointModel>[], history: sensor.recentReadings);
    }
    try {
      final results = await Future.wait([
        _domainApi.fetchSensorReadingsSummary(
          sensor.id,
          range: range,
          iconType: sensor.iconType,
        ),
        _domainApi.fetchSensorReadingsHistory(
          sensor.id,
          iconType: sensor.iconType,
          unit: sensor.unit,
          minThreshold: sensor.minThreshold,
          maxThreshold: sensor.maxThreshold,
        ),
      ]);
      final points = results[0] as List<SensorChartPointModel>;
      final history = results[1] as List<SensorReadingLogEntry>;
      return (
        points: points,
        history: history.isNotEmpty ? history : sensor.recentReadings,
      );
    } catch (_) {
      return (points: const <SensorChartPointModel>[], history: sensor.recentReadings);
    }
  }

  Future<void> completeRecommendation(String id) async {
    final idx = recommendations.indexWhere((r) => r.id == id);
    if (_currentUser != null) {
      await _domainApi.completeRecommendation(id);
    }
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

  Future<void> deleteFarm(String id) async {
    if (_currentUser != null) {
      await _domainApi.deleteFarm(id);
    }
    farms.removeWhere((f) => f.id == id);
    if (selectedFarmIndex >= farms.length) {
      selectedFarmIndex = 0;
    }
    notifyListeners();
  }

  Future<void> addProduct(
    ProductModel product, {
    String? farmId,
    String? imagePath,
    String? clientEventId,
  }) async {
    if (_currentUser != null && farms.isNotEmpty) {
      final matchingFarm = (farmId != null && farmId.isNotEmpty)
          ? farms.firstWhere((f) => f.id == farmId, orElse: () => farms.first)
          : farms.firstWhere(
              (f) => f.name == product.farmName,
              orElse: () => farms.first,
            );
      final created = await _domainApi.createProduct(
        farmId: matchingFarm.id,
        product: product,
        clientEventId: clientEventId,
      );
      products.insert(0, created);
      notifyListeners();
      if (imagePath != null && imagePath.trim().isNotEmpty) {
        try {
          final uploadedUrl = await _domainApi.uploadProductImage(
            productId: created.id,
            imagePath: imagePath,
            isPrimary: true,
          );
          if (uploadedUrl != null) {
            created.imageUrl = uploadedUrl;
            created.galleryUrls = [uploadedUrl, ...created.galleryUrls];
            notifyListeners();
          }
        } on ApiException catch (e) {
          if (_isConnectivityFailure(e)) {
            await syncEngine.enqueueOfflineOperation(
              entityType: 'product_image',
              operation: 'upload',
              payload: {
                'product_id': int.tryParse(created.id) ?? created.id,
                'image_path': imagePath.trim(),
                'is_primary': true,
              },
            );
          }
          throw ApiException(
            type: e.type,
            statusCode: e.statusCode,
            fieldErrors: e.fieldErrors,
            serverMessage:
                'PRODUCT_SAVED_IMAGE_UPLOAD_FAILED: ${e.serverMessage ?? e.userMessageAr}',
            userMessageAr: _isConnectivityFailure(e)
                ? AppStrings.tr(
                    'تم حفظ المنتج، لكن تعذر رفع الصورة بسبب الشبكة وتمت جدولتها لإعادة الرفع تلقائياً عند عودة الاتصال.',
                  )
                : AppStrings.tr(
                    'تم حفظ المنتج بنجاح، لكن تعذر رفع الصورة: ${e.localizedMessage(isArabic)} يمكنك تعديل المنتج لإعادة رفع الصورة.',
                  ),
          );
        } catch (e) {
          throw ApiException(
            type: ApiErrorType.unknown,
            serverMessage: 'PRODUCT_SAVED_IMAGE_UPLOAD_FAILED: $e',
            userMessageAr: AppStrings.tr(
              'تم حفظ المنتج بنجاح، لكن تعذر رفع الصورة. يمكنك تعديل المنتج لإعادة رفع الصورة.',
            ),
          );
        }
      }
      return;
    }

    if (imagePath != null && imagePath.trim().isNotEmpty) {
      product.imageUrl = imagePath.trim();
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

  Future<void> updateProduct(
    String id,
    ProductModel updated, {
    String? imagePath,
  }) async {
    if (_currentUser != null) {
      final saved = await _domainApi.updateProduct(
        productId: id,
        product: updated,
      );
      if (imagePath != null && imagePath.trim().isNotEmpty) {
        try {
          final uploadedUrl = await _domainApi.uploadProductImage(
            productId: id,
            imagePath: imagePath,
            isPrimary: true,
          );
          if (uploadedUrl != null) {
            saved.imageUrl = uploadedUrl;
            saved.galleryUrls = [uploadedUrl, ...saved.galleryUrls];
          }
        } on ApiException catch (e) {
          if (_isConnectivityFailure(e)) {
            await syncEngine.enqueueOfflineOperation(
              entityType: 'product_image',
              operation: 'upload',
              payload: {
                'product_id': int.tryParse(id) ?? id,
                'image_path': imagePath.trim(),
                'is_primary': true,
              },
            );
          }
          rethrow;
        }
      }
      final idx = products.indexWhere((p) => p.id == id);
      if (idx != -1) {
        saved.reservations = products[idx].reservations;
        products[idx] = saved;
      }
      notifyListeners();
      return;
    }

    final idx = products.indexWhere((p) => p.id == id);
    if (idx != -1) {
      if (imagePath != null && imagePath.trim().isNotEmpty) {
        updated.imageUrl = imagePath.trim();
      }
      products[idx] = updated;
      notifyListeners();
    }
  }

  Future<void> deleteProduct(String id) async {
    if (_currentUser != null) {
      await _domainApi.deleteProduct(id);
    }
    products.removeWhere((p) => p.id == id);
    notifyListeners();
  }

  Future<void> updateFarmerReservationStatus({
    required String productId,
    required String orderDetailId,
    required String newStatus,
  }) async {
    if (_currentUser != null) {
      await _domainApi.updateOrderDetailStatus(
        orderDetailId: orderDetailId,
        itemStatus: newStatus,
      );
      await syncFromServer();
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

  Future<void> approveAdminProduct(String productId, {String? note}) async {
    if (_currentUser != null) {
      await _domainApi.moderateAdminProduct(
        productId: productId,
        publicationStatus: 'approved',
        note: note,
      );
      final idx = adminProducts.indexWhere((p) => p.id == productId);
      if (idx != -1) {
        adminProducts[idx]
          ..reviewStatus = 'approved'
          ..isPublishedOnPlatform = true;
      }
      notifyListeners();
      await refreshAdminProducts(silent: true);
      return;
    }
    final idx = adminProducts.indexWhere((p) => p.id == productId);
    if (idx != -1) {
      adminProducts[idx]
        ..reviewStatus = 'approved'
        ..isPublishedOnPlatform = true;
      notifyListeners();
    }
  }

  Future<void> rejectAdminProduct(String productId, {String? note}) async {
    if (_currentUser != null) {
      await _domainApi.moderateAdminProduct(
        productId: productId,
        publicationStatus: 'rejected',
        note: note,
      );
      final idx = adminProducts.indexWhere((p) => p.id == productId);
      if (idx != -1) {
        adminProducts[idx]
          ..reviewStatus = 'rejected'
          ..isPublishedOnPlatform = false;
      }
      notifyListeners();
      await refreshAdminProducts(silent: true);
      return;
    }
    final idx = adminProducts.indexWhere((p) => p.id == productId);
    if (idx != -1) {
      adminProducts[idx]
        ..reviewStatus = 'rejected'
        ..isPublishedOnPlatform = false;
      notifyListeners();
    }
  }

  Future<void> toggleAdminProductPublication(
    String productId, {
    String? note,
  }) async {
    final idx = adminProducts.indexWhere((p) => p.id == productId);
    if (idx == -1) return;
    final item = adminProducts[idx];
    final targetPublish = !item.isPublishedOnPlatform;
    final targetStatus = targetPublish ? 'approved' : 'suspended';

    if (_currentUser != null) {
      await _domainApi.moderateAdminProduct(
        productId: productId,
        publicationStatus: targetStatus,
        note: note,
      );
      item
        ..isPublishedOnPlatform = targetPublish
        ..reviewStatus = targetStatus;
      notifyListeners();
      await refreshAdminProducts(silent: true);
      return;
    }

    item
      ..isPublishedOnPlatform = targetPublish
      ..reviewStatus = targetStatus;
    notifyListeners();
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

  Future<void> deleteAdminProduct(String productId) async {
    if (_currentUser != null) {
      await _domainApi.deleteAdminProduct(productId);
      adminProducts.removeWhere((p) => p.id == productId);
      if (adminProducts.isNotEmpty &&
          !adminProducts.any((p) => p.id == selectedAdminProductId)) {
        selectedAdminProductId = adminProducts.first.id;
      }
      notifyListeners();
      await refreshAdminProducts(silent: true);
      return;
    }
    adminProducts.removeWhere((p) => p.id == productId);
    if (adminProducts.isNotEmpty &&
        !adminProducts.any((p) => p.id == selectedAdminProductId)) {
      selectedAdminProductId = adminProducts.first.id;
    }
    notifyListeners();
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
    String? codeEn,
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
            nameEn: (codeEn != null && codeEn.trim().isNotEmpty)
                ? codeEn.trim()
                : scientificName,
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
      final matchedDiseaseIds = adminDiseases
          .where((d) => d.nameAr.trim() == targetDiseaseName.trim())
          .map((d) => int.tryParse(d.id))
          .whereType<int>()
          .toList();
      unawaited(() async {
        try {
          final created = await _domainApi.createAdminTreatment(
            treatmentName: title,
            treatmentType: apiType,
            diseaseIds: matchedDiseaseIds.isNotEmpty ? matchedDiseaseIds : null,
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
            conditionType: 'outside_range',
            recommendationTemplateAr: recommendationText,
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
      final nextActive = !adminRules[idx].isActive;
      adminRules[idx].isActive = nextActive;
      notifyListeners();
      if (_currentUser != null) {
        unawaited(
          _domainApi
              .updateAdminRuleActive(ruleId: id, isActive: nextActive)
              .catchError((_) {}),
        );
      }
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
      final refType = switch (category) {
        'disease' || 'مرجع أمراض' => 'disease',
        'treatment' || 'مرجع علاجات' => 'treatment',
        'general' || 'دليل عام' => 'general',
        _ => category.contains('مرض')
            ? 'disease'
            : (category.contains('علاج') ? 'treatment' : 'general'),
      };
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
