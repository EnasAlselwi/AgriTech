import 'dart:convert';
import 'dart:typed_data';

import 'package:agritech/services/database/app_database.dart';
import 'package:agritech/services/iot/esp32_connectivity_service.dart';
import 'package:agritech/services/iot/iot_repository.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:agritech/services/sync/sync_engine.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryTokenStorage implements TokenStorage {
  _MemoryTokenStorage(this._token);
  String? _token;

  @override
  Future<void> deleteToken() async => _token = null;

  @override
  Future<bool> hasToken() async => _token != null && _token!.isNotEmpty;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> saveToken(String token) async => _token = token;
}

class _StubConnectivityDriver implements Esp32ConnectivityDriver {
  @override
  Future<BluetoothAdapterState> checkBluetoothStatus() async =>
      const BluetoothAdapterState(
        supported: false,
        enabled: false,
        permissionsGranted: false,
      );

  @override
  Future<BleConnectionResult> connectBleDevice(
    String deviceId, {
    int timeoutMs = 10000,
  }) async => BleConnectionResult(
    connected: false,
    deviceId: deviceId,
    provisioningSupported: false,
  );

  @override
  Future<void> disconnectBleDevice() async {}

  @override
  Future<NetworkConnectivityState> getNetworkStatus() async =>
      const NetworkConnectivityState(
        hasWifiTransport: true,
        hasCellularTransport: false,
        hasValidatedInternet: true,
      );

  @override
  Future<LocalEsp32ProbeResult> probeLocalEsp32({
    required String host,
    int port = 80,
    int timeoutMs = 3000,
  }) async => LocalEsp32ProbeResult(reachable: false, host: host, port: port);

  @override
  Future<WifiProvisioningResult> provisionWifiOverBle({
    required String ssid,
    required String password,
    String apiBaseUrl = '',
  }) async => const WifiProvisioningResult(sent: false);

  @override
  Future<bool> requestBluetoothPermissions() async => false;

  @override
  Future<List<BleDiscoveredDevice>> scanBleDevices({
    int timeoutMs = 6000,
  }) async => const [];

  @override
  Future<void> stopBleScan() async {}
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);
  final ResponseBody Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return _handler(options);
  }
}

ResponseBody _json(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  setUp(() {
    AppDatabase.instance.clearInMemoryReferenceCache();
  });

  SyncEngine buildEngine(
    ResponseBody Function(RequestOptions options) handler, {
    Future<void> Function()? onAuthExpired,
  }) {
    final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
      ..httpClientAdapter = _StubAdapter(handler);
    final apiClient = ApiClient(
      tokenStorage: _MemoryTokenStorage('sanctum-token'),
      dio: dio,
    );
    return SyncEngine(
      apiClient: apiClient,
      iotRepository: IoTRepository(apiClient: apiClient),
      connectivityDriver: _StubConnectivityDriver(),
      onAuthExpired: onAuthExpired,
    );
  }

  group('Offline Sync Hardening', () {
    test('marks 422, 403, 400, and non-DELETE 404 as permanent errors without retrying', () async {
      final statusByEvent = <String, int>{
        'evt-422': 422,
        'evt-403': 403,
        'evt-400': 400,
        'evt-404': 404,
      };
      int calls = 0;

      final engine = buildEngine((options) {
        if (options.path.contains('/sensor-types')) {
          return _json({'success': true, 'data': []});
        }
        calls++;
        final data = options.data as Map<String, dynamic>? ?? {};
        final eventId = data['client_event_id']?.toString() ?? 'evt-404';
        final code = statusByEvent[eventId] ?? 404;
        return _json({'message': 'Rejected $code'}, statusCode: code);
      });

      final t0 = DateTime.utc(2026, 12, 20, 12, 0, 0);
      await engine.enqueueOfflineOperation(
        entityType: 'diagnosis',
        operation: 'create',
        clientEventId: 'evt-422',
        createdAtUtc: t0,
        payload: {'farm_id': 1, 'confidence_score': 0.8},
      );
      await engine.enqueueOfflineOperation(
        entityType: 'diagnosis',
        operation: 'create',
        clientEventId: 'evt-403',
        createdAtUtc: t0,
        payload: {'farm_id': 1, 'confidence_score': 0.8},
      );
      await engine.enqueueOfflineOperation(
        entityType: 'diagnosis',
        operation: 'create',
        clientEventId: 'evt-400',
        createdAtUtc: t0,
        payload: {'farm_id': 1, 'confidence_score': 0.8},
      );
      await engine.enqueueOfflineOperation(
        entityType: 'farm',
        operation: 'update',
        clientEventId: 'evt-404',
        createdAtUtc: t0,
        payload: {'farm_id': 999, 'farm_name': 'Missing'},
      );

      final run = await engine.synchronizeNow(nowUtc: t0);
      expect(run.backendReachable, isTrue);
      expect(run.syncedCount, 0);
      expect(run.failedCount, 4);
      expect(calls, 4);

      final rows = await AppDatabase.instance.fetchAllSyncItems();
      expect(rows.length, 4);
      for (final row in rows) {
        expect(row.status, 'failed');
        expect(row.retryCount, 99);
        expect(row.nextRetryAtUtc, isNull);
        expect(row.lastError, startsWith('CLIENT_ERROR (HTTP '));
      }

      // حتى عند الضغط اليدوي (ignoreBackoff: true) لا تُعاد العناصر ذات retry_count=99
      final manualRetry = await engine.synchronizeNow(
        ignoreBackoff: true,
        nowUtc: t0.add(const Duration(hours: 2)),
      );
      expect(manualRetry.syncedCount, 0);
      expect(manualRetry.failedCount, 0);
      expect(calls, 4);
    });

    test('keeps 429, 408, and 503 retryable with exponential backoff', () async {
      final codes = [429, 408, 503];
      int idx = 0;

      final engine = buildEngine((options) {
        if (options.path.contains('/sensor-types')) {
          return _json({'success': true, 'data': []});
        }
        final code = codes[idx % codes.length];
        idx++;
        return _json({'message': 'Transient $code'}, statusCode: code);
      });

      final t0 = DateTime.utc(2026, 12, 20, 12, 0, 0);
      for (final c in codes) {
        await engine.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          clientEventId: 'evt-$c',
          createdAtUtc: t0,
          payload: {'farm_id': 1, 'confidence_score': 0.9},
        );
      }

      final run = await engine.synchronizeNow(nowUtc: t0);
      expect(run.failedCount, 3);
      expect(run.syncedCount, 0);

      final rows = await AppDatabase.instance.fetchAllSyncItems();
      for (final row in rows) {
        expect(row.status, 'failed');
        expect(row.retryCount, 1);
        expect(row.nextRetryAtUtc, isNotNull);
        expect(DateTime.parse(row.nextRetryAtUtc!).isAfter(t0), isTrue);
      }
    });

    test('preserves 401 pause, 409 conflict, and idempotent 404 DELETE behavior', () async {
      bool authExpiredCalled = false;
      final engine = buildEngine(
        (options) {
          if (options.path.contains('/sensor-types')) {
            return _json({'success': true, 'data': []});
          }
          if (options.method == 'DELETE' && options.path == '/fields/77') {
            return _json({'message': 'Already deleted'}, statusCode: 404);
          }
          if (options.path == '/diagnoses') {
            final data = options.data as Map<String, dynamic>;
            if (data['client_event_id'] == 'evt-409') {
              return _json({'message': 'Payload mismatch'}, statusCode: 409);
            }
            if (data['client_event_id'] == 'evt-401') {
              return _json({'message': 'Unauthenticated'}, statusCode: 401);
            }
          }
          return _json({'success': true, 'data': {}});
        },
        onAuthExpired: () async {
          authExpiredCalled = true;
        },
      );

      final t0 = DateTime.utc(2026, 12, 20, 12, 0, 0);
      await engine.enqueueOfflineOperation(
        entityType: 'field',
        operation: 'delete',
        clientEventId: 'evt-del-404',
        createdAtUtc: t0,
        payload: {'field_id': 77},
      );
      await engine.enqueueOfflineOperation(
        entityType: 'diagnosis',
        operation: 'create',
        clientEventId: 'evt-409',
        createdAtUtc: t0,
        payload: {'farm_id': 1, 'confidence_score': 0.5},
      );
      await engine.enqueueOfflineOperation(
        entityType: 'diagnosis',
        operation: 'create',
        clientEventId: 'evt-401',
        createdAtUtc: t0,
        payload: {'farm_id': 1, 'confidence_score': 0.6},
      );

      final run = await engine.synchronizeNow(nowUtc: t0);
      expect(run.syncedCount, 1);
      expect(run.conflictCount, 1);
      expect(run.authPaused, isTrue);
      expect(authExpiredCalled, isTrue);

      final rows = {
        for (final r in await AppDatabase.instance.fetchAllSyncItems())
          r.clientEventId: r,
      };
      expect(rows['evt-del-404']!.status, 'synced');
      expect(rows['evt-409']!.status, 'failed');
      expect(rows['evt-409']!.retryCount, 99);
      expect(rows['evt-409']!.lastError, startsWith('CONFLICT:'));
      expect(rows['evt-401']!.status, 'pending');
    });

    test('normalizes UTC ISO8601 offset formats (+00:00 vs Z) in comparisons', () async {
      final db = AppDatabase.instance;
      final tBase = DateTime.utc(2026, 12, 20, 12, 0, 0);

      // +00:00 مقابل Z لنفس اللحظة الزمنية
      await db.enqueueSyncOperation(
        entityType: 'farm',
        operation: 'create',
        clientEventId: 'evt-offset',
        createdAtUtc: tBase,
        payload: {'farm_name': 'Offset Farm'},
      );
      final dueAtExactSameInstant = await db.fetchPendingSyncItems(
        nowUtc: DateTime.parse('2026-12-20T12:00:00+00:00'),
      );
      expect(dueAtExactSameInstant.map((e) => e.clientEventId), ['evt-offset']);

      // حارس serverTimestampUtc لا يسمح بالكتابة فوق لقطة أحدث بلقطة أقدم
      await db.saveCachedEntity(
        entityType: 'sensor',
        entityId: '10',
        payload: {'value': 'new'},
        serverTimestampUtc: DateTime.parse('2026-12-20T12:05:00+00:00'),
      );
      await db.saveCachedEntity(
        entityType: 'sensor',
        entityId: '10',
        payload: {'value': 'old'},
        serverTimestampUtc: DateTime.parse('2026-12-20T12:04:59Z'),
      );
      final cached = await db.readCachedEntity(entityType: 'sensor', entityId: '10');
      expect(cached?.payload['value'], 'new');
    });
  });
}
