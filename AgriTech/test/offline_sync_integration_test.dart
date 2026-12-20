// REAL END-TO-END INTEGRATION TEST (On-Disk SQLite <-> Running Local Laravel HTTP)
//
// Unlike unit tests that use mocked Dio adapters and AppDatabase's in-memory
// fallback, this integration suite executes:
// 1. Real on-disk SQLite `.db` files via PDO SQLite implementing sqflite's
//    DatabaseFactory / Database interfaces (running AppDatabase's real DDL,
//    UNIQUE constraints, indexes, updates, close/reopen restart survival).
// 2. A real running local Laravel HTTP server (`php artisan serve`) backed by a
//    disposable temporary copy of `agritech_backend/database/database.sqlite`
//    (the active production/dev database file is NEVER modified).
// 3. Real Dio TCP HTTP requests against localhost (zero mocked HttpClientAdapter).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/core/errors/api_exception.dart';
import 'package:agritech/models/agritech_models.dart';
import 'package:agritech/services/database/app_database.dart';
import 'package:agritech/services/iot/esp32_connectivity_service.dart';
import 'package:agritech/services/iot/iot_repository.dart';
import 'package:agritech/services/network/api_client.dart';
import 'package:agritech/services/storage/secure_token_storage.dart';
import 'package:agritech/services/sync/sync_engine.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

// =============================================================================
// 1. Real On-Disk SQLite Driver (Persistent PHP PDO SQLite Worker -> sqflite API)
// =============================================================================

const String _phpSqliteWorkerScript = r'''
<?php
ini_set('display_errors', '0');
$dbPath = $argv[1];
$pdo = new PDO('sqlite:' . $dbPath);
$pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
$pdo->exec('PRAGMA foreign_keys = ON;');
$pdo->exec('PRAGMA busy_timeout = 5000;');

while (($line = fgets(STDIN)) !== false) {
    $line = trim($line);
    if ($line === '') {
        continue;
    }
    $req = json_decode($line, true);
    if (!is_array($req)) {
        fwrite(STDOUT, json_encode(['ok' => false, 'error' => 'Invalid JSON']) . "\n");
        fflush(STDOUT);
        continue;
    }
    $cmd = $req['cmd'] ?? '';
    if ($cmd === 'close') {
        $pdo = null;
        fwrite(STDOUT, json_encode(['ok' => true]) . "\n");
        fflush(STDOUT);
        break;
    }
    try {
        $sql = $req['sql'] ?? '';
        $args = $req['args'] ?? [];
        if ($cmd === 'execute') {
            $stmt = $pdo->prepare($sql);
            $stmt->execute($args);
            fwrite(STDOUT, json_encode(['ok' => true]) . "\n");
        } elseif ($cmd === 'query') {
            $stmt = $pdo->prepare($sql);
            $stmt->execute($args);
            $rows = $stmt->fetchAll(PDO::FETCH_ASSOC);
            fwrite(STDOUT, json_encode(['ok' => true, 'rows' => $rows]) . "\n");
        } elseif ($cmd === 'insert') {
            $stmt = $pdo->prepare($sql);
            $stmt->execute($args);
            $id = (int) $pdo->lastInsertId();
            fwrite(STDOUT, json_encode(['ok' => true, 'lastInsertId' => $id, 'changes' => $stmt->rowCount()]) . "\n");
        } elseif ($cmd === 'update' || $cmd === 'delete') {
            $stmt = $pdo->prepare($sql);
            $stmt->execute($args);
            fwrite(STDOUT, json_encode(['ok' => true, 'changes' => $stmt->rowCount()]) . "\n");
        } else {
            fwrite(STDOUT, json_encode(['ok' => false, 'error' => 'Unknown cmd: ' . $cmd]) . "\n");
        }
    } catch (Throwable $e) {
        fwrite(STDOUT, json_encode(['ok' => false, 'error' => $e->getMessage()]) . "\n");
    }
    fflush(STDOUT);
}
''';

String _resolvePhpBinary() {
  final res = Process.runSync(
    'php',
    ['-r', 'echo PHP_BINARY;'],
    runInShell: true,
  );
  if (res.exitCode == 0) {
    final resolved = res.stdout.toString().trim();
    if (resolved.isNotEmpty && File(resolved).existsSync()) {
      return resolved;
    }
  }
  return 'php';
}

final String _phpBinary = _resolvePhpBinary();

class _RealDiskSqliteDatabase implements Database {
  _RealDiskSqliteDatabase._(this._path, this._process, this._workerScriptPath) {
    _stdoutSub = _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          if (_pendingResponses.isNotEmpty) {
            final completer = _pendingResponses.removeAt(0);
            completer.complete(line);
          }
        });
  }

  final String _path;
  final Process _process;
  final String _workerScriptPath;
  late final StreamSubscription<String> _stdoutSub;
  final List<Completer<String>> _pendingResponses = [];
  Future<void> _sendChain = Future<void>.value();
  bool _open = true;

  static Future<_RealDiskSqliteDatabase> open(
    String path,
    String workerScriptPath, {
    OpenDatabaseOptions? options,
  }) async {
    final proc = await Process.start(_phpBinary, [workerScriptPath, path]);
    unawaited(proc.stderr.drain<void>());
    final db = _RealDiskSqliteDatabase._(path, proc, workerScriptPath);
    final version = options?.version ?? 1;
    final rows = await db.rawQuery('PRAGMA user_version');
    final currentVersion = (rows.first.values.first as num?)?.toInt() ?? 0;
    if (currentVersion == 0 && options?.onCreate != null) {
      await options!.onCreate!(db, version);
      await db.execute('PRAGMA user_version = $version');
    }
    return db;
  }

  Future<Map<String, dynamic>> _send(Map<String, dynamic> payload) {
    final result = _sendChain.then((_) async {
      if (!_open) {
        throw StateError('Database $_path is closed.');
      }
      final completer = Completer<String>();
      _pendingResponses.add(completer);
      _process.stdin.writeln(jsonEncode(payload));
      await _process.stdin.flush();
      final raw = await completer.future.timeout(const Duration(seconds: 15));
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['ok'] != true) {
        throw Exception('SQLite error: ${decoded['error']}');
      }
      return decoded;
    });
    _sendChain = result.then((_) {}, onError: (_) {});
    return result;
  }

  @override
  String get path => _path;

  @override
  bool get isOpen => _open;

  @override
  Database get database => this;

  @override
  Future<void> close() async {
    if (!_open) return;
    try {
      await _send({'cmd': 'close'});
    } catch (_) {}
    _open = false;
    while (_pendingResponses.isNotEmpty) {
      final c = _pendingResponses.removeAt(0);
      if (!c.isCompleted) {
        c.completeError(StateError('Database $_path closed.'));
      }
    }
    await _stdoutSub.cancel();
    try {
      await _process.stdin.close();
    } catch (_) {}
    await _process.exitCode.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        _process.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
  }

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {
    await _send({'cmd': 'execute', 'sql': sql, 'args': arguments ?? const []});
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    final res = await _send({
      'cmd': 'query',
      'sql': sql,
      'args': arguments ?? const [],
    });
    final rawRows = (res['rows'] as List? ?? const []);
    return rawRows
        .map((r) => Map<String, Object?>.from(r as Map))
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) {
    final buf = StringBuffer('SELECT ');
    if (distinct == true) buf.write('DISTINCT ');
    buf.write(
      (columns != null && columns.isNotEmpty) ? columns.join(', ') : '*',
    );
    buf.write(' FROM $table');
    if (where != null && where.isNotEmpty) buf.write(' WHERE $where');
    if (groupBy != null && groupBy.isNotEmpty) buf.write(' GROUP BY $groupBy');
    if (having != null && having.isNotEmpty) buf.write(' HAVING $having');
    if (orderBy != null && orderBy.isNotEmpty) buf.write(' ORDER BY $orderBy');
    if (limit != null) buf.write(' LIMIT $limit');
    if (offset != null) buf.write(' OFFSET $offset');
    return rawQuery(buf.toString(), whereArgs);
  }

  @override
  Future<int> rawInsert(String sql, [List<Object?>? arguments]) async {
    final res = await _send({
      'cmd': 'insert',
      'sql': sql,
      'args': arguments ?? const [],
    });
    return (res['lastInsertId'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    final conflictClause = switch (conflictAlgorithm) {
      ConflictAlgorithm.replace => ' OR REPLACE',
      ConflictAlgorithm.ignore => ' OR IGNORE',
      ConflictAlgorithm.abort => ' OR ABORT',
      ConflictAlgorithm.fail => ' OR FAIL',
      ConflictAlgorithm.rollback => ' OR ROLLBACK',
      null => '',
    };
    final keys = values.keys.toList(growable: false);
    final placeholders = List.filled(keys.length, '?').join(', ');
    final sql =
        'INSERT$conflictClause INTO $table (${keys.join(', ')}) VALUES ($placeholders)';
    return rawInsert(sql, keys.map((k) => values[k]).toList(growable: false));
  }

  @override
  Future<int> rawUpdate(String sql, [List<Object?>? arguments]) async {
    final res = await _send({
      'cmd': 'update',
      'sql': sql,
      'args': arguments ?? const [],
    });
    return (res['changes'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    final keys = values.keys.toList(growable: false);
    final setClause = keys.map((k) => '$k = ?').join(', ');
    final sql = StringBuffer('UPDATE $table SET $setClause');
    if (where != null && where.isNotEmpty) sql.write(' WHERE $where');
    final args = <Object?>[
      ...keys.map((k) => values[k]),
      ...?whereArgs,
    ];
    return rawUpdate(sql.toString(), args);
  }

  @override
  Future<int> rawDelete(String sql, [List<Object?>? arguments]) async {
    final res = await _send({
      'cmd': 'delete',
      'sql': sql,
      'args': arguments ?? const [],
    });
    return (res['changes'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> delete(String table, {String? where, List<Object?>? whereArgs}) {
    final sql = StringBuffer('DELETE FROM $table');
    if (where != null && where.isNotEmpty) sql.write(' WHERE $where');
    return rawDelete(sql.toString(), whereArgs);
  }

  @override
  Batch batch() => throw UnimplementedError('Batch not used by AppDatabase');

  @override
  Future<QueryCursor> queryCursor(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
    int? bufferSize,
  }) => throw UnimplementedError('Cursor not used by AppDatabase');

  @override
  Future<QueryCursor> rawQueryCursor(
    String sql,
    List<Object?>? arguments, {
    int? bufferSize,
  }) => throw UnimplementedError('Cursor not used by AppDatabase');

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action, {
    bool? exclusive,
  }) => throw UnimplementedError('Transaction not used by AppDatabase');

  @override
  Future<T> readTransaction<T>(Future<T> Function(Transaction txn) action) =>
      throw UnimplementedError('ReadTransaction not used by AppDatabase');

  @override
  @Deprecated('Dev only')
  Future<T> devInvokeMethod<T>(String method, [Object? arguments]) =>
      throw UnimplementedError('devInvokeMethod not used');

  @override
  @Deprecated('Dev only')
  Future<T> devInvokeSqlMethod<T>(
    String method,
    String sql, [
    List<Object?>? arguments,
  ]) => throw UnimplementedError('devInvokeSqlMethod not used');

  String get workerScriptPath => _workerScriptPath;
}

class _RealDiskSqliteDatabaseFactory implements DatabaseFactory {
  _RealDiskSqliteDatabaseFactory(this._baseDir) {
    _workerScriptPath = p.join(_baseDir.path, 'sqlite_worker.php');
    File(_workerScriptPath).writeAsStringSync(_phpSqliteWorkerScript);
  }

  final Directory _baseDir;
  late final String _workerScriptPath;
  final List<_RealDiskSqliteDatabase> _opened = [];

  @override
  Future<Database> openDatabase(
    String path, {
    OpenDatabaseOptions? options,
  }) async {
    final db = await _RealDiskSqliteDatabase.open(
      path,
      _workerScriptPath,
      options: options,
    );
    _opened.add(db);
    return db;
  }

  Future<void> closeAll() async {
    for (final db in List<_RealDiskSqliteDatabase>.from(_opened)) {
      if (db.isOpen) {
        await db.close();
      }
    }
    _opened.clear();
  }

  @override
  Future<String> getDatabasesPath() async => _baseDir.path;

  @override
  Future<void> setDatabasesPath(String path) async {}

  @override
  Future<void> deleteDatabase(String path) async {
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
  }

  @override
  Future<bool> databaseExists(String path) async => File(path).existsSync();

  @override
  Future<Uint8List> readDatabaseBytes(String path) async =>
      File(path).readAsBytesSync();

  @override
  Future<void> writeDatabaseBytes(String path, Uint8List bytes) async =>
      File(path).writeAsBytesSync(bytes);
}

// =============================================================================
// 2. Real Local TCP Reverse Proxy (Offline / Transient 503 / PassThrough -> Laravel)
// =============================================================================

enum _ProxyMode { passThrough, offline, transient503 }

class _LocalLaravelToggleProxy {
  _LocalLaravelToggleProxy(this._targetPort);

  final int _targetPort;
  late HttpServer _server;
  final HttpClient _httpClient = HttpClient();
  _ProxyMode mode = _ProxyMode.passThrough;
  final List<String> recordedRequests = [];

  int get port => _server.port;
  String get apiBaseUrl => 'http://127.0.0.1:$port/api/v1';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(_handleRequest);
  }

  Future<void> _handleRequest(HttpRequest req) async {
    recordedRequests.add('${req.method} ${req.uri.path}');

    if (mode == _ProxyMode.offline) {
      // Simulate complete connectivity failure at socket level.
      await req.response.detachSocket().then((s) => s.destroy());
      return;
    }

    if (mode == _ProxyMode.transient503 &&
        req.uri.path != '/api/v1/sensor-types') {
      req.response.statusCode = HttpStatus.serviceUnavailable;
      req.response.headers.contentType = ContentType.json;
      req.response.write(
        jsonEncode({
          'success': false,
          'message': 'Simulated transient 503 upstream failure.',
        }),
      );
      await req.response.close();
      return;
    }

    // Real HTTP pass-through to the running local Laravel server.
    try {
      final targetUri = Uri(
        scheme: 'http',
        host: '127.0.0.1',
        port: _targetPort,
        path: req.uri.path,
        query: req.uri.hasQuery ? req.uri.query : null,
      );
      final upstreamReq = await _httpClient.openUrl(req.method, targetUri);
      req.headers.forEach((name, values) {
        if (name.toLowerCase() == 'host') return;
        for (final v in values) {
          upstreamReq.headers.add(name, v);
        }
      });
      await upstreamReq.addStream(req);
      final upstreamRes = await upstreamReq.close();

      req.response.statusCode = upstreamRes.statusCode;
      upstreamRes.headers.forEach((name, values) {
        if (name.toLowerCase() == 'transfer-encoding') return;
        for (final v in values) {
          req.response.headers.add(name, v);
        }
      });
      await req.response.addStream(upstreamRes);
      await req.response.close();
    } catch (e) {
      req.response.statusCode = HttpStatus.badGateway;
      req.response.write(jsonEncode({'error': e.toString()}));
      await req.response.close();
    }
  }

  Future<void> stop() async {
    _httpClient.close(force: true);
    await _server.close(force: true);
  }
}

class _TestConnectivityDriver implements Esp32ConnectivityDriver {
  bool online = true;

  @override
  Future<NetworkConnectivityState> getNetworkStatus() async =>
      NetworkConnectivityState(
        hasWifiTransport: online,
        hasCellularTransport: false,
        hasValidatedInternet: online,
      );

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

// =============================================================================
// 3. Direct External SQLite Query Helper (Independently Verifies Disk State)
// =============================================================================

List<Map<String, dynamic>> _querySqliteFileSync(
  String dbPath,
  String sql, [
  List<Object?> args = const [],
]) {
  const script = r'''
$pdo = new PDO('sqlite:' . $argv[1]);
$pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
$stmt = $pdo->prepare($argv[2]);
$args = json_decode($argv[3], true) ?: [];
$stmt->execute($args);
echo json_encode($stmt->fetchAll(PDO::FETCH_ASSOC));
''';
  final res = Process.runSync(
    _phpBinary,
    ['-r', script, dbPath, sql, jsonEncode(args)],
  );
  if (res.exitCode != 0) {
    throw Exception('Direct SQLite query failed: ${res.stderr}');
  }
  final decoded = jsonDecode(res.stdout.toString()) as List;
  return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

Future<int> _findFreePort() async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return port;
}

// =============================================================================
// 4. Real Integration Test Suite (All 9 Required Behaviors + Lifecycle)
// =============================================================================

void main() {
  late Directory tempDir;
  late String backendDir;
  late String activeDbPath;
  late int activeDbLengthBefore;
  late DateTime activeDbMtimeBefore;
  late String laravelTempDbPath;
  Process? laravelServer;
  late int laravelPort;
  _LocalLaravelToggleProxy? proxy;
  _RealDiskSqliteDatabaseFactory? dbFactory;
  late Map<String, dynamic> seeded;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('agritech_sync_e2e_');
    backendDir = p.normalize(
      p.join(Directory.current.path, '..', 'agritech_backend'),
    );
    activeDbPath = p.join(backendDir, 'database', 'database.sqlite');
    final activeDbFile = File(activeDbPath);
    expect(
      activeDbFile.existsSync(),
      isTrue,
      reason: 'Active Laravel SQLite DB must exist to copy safely.',
    );
    activeDbLengthBefore = activeDbFile.lengthSync();
    activeDbMtimeBefore = activeDbFile.lastModifiedSync();

    // Create a disposable temporary copy — NEVER modify active database.sqlite!
    laravelTempDbPath = p.join(tempDir.path, 'laravel_disposable.sqlite');
    activeDbFile.copySync(laravelTempDbPath);

    // Seed isolated test fixtures inside ONLY the temporary copy using Laravel Eloquent.
    final seedScriptPath = p.join(tempDir.path, 'seed_e2e.php');
    File(seedScriptPath).writeAsStringSync(r'''
<?php
require $argv[1] . '/vendor/autoload.php';
$app = require $argv[1] . '/bootstrap/app.php';
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();

use App\Models\Disease;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Product;
use App\Models\Sensor;
use App\Models\User;

$user = User::query()->create([
    'username' => 'sync_e2e_farmer',
    'first_name' => 'Sync',
    'last_name' => 'Farmer',
    'email' => 'sync.e2e.farmer@agritech.ye',
    'password_hash' => 'Password@123',
    'phone' => '+967770001122',
    'role' => 'farmer',
    'account_status' => 'active',
]);

$farmer = Farmer::query()->create([
    'user_id' => $user->user_id,
    'full_name' => 'Sync E2E Farmer',
]);

$farm = Farm::query()->create([
    'farmer_id' => $farmer->farmer_id,
    'farm_name' => 'Initial E2E Farm',
    'governorate' => 'صنعاء',
    'district' => 'مناخة',
    'address' => 'Haraz Ridge',
]);

$fieldKeep = Field::query()->create([
    'farm_id' => $farm->farm_id,
    'field_name' => 'Initial Terrace Field',
    'area_value' => 1.5,
    'area_unit' => 'hectare',
    'crop_type' => 'بن يمني',
]);

$fieldToDelete = Field::query()->create([
    'farm_id' => $farm->farm_id,
    'field_name' => 'Disposable Field To Delete',
    'area_value' => 0.5,
    'area_unit' => 'hectare',
]);

$device = Esp32Device::query()->create([
    'farmer_id' => $farmer->farmer_id,
    'device_code' => 'ESP32-E2E-01',
    'device_name' => 'E2E Controller',
    'status' => 'active',
    'connection_state' => 'not_connected',
]);

$sensor = Sensor::query()->create([
    'field_id' => $fieldKeep->field_id,
    'device_id' => $device->device_id,
    'serial_number' => 'SNS-E2E-DHT22-01',
    'sensor_type' => 'DHT22',
    'description' => 'Initial DHT22 Description',
    'unit_of_measure' => 'C/%',
    'status' => 'active',
    'connection_state' => 'not_connected',
]);

$product = Product::query()->create([
    'farm_id' => $farm->farm_id,
    'product_name' => 'Initial Approved Harazi Coffee',
    'description' => 'Approved listing before offline edit',
    'price' => 5000,
    'currency' => 'USD',
    'available_quantity' => 10000,
    'unit_of_measure' => 'kg',
    'publication_status' => 'approved',
    'published_at' => now(),
    'processing_method' => 'natural',
    'agricultural_region' => 'Haraz',
]);

$disease = Disease::query()->create([
    'name_ar' => 'صدأ أوراق البن',
    'name_en' => 'Coffee Leaf Rust',
    'scientific_name' => 'Hemileia vastatrix',
    'description' => 'E2E test disease record',
]);

$token = $user->createToken('e2e-sync-token')->plainTextToken;

echo json_encode([
    'user_id' => $user->user_id,
    'email' => $user->email,
    'password' => 'Password@123',
    'token' => $token,
    'farm_id' => $farm->farm_id,
    'field_keep_id' => $fieldKeep->field_id,
    'field_delete_id' => $fieldToDelete->field_id,
    'device_id' => $device->device_id,
    'sensor_id' => $sensor->sensor_id,
    'product_id' => $product->product_id,
    'disease_id' => $disease->disease_id,
]);
''');

    final seedRes = Process.runSync(
      _phpBinary,
      [seedScriptPath, backendDir],
      workingDirectory: backendDir,
      environment: {
        'DB_CONNECTION': 'sqlite',
        'DB_DATABASE': laravelTempDbPath,
        'APP_ENV': 'testing',
      },
    );
    expect(
      seedRes.exitCode,
      0,
      reason: 'Temp Laravel DB seed failed: ${seedRes.stderr}\n${seedRes.stdout}',
    );
    seeded = jsonDecode(seedRes.stdout.toString().trim()) as Map<String, dynamic>;

    // Spin up a real local Laravel HTTP server on an ephemeral localhost port
    // bound strictly to the disposable temporary SQLite copy (using `php -S`
    // directly so `DB_DATABASE` is never stripped by `artisan serve` passthrough).
    final routerScriptPath = p.join(tempDir.path, 'laravel_router.php');
    File(routerScriptPath).writeAsStringSync(r'''
<?php
$uri = urldecode(parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH) ?? '/');
$publicPath = getenv('LARAVEL_PUBLIC_PATH');
if ($uri !== '/' && is_file($publicPath . $uri)) {
    return false;
}
require $publicPath . '/index.php';
''');

    laravelPort = await _findFreePort();
    final publicDir = p.join(backendDir, 'public');
    laravelServer = await Process.start(
      _phpBinary,
      ['-S', '127.0.0.1:$laravelPort', '-t', publicDir, routerScriptPath],
      workingDirectory: backendDir,
      environment: {
        'DB_CONNECTION': 'sqlite',
        'DB_DATABASE': laravelTempDbPath,
        'LARAVEL_PUBLIC_PATH': publicDir,
        'APP_ENV': 'testing',
        'CACHE_STORE': 'array',
        'SESSION_DRIVER': 'array',
      },
    );
    unawaited(laravelServer!.stdout.drain<void>());
    unawaited(laravelServer!.stderr.drain<void>());

    // Wait until Laravel HTTP server responds 200 OK on /api/v1/sensor-types.
    final healthDio = Dio(
      BaseOptions(
        baseUrl: 'http://127.0.0.1:$laravelPort/api/v1',
        connectTimeout: const Duration(seconds: 2),
        receiveTimeout: const Duration(seconds: 2),
      ),
    );
    var ready = false;
    for (var attempt = 0; attempt < 40; attempt++) {
      try {
        final res = await healthDio.get('/sensor-types');
        if (res.statusCode == 200) {
          ready = true;
          break;
        }
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    healthDio.close(force: true);
    expect(
      ready,
      isTrue,
      reason: 'Local Laravel test server failed to start on 127.0.0.1:$laravelPort',
    );

    proxy = _LocalLaravelToggleProxy(laravelPort);
    await proxy!.start();
    dbFactory = _RealDiskSqliteDatabaseFactory(tempDir);
  });

  tearDownAll(() async {
    await dbFactory?.closeAll();
    await proxy?.stop();

    final serverProc = laravelServer;
    if (serverProc != null) {
      if (Platform.isWindows) {
        Process.runSync('taskkill', ['/PID', '${serverProc.pid}', '/T', '/F']);
      } else {
        serverProc.kill(ProcessSignal.sigterm);
      }
      await serverProc.exitCode.timeout(
        const Duration(seconds: 5),
        onTimeout: () => -1,
      );
    }

    // Verify active production/dev database.sqlite was NEVER touched.
    final activeDbFile = File(activeDbPath);
    expect(activeDbFile.lengthSync(), activeDbLengthBefore);
    expect(activeDbFile.lastModifiedSync(), activeDbMtimeBefore);

    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  ApiClient createRealHttpClient(TokenStorage storage) {
    final dio = Dio(
      BaseOptions(
        baseUrl: proxy!.apiBaseUrl,
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
    return ApiClient(
      tokenStorage: storage,
      dio: dio,
      fallbackBaseUrls: const [],
    );
  }

  group('Real On-Disk SQLite <-> Running Local Laravel HTTP Integration', () {
    const sharedDiagnosisEventId = '11111111-2222-4333-8444-555555555555';

    test(
      'Behaviors 1-6: Real on-disk SQLite persistence, restart survival, real Laravel HTTP sync, server DB verification, post-ack synced transition, and idempotency',
      () async {
        final clientDbPath = p.join(tempDir.path, 'client_behaviors_1_6.db');
        final storage = InMemoryTokenStorage(seeded['token'] as String);
        final netDriver = _TestConnectivityDriver()..online = false;

        // 1. Offline mutation persists real rows in on-disk SQLite sync_queue
        proxy!.mode = _ProxyMode.offline;
        final db1 = AppDatabase.forTesting(
          databaseFactory: dbFactory!,
          dbPath: clientDbPath,
        );
        final api1 = createRealHttpClient(storage);
        final engine1 = SyncEngine(
          apiClient: api1,
          iotRepository: IoTRepository(apiClient: api1, database: db1),
          connectivityDriver: netDriver,
          database: db1,
        );

        await engine1.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          clientEventId: sharedDiagnosisEventId,
          payload: {
            'farm_id': seeded['farm_id'],
            'disease_id': seeded['disease_id'],
            'confidence_score': 0.92,
            'predicted_label': 'coffee_leaf_rust',
            'model_version': 'v1-e2e',
          },
        );
        await engine1.enqueueOfflineOperation(
          entityType: 'farm',
          operation: 'update',
          payload: {
            'farm_id': seeded['farm_id'],
            'farm_name': 'Updated Offline Farm',
            'address': 'Synced Ridge Road',
          },
        );
        await engine1.enqueueOfflineOperation(
          entityType: 'field',
          operation: 'update',
          payload: {
            'field_id': seeded['field_keep_id'],
            'field_name': 'Updated Terrace Field',
            'area_value': 2.25,
            'area_unit': 'hectare',
            'notes': 'Edited offline',
          },
        );
        await engine1.enqueueOfflineOperation(
          entityType: 'field',
          operation: 'delete',
          payload: {'field_id': seeded['field_delete_id']},
        );
        await engine1.enqueueOfflineOperation(
          entityType: 'sensor',
          operation: 'update',
          payload: {
            'sensor_id': seeded['sensor_id'],
            'description': 'Calibrated DHT22 Shade',
            'status': 'maintenance',
          },
        );
        await engine1.enqueueOfflineOperation(
          entityType: 'product',
          operation: 'update',
          payload: {
            'product_id': seeded['product_id'],
            'product_name': 'Updated Offline Harazi Coffee',
            'price': 5500,
          },
        );
        await engine1.enqueueOfflineOperation(
          entityType: 'support_ticket',
          operation: 'create',
          payload: {
            'issue_type': 'sensor',
            'issue_details': 'Offline support ticket created without connectivity',
          },
        );

        expect(db1.isUsingRealSqlite, isTrue);
        final clientDbFile = File(clientDbPath);
        expect(clientDbFile.existsSync(), isTrue);
        final headerBytes = clientDbFile.readAsBytesSync().sublist(0, 15);
        expect(utf8.decode(headerBytes), 'SQLite format 3');

        // Confirm directly on disk that all 7 rows are `pending` before sync
        final preSyncDiskRows = _querySqliteFileSync(
          clientDbPath,
          'SELECT client_event_id, entity_type, operation, status FROM sync_queue ORDER BY id ASC',
        );
        expect(preSyncDiskRows.length, 7);
        expect(preSyncDiskRows.every((r) => r['status'] == 'pending'), isTrue);

        // Sync while offline must NOT mark rows synced
        final offlineRun = await engine1.synchronizeNow();
        expect(offlineRun.backendReachable, isFalse);
        expect(engine1.status.pendingCount, 7);
        expect(engine1.status.syncedCount, 0);

        // 2. Simulated app restart: close SQLite file and construct brand-new DB + SyncEngine
        await db1.close();
        expect(db1.isUsingRealSqlite, isFalse);

        final db2 = AppDatabase.forTesting(
          databaseFactory: dbFactory!,
          dbPath: clientDbPath,
        );
        final api2 = createRealHttpClient(storage);
        final engine2 = SyncEngine(
          apiClient: api2,
          iotRepository: IoTRepository(apiClient: api2, database: db2),
          connectivityDriver: netDriver,
          database: db2,
        );
        final restoredStatus = await engine2.refreshQueueMetrics();
        expect(db2.isUsingRealSqlite, isTrue);
        expect(restoredStatus.pendingCount, 7);
        expect(restoredStatus.syncingCount, 0);
        expect(restoredStatus.syncedCount, 0);
        expect(restoredStatus.failedCount, 0);

        // 3. Reconnection sends real HTTP requests to running local Laravel server
        netDriver.online = true;
        proxy!.mode = _ProxyMode.passThrough;
        final runResult = await engine2.synchronizeNow();
        expect(runResult.backendReachable, isTrue);
        expect(runResult.syncedCount, 7);
        expect(runResult.failedCount, 0);
        expect(runResult.conflictCount, 0);
        expect(runResult.authPaused, isFalse);

        // 5. Flutter marks sync_queue rows `synced` ONLY after real HTTP 200/201 confirmation
        expect(engine2.status.pendingCount, 0);
        expect(engine2.status.syncingCount, 0);
        expect(engine2.status.failedCount, 0);
        expect(engine2.status.syncedCount, 7);
        final postSyncDiskRows = _querySqliteFileSync(
          clientDbPath,
          'SELECT status FROM sync_queue',
        );
        expect(postSyncDiskRows.every((r) => r['status'] == 'synced'), isTrue);

        // 4. Verify Laravel ACTUALLY persisted every mutation in its temporary SQLite DB
        final diagRows = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT client_event_id, confidence_score, predicted_label FROM disease_case_logs WHERE client_event_id = ?',
          [sharedDiagnosisEventId],
        );
        expect(diagRows.length, 1);
        expect(diagRows.single['predicted_label'], 'coffee_leaf_rust');
        expect((diagRows.single['confidence_score'] as num).toDouble(), closeTo(0.92, 0.001));

        final farmRow = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT farm_name, address FROM farms WHERE farm_id = ?',
          [seeded['farm_id']],
        ).single;
        expect(farmRow['farm_name'], 'Updated Offline Farm');
        expect(farmRow['address'], 'Synced Ridge Road');

        final keptFieldRow = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT field_name, area_value, notes FROM fields WHERE field_id = ?',
          [seeded['field_keep_id']],
        ).single;
        expect(keptFieldRow['field_name'], 'Updated Terrace Field');
        expect((keptFieldRow['area_value'] as num).toDouble(), closeTo(2.25, 0.001));
        expect(keptFieldRow['notes'], 'Edited offline');

        final deletedFieldRows = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT field_id FROM fields WHERE field_id = ?',
          [seeded['field_delete_id']],
        );
        expect(deletedFieldRows, isEmpty);

        final sensorRow = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT description, status FROM sensors WHERE sensor_id = ?',
          [seeded['sensor_id']],
        ).single;
        expect(sensorRow['description'], 'Calibrated DHT22 Shade');
        expect(sensorRow['status'], 'maintenance');

        // Product update must preserve server-authoritative moderation (approved -> pending)
        final productRow = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT product_name, price, publication_status FROM products WHERE product_id = ?',
          [seeded['product_id']],
        ).single;
        expect(productRow['product_name'], 'Updated Offline Harazi Coffee');
        expect(productRow['price'], 5500);
        expect(productRow['publication_status'], 'pending');

        final ticketRows = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT issue_type, issue_details FROM support_tickets WHERE user_id = ?',
          [seeded['user_id']],
        );
        expect(ticketRows.length, 1);
        expect(ticketRows.single['issue_type'], 'sensor');

        // 6. Repeated synchronization does NOT create duplicate rows in Laravel
        final repeatRun = await engine2.synchronizeNow();
        expect(repeatRun.syncedCount, 0);

        // Even if the exact diagnosis event & field:delete are replayed (e.g., crash
        // right before client ack), Laravel deduplicates diagnosis (200) and DELETE 404
        // is treated idempotently without creating duplicates or failing!
        final replayDbPath = p.join(tempDir.path, 'client_replay.db');
        final replayDb = AppDatabase.forTesting(
          databaseFactory: dbFactory!,
          dbPath: replayDbPath,
        );
        final replayEngine = SyncEngine(
          apiClient: api2,
          iotRepository: IoTRepository(apiClient: api2, database: replayDb),
          connectivityDriver: netDriver,
          database: replayDb,
        );
        await replayEngine.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          clientEventId: sharedDiagnosisEventId,
          payload: {
            'farm_id': seeded['farm_id'],
            'disease_id': seeded['disease_id'],
            'confidence_score': 0.92,
            'predicted_label': 'coffee_leaf_rust',
            'model_version': 'v1-e2e',
          },
        );
        await replayEngine.enqueueOfflineOperation(
          entityType: 'field',
          operation: 'delete',
          payload: {'field_id': seeded['field_delete_id']},
        );
        final replayRes = await replayEngine.synchronizeNow();
        expect(replayRes.syncedCount, 2);
        expect(replayRes.failedCount, 0);

        final diagCountAfterReplay = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT COUNT(*) AS cnt FROM disease_case_logs WHERE client_event_id = ?',
          [sharedDiagnosisEventId],
        );
        expect(diagCountAfterReplay.single['cnt'], 1);

        await db2.close();
        await replayDb.close();
      },
    );

    test(
      'Behavior 7: Real 401 Unauthorized preserves pending rows intact (authPaused = true) and resumes after re-auth',
      () async {
        proxy!.mode = _ProxyMode.passThrough;
        final clientDbPath = p.join(tempDir.path, 'client_401.db');
        final db = AppDatabase.forTesting(
          databaseFactory: dbFactory!,
          dbPath: clientDbPath,
        );
        final tokenStorage = InMemoryTokenStorage('999|revoked_invalid_token');
        final api = createRealHttpClient(tokenStorage);
        final netDriver = _TestConnectivityDriver()..online = true;
        var authExpiredCalls = 0;

        final engine = SyncEngine(
          apiClient: api,
          iotRepository: IoTRepository(apiClient: api, database: db),
          connectivityDriver: netDriver,
          database: db,
          onAuthExpired: () async {
            authExpiredCalls++;
          },
        );

        const evt401 = '22222222-3333-4444-8555-666666666666';
        await engine.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          clientEventId: evt401,
          payload: {
            'farm_id': seeded['farm_id'],
            'disease_id': seeded['disease_id'],
            'confidence_score': 0.85,
            'predicted_label': 'coffee_leaf_rust',
          },
        );

        final run401 = await engine.synchronizeNow();
        expect(run401.backendReachable, isTrue);
        expect(run401.authPaused, isTrue);
        expect(run401.syncedCount, 0);
        expect(run401.failedCount, 0);
        expect(authExpiredCalls, 1);
        expect(engine.status.authPaused, isTrue);
        expect(engine.status.pendingCount, 1);
        expect(engine.status.syncingCount, 0);

        // Verify directly on disk that the row stayed `pending` (never dropped or failed)
        final diskRow401 = _querySqliteFileSync(
          clientDbPath,
          'SELECT status, retry_count FROM sync_queue WHERE client_event_id = ?',
          [evt401],
        ).single;
        expect(diskRow401['status'], 'pending');
        expect(diskRow401['retry_count'], 0);

        // Re-authenticate with valid token, clearAuthPaused, and flush to real Laravel
        await tokenStorage.saveToken(seeded['token'] as String);
        engine.clearAuthPaused();
        expect(engine.status.authPaused, isFalse);

        final runResumed = await engine.synchronizeNow();
        expect(runResumed.syncedCount, 1);
        expect(runResumed.authPaused, isFalse);
        expect(engine.status.pendingCount, 0);
        expect(engine.status.syncedCount, 1);

        final persisted = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT client_event_id FROM disease_case_logs WHERE client_event_id = ?',
          [evt401],
        );
        expect(persisted.length, 1);

        await db.close();
      },
    );

    test(
      'Behavior 8: Real transient HTTP 503 failure marks row failed with exponential backoff and succeeds on retry',
      () async {
        final clientDbPath = p.join(tempDir.path, 'client_503.db');
        final db = AppDatabase.forTesting(
          databaseFactory: dbFactory!,
          dbPath: clientDbPath,
        );
        final storage = InMemoryTokenStorage(seeded['token'] as String);
        final api = createRealHttpClient(storage);
        final netDriver = _TestConnectivityDriver()..online = true;
        final engine = SyncEngine(
          apiClient: api,
          iotRepository: IoTRepository(apiClient: api, database: db),
          connectivityDriver: netDriver,
          database: db,
        );

        const evt503 = '33333333-4444-4555-8666-777777777777';
        final t0 = DateTime.utc(2026, 12, 15, 14, 0, 0);
        await engine.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          clientEventId: evt503,
          createdAtUtc: t0,
          payload: {
            'farm_id': seeded['farm_id'],
            'disease_id': seeded['disease_id'],
            'confidence_score': 0.81,
            'predicted_label': 'coffee_leaf_rust',
          },
        );

        // Simulate real upstream HTTP 503 during mutation dispatch
        proxy!.mode = _ProxyMode.transient503;
        final failedRun = await engine.synchronizeNow(nowUtc: t0);
        expect(failedRun.backendReachable, isTrue);
        expect(failedRun.failedCount, 1);
        expect(failedRun.syncedCount, 0);
        expect(engine.status.failedCount, 1);
        expect(engine.status.pendingCount, 0);

        final failedRow = _querySqliteFileSync(
          clientDbPath,
          'SELECT status, retry_count, next_retry_at_utc FROM sync_queue WHERE client_event_id = ?',
          [evt503],
        ).single;
        expect(failedRow['status'], 'failed');
        expect(failedRow['retry_count'], 1);
        final nextRetry = DateTime.parse(failedRow['next_retry_at_utc'] as String);
        expect(nextRetry.isAfter(t0), isTrue);

        // Premature retry before backoff window elapses is skipped
        proxy!.mode = _ProxyMode.passThrough;
        final tooEarly = await engine.synchronizeNow(
          nowUtc: t0.add(const Duration(seconds: 15)),
        );
        expect(tooEarly.syncedCount, 0);
        expect(tooEarly.failedCount, 0);

        // After backoff window elapses, row retries and commits to real Laravel
        final recovered = await engine.synchronizeNow(
          nowUtc: t0.add(const Duration(minutes: 2)),
        );
        expect(recovered.syncedCount, 1);
        expect(recovered.failedCount, 0);
        expect(engine.status.failedCount, 0);
        expect(engine.status.syncedCount, 1);

        final persisted = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT client_event_id FROM disease_case_logs WHERE client_event_id = ?',
          [evt503],
        );
        expect(persisted.length, 1);

        await db.close();
      },
    );

    test(
      'Behavior 9: Real Laravel 409 Conflict (reused client_event_id with different payload) stops retry loop without losing record',
      () async {
        proxy!.mode = _ProxyMode.passThrough;
        final clientDbPath = p.join(tempDir.path, 'client_409.db');
        final db = AppDatabase.forTesting(
          databaseFactory: dbFactory!,
          dbPath: clientDbPath,
        );
        final storage = InMemoryTokenStorage(seeded['token'] as String);
        final api = createRealHttpClient(storage);
        final netDriver = _TestConnectivityDriver()..online = true;
        final engine = SyncEngine(
          apiClient: api,
          iotRepository: IoTRepository(apiClient: api, database: db),
          connectivityDriver: netDriver,
          database: db,
        );

        // Reuse sharedDiagnosisEventId from Test 1, but with a DIFFERENT payload
        await engine.enqueueOfflineOperation(
          entityType: 'diagnosis',
          operation: 'create',
          clientEventId: sharedDiagnosisEventId,
          payload: {
            'farm_id': seeded['farm_id'],
            'disease_id': seeded['disease_id'],
            'confidence_score': 0.15,
            'predicted_label': 'conflicting_label',
          },
        );

        final conflictRun = await engine.synchronizeNow(ignoreBackoff: true);
        expect(conflictRun.backendReachable, isTrue);
        expect(conflictRun.conflictCount, 1);
        expect(conflictRun.syncedCount, 0);
        expect(conflictRun.failedCount, 0);

        // Record is preserved on disk as non-retryable conflict (retry_count = 99)
        final diskRow = _querySqliteFileSync(
          clientDbPath,
          'SELECT status, retry_count, last_error FROM sync_queue WHERE client_event_id = ?',
          [sharedDiagnosisEventId],
        ).single;
        expect(diskRow['status'], 'failed');
        expect(diskRow['retry_count'], 99);
        expect(diskRow['last_error'].toString(), startsWith('CONFLICT:'));

        // Never fetched again for infinite retries
        final dueAgain = await db.fetchPendingSyncItems(ignoreBackoff: true);
        expect(dueAgain, isEmpty);

        // Original Laravel diagnosis row remained untouched (0.92, coffee_leaf_rust)
        final serverRows = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT confidence_score, predicted_label FROM disease_case_logs WHERE client_event_id = ?',
          [sharedDiagnosisEventId],
        );
        expect(serverRows.length, 1);
        expect(serverRows.single['predicted_label'], 'coffee_leaf_rust');
        expect((serverRows.single['confidence_score'] as num).toDouble(), closeTo(0.92, 0.001));

        await db.close();
      },
    );

    test(
      'AppState Lifecycle: Login caches AuthUser without token, offline restart restores farmer state + auto-sync monitor, safe mutations & guardrails work end-to-end',
      () async {
        proxy!.mode = _ProxyMode.passThrough;
        final clientDbPath = p.join(tempDir.path, 'client_appstate_lifecycle.db');
        final tokenStorage = InMemoryTokenStorage();
        final netDriver = _TestConnectivityDriver()..online = true;

        // Session 1: Online login against real running Laravel
        final db1 = AppDatabase.forTesting(
          databaseFactory: dbFactory!,
          dbPath: clientDbPath,
        );
        final api1 = createRealHttpClient(tokenStorage);
        final state1 = AppState(
          apiClient: api1,
          tokenStorage: tokenStorage,
          database: db1,
          esp32ConnectivityDriver: netDriver,
        );

        final loggedIn = await state1.loginWithEmail(
          email: seeded['email'] as String,
          password: seeded['password'] as String,
        );
        expect(loggedIn.userId, seeded['user_id']);
        expect(state1.syncEngine.isAutoSyncRunning, isTrue);

        // Allow post-login syncFromServer to populate caches on disk
        await state1.syncFromServer();
        expect(state1.farms, isNotEmpty);
        expect(state1.iotSensors, isNotEmpty);

        // Verify cached AuthUser exists on disk WITHOUT any token field
        final cachedUserRows = _querySqliteFileSync(
          clientDbPath,
          "SELECT payload_json FROM cached_entities WHERE entity_type = 'auth_user' AND entity_id = 'current'",
        );
        expect(cachedUserRows.length, 1);
        final cachedUserJson =
            jsonDecode(cachedUserRows.single['payload_json'] as String)
                as Map<String, dynamic>;
        expect(cachedUserJson['email'], seeded['email']);
        expect(cachedUserJson.containsKey('token'), isFalse);

        // Dispose stops auto-sync monitor cleanly; close DB to simulate restart
        state1.dispose();
        expect(state1.syncEngine.isAutoSyncRunning, isFalse);
        await db1.close();

        // Session 2: App restarts OFFLINE with preserved Sanctum token
        proxy!.mode = _ProxyMode.offline;
        netDriver.online = false;
        final db2 = AppDatabase.forTesting(
          databaseFactory: dbFactory!,
          dbPath: clientDbPath,
        );
        final api2 = createRealHttpClient(tokenStorage);
        final state2 = AppState(
          apiClient: api2,
          tokenStorage: tokenStorage,
          database: db2,
          esp32ConnectivityDriver: netDriver,
        );

        final restoreRes = await state2.restoreSession();
        expect(restoreRes.networkError, isTrue);
        expect(restoreRes.tokenExpired, isFalse);
        expect(restoreRes.user, isNotNull);
        expect(restoreRes.user!.userId, seeded['user_id']);
        expect(state2.isAuthenticated, isTrue);
        expect(state2.isOfflineRestoredSession, isTrue);
        expect(state2.syncEngine.isAutoSyncRunning, isTrue);
        expect(state2.farms, isNotEmpty);
        expect(state2.iotSensors, isNotEmpty);
        expect(state2.iotDataFromCache, isTrue);

        // Safe offline mutations via AppState queue directly into on-disk SQLite sync_queue
        await state2.updateFarm(
          '${seeded['farm_id']}',
          name: 'AppState Offline Farm',
          location: 'صنعاء - مناخة',
          address: 'Offline Cached Address',
        );
        await state2.updateFieldSensor(
          sensorId: seeded['sensor_id'] as int,
          description: 'AppState Offline Sensor Desc',
          status: 'active',
        );
        final diagRes = await state2.submitDiagnosisOfflineSafe(
          farmId: seeded['farm_id'] as int,
          diseaseId: seeded['disease_id'] as int,
          confidenceScore: 0.77,
          predictedLabel: 'appstate_offline_diag',
        );
        expect(diagRes.queuedOffline, isTrue);

        // Guardrail: cannot queue field:create under an unsynced local-only farm ID
        await expectLater(
          state2.addFieldToFarm(
            farmId: 'local_farm_999999',
            fieldName: 'Unsafe Child Field',
          ),
          throwsA(isA<ApiException>()),
        );
        // Guardrail: cannot queue farm:create offline when multipart image is attached
        final tempPhoto = File(p.join(tempDir.path, 'fake_farm_photo.jpg'))
          ..writeAsBytesSync(const [0xFF, 0xD8, 0xFF, 0xD9]);
        await expectLater(
          state2.addFarm(
            name: 'Photo Farm Offline',
            location: 'صنعاء - مناخة',
            imagePath: tempPhoto.path,
          ),
          throwsA(isA<ApiException>()),
        );

        // Also test product:update offline guardrail with a server-backed product ID
        state2.products.add(
          ProductModel(
            id: '${seeded['product_id']}',
            name: 'AppState Offline Coffee',
            category: 'natural',
            originBadge: 'Haraz',
            description: 'Updated via AppState offline',
            quantity: 12.5,
            unit: 'kg',
            price: 62,
            currency: 'USD',
            farmName: 'AppState Offline Farm',
            location: 'Haraz',
            addedDate: '2026-12-15',
            status: 'pending',
          ),
        );
        state2.updateProduct(
          '${seeded['product_id']}',
          state2.products.first,
        );
        await Future<void>.delayed(const Duration(milliseconds: 250));

        expect(state2.syncStatus.pendingCount, greaterThanOrEqualTo(4));

        // Reconnect and flush via AppState.syncPendingNow()
        proxy!.mode = _ProxyMode.passThrough;
        netDriver.online = true;
        final flushRes = await state2.syncPendingNow();
        expect(flushRes.backendReachable, isTrue);
        expect(flushRes.syncedCount, greaterThanOrEqualTo(4));
        expect(flushRes.failedCount, 0);
        expect(state2.isOfflineRestoredSession, isFalse);

        final updatedFarmRow = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT farm_name FROM farms WHERE farm_id = ?',
          [seeded['farm_id']],
        ).single;
        expect(updatedFarmRow['farm_name'], 'AppState Offline Farm');

        final updatedSensorRow = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT description, status FROM sensors WHERE sensor_id = ?',
          [seeded['sensor_id']],
        ).single;
        expect(updatedSensorRow['description'], 'AppState Offline Sensor Desc');
        expect(updatedSensorRow['status'], 'active');

        final appStateDiagRows = _querySqliteFileSync(
          laravelTempDbPath,
          'SELECT predicted_label FROM disease_case_logs WHERE client_event_id = ?',
          [diagRes.clientEventId],
        );
        expect(appStateDiagRows.length, 1);
        expect(appStateDiagRows.single['predicted_label'], 'appstate_offline_diag');

        // Logout stops auto-sync monitor and removes cached AuthUser metadata
        await state2.logout();
        expect(state2.syncEngine.isAutoSyncRunning, isFalse);
        final cachedAfterLogout = _querySqliteFileSync(
          clientDbPath,
          "SELECT * FROM cached_entities WHERE entity_type = 'auth_user' AND entity_id = 'current'",
        );
        expect(cachedAfterLogout, isEmpty);

        state2.dispose();
        await db2.close();
      },
    );
  });
}
