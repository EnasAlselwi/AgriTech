import 'dart:convert';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Represents an offline operation queued in the local SQLite transactional outbox.
class SyncQueueItem {
  const SyncQueueItem({
    this.id,
    required this.clientEventId,
    required this.entityType,
    required this.operation,
    required this.payloadJson,
    this.status = 'pending',
    this.retryCount = 0,
    this.nextRetryAtUtc,
    this.lastError,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final int? id;
  final String clientEventId;
  final String entityType;
  final String operation;
  final String payloadJson;
  final String status; // 'pending' | 'syncing' | 'synced' | 'failed'
  final int retryCount;
  final String? nextRetryAtUtc;
  final String? lastError;
  final String createdAtUtc;
  final String updatedAtUtc;

  Map<String, Object?> toMap() => {
    'client_event_id': clientEventId,
    'entity_type': entityType,
    'operation': operation,
    'payload_json': payloadJson,
    'status': status,
    'retry_count': retryCount,
    'next_retry_at_utc': nextRetryAtUtc,
    'last_error': lastError,
    'created_at_utc': createdAtUtc,
    'updated_at_utc': updatedAtUtc,
  };

  factory SyncQueueItem.fromMap(Map<String, Object?> map) {
    return SyncQueueItem(
      id: (map['id'] as num?)?.toInt(),
      clientEventId: (map['client_event_id'] ?? '').toString(),
      entityType: (map['entity_type'] ?? '').toString(),
      operation: (map['operation'] ?? '').toString(),
      payloadJson: (map['payload_json'] ?? '{}').toString(),
      status: (map['status'] ?? 'pending').toString(),
      retryCount: (map['retry_count'] as num?)?.toInt() ?? 0,
      nextRetryAtUtc: map['next_retry_at_utc']?.toString(),
      lastError: map['last_error']?.toString(),
      createdAtUtc: (map['created_at_utc'] ?? '').toString(),
      updatedAtUtc: (map['updated_at_utc'] ?? '').toString(),
    );
  }
}

/// Local SQLite offline-first storage and transactional sync queue foundation.
///
/// Tables:
/// - `reference_cache`: stores bilingual reference catalogs (`governorates`,
///   `districts`, `crop_categories`, `crops`, `crop_varieties`) with UTC timestamp.
/// - `cached_entities`: local JSON snapshot cache for farms, fields, products,
///   diagnoses, and recommendations.
/// - `sync_queue`: persistent outbox with unique `client_event_id`, exponential
///   backoff (`retry_count`, `next_retry_at_utc`), and explicit `status` tracking
///   so pending operations are never silently dropped before server acknowledgement.
class AppDatabase {
  AppDatabase._({DatabaseFactory? databaseFactory, String? dbPath})
    : _databaseFactory = databaseFactory,
      _dbPathOverride = dbPath;

  static final AppDatabase instance = AppDatabase._();

  /// Creates an isolated [AppDatabase] bound to an explicit [DatabaseFactory]
  /// and on-disk [dbPath] (used by real on-disk SQLite integration tests).
  factory AppDatabase.forTesting({
    required DatabaseFactory databaseFactory,
    required String dbPath,
  }) {
    return AppDatabase._(databaseFactory: databaseFactory, dbPath: dbPath);
  }

  static const String _dbName = 'agritech_offline_v1.db';
  static const int _dbVersion = 1;

  final DatabaseFactory? _databaseFactory;
  final String? _dbPathOverride;
  Database? _db;
  Future<Database?>? _openingFuture;

  /// True when backed by an active native/on-disk SQLite [Database] connection
  /// rather than the unit-test in-memory fallback.
  bool get isUsingRealSqlite => _db != null && _db!.isOpen;

  /// Explicitly opens and initializes the underlying database if supported.
  Future<void> ensureInitialized() async {
    await _openIfSupported();
  }

  /// Closes the underlying SQLite connection and resets memory mirrors.
  Future<void> close() async {
    final inFlight = _openingFuture;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {}
      _openingFuture = null;
    }
    final active = _db;
    _db = null;
    if (active != null && active.isOpen) {
      await active.close();
    }
    clearInMemoryReferenceCache();
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS reference_cache (
        cache_key TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cached_entities (
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL,
        PRIMARY KEY (entity_type, entity_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        client_event_id TEXT NOT NULL UNIQUE,
        entity_type TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        retry_count INTEGER NOT NULL DEFAULT 0,
        next_retry_at_utc TEXT,
        last_error TEXT,
        created_at_utc TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_sync_queue_status_retry
      ON sync_queue (status, next_retry_at_utc)
    ''');
  }

  Future<Database?> _openIfSupported() async {
    if (_db != null && _db!.isOpen) return _db;
    final inFlight = _openingFuture;
    if (inFlight != null) return inFlight;

    final future = _openInternal();
    _openingFuture = future;
    try {
      return await future;
    } finally {
      if (identical(_openingFuture, future)) {
        _openingFuture = null;
      }
    }
  }

  Future<Database?> _openInternal() async {
    if (_db != null && _db!.isOpen) return _db;
    if (_databaseFactory != null && _dbPathOverride != null) {
      _db = await _databaseFactory.openDatabase(
        _dbPathOverride,
        options: OpenDatabaseOptions(version: _dbVersion, onCreate: _onCreate),
      );
      return _db;
    }
    try {
      final dbDir = await getDatabasesPath();
      final dbPath = p.join(dbDir, _dbName);
      _db = await openDatabase(
        dbPath,
        version: _dbVersion,
        onCreate: _onCreate,
      );
      return _db;
    } catch (_) {
      // Gracefully degrade in non-native unit/widget test environments.
      return null;
    }
  }

  /// Generates a stable RFC 4122-style UUIDv4 client event ID for idempotency.
  static String generateClientEventId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<void> saveReferenceCache(
    String cacheKey,
    Map<String, dynamic> payload,
  ) async {
    _memoryReferenceCache[cacheKey] = Map<String, dynamic>.from(payload);
    final db = await _openIfSupported();
    if (db == null) return;
    await db.insert('reference_cache', {
      'cache_key': cacheKey,
      'payload_json': jsonEncode(payload),
      'updated_at_utc': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<String, dynamic>?> readReferenceCache(String cacheKey) async {
    final db = await _openIfSupported();
    if (db != null) {
      final rows = await db.query(
        'reference_cache',
        where: 'cache_key = ?',
        whereArgs: [cacheKey],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        try {
          final decoded = jsonDecode(rows.first['payload_json'].toString());
          if (decoded is Map<String, dynamic>) {
            _memoryReferenceCache[cacheKey] = decoded;
            return decoded;
          }
          if (decoded is Map) {
            final map = Map<String, dynamic>.from(decoded);
            _memoryReferenceCache[cacheKey] = map;
            return map;
          }
        } catch (_) {}
      }
      return null;
    }
    final mem = _memoryReferenceCache[cacheKey];
    return mem == null ? null : Map<String, dynamic>.from(mem);
  }

  final Map<String, Map<String, dynamic>> _memoryReferenceCache = {};

  /// Clears in-memory fallback cache (used in unit tests to isolate runs).
  void clearInMemoryReferenceCache() {
    _memoryReferenceCache.clear();
    _memoryEntityCache.clear();
    _memorySyncQueue.clear();
    _nextMemoryQueueId = 1;
  }

  final Map<String, Map<String, dynamic>> _memoryEntityCache = {};
  final List<Map<String, Object?>> _memorySyncQueue = [];
  int _nextMemoryQueueId = 1;

  /// Persists a JSON snapshot in `cached_entities` keyed by `(entityType, entityId)`.
  /// Never overwrites a newer server snapshot with an older cached timestamp.
  Future<void> saveCachedEntity({
    required String entityType,
    required String entityId,
    required Map<String, dynamic> payload,
    DateTime? serverTimestampUtc,
  }) async {
    final nowUtc = (serverTimestampUtc ?? DateTime.now()).toUtc();
    final key = '$entityType::$entityId';
    final existing = await readCachedEntity(
      entityType: entityType,
      entityId: entityId,
    );
    if (existing != null) {
      final prevTs = DateTime.tryParse(existing.updatedAtUtc)?.toUtc();
      if (prevTs != null && nowUtc.isBefore(prevTs)) {
        return;
      }
      if (prevTs == null &&
          nowUtc.toIso8601String().compareTo(existing.updatedAtUtc) < 0) {
        return;
      }
    }

    final envelope = <String, dynamic>{
      'payload': payload,
      'updated_at_utc': nowUtc.toIso8601String(),
    };
    _memoryEntityCache[key] = envelope;

    final db = await _openIfSupported();
    if (db == null) return;
    await db.insert('cached_entities', {
      'entity_type': entityType,
      'entity_id': entityId,
      'payload_json': jsonEncode(payload),
      'updated_at_utc': nowUtc.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<({Map<String, dynamic> payload, String updatedAtUtc})?>
  readCachedEntity({
    required String entityType,
    required String entityId,
  }) async {
    final key = '$entityType::$entityId';
    final db = await _openIfSupported();
    if (db != null) {
      final rows = await db.query(
        'cached_entities',
        where: 'entity_type = ? AND entity_id = ?',
        whereArgs: [entityType, entityId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        try {
          final decoded = jsonDecode(rows.first['payload_json'].toString());
          if (decoded is Map) {
            final map = Map<String, dynamic>.from(decoded);
            final ts = (rows.first['updated_at_utc'] ?? '').toString();
            _memoryEntityCache[key] = {'payload': map, 'updated_at_utc': ts};
            return (payload: map, updatedAtUtc: ts);
          }
        } catch (_) {}
      }
      return null;
    }
    final mem = _memoryEntityCache[key];
    if (mem == null) return null;
    final payload = mem['payload'];
    if (payload is! Map) return null;
    return (
      payload: Map<String, dynamic>.from(payload),
      updatedAtUtc: (mem['updated_at_utc'] ?? '').toString(),
    );
  }

  /// Removes a cached entity snapshot (e.g., cached user metadata on logout).
  Future<void> deleteCachedEntity({
    required String entityType,
    required String entityId,
  }) async {
    _memoryEntityCache.remove('$entityType::$entityId');
    final db = await _openIfSupported();
    if (db == null) return;
    await db.delete(
      'cached_entities',
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: [entityType, entityId],
    );
  }

  Future<SyncQueueItem> enqueueSyncOperation({
    required String entityType,
    required String operation,
    required Map<String, dynamic> payload,
    String? clientEventId,
    DateTime? createdAtUtc,
  }) async {
    final eventId = (clientEventId != null && clientEventId.trim().isNotEmpty)
        ? clientEventId.trim()
        : generateClientEventId();
    final nowUtc = (createdAtUtc ?? DateTime.now()).toUtc().toIso8601String();
    final row = <String, Object?>{
      'client_event_id': eventId,
      'entity_type': entityType,
      'operation': operation,
      'payload_json': jsonEncode(payload),
      'status': 'pending',
      'retry_count': 0,
      'next_retry_at_utc': nowUtc,
      'last_error': null,
      'created_at_utc': nowUtc,
      'updated_at_utc': nowUtc,
    };

    // Idempotent insert in memory mirror (unique client_event_id)
    final existingIdx = _memorySyncQueue.indexWhere(
      (r) => r['client_event_id'] == eventId,
    );
    if (existingIdx == -1) {
      final memEntry = Map<String, Object?>.from(row);
      memEntry['id'] = _nextMemoryQueueId++;
      _memorySyncQueue.add(memEntry);
    }

    final db = await _openIfSupported();
    if (db != null) {
      await db.insert(
        'sync_queue',
        row,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      final persisted = await db.query(
        'sync_queue',
        where: 'client_event_id = ?',
        whereArgs: [eventId],
        limit: 1,
      );
      if (persisted.isNotEmpty) {
        return SyncQueueItem.fromMap(persisted.first);
      }
    }

    final memRow = _memorySyncQueue.firstWhere(
      (r) => r['client_event_id'] == eventId,
      orElse: () => row,
    );
    return SyncQueueItem.fromMap(memRow);
  }

  /// مقارنة زمنية موحّدة بتوقيت UTC تدعم صيغ ISO8601 المختلفة (مثل `Z` و`+00:00`)
  /// مع العودة الآمنة للمقارنة النصية عند تعذّر تحليل أحد الطوابع.
  static bool _isTimestampDue(String? nextRetryRaw, String cutoffRaw) {
    if (nextRetryRaw == null || nextRetryRaw.trim().isEmpty) {
      return true;
    }
    final nextRetryUtc = DateTime.tryParse(nextRetryRaw)?.toUtc();
    final cutoffUtc = DateTime.tryParse(cutoffRaw)?.toUtc();
    if (nextRetryUtc != null && cutoffUtc != null) {
      return !nextRetryUtc.isAfter(cutoffUtc);
    }
    return nextRetryRaw.compareTo(cutoffRaw) <= 0;
  }

  Future<List<SyncQueueItem>> fetchPendingSyncItems({
    int limit = 25,
    bool ignoreBackoff = false,
    DateTime? nowUtc,
  }) async {
    final cutoff = (nowUtc ?? DateTime.now()).toUtc().toIso8601String();
    final db = await _openIfSupported();
    if (db != null) {
      final rows = ignoreBackoff
          ? await db.query(
              'sync_queue',
              where: "status IN ('pending', 'failed') AND retry_count < 99",
              orderBy: 'id ASC',
              limit: limit,
            )
          : await db.query(
              'sync_queue',
              where: "status IN ('pending', 'failed') AND retry_count < 99",
              orderBy: 'id ASC',
              limit: limit * 2,
            );
      final parsed = rows.map(SyncQueueItem.fromMap);
      if (ignoreBackoff) {
        return parsed.toList();
      }
      return parsed
          .where((item) => _isTimestampDue(item.nextRetryAtUtc, cutoff))
          .take(limit)
          .toList();
    }

    return _memorySyncQueue
        .where((r) {
          final status = (r['status'] ?? '').toString();
          final retries = (r['retry_count'] as num?)?.toInt() ?? 0;
          if ((status != 'pending' && status != 'failed') || retries >= 99) {
            return false;
          }
          if (ignoreBackoff) return true;
          final nextRetry = r['next_retry_at_utc']?.toString();
          return _isTimestampDue(nextRetry, cutoff);
        })
        .take(limit)
        .map(SyncQueueItem.fromMap)
        .toList();
  }

  Future<List<SyncQueueItem>> fetchAllSyncItems({int limit = 100}) async {
    final db = await _openIfSupported();
    if (db != null) {
      final rows = await db.query(
        'sync_queue',
        orderBy: 'id ASC',
        limit: limit,
      );
      return rows.map(SyncQueueItem.fromMap).toList();
    }
    return _memorySyncQueue.take(limit).map(SyncQueueItem.fromMap).toList();
  }

  Future<void> markSyncItemSyncing(String clientEventId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    for (final r in _memorySyncQueue) {
      if (r['client_event_id'] == clientEventId) {
        r['status'] = 'syncing';
        r['updated_at_utc'] = now;
      }
    }
    final db = await _openIfSupported();
    if (db == null) return;
    await db.update(
      'sync_queue',
      {'status': 'syncing', 'updated_at_utc': now},
      where: 'client_event_id = ?',
      whereArgs: [clientEventId],
    );
  }

  /// Restores any interrupted `syncing` rows back to `pending` (e.g., after app
  /// restart or session expiry) so no offline event is ever lost.
  Future<void> resetStaleSyncingItems({String? onlyClientEventId}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    for (final r in _memorySyncQueue) {
      final matches =
          onlyClientEventId == null ||
          r['client_event_id'] == onlyClientEventId;
      if (matches && r['status'] == 'syncing') {
        r['status'] = 'pending';
        r['updated_at_utc'] = now;
      }
    }
    final db = await _openIfSupported();
    if (db == null) return;
    if (onlyClientEventId != null) {
      await db.update(
        'sync_queue',
        {'status': 'pending', 'updated_at_utc': now},
        where: "client_event_id = ? AND status = 'syncing'",
        whereArgs: [onlyClientEventId],
      );
    } else {
      await db.update(
        'sync_queue',
        {'status': 'pending', 'updated_at_utc': now},
        where: "status = 'syncing'",
      );
    }
  }

  Future<void> markSyncItemSynced(String clientEventId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    for (final r in _memorySyncQueue) {
      if (r['client_event_id'] == clientEventId) {
        r['status'] = 'synced';
        r['last_error'] = null;
        r['updated_at_utc'] = now;
      }
    }
    final db = await _openIfSupported();
    if (db == null) return;
    await db.update(
      'sync_queue',
      {'status': 'synced', 'last_error': null, 'updated_at_utc': now},
      where: 'client_event_id = ?',
      whereArgs: [clientEventId],
    );
  }

  /// Marks an item as failed with capped exponential backoff (30s * 2^retry, max 30m).
  Future<void> markSyncItemFailed(
    String clientEventId,
    String error, {
    DateTime? nowUtc,
  }) async {
    final now = (nowUtc ?? DateTime.now()).toUtc();
    int prevRetries = 0;

    final db = await _openIfSupported();
    if (db != null) {
      final rows = await db.query(
        'sync_queue',
        columns: ['retry_count'],
        where: 'client_event_id = ?',
        whereArgs: [clientEventId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        prevRetries = (rows.first['retry_count'] as num?)?.toInt() ?? 0;
      }
    } else {
      for (final r in _memorySyncQueue) {
        if (r['client_event_id'] == clientEventId) {
          prevRetries = (r['retry_count'] as num?)?.toInt() ?? 0;
          break;
        }
      }
    }

    final nextRetries = prevRetries + 1;
    final delaySec = min(1800, 30 * (1 << min(nextRetries, 6)));
    final nextRetryIso = now.add(Duration(seconds: delaySec)).toIso8601String();

    for (final r in _memorySyncQueue) {
      if (r['client_event_id'] == clientEventId) {
        r['status'] = 'failed';
        r['retry_count'] = nextRetries;
        r['next_retry_at_utc'] = nextRetryIso;
        r['last_error'] = error;
        r['updated_at_utc'] = now.toIso8601String();
      }
    }

    if (db == null) return;
    await db.update(
      'sync_queue',
      {
        'status': 'failed',
        'retry_count': nextRetries,
        'next_retry_at_utc': nextRetryIso,
        'last_error': error,
        'updated_at_utc': now.toIso8601String(),
      },
      where: 'client_event_id = ?',
      whereArgs: [clientEventId],
    );
  }

  /// يعلّم أخطاء العميل الدائمة (`4xx` عدا `401`/`408`/`409`/`429`) كفاشلة نهائياً
  /// دون حذف السجل من `sync_queue` ودون إدخاله في حلقة إعادة محاولة غير مجدية.
  Future<void> markSyncItemPermanentError(
    String clientEventId,
    String error, {
    int? statusCode,
    DateTime? nowUtc,
  }) async {
    final now = (nowUtc ?? DateTime.now()).toUtc().toIso8601String();
    final prefix = statusCode != null
        ? 'CLIENT_ERROR (HTTP $statusCode): '
        : 'CLIENT_ERROR: ';
    final taggedError = '$prefix$error';

    for (final r in _memorySyncQueue) {
      if (r['client_event_id'] == clientEventId) {
        r['status'] = 'failed';
        r['retry_count'] = 99;
        r['next_retry_at_utc'] = null;
        r['last_error'] = taggedError;
        r['updated_at_utc'] = now;
      }
    }
    final db = await _openIfSupported();
    if (db == null) return;
    await db.update(
      'sync_queue',
      {
        'status': 'failed',
        'retry_count': 99,
        'next_retry_at_utc': null,
        'last_error': taggedError,
        'updated_at_utc': now,
      },
      where: 'client_event_id = ?',
      whereArgs: [clientEventId],
    );
  }

  /// Marks a non-retryable server conflict (`409 Conflict`, e.g., reused
  /// `client_event_id` with a different payload) without deleting audit history.
  Future<void> markSyncItemConflict(String clientEventId, String error) async {
    final now = DateTime.now().toUtc().toIso8601String();
    for (final r in _memorySyncQueue) {
      if (r['client_event_id'] == clientEventId) {
        r['status'] = 'failed';
        r['retry_count'] = 99;
        r['next_retry_at_utc'] = null;
        r['last_error'] = 'CONFLICT: $error';
        r['updated_at_utc'] = now;
      }
    }
    final db = await _openIfSupported();
    if (db == null) return;
    await db.update(
      'sync_queue',
      {
        'status': 'failed',
        'retry_count': 99,
        'next_retry_at_utc': null,
        'last_error': 'CONFLICT: $error',
        'updated_at_utc': now,
      },
      where: 'client_event_id = ?',
      whereArgs: [clientEventId],
    );
  }

  /// جلب العمليات ذات الفشل الدائم فقط (`status = 'failed' AND retry_count >= 99`).
  Future<List<SyncQueueItem>> fetchPermanentFailedSyncItems({
    int limit = 50,
  }) async {
    final db = await _openIfSupported();
    if (db != null) {
      final rows = await db.query(
        'sync_queue',
        where: "status = 'failed' AND retry_count >= 99",
        orderBy: 'id DESC',
        limit: limit,
      );
      return rows.map(SyncQueueItem.fromMap).toList();
    }

    return _memorySyncQueue
        .where((r) {
          final status = (r['status'] ?? '').toString();
          final retries = (r['retry_count'] as num?)?.toInt() ?? 0;
          return status == 'failed' && retries >= 99;
        })
        .toList()
        .reversed
        .take(limit)
        .map(SyncQueueItem.fromMap)
        .toList();
  }

  /// حذف سجل فشل دائم واحد فقط بشرط `id = ? AND status = 'failed' AND retry_count >= 99`.
  /// يُحظر تماماً حذف أي عملية `pending` أو `syncing` أو قابلة لإعادة المحاولة (`retry_count < 99`).
  Future<int> dismissPermanentFailedSyncItem(int id) async {
    final db = await _openIfSupported();
    if (db != null) {
      final deleted = await db.delete(
        'sync_queue',
        where: "id = ? AND status = 'failed' AND retry_count >= 99",
        whereArgs: [id],
      );
      _memorySyncQueue.removeWhere(
        (r) =>
            (r['id'] as num?)?.toInt() == id &&
            r['status'] == 'failed' &&
            ((r['retry_count'] as num?)?.toInt() ?? 0) >= 99,
      );
      return deleted;
    }

    final before = _memorySyncQueue.length;
    _memorySyncQueue.removeWhere(
      (r) =>
          (r['id'] as num?)?.toInt() == id &&
          r['status'] == 'failed' &&
          ((r['retry_count'] as num?)?.toInt() ?? 0) >= 99,
    );
    return before - _memorySyncQueue.length;
  }

  Future<({int pending, int syncing, int failed, int synced})>
  getSyncQueueSummary() async {
    final db = await _openIfSupported();
    if (db != null) {
      final rows = await db.rawQuery(
        'SELECT status, COUNT(*) AS cnt FROM sync_queue GROUP BY status',
      );
      int pending = 0, syncing = 0, failed = 0, synced = 0;
      for (final row in rows) {
        final cnt = (row['cnt'] as num?)?.toInt() ?? 0;
        switch (row['status']) {
          case 'pending':
            pending = cnt;
          case 'syncing':
            syncing = cnt;
          case 'failed':
            failed = cnt;
          case 'synced':
            synced = cnt;
        }
      }
      return (pending: pending, syncing: syncing, failed: failed, synced: synced);
    }

    int pending = 0, syncing = 0, failed = 0, synced = 0;
    for (final r in _memorySyncQueue) {
      switch (r['status']) {
        case 'pending':
          pending++;
        case 'syncing':
          syncing++;
        case 'failed':
          failed++;
        case 'synced':
          synced++;
      }
    }
    return (pending: pending, syncing: syncing, failed: failed, synced: synced);
  }

  Future<int> countPendingSyncItems() async {
    final summary = await getSyncQueueSummary();
    return summary.pending + summary.failed + summary.syncing;
  }
}
