import 'package:flutter/services.dart';
import '../../core/localization/app_strings.dart';

/// Represents a Bluetooth Low Energy (BLE) device discovered during a real scan.
class BleDiscoveredDevice {
  const BleDiscoveredDevice({
    required this.id,
    required this.name,
    required this.rssi,
    this.serviceUuids = const [],
  });

  final String id;
  final String name;
  final int rssi;
  final List<String> serviceUuids;

  bool get looksLikeEsp32 {
    final lower = name.toLowerCase();
    return lower.contains('esp32') ||
        lower.contains('agritech') ||
        serviceUuids.any(
          (u) => u.toLowerCase() == Esp32ConnectivityService.provisioningServiceUuid,
        );
  }

  factory BleDiscoveredDevice.fromMap(Map<dynamic, dynamic> map) {
    final rawUuids = map['serviceUuids'];
    return BleDiscoveredDevice(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      rssi: (map['rssi'] as num?)?.toInt() ?? -100,
      serviceUuids: rawUuids is List
          ? rawUuids.map((e) => e.toString()).toList()
          : const [],
    );
  }
}

class BluetoothAdapterState {
  const BluetoothAdapterState({
    required this.supported,
    required this.enabled,
    required this.permissionsGranted,
    this.locationEnabled = true,
    this.locationRequiredForBleScan = false,
    this.sdkInt = 0,
    this.connectedDeviceId,
  });

  final bool supported;
  final bool enabled;
  final bool permissionsGranted;
  final bool locationEnabled;
  final bool locationRequiredForBleScan;
  final int sdkInt;
  final String? connectedDeviceId;

  factory BluetoothAdapterState.fromMap(Map<dynamic, dynamic> map) {
    return BluetoothAdapterState(
      supported: map['supported'] == true,
      enabled: map['enabled'] == true,
      permissionsGranted: map['permissionsGranted'] == true,
      locationEnabled: map['locationEnabled'] == null
          ? true
          : map['locationEnabled'] == true,
      locationRequiredForBleScan: map['locationRequiredForBleScan'] == true,
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
      connectedDeviceId: map['connectedDeviceId']?.toString(),
    );
  }
}

class BleConnectionResult {
  const BleConnectionResult({
    required this.connected,
    required this.deviceId,
    required this.provisioningSupported,
    this.supportsFirmwareAck = false,
    this.firmwareMode = 'legacy_json',
    this.discoveredServices = const [],
    this.negotiatedMtu = 23,
    this.maxWriteSize = 20,
    this.errorMessage,
  });

  final bool connected;
  final String deviceId;
  final bool provisioningSupported;
  final bool supportsFirmwareAck;
  final String firmwareMode;
  final List<String> discoveredServices;
  final int negotiatedMtu;
  final int maxWriteSize;
  final String? errorMessage;
}

class WifiProvisioningResult {
  const WifiProvisioningResult({
    required this.sent,
    this.writeAcknowledged = false,
    this.acknowledged = false,
    this.verifiedOnDevice = false,
    this.firmwareMode = 'legacy_json',
    this.chunksSent = 0,
    this.negotiatedMtu = 23,
    this.maxWriteSize = 20,
    this.wifiConnected = false,
    this.deviceId,
    this.errorCode,
    this.errorMessage,
  });

  final bool sent;
  final bool writeAcknowledged;
  final bool acknowledged;
  final bool verifiedOnDevice;
  final String firmwareMode;
  final int chunksSent;
  final int negotiatedMtu;
  final int maxWriteSize;
  final bool wifiConnected;
  final String? deviceId;
  final String? errorCode;
  final String? errorMessage;
}

class NetworkConnectivityState {
  const NetworkConnectivityState({
    required this.hasWifiTransport,
    required this.hasCellularTransport,
    required this.hasValidatedInternet,
  });

  final bool hasWifiTransport;
  final bool hasCellularTransport;
  final bool hasValidatedInternet;

  factory NetworkConnectivityState.fromMap(Map<dynamic, dynamic> map) {
    return NetworkConnectivityState(
      hasWifiTransport: map['hasWifiTransport'] == true,
      hasCellularTransport: map['hasCellularTransport'] == true,
      hasValidatedInternet: map['hasValidatedInternet'] == true,
    );
  }
}

class LocalEsp32ProbeResult {
  const LocalEsp32ProbeResult({
    required this.reachable,
    required this.host,
    required this.port,
    this.latencyMs = 0,
    this.errorMessage,
    this.isHttpJsonValid = false,
    this.httpStatus,
    this.deviceName,
    this.wifiConnected,
    this.staIp,
    this.bufferedReadings,
    this.authOk,
    this.lastHttpStatus,
  });

  final bool reachable;
  final String host;
  final int port;
  final int latencyMs;
  final String? errorMessage;
  final bool isHttpJsonValid;
  final int? httpStatus;
  final String? deviceName;
  final bool? wifiConnected;
  final String? staIp;
  final int? bufferedReadings;
  final bool? authOk;
  final int? lastHttpStatus;
}

/// Hardware connectivity abstraction enabling real Android MethodChannel
/// execution on physical devices and deterministic fake drivers in tests.
abstract class Esp32ConnectivityDriver {
  Future<BluetoothAdapterState> checkBluetoothStatus();
  Future<bool> requestBluetoothPermissions();
  Future<bool> openDeviceSettings(String type) async => false;
  Future<List<BleDiscoveredDevice>> scanBleDevices({int timeoutMs = 6000});
  Future<void> stopBleScan();
  Future<BleConnectionResult> connectBleDevice(
    String deviceId, {
    int timeoutMs = 10000,
  });
  Future<void> disconnectBleDevice();
  Future<WifiProvisioningResult> provisionWifiOverBle({
    required String ssid,
    required String password,
    String apiBaseUrl = '',
    String deviceKey = '',
  });
  Future<NetworkConnectivityState> getNetworkStatus();
  Future<LocalEsp32ProbeResult> probeLocalEsp32({
    required String host,
    int port = 80,
    int timeoutMs = 3000,
  });
}

class Esp32ConnectivityException implements Exception {
  const Esp32ConnectivityException({
    required this.code,
    required this.messageAr,
    required this.messageEn,
  });

  final String code;
  final String messageAr;
  final String messageEn;

  String localizedMessage(bool isArabic) => isArabic ? messageAr : messageEn;

  @override
  String toString() => 'Esp32ConnectivityException($code: $messageEn)';
}

/// Real Android MethodChannel driver backed by `Esp32ConnectivityChannelHandler.kt`.
class Esp32ConnectivityService implements Esp32ConnectivityDriver {
  Esp32ConnectivityService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'com.agritech.agritech/esp32_connectivity';
  static const String provisioningServiceUuid =
      '4fafc201-1fb5-459e-8fcc-c5c9c331914b';
  static const String provisioningWifiCharUuid =
      'beb5483e-36e1-4688-b7f5-ea07361b26a8';

  final MethodChannel _channel;

  @override
  Future<BluetoothAdapterState> checkBluetoothStatus() async {
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
        'checkBluetoothStatus',
      );
      if (raw == null) {
        return const BluetoothAdapterState(
          supported: false,
          enabled: false,
          permissionsGranted: false,
        );
      }
      return BluetoothAdapterState.fromMap(raw);
    } on MissingPluginException {
      return const BluetoothAdapterState(
        supported: false,
        enabled: false,
        permissionsGranted: false,
      );
    }
  }

  @override
  Future<bool> requestBluetoothPermissions() async {
    try {
      final granted = await _channel.invokeMethod<bool>(
        'requestBluetoothPermissions',
      );
      return granted == true;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<bool> openDeviceSettings(String type) async {
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openDeviceSettings',
        {'type': type},
      );
      return opened == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<BleDiscoveredDevice>> scanBleDevices({int timeoutMs = 6000}) async {
    try {
      final list = await _channel.invokeListMethod<dynamic>(
        'scanBleDevices',
        {'timeoutMs': timeoutMs},
      );
      if (list == null) return const [];
      final devices = list
          .whereType<Map<dynamic, dynamic>>()
          .map(BleDiscoveredDevice.fromMap)
          .toList();
      devices.sort((a, b) {
        if (a.looksLikeEsp32 != b.looksLikeEsp32) {
          return a.looksLikeEsp32 ? -1 : 1;
        }
        return b.rssi.compareTo(a.rssi);
      });
      return devices;
    } on MissingPluginException {
      throw Esp32ConnectivityException(
        code: 'BLE_UNSUPPORTED',
        messageAr: AppStrings.tr('البلوتوث منخفض الطاقة (BLE) غير متاح على هذه المنصة.'),
        messageEn: 'Bluetooth Low Energy (BLE) is unavailable on this platform.',
      );
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<void> stopBleScan() async {
    try {
      await _channel.invokeMethod<void>('stopBleScan');
    } on MissingPluginException {
      // No-op on unsupported platform.
    }
  }

  @override
  Future<BleConnectionResult> connectBleDevice(
    String deviceId, {
    int timeoutMs = 10000,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
        'connectBleDevice',
        {'deviceId': deviceId, 'timeoutMs': timeoutMs},
      );
      if (raw == null) {
        return BleConnectionResult(
          connected: false,
          deviceId: deviceId,
          provisioningSupported: false,
          errorMessage: 'No response from Bluetooth stack.',
        );
      }
      final services = raw['discoveredServices'];
      return BleConnectionResult(
        connected: raw['connected'] == true,
        deviceId: (raw['deviceId'] ?? deviceId).toString(),
        provisioningSupported: raw['provisioningSupported'] == true,
        supportsFirmwareAck: raw['supportsFirmwareAck'] == true,
        firmwareMode: (raw['firmwareMode'] ?? 'legacy_json').toString(),
        discoveredServices: services is List
            ? services.map((e) => e.toString()).toList()
            : const [],
        negotiatedMtu: (raw['negotiatedMtu'] as num?)?.toInt() ?? 23,
        maxWriteSize: (raw['maxWriteSize'] as num?)?.toInt() ?? 20,
      );
    } on MissingPluginException {
      throw Esp32ConnectivityException(
        code: 'BLE_UNSUPPORTED',
        messageAr: AppStrings.tr('اتصال BLE يتطلب جهاز Android فعلي يدعم البلوتوث.'),
        messageEn: 'BLE connection requires a physical Android device with Bluetooth.',
      );
    } on PlatformException catch (e) {
      throw _mapPlatformError(e);
    }
  }

  @override
  Future<void> disconnectBleDevice() async {
    try {
      await _channel.invokeMethod<void>('disconnectBleDevice');
    } on MissingPluginException {
      // No-op
    }
  }

  @override
  Future<WifiProvisioningResult> provisionWifiOverBle({
    required String ssid,
    required String password,
    String apiBaseUrl = '',
    String deviceKey = '',
  }) async {
    // Password and deviceKey are sent directly to the native GATT channel and NEVER logged.
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
        'provisionWifiOverBle',
        {
          'ssid': ssid.trim(),
          'password': password,
          'apiBaseUrl': apiBaseUrl.trim(),
          'deviceKey': deviceKey.trim(),
        },
      );
      return WifiProvisioningResult(
        sent: raw?['sent'] == true,
        writeAcknowledged: raw?['writeAcknowledged'] == true,
        acknowledged: raw?['acknowledged'] == true,
        verifiedOnDevice: raw?['verifiedOnDevice'] == true,
        firmwareMode: (raw?['firmwareMode'] ?? 'legacy_json').toString(),
        chunksSent: (raw?['chunksSent'] as num?)?.toInt() ?? 0,
        negotiatedMtu: (raw?['negotiatedMtu'] as num?)?.toInt() ?? 23,
        maxWriteSize: (raw?['maxWriteSize'] as num?)?.toInt() ?? 20,
        wifiConnected: raw?['wifiConnected'] == true,
        deviceId: raw?['deviceId']?.toString(),
      );
    } on MissingPluginException {
      return const WifiProvisioningResult(
        sent: false,
        errorCode: 'BLE_UNSUPPORTED',
        errorMessage: 'BLE provisioning is only available on Android devices.',
      );
    } on PlatformException catch (e) {
      final mapped = _mapPlatformError(e);
      return WifiProvisioningResult(
        sent: false,
        errorCode: mapped.code,
        errorMessage: mapped.messageEn,
      );
    }
  }

  @override
  Future<NetworkConnectivityState> getNetworkStatus() async {
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
        'getNetworkStatus',
      );
      if (raw == null) {
        return const NetworkConnectivityState(
          hasWifiTransport: false,
          hasCellularTransport: false,
          hasValidatedInternet: false,
        );
      }
      return NetworkConnectivityState.fromMap(raw);
    } on MissingPluginException {
      return const NetworkConnectivityState(
        hasWifiTransport: false,
        hasCellularTransport: false,
        hasValidatedInternet: false,
      );
    }
  }

  @override
  Future<LocalEsp32ProbeResult> probeLocalEsp32({
    required String host,
    int port = 80,
    int timeoutMs = 3000,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<dynamic, dynamic>(
        'probeLocalEsp32',
        {'host': host.trim(), 'port': port, 'timeoutMs': timeoutMs},
      );
      return LocalEsp32ProbeResult(
        reachable: raw?['reachable'] == true,
        host: (raw?['host'] ?? host).toString(),
        port: (raw?['port'] as num?)?.toInt() ?? port,
        latencyMs: (raw?['latencyMs'] as num?)?.toInt() ?? 0,
        errorMessage: raw?['error']?.toString(),
        isHttpJsonValid: raw?['isHttpJsonValid'] == true,
        httpStatus: (raw?['httpStatus'] as num?)?.toInt(),
        deviceName: raw?['deviceName']?.toString(),
        wifiConnected: raw?['wifiConnected'] is bool
            ? raw!['wifiConnected'] as bool
            : null,
        staIp: raw?['staIp']?.toString(),
        bufferedReadings: (raw?['bufferedReadings'] as num?)?.toInt(),
        authOk: raw?['authOk'] is bool ? raw!['authOk'] as bool : null,
        lastHttpStatus: (raw?['lastHttpStatus'] as num?)?.toInt(),
      );
    } on MissingPluginException {
      return LocalEsp32ProbeResult(
        reachable: false,
        host: host,
        port: port,
        errorMessage: 'Local network probe unavailable on this platform.',
      );
    } on PlatformException catch (e) {
      return LocalEsp32ProbeResult(
        reachable: false,
        host: host,
        port: port,
        errorMessage: e.message ?? e.code,
      );
    }
  }

  Esp32ConnectivityException _mapPlatformError(PlatformException e) {
    return switch (e.code) {
      'BLE_PERMISSION_DENIED' => Esp32ConnectivityException(
        code: 'BLE_PERMISSION_DENIED',
        messageAr: AppStrings.tr('يرجى منح أذونات البلوتوث للبحث عن وحدات ESP32 والاتصال بها.'),
        messageEn: 'Bluetooth permissions are required to scan and connect to ESP32 devices.',
      ),
      'BLE_DISABLED' => Esp32ConnectivityException(
        code: 'BLE_DISABLED',
        messageAr: AppStrings.tr('البلوتوث متوقف حالياً. يرجى تفعيل البلوتوث والمحاولة مجدداً.'),
        messageEn: 'Bluetooth is disabled. Enable Bluetooth and try again.',
      ),
      'BLE_LOCATION_DISABLED' => Esp32ConnectivityException(
        code: 'BLE_LOCATION_DISABLED',
        messageAr:
            AppStrings.tr('خدمة الموقع متوقفة حالياً. يتطلب إصدار Android الحالي تشغيل الموقع لاكتشاف وحدات ESP32 عبر البلوتوث.'),
        messageEn:
            'Location services are disabled. This Android version requires Location to be enabled to discover ESP32 devices over Bluetooth.',
      ),
      'BLE_UNSUPPORTED' => Esp32ConnectivityException(
        code: 'BLE_UNSUPPORTED',
        messageAr: AppStrings.tr('هذا الجهاز لا يدعم البلوتوث منخفض الطاقة (BLE).'),
        messageEn: 'This device does not support Bluetooth Low Energy (BLE).',
      ),
      'BLE_TIMEOUT' => Esp32ConnectivityException(
        code: 'BLE_TIMEOUT',
        messageAr: AppStrings.tr('انتهت مهلة الاتصال بوحدة ESP32. تأكد من قرب الوحدة وتشغيلها.'),
        messageEn: 'Connection to ESP32 timed out. Ensure the board is powered and nearby.',
      ),
      'FIRMWARE_PROTOCOL_UNSUPPORTED' => Esp32ConnectivityException(
        code: 'FIRMWARE_PROTOCOL_UNSUPPORTED',
        messageAr:
            AppStrings.tr('البرنامج الثابت (Firmware) على وحدة ESP32 لا يدعم خدمة تهيئة Wi-Fi عبر BLE المطلوبة بعد.'),
        messageEn:
            'Connected ESP32 firmware does not expose the required AgriTech BLE Wi-Fi provisioning service yet.',
      ),
      'BLE_CONNECT_FAILED' => _mapBleConnectFailure(e),
      _ => Esp32ConnectivityException(
        code: e.code,
        messageAr: e.message ?? AppStrings.tr('تعذر إتمام عملية اتصال البلوتوث.'),
        messageEn: e.message ?? 'Bluetooth operation failed.',
      ),
    };
  }

  Esp32ConnectivityException _mapBleConnectFailure(PlatformException e) {
    int? status;
    final details = e.details;
    if (details is Map && details['status'] is num) {
      status = (details['status'] as num).toInt();
    } else if (e.message != null) {
      final match = RegExp(r'GATT status (\d+)').firstMatch(e.message!);
      if (match != null) {
        status = int.tryParse(match.group(1)!);
      }
    }

    if (status == 133) {
      return const Esp32ConnectivityException(
        code: 'BLE_CONNECT_FAILED',
        messageAr:
            'فشل الاتصال عبر البلوتوث (خطأ GATT 133). تأكد من اختيار وحدة AgriTech-ESP32 وليس جهازاً مجاوراً آخر، واقترب من الوحدة (إشارة RSSI ضعيفة تسبب الانقطاع)، ثم أطفئ البلوتوث وشغّله مجدداً وحاول الاتصال مرة أخرى.',
        messageEn:
            'Bluetooth handshake failed (GATT status 133). Verify you selected the AgriTech-ESP32 board rather than another nearby device, move closer if the signal is weak, toggle Bluetooth off and on, then retry.',
      );
    }
    if (status == 8) {
      return const Esp32ConnectivityException(
        code: 'BLE_CONNECT_FAILED',
        messageAr:
            'انتهت مهلة الاتصال بالوحدة (GATT 8). تأكد من تشغيل وحدة ESP32 والاقتراب منها.',
        messageEn:
            'Connection timed out or device out of range (GATT status 8). Ensure the ESP32 is powered on and nearby.',
      );
    }
    if (status == 19 || status == 22 || status == 62) {
      return Esp32ConnectivityException(
        code: 'BLE_CONNECT_FAILED',
        messageAr:
            'انقطع الاتصال بالوحدة أثناء المصافحة (GATT $status). أعد تشغيل وحدة ESP32 وحاول مجدداً.',
        messageEn:
            'Device disconnected during handshake (GATT status $status). Restart the ESP32 board and try again.',
      );
    }
    return Esp32ConnectivityException(
      code: e.code,
      messageAr: status != null
          ? 'فشل الاتصال بجهاز البلوتوث (رمز GATT $status). تأكد من اختيار وحدة ESP32 وحاول مجدداً.'
          : (e.message ?? 'تعذر الاتصال بجهاز البلوتوث. حاول مجدداً.'),
      messageEn: e.message ?? 'Bluetooth handshake failed.',
    );
  }
}
