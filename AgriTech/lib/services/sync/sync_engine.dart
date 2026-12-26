import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../core/errors/api_exception.dart';
import '../database/app_database.dart';
import '../iot/esp32_connectivity_service.dart';
import '../iot/iot_repository.dart';
import '../network/api_client.dart';
import '../../core/localization/app_strings.dart';

class SyncEngineStatus {
  const SyncEngineStatus({
    this.isSyncing = false,
    this.hasWifiOrCellular = false,
    this.hasValidatedInternet = false,
    this.isBackendReachable = false,
    this.pendingCount = 0,
    this.syncingCount = 0,
    this.failedCount = 0,
    this.syncedCount = 0,
    this.authPaused = false,
    this.lastSyncAtUtc,
    this.lastError,
  });

  final bool isSyncing;
  final bool hasWifiOrCellular;
  final bool hasValidatedInternet;
  final bool isBackendReachable;
  final int pendingCount;
  final int syncingCount;
  final int failedCount;
  final int syncedCount;
  final bool authPaused;
  final DateTime? lastSyncAtUtc;
  final String? lastError;

  int get totalUnsynced => pendingCount + syncingCount + failedCount;

  SyncEngineStatus copyWith({
    bool? isSyncing,
    bool? hasWifiOrCellular,
    bool? hasValidatedInternet,
    bool? isBackendReachable,
    int? pendingCount,
    int? syncingCount,
    int? failedCount,
    int? syncedCount,
    bool? authPaused,
    DateTime? lastSyncAtUtc,
    String? lastError,
    bool clearLastError = false,
  }) {
    return SyncEngineStatus(
      isSyncing: isSyncing ?? this.isSyncing,
      hasWifiOrCellular: hasWifiOrCellular ?? this.hasWifiOrCellular,
      hasValidatedInternet: hasValidatedInternet ?? this.hasValidatedInternet,
      isBackendReachable: isBackendReachable ?? this.isBackendReachable,
      pendingCount: pendingCount ?? this.pendingCount,
      syncingCount: syncingCount ?? this.syncingCount,
      failedCount: failedCount ?? this.failedCount,
      syncedCount: syncedCount ?? this.syncedCount,
      authPaused: authPaused ?? this.authPaused,
      lastSyncAtUtc: lastSyncAtUtc ?? this.lastSyncAtUtc,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }
}

class SyncRunResult {
  const SyncRunResult({
    required this.backendReachable,
    required this.syncedCount,
    required this.failedCount,
    required this.conflictCount,
    required this.authPaused,
    this.errorMessage,
  });

  final bool backendReachable;
  final int syncedCount;
  final int failedCount;
  final int conflictCount;
  final bool authPaused;
  final String? errorMessage;
}

/// Real offline-first synchronization engine backed by the existing SQLite
/// `sync_queue` table in [AppDatabase].
///
/// Guarantees:
/// - Unique immutable UUIDv4 `client_event_id` for every queued event.
/// - Never assumes Wi-Fi/cellular availability means Laravel API is reachable.
/// - Exponential backoff on transient failures; never discards pending items.
/// - Safe `401` handling: pauses sync and keeps all pending items intact.
/// - Explicit `409 Conflict` handling without infinite retry loops.
class SyncEngine {
  SyncEngine({
    required ApiClient apiClient,
    required IoTRepository iotRepository,
    required Esp32ConnectivityDriver connectivityDriver,
    AppDatabase? database,
    this.onStatusChanged,
    this.onAuthExpired,
    this.onSyncBatchCompleted,
  }) : _apiClient = apiClient,
       _iotRepository = iotRepository,
       _connectivity = connectivityDriver,
       _db = database ?? AppDatabase.instance;

  final ApiClient _apiClient;
  final IoTRepository _iotRepository;
  final Esp32ConnectivityDriver _connectivity;
  final AppDatabase _db;

  final void Function(SyncEngineStatus status)? onStatusChanged;
  final Future<void> Function()? onAuthExpired;
  final Future<void> Function()? onSyncBatchCompleted;

  SyncEngineStatus _status = const SyncEngineStatus();
  SyncEngineStatus get status => _status;

  Timer? _autoSyncTimer;
  bool _isRunning = false;

  /// True while the periodic auto-sync connectivity monitor is active.
  bool get isAutoSyncRunning => _autoSyncTimer != null && _autoSyncTimer!.isActive;

  void _emit(SyncEngineStatus next) {
    _status = next;
    onStatusChanged?.call(next);
  }

  /// Refreshes local `sync_queue` counts without touching the network.
  Future<SyncEngineStatus> refreshQueueMetrics() async {
    final summary = await _db.getSyncQueueSummary();
    final next = _status.copyWith(
      pendingCount: summary.pending,
      syncingCount: summary.syncing,
      failedCount: summary.failed,
      syncedCount: summary.synced,
    );
    _emit(next);
    return next;
  }

  /// Saves a supported offline operation to `sync_queue` with a unique
  /// immutable `client_event_id` and preserves the original payload/timestamp.
  Future<SyncQueueItem> enqueueOfflineOperation({
    required String entityType,
    required String operation,
    required Map<String, dynamic> payload,
    String? clientEventId,
    DateTime? createdAtUtc,
  }) async {
    final item = await _db.enqueueSyncOperation(
      entityType: entityType,
      operation: operation,
      payload: payload,
      clientEventId: clientEventId,
      createdAtUtc: createdAtUtc,
    );
    await refreshQueueMetrics();
    return item;
  }

  /// Checks both OS transport connectivity AND actual Laravel API reachability.
  Future<SyncEngineStatus> checkConnectivityAndReachability() async {
    final net = await _connectivity.getNetworkStatus();
    final hasTransport = net.hasWifiTransport || net.hasCellularTransport;
    final reachable = await _iotRepository.checkBackendReachable();
    final summary = await _db.getSyncQueueSummary();
    final next = _status.copyWith(
      hasWifiOrCellular: hasTransport,
      hasValidatedInternet: net.hasValidatedInternet,
      isBackendReachable: reachable,
      pendingCount: summary.pending,
      syncingCount: summary.syncing,
      failedCount: summary.failed,
      syncedCount: summary.synced,
    );
    _emit(next);
    return next;
  }

  /// Starts lightweight periodic connectivity detection so pending events
  /// automatically flush when Laravel connectivity returns.
  void startAutoSyncMonitor({
    Duration interval = const Duration(seconds: 30),
  }) {
    stopAutoSyncMonitor();
    _autoSyncTimer = Timer.periodic(interval, (_) async {
      if (_isRunning || _status.authPaused) return;
      final summary = await _db.getSyncQueueSummary();
      if (summary.pending + summary.failed == 0) return;
      await synchronizeNow();
    });
  }

  void stopAutoSyncMonitor() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
  }

  /// Resumes synchronization after re-authentication clears `authPaused`.
  void clearAuthPaused() {
    if (_status.authPaused) {
      _emit(_status.copyWith(authPaused: false, clearLastError: true));
    }
  }

  /// Executes a real synchronization pass against the Laravel backend.
  Future<SyncRunResult> synchronizeNow({
    bool ignoreBackoff = false,
    DateTime? nowUtc,
  }) async {
    if (_isRunning) {
      return SyncRunResult(
        backendReachable: _status.isBackendReachable,
        syncedCount: 0,
        failedCount: 0,
        conflictCount: 0,
        authPaused: _status.authPaused,
      );
    }

    _isRunning = true;
    _emit(_status.copyWith(isSyncing: true, clearLastError: true));

    int synced = 0;
    int failed = 0;
    int conflicts = 0;
    bool authPaused = false;
    String? lastError;

    try {
      // Recover any events interrupted by an app restart or crash.
      await _db.resetStaleSyncingItems();

      final net = await _connectivity.getNetworkStatus();
      final reachable = await _iotRepository.checkBackendReachable();
      if (!reachable) {
        final summary = await _db.getSyncQueueSummary();
        _emit(
          _status.copyWith(
            isSyncing: false,
            hasWifiOrCellular: net.hasWifiTransport || net.hasCellularTransport,
            hasValidatedInternet: net.hasValidatedInternet,
            isBackendReachable: false,
            pendingCount: summary.pending,
            syncingCount: summary.syncing,
            failedCount: summary.failed,
            syncedCount: summary.synced,
          ),
        );
        return const SyncRunResult(
          backendReachable: false,
          syncedCount: 0,
          failedCount: 0,
          conflictCount: 0,
          authPaused: false,
          errorMessage: 'Backend API is currently unreachable.',
        );
      }

      final dueItems = await _db.fetchPendingSyncItems(
        limit: 50,
        ignoreBackoff: ignoreBackoff,
        nowUtc: nowUtc,
      );

      for (final item in dueItems) {
        await _db.markSyncItemSyncing(item.clientEventId);
        await refreshQueueMetrics();
        try {
          await _dispatchItem(item);
          await _db.markSyncItemSynced(item.clientEventId);
          synced++;
        } on ApiException catch (e) {
          if (e.statusCode == 401) {
            // Preserve item safely as pending; do not drop or mark permanently failed.
            await _db.resetStaleSyncingItems(
              onlyClientEventId: item.clientEventId,
            );
            authPaused = true;
            lastError = e.localizedMessage(false);
            await onAuthExpired?.call();
            break;
          } else if (e.statusCode == 409) {
            await _db.markSyncItemConflict(
              item.clientEventId,
              e.localizedMessage(false),
            );
            conflicts++;
            lastError = e.localizedMessage(false);
          } else if (_isPermanentClientError(e.statusCode)) {
            // Stop permanent 4xx client errors (400/403/404 non-DELETE/422) from looping forever.
            await _db.markSyncItemPermanentError(
              item.clientEventId,
              e.localizedMessage(false),
              statusCode: e.statusCode,
              nowUtc: nowUtc,
            );
            failed++;
            lastError = e.localizedMessage(false);
          } else {
            await _db.markSyncItemFailed(
              item.clientEventId,
              e.localizedMessage(false),
              nowUtc: nowUtc,
            );
            failed++;
            lastError = e.localizedMessage(false);
          }
        } catch (e) {
          await _db.markSyncItemFailed(
            item.clientEventId,
            e.toString(),
            nowUtc: nowUtc,
          );
          failed++;
          lastError = e.toString();
        }
      }

      final summary = await _db.getSyncQueueSummary();
      _emit(
        _status.copyWith(
          isSyncing: false,
          hasWifiOrCellular: net.hasWifiTransport || net.hasCellularTransport,
          hasValidatedInternet: net.hasValidatedInternet,
          isBackendReachable: true,
          pendingCount: summary.pending,
          syncingCount: summary.syncing,
          failedCount: summary.failed,
          syncedCount: summary.synced,
          authPaused: authPaused,
          lastSyncAtUtc: !authPaused
              ? (nowUtc ?? DateTime.now()).toUtc()
              : _status.lastSyncAtUtc,
          lastError: lastError,
          clearLastError: lastError == null,
        ),
      );

      if (!authPaused && onSyncBatchCompleted != null) {
        try {
          await onSyncBatchCompleted!();
        } catch (_) {
          // Post-sync refresh error must not discard already-acked outbox items.
        }
      }

      return SyncRunResult(
        backendReachable: true,
        syncedCount: synced,
        failedCount: failed,
        conflictCount: conflicts,
        authPaused: authPaused,
        errorMessage: lastError,
      );
    } finally {
      _isRunning = false;
    }
  }

  /// Identifies non-retryable 4xx client errors, excluding 401 (auth pause),
  /// 409 (conflict), and 408/429 (transient/rate-limit retryable).
  bool _isPermanentClientError(int? statusCode) {
    if (statusCode == null || statusCode < 400 || statusCode >= 500) {
      return false;
    }
    return statusCode != 401 &&
        statusCode != 408 &&
        statusCode != 409 &&
        statusCode != 429;
  }

  Future<void> _dispatchItem(SyncQueueItem item) async {
    final decoded = jsonDecode(item.payloadJson);
    final payload = decoded is Map
        ? Map<String, dynamic>.from(decoded)
        : <String, dynamic>{};

    switch ('${item.entityType}:${item.operation}') {
      case 'farm:create':
        payload['client_event_id'] = item.clientEventId;
        await _apiClient.post(
          '/farms',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'farm:update':
        final farmId = payload.remove('farm_id');
        await _apiClient.patch(
          '/farms/$farmId',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'field:create':
        final farmId = payload.remove('farm_id');
        payload['client_event_id'] = item.clientEventId;
        await _apiClient.post(
          '/farms/$farmId/fields',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'field:update':
        final fieldId = payload.remove('field_id');
        await _apiClient.patch(
          '/fields/$fieldId',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'field:delete':
        final fieldId = payload['field_id'];
        try {
          await _apiClient.delete(
            '/fields/$fieldId',
            skipUnauthorizedCallback: true,
          );
        } on ApiException catch (e) {
          // DELETE is idempotent: 404 means the field is already removed on server.
          if (e.statusCode != 404) rethrow;
        }
      case 'product:create':
        payload['client_event_id'] = item.clientEventId;
        await _apiClient.post(
          '/products',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'product:update':
        final productId = payload.remove('product_id');
        await _apiClient.patch(
          '/products/$productId',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'product:delete':
        final productId = payload['product_id'];
        try {
          await _apiClient.delete(
            '/products/$productId',
            skipUnauthorizedCallback: true,
          );
        } on ApiException catch (e) {
          // DELETE is idempotent: 404 means the product is already removed on server.
          if (e.statusCode != 404) rethrow;
        }
      case 'diagnosis:create':
        payload['client_event_id'] = item.clientEventId;
        await _apiClient.post(
          '/diagnoses',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'sensor:create':
        final fieldId = payload.remove('field_id');
        await _apiClient.post(
          '/fields/$fieldId/sensors',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'sensor:update':
        final sensorId = payload.remove('sensor_id');
        await _apiClient.patch(
          '/sensors/$sensorId',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'support_ticket:create':
        payload['client_event_id'] = item.clientEventId;
        await _apiClient.post(
          '/support-tickets',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'support_reply:create':
        final ticketId = payload.remove('ticket_id');
        final isAdminReply = payload.remove('is_admin') == true;
        payload['client_event_id'] = item.clientEventId;
        await _apiClient.post(
          isAdminReply
              ? '/admin/support/tickets/$ticketId/replies'
              : '/support/tickets/$ticketId/replies',
          data: payload,
          skipUnauthorizedCallback: true,
        );
      case 'product_image:upload':
        final productId = payload['product_id'];
        final imagePath = (payload['image_path'] ?? '').toString().trim();
        final isPrimary = payload['is_primary'] != false;
        final file = File(imagePath);
        if (productId == null || imagePath.isEmpty || !file.existsSync() || file.lengthSync() <= 0) {
          throw ApiException(
            type: ApiErrorType.validation,
            statusCode: 400,
            userMessageAr: AppStrings.tr('تعذر العثور على ملف الصورة المحلي لإعادة الرفع.'),
            serverMessage: 'Queued product image file missing: $imagePath',
          );
        }
        await _apiClient.postMultipart(
          '/products/$productId/images',
          buildFormData: () => FormData.fromMap({
            'image': MultipartFile.fromFileSync(imagePath),
            'is_primary': isPrimary ? '1' : '0',
          }),
          skipUnauthorizedCallback: true,
        );
      default:
        throw ApiException(
          type: ApiErrorType.unknown,
          userMessageAr: AppStrings.tr('عملية مزامنة غير مدعومة.'),
          serverMessage:
              'Unsupported sync operation: ${item.entityType}:${item.operation}',
          statusCode: 400,
        );
    }
  }
}
