import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/config/app_state.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../models/iot_models.dart';
import '../../../../services/iot/esp32_connectivity_service.dart';
import '../../../../shared/widgets/agritech_bottom_nav.dart';
import '../../../../shared/widgets/agritech_header_banner.dart';

/// Screen 3 — ESP32 Connection (Bluetooth BLE & Wi-Fi).
///
/// Uses real Android BLE APIs and real Wi-Fi/internet status checks through
/// [Esp32ConnectivityDriver] and verifies server-side controller telemetry via
/// [IoTRepository.fetchDeviceStatus]. Never fabricates connections or logs
/// Wi-Fi passwords.
class Esp32ConnectionPage extends StatefulWidget {
  const Esp32ConnectionPage({super.key});

  @override
  State<Esp32ConnectionPage> createState() => _Esp32ConnectionPageState();
}

enum _BleProvState { notAttempted, inProgress, writeCompletedLegacy, verified, failed }

class _Esp32ConnectionPageState extends State<Esp32ConnectionPage>
    with WidgetsBindingObserver {
  int _selectedTab = 0; // 0 = Bluetooth BLE, 1 = Wi-Fi
  bool _initialized = false;
  static const String _firstTimeGuidanceKey = 'ble_first_time_guidance_seen_v1';
  bool _hasSeenFirstTimeGuidance = false;
  bool _guidanceDismissedThisVisit = false;
  bool _guidanceLoadComplete = false;
  bool _permissionDeniedRecently = false;

  // --- BLE state ---
  BluetoothAdapterState? _btState;
  bool _isScanning = false;
  bool _isConnecting = false;
  bool _isProvisioning = false;
  List<BleDiscoveredDevice> _discoveredDevices = const [];
  BleConnectionResult? _bleConnection;
  String? _bleError;
  String? _bleInfo;
  bool _obscureWifiPassword = true;
  final TextEditingController _wifiSsidCtrl = TextEditingController();
  final TextEditingController _wifiPassCtrl = TextEditingController();

  // --- Wi-Fi state ---
  NetworkConnectivityState? _netState;
  bool? _backendReachable;
  bool _isCheckingNetwork = false;
  bool _isProbingLocal = false;
  LocalEsp32ProbeResult? _probeResult;
  final TextEditingController _localHostCtrl = TextEditingController(
    text: '192.168.4.1',
  );
  final TextEditingController _localPortCtrl = TextEditingController(
    text: '80',
  );

  int? _selectedDeviceId;
  bool _isCheckingDeviceStatus = false;
  Esp32DeviceStatusModel? _serverDeviceStatus;
  String? _wifiError;

  // In-memory pending key protection (NEVER logged or persisted):
  // reuses the same unconfirmed key on BLE retries instead of issuing/revoking
  // new keys on every attempt.
  String? _pendingProvisionKey;
  int? _pendingProvisionDeviceId;
  bool _issueNewDeviceKey = false;
  _BleProvState _bleProvState = _BleProvState.notAttempted;
  int? _bleProvDeviceId;
  String? _bleProvErrorCode;
  String? _bleProvMeta;
  bool _lastBleWifiConnected = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _refreshBluetoothStatus();
      _refreshNetworkStatus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pendingProvisionKey = null;
    _pendingProvisionDeviceId = null;
    _wifiSsidCtrl.dispose();
    _wifiPassCtrl.dispose();
    _localHostCtrl.dispose();
    _localPortCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final appState = AppStateScope.of(context);
      if (appState.iotDevices.isNotEmpty) {
        _selectedDeviceId = appState.iotDevices.first.id;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadFirstTimeGuidanceState();
        _refreshBluetoothStatus();
        _refreshNetworkStatus();
        if (appState.iotDevices.isEmpty &&
            !appState.isLoadingIoT &&
            appState.currentUser != null) {
          appState.refreshIoTData().then((_) {
            if (mounted &&
                _selectedDeviceId == null &&
                appState.iotDevices.isNotEmpty) {
              setState(() => _selectedDeviceId = appState.iotDevices.first.id);
            }
          });
        }
      });
    }
  }

  Future<void> _loadFirstTimeGuidanceState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool(_firstTimeGuidanceKey) == true;
      if (!mounted) return;
      setState(() {
        _hasSeenFirstTimeGuidance = seen;
        _guidanceLoadComplete = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _guidanceLoadComplete = true);
    }
  }

  Future<void> _markFirstTimeGuidanceCompleted() async {
    _hasSeenFirstTimeGuidance = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_firstTimeGuidanceKey, true);
    } catch (_) {}
  }

  bool _shouldShowGuidanceBanner(BluetoothAdapterState? bt) {
    if (!_guidanceLoadComplete) return false;
    final missingServiceOrPermission = bt != null &&
        (!bt.enabled ||
            !bt.permissionsGranted ||
            (bt.locationRequiredForBleScan && !bt.locationEnabled));
    return (!_hasSeenFirstTimeGuidance && !_guidanceDismissedThisVisit) ||
        missingServiceOrPermission;
  }

  Future<void> _openSettings(String type) async {
    final appState = AppStateScope.of(context);
    await appState.esp32Connectivity.openDeviceSettings(type);
  }

  Future<void> _refreshBluetoothStatus() async {
    final appState = AppStateScope.of(context);
    final status = await appState.esp32Connectivity.checkBluetoothStatus();
    if (!mounted) return;
    final allReady = status.supported &&
        status.enabled &&
        status.permissionsGranted &&
        (!status.locationRequiredForBleScan || status.locationEnabled);
    if (allReady && !_hasSeenFirstTimeGuidance) {
      await _markFirstTimeGuidanceCompleted();
    }
    if (!mounted) return;
    setState(() {
      _btState = status;
      if (status.permissionsGranted) {
        _permissionDeniedRecently = false;
      }
    });
  }

  Future<void> _requestBlePermissions() async {
    final appState = AppStateScope.of(context);
    final strings = AppStrings.of(context);
    final isAr = strings.isAr;

    // Explain why each permission is required before requesting it.
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => Directionality(
        textDirection: strings.textDirection,
        child: AlertDialog(
          key: const Key('ble_permission_rationale_dialog'),
          title: Text(strings.bleFirstTimeGuidanceTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.bleFirstTimeGuidanceMessage,
                style: AppTextStyles.bodySm.copyWith(height: 1.5),
              ),
              const SizedBox(height: 10),
              Text(
                strings.blePermissionRationale,
                style: AppTextStyles.labelSm.copyWith(
                  color: AppColors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text(strings.cancelLabel),
            ),
            ElevatedButton(
              key: const Key('ble_permission_rationale_continue_button'),
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: Text(strings.bleGotItContinue),
            ),
          ],
        ),
      ),
    );
    if (proceed != true || !mounted) return;

    setState(() {
      _bleError = null;
      _bleInfo = null;
    });
    try {
      final granted =
          await appState.esp32Connectivity.requestBluetoothPermissions();
      await _refreshBluetoothStatus();
      if (!mounted) return;
      if (!granted) {
        setState(() {
          _permissionDeniedRecently = true;
          _bleError = isAr
              ? AppStrings.tr('لم يتم منح أذونات البلوتوث. يرجى السماح بها من إعدادات التطبيق لإتمام البحث والربط.')
              : 'Bluetooth permissions were denied. Please allow them in app settings to discover and pair.';
        });
      }
    } on Esp32ConnectivityException catch (e) {
      if (!mounted) return;
      setState(() => _bleError = e.localizedMessage(isAr));
    }
  }

  Future<void> _scanBle() async {
    final appState = AppStateScope.of(context);
    final strings = AppStrings.of(context);
    final isAr = strings.isAr;

    final bt = _btState;
    if (bt != null && bt.locationRequiredForBleScan && !bt.locationEnabled) {
      setState(() {
        _bleError = strings.bleLocationRequiredError;
      });
      return;
    }

    setState(() {
      _isScanning = true;
      _bleError = null;
      _bleInfo = null;
    });
    try {
      final devices = await appState.esp32Connectivity.scanBleDevices(
        timeoutMs: 6000,
      );
      if (!_hasSeenFirstTimeGuidance) {
        await _markFirstTimeGuidanceCompleted();
      }
      if (!mounted) return;
      final sorted = [...devices]..sort((a, b) {
        if (a.looksLikeEsp32 != b.looksLikeEsp32) {
          return a.looksLikeEsp32 ? -1 : 1;
        }
        final aNamed = a.name.trim().isNotEmpty;
        final bNamed = b.name.trim().isNotEmpty;
        if (aNamed != bNamed) return aNamed ? -1 : 1;
        return b.rssi.compareTo(a.rssi);
      });
      setState(() {
        _discoveredDevices = sorted;
        _isScanning = false;
        if (devices.isEmpty) {
          _bleInfo = isAr
              ? AppStrings.tr('لم يتم العثور على أجهزة BLE قريبة. تأكد من تشغيل وحدة ESP32 وتفعيل وضع البث.')
              : 'No nearby BLE devices found. Ensure ESP32 is powered and advertising.';
        }
      });
    } on Esp32ConnectivityException catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _bleError = e.localizedMessage(isAr);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _bleError = isAr
            ? AppStrings.tr('تعذر إجراء مسح البلوتوث في الوقت الحالي.')
            : 'Failed to scan for BLE devices.';
      });
    }
  }

  Future<void> _connectBle(BleDiscoveredDevice device) async {
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    setState(() {
      _isConnecting = true;
      _bleError = null;
      _bleInfo = null;
    });
    try {
      final res = await appState.esp32Connectivity.connectBleDevice(
        device.id,
        timeoutMs: 15000,
      );
      await _refreshBluetoothStatus();
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _bleConnection = res;
        if (!res.connected) {
          _bleError = res.errorMessage ??
              (isAr
                  ? AppStrings.tr('تعذر الاتصال بالجهاز عبر BLE.')
                  : 'Could not connect to BLE device.');
        }
      });
    } on Esp32ConnectivityException catch (e) {
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _bleError = e.localizedMessage(isAr);
      });
    }
  }

  Future<void> _disconnectBle() async {
    final appState = AppStateScope.of(context);
    await appState.esp32Connectivity.disconnectBleDevice();
    await _refreshBluetoothStatus();
    if (!mounted) return;
    setState(() {
      _bleConnection = null;
      _pendingProvisionKey = null;
      _pendingProvisionDeviceId = null;
      _bleInfo = appState.isArabic
          ? AppStrings.tr('تم قطع اتصال البلوتوث.')
          : 'Bluetooth GATT connection closed.';
    });
  }

  Future<void> _sendWifiProvisioning() async {
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    final ssid = _wifiSsidCtrl.text.trim();
    final pass = _wifiPassCtrl.text;

    if (_bleConnection == null || !_bleConnection!.connected) {
      setState(() {
        _bleProvState = _BleProvState.failed;
        _bleProvDeviceId = _selectedDeviceId;
        _bleProvErrorCode = 'BLE_NOT_CONNECTED';
        _bleError = isAr
            ? 'لا يوجد اتصال BLE نشط بوحدة ESP32. اتصل بالوحدة أولاً قبل إرسال الإعدادات.'
            : 'No active BLE connection to ESP32. Connect to the board first.';
      });
      return;
    }

    if (ssid.isEmpty) {
      setState(() {
        _bleError = isAr
            ? AppStrings.tr('يرجى إدخال اسم شبكة Wi-Fi (SSID).')
            : 'Please enter the Wi-Fi network SSID.';
      });
      return;
    }

    if (pass.isNotEmpty && (pass.length < 8 || pass.length > 63)) {
      setState(() {
        _bleError = isAr
            ? 'كلمة مرور Wi-Fi (WPA/WPA2) يجب أن تكون فارغة للشبكات المفتوحة أو بين 8 و63 حرفاً.'
            : 'WPA/WPA2 Wi-Fi password must be empty (open network) or 8–63 characters.';
      });
      return;
    }

    final targetDeviceId = _selectedDeviceId;
    setState(() {
      _isProvisioning = true;
      _bleProvState = _BleProvState.inProgress;
      _bleProvDeviceId = targetDeviceId;
      _bleProvErrorCode = null;
      _bleProvMeta = null;
      _bleError = null;
      _bleInfo = null;
    });

    String deviceKey = '';
    if (targetDeviceId != null && appState.currentUser != null) {
      final hasCachedPendingKey = _pendingProvisionKey != null &&
          _pendingProvisionKey!.isNotEmpty &&
          _pendingProvisionDeviceId == targetDeviceId;
      final alreadyConfirmed = _serverDeviceStatus?.deviceId == targetDeviceId &&
          _serverDeviceStatus?.hasConfirmedKey == true;

      if (hasCachedPendingKey && !_issueNewDeviceKey) {
        deviceKey = _pendingProvisionKey!;
        debugPrint('[BLE-UI] Reusing cached pending key for device $targetDeviceId');
      } else if (_issueNewDeviceKey || !alreadyConfirmed) {
        try {
          deviceKey = await appState.iotRepository.provisionDeviceKey(
            deviceId: targetDeviceId,
            revokePrevious: false,
          );
          _pendingProvisionKey = deviceKey;
          _pendingProvisionDeviceId = targetDeviceId;
          _issueNewDeviceKey = false;
          debugPrint('[BLE-UI] Issued deferred key for device $targetDeviceId');
        } on ApiException catch (e) {
          if (!mounted) return;
          setState(() {
            _isProvisioning = false;
            _bleProvState = _BleProvState.failed;
            _bleProvErrorCode = 'KEY_PROVISION_FAILED';
            _bleError = e.localizedMessage(isAr);
          });
          return;
        }
      }
    }

    debugPrint('[BLE-UI] Invoking provisionWifiOverBle (device=$targetDeviceId ssidLen=${ssid.length} passLen=${pass.length} hasKey=${deviceKey.isNotEmpty})');
    final result = await appState.esp32Connectivity.provisionWifiOverBle(
      ssid: ssid,
      password: pass,
      apiBaseUrl: ApiConfig.baseUrl,
      deviceKey: deviceKey,
    );
    debugPrint('[BLE-UI] Result: sent=${result.sent} ack=${result.acknowledged} verified=${result.verifiedOnDevice} mtu=${result.negotiatedMtu} chunks=${result.chunksSent} err=${result.errorCode}');

    if (!mounted) return;

    setState(() {
      _isProvisioning = false;
      if (result.sent && result.acknowledged && result.verifiedOnDevice) {
        _wifiPassCtrl.clear();
        final meta = 'MTU ${result.negotiatedMtu} • ${result.chunksSent} '
            '${isAr ? 'حزمة' : 'chunk(s)'}';
        _bleProvState = _BleProvState.verified;
        _bleProvDeviceId = targetDeviceId;
        _bleProvMeta = meta;
        _bleProvErrorCode = null;
        _lastBleWifiConnected = result.wifiConnected;
        _bleInfo = isAr
            ? (deviceKey.isNotEmpty
                  ? 'تم التحقق من استلام وحفظ إعدادات Wi-Fi والمفتاح على وحدة ESP32 عبر BLE ($meta). يبقى المفتاح السابق فعالاً حتى توثّق اللوحة اتصالها بالخادم بالمفتاح الجديد.'
                  : 'تم التحقق من استلام وحفظ إعدادات Wi-Fi على وحدة ESP32 عبر BLE ($meta). انتقل إلى تبويب Wi-Fi للتحقق من اتصال اللوحة بالخادم.')
            : (deviceKey.isNotEmpty
                  ? 'ESP32 verified and saved Wi-Fi credentials and device key over BLE ($meta). Previous key stays active until the board authenticates with the new key.'
                  : 'ESP32 verified and saved Wi-Fi credentials over BLE ($meta). Switch to the Wi-Fi tab to verify backend check-in.');
      } else if (result.sent &&
          result.writeAcknowledged &&
          result.firmwareMode == 'legacy_json') {
        // Existing physical firmware accepted raw JSON write (GATT_SUCCESS) without ACK notify protocol.
        _wifiPassCtrl.clear();
        final meta = 'Legacy JSON • MTU ${result.negotiatedMtu}';
        _bleProvState = _BleProvState.writeCompletedLegacy;
        _bleProvDeviceId = targetDeviceId;
        _bleProvMeta = meta;
        _bleProvErrorCode = null;
        _lastBleWifiConnected = false;
        _bleInfo = isAr
            ? (deviceKey.isNotEmpty
                  ? 'اكتملت كتابة إعدادات Wi-Fi ومفتاح الجهاز إلى اللوحة عبر BLE ($meta). البرنامج الثابت الحالي لا يرسل تأكيد حفظ داخلي عبر BLE، لذا انتقل إلى تبويب Wi-Fi للتحقق من اتصال اللوحة بالراوتر والخادم.'
                  : 'اكتملت كتابة إعدادات Wi-Fi إلى اللوحة عبر BLE ($meta). انتقل إلى تبويب Wi-Fi للتحقق من اتصال اللوحة بالراوتر والخادم.')
            : (deviceKey.isNotEmpty
                  ? 'BLE write completed in legacy JSON mode ($meta). This firmware does not send a BLE NVS verification ACK; check the Wi-Fi tab to verify real router and Laravel check-in.'
                  : 'BLE Wi-Fi write completed in legacy JSON mode ($meta). Check the Wi-Fi tab to verify real router and Laravel check-in.');
      } else if (result.sent && !result.acknowledged) {
        _bleProvState = _BleProvState.failed;
        _bleProvDeviceId = targetDeviceId;
        _bleProvErrorCode = 'BLE_ACK_MISSING';
        _bleError = isAr
            ? 'تم بدء الكتابة عبر BLE لكن وحدة ESP32 لم ترسل تأكيد الحفظ والتحقق.'
            : 'BLE write started, but the ESP32 did not return a storage verification ACK.';
      } else {
        _bleProvState = _BleProvState.failed;
        _bleProvDeviceId = targetDeviceId;
        _bleProvErrorCode = result.errorCode ?? 'BLE_WRITE_FAILED';
        _bleError = result.errorCode == 'FIRMWARE_PROTOCOL_UNSUPPORTED'
            ? (isAr
                  ? AppStrings.tr('البرنامج الثابت على وحدة ESP32 لا يدعم خدمة تهيئة Wi-Fi عبر BLE بعد.')
                  : 'ESP32 firmware does not expose the AgriTech BLE Wi-Fi provisioning characteristic yet.')
            : result.errorCode == 'BLE_PAYLOAD_EXCEEDS_MTU'
                ? (isAr
                      ? 'حجم بيانات التهيئة يتجاوز حد MTU المتفق عليه حالياً. اقترب من اللوحة وأعد الاتصال عبر BLE ثم حاول مجدداً.'
                      : 'Provisioning payload exceeds the negotiated BLE MTU write limit. Move closer, reconnect over BLE, and retry.')
                : result.errorCode == 'BLE_ACK_TIMEOUT'
                    ? (isAr
                          ? 'تم إرسال حزم BLE لكن اللوحة لم ترسل تأكيد الحفظ والتحقق (BLE_ACK_TIMEOUT).'
                          : 'BLE chunks were written, but the ESP32 did not return a verification ACK (BLE_ACK_TIMEOUT).')
                    : (result.errorMessage ??
                          (isAr
                              ? AppStrings.tr('فشل إرسال إعدادات Wi-Fi عبر BLE.')
                              : 'Failed to transmit Wi-Fi configuration over BLE.'));
      }
    });
  }

  Future<void> _refreshNetworkStatus() async {
    final appState = AppStateScope.of(context);
    setState(() => _isCheckingNetwork = true);
    final net = await appState.esp32Connectivity.getNetworkStatus();
    final reachable = await appState.iotRepository.checkBackendReachable();
    if (!mounted) return;
    setState(() {
      _netState = net;
      _backendReachable = reachable;
      _isCheckingNetwork = false;
    });
  }

  Future<void> _probeLocalEsp32() async {
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    final host = _localHostCtrl.text.trim();
    final port = int.tryParse(_localPortCtrl.text.trim()) ?? 80;
    if (host.isEmpty) {
      setState(() {
        _wifiError = isAr
            ? AppStrings.tr('يرجى إدخال عنوان IP المحلي لوحدة ESP32.')
            : 'Please enter the local ESP32 IP address.';
      });
      return;
    }

    setState(() {
      _isProbingLocal = true;
      _wifiError = null;
      _probeResult = null;
    });

    final res = await appState.esp32Connectivity.probeLocalEsp32(
      host: host,
      port: port,
    );
    if (!mounted) return;
    setState(() {
      _isProbingLocal = false;
      _probeResult = res;
    });
  }

  Future<void> _verifyControllerServerStatus() async {
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    final deviceId = _selectedDeviceId;
    if (deviceId == null) {
      setState(() {
        _wifiError = isAr
            ? AppStrings.tr('اختر وحدة ESP32 مسجلة أولاً.')
            : 'Select a registered ESP32 controller first.';
      });
      return;
    }

    setState(() {
      _isCheckingDeviceStatus = true;
      _wifiError = null;
    });

    try {
      final status = await appState.iotRepository.fetchDeviceStatus(deviceId);
      if (!mounted) return;
      setState(() {
        _isCheckingDeviceStatus = false;
        _serverDeviceStatus = status;
        // Once the board confirms authentication on the server, drop any pending in-memory key.
        if (status.hasConfirmedKey && !status.hasPendingKey && _pendingProvisionDeviceId == deviceId) {
          _pendingProvisionKey = null;
          _pendingProvisionDeviceId = null;
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isCheckingDeviceStatus = false;
        _wifiError = e.localizedMessage(isAr);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCheckingDeviceStatus = false;
        _wifiError = isAr
            ? AppStrings.tr('تعذر التحقق من حالة وحدة ESP32 من الخادم.')
            : 'Unable to fetch controller status from server.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final isAr = appState.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.onSurface
        : AppColors.authBannerBackground;
    final cardBg = isDark
        ? AppColors.inverseSurface
        : AppColors.surfaceContainerLowest;
    final textColor = isDark ? AppColors.inverseOnSurface : AppColors.onSurface;
    final subColor = isDark
        ? AppColors.outlineVariant
        : AppColors.onSurfaceVariant;
    final borderColor = isDark
        ? AppColors.onSurfaceVariant
        : AppColors.borderOutline;

    return Directionality(
      textDirection: appState.textDirection,
      child: Scaffold(
        key: const Key('esp32_connection_page'),
        backgroundColor: bgColor,
        bottomNavigationBar: const AgriTechBottomNav(
          currentTab: AgriTechNavTab.monitoring,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AgriTechInternalHeader(
              title: isAr ? 'ربط وحدة ESP32' : 'Connect ESP32 Controller',
              subtitle: isAr
                  ? 'اكتشاف وتهيئة عبر البلوتوث BLE أو التحقق عبر Wi-Fi'
                  : 'Discover via Bluetooth BLE or verify over Wi-Fi',
              showBackButton: true,
            ),
            AgriTechWhiteSheetContainer(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- Mode Switcher (Bluetooth BLE / Wi-Fi) ---
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.onSurface
                          : AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _TabPill(
                            key: const Key('esp32_tab_ble'),
                            icon: Icons.bluetooth_searching,
                            label: isAr ? 'بلوتوث BLE' : 'Bluetooth BLE',
                            selected: _selectedTab == 0,
                            onTap: () => setState(() => _selectedTab = 0),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _TabPill(
                            key: const Key('esp32_tab_wifi'),
                            icon: Icons.wifi,
                            label: isAr ? 'شبكة Wi-Fi' : 'Wi-Fi',
                            selected: _selectedTab == 1,
                            onTap: () => setState(() => _selectedTab = 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_selectedTab == 0)
                    _buildBleSection(
                      isAr: isAr,
                      cardBg: cardBg,
                      textColor: textColor,
                      subColor: subColor,
                      borderColor: borderColor,
                    )
                  else
                    _buildWifiSection(
                      appState: appState,
                      isAr: isAr,
                      cardBg: cardBg,
                      textColor: textColor,
                      subColor: subColor,
                      borderColor: borderColor,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBleSection({
    required bool isAr,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    final strings = AppStrings.of(context);
    final bt = _btState;
    final locationOk =
        bt == null || !bt.locationRequiredForBleScan || bt.locationEnabled;
    final canScan = bt != null &&
        bt.supported &&
        bt.enabled &&
        bt.permissionsGranted &&
        locationOk;
    final showGuidance = _shouldShowGuidanceBanner(bt);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showGuidance) ...[
          Container(
            key: const Key('ble_first_time_guidance_banner'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primaryContainer.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primaryContainer.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: AppColors.primaryContainer,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.bleFirstTimeGuidanceTitle,
                            style: AppTextStyles.labelMd.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            strings.bleFirstTimeGuidanceMessage,
                            style: AppTextStyles.bodySm.copyWith(
                              color: textColor,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            strings.blePermissionRationale,
                            style: AppTextStyles.labelSm.copyWith(
                              color: subColor,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (bt != null && bt.supported && !bt.enabled)
                      OutlinedButton.icon(
                        key: const Key('ble_open_bt_settings_button'),
                        onPressed: () => _openSettings('bluetooth'),
                        icon: const Icon(Icons.bluetooth, size: 16),
                        label: Text(strings.bleOpenBluetoothSettings),
                      ),
                    if (bt != null &&
                        bt.locationRequiredForBleScan &&
                        !bt.locationEnabled)
                      OutlinedButton.icon(
                        key: const Key('ble_open_location_settings_button'),
                        onPressed: () => _openSettings('location'),
                        icon: const Icon(Icons.location_on_outlined, size: 16),
                        label: Text(strings.bleOpenLocationSettings),
                      ),
                    if (bt != null &&
                        !bt.permissionsGranted &&
                        _permissionDeniedRecently)
                      OutlinedButton.icon(
                        key: const Key('ble_open_app_settings_button'),
                        onPressed: () => _openSettings('app'),
                        icon: const Icon(Icons.settings_outlined, size: 16),
                        label: Text(strings.bleOpenAppSettings),
                      ),
                    if (!_hasSeenFirstTimeGuidance && canScan)
                      TextButton(
                        key: const Key('ble_guidance_dismiss_button'),
                        onPressed: () async {
                          await _markFirstTimeGuidanceCompleted();
                          if (mounted) {
                            setState(() => _guidanceDismissedThisVisit = true);
                          }
                        },
                        child: Text(strings.understoodLabel),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Adapter status card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bluetooth,
                    color: AppColors.primaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr ? 'حالة البلوتوث BLE' : 'Bluetooth BLE Status',
                      style: AppTextStyles.labelLg.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isAr ? 'تحديث' : 'Refresh',
                    onPressed: _refreshBluetoothStatus,
                    icon: Icon(Icons.refresh, color: subColor, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (bt == null)
                const LinearProgressIndicator(minHeight: 3)
              else ...[
                _StatusRow(
                  label: isAr ? 'دعم BLE على الجهاز' : 'BLE Hardware Support',
                  value: bt.supported
                      ? (isAr ? 'مدعوم' : 'Supported')
                      : (isAr ? 'غير مدعوم' : 'Unsupported'),
                  positive: bt.supported,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? 'حالة المحول' : 'Bluetooth Adapter',
                  value: bt.enabled
                      ? (isAr ? 'مفعل' : 'Enabled')
                      : (isAr ? 'متوقف' : 'Disabled'),
                  positive: bt.enabled,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? 'أذونات التطبيق' : 'Runtime Permissions',
                  value: bt.permissionsGranted
                      ? (isAr ? 'ممنوحة' : 'Granted')
                      : (isAr ? 'غير ممنوحة' : 'Missing'),
                  positive: bt.permissionsGranted,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: strings.bleLocationServiceLabel,
                  value: bt.locationRequiredForBleScan
                      ? (bt.locationEnabled
                            ? strings.bleLocationEnabled
                            : strings.bleLocationDisabled)
                      : strings.bleLocationNotRequiredAndroid12,
                  positive:
                      !bt.locationRequiredForBleScan || bt.locationEnabled,
                  textColor: textColor,
                  subColor: subColor,
                ),
              ],
              const SizedBox(height: 12),
              if (bt != null && !bt.permissionsGranted)
                OutlinedButton.icon(
                  key: const Key('ble_request_permissions_button'),
                  onPressed: _requestBlePermissions,
                  icon: const Icon(Icons.verified_user_outlined, size: 18),
                  label: Text(strings.bleGrantPermissionsAction),
                ),
              if (bt != null && !bt.enabled && bt.supported) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    isAr
                        ? AppStrings.tr('يرجى تشغيل البلوتوث من إعدادات Android ثم الضغط على تحديث.')
                        : 'Turn on Bluetooth in Android settings, then tap refresh.',
                    style: AppTextStyles.bodySm.copyWith(
                      color: const Color(0xFFB45309),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () => _openSettings('bluetooth'),
                  icon: const Icon(Icons.settings_bluetooth, size: 18),
                  label: Text(strings.bleOpenBluetoothSettings),
                ),
              ],
              if (bt != null &&
                  bt.locationRequiredForBleScan &&
                  !bt.locationEnabled) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    strings.bleLocationRequiredError,
                    style: AppTextStyles.bodySm.copyWith(
                      color: const Color(0xFFB45309),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () => _openSettings('location'),
                  icon: const Icon(Icons.location_on_outlined, size: 18),
                  label: Text(strings.bleOpenLocationSettings),
                ),
              ],
              const SizedBox(height: 8),
              ElevatedButton.icon(
                key: const Key('ble_scan_button'),
                onPressed: (_isScanning || !canScan) ? null : _scanBle,
                icon: _isScanning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.radar, size: 18),
                label: Text(
                  _isScanning
                      ? (isAr ? 'جاري البحث عبر BLE...' : 'Scanning BLE...')
                      : (isAr
                            ? 'البحث عن وحدات ESP32 القريبة'
                            : 'Scan for Nearby ESP32 Devices'),
                ),
              ),
            ],
          ),
        ),

        if (_bleError != null) ...[
          const SizedBox(height: 12),
          _NoticeBox(
            key: const Key('ble_error_box'),
            isError: true,
            message: _bleError!,
          ),
        ],
        if (_bleInfo != null) ...[
          const SizedBox(height: 12),
          _NoticeBox(
            key: const Key('ble_info_box'),
            isError: false,
            message: _bleInfo!,
          ),
        ],

        // Active BLE connection panel
        if (_bleConnection != null && _bleConnection!.connected) ...[
          const SizedBox(height: 16),
          Container(
            key: const Key('ble_connected_panel'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primaryContainer.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.bluetooth_connected,
                      color: AppColors.primaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? AppStrings.tr('متصل عبر BLE: ${_bleConnection!.deviceId}')
                                : 'BLE Connected: ${_bleConnection!.deviceId}',
                            style: AppTextStyles.labelMd.copyWith(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_bleConnection!.provisioningSupported)
                            Text(
                              isAr
                                  ? 'الوضع: ${_bleConnection!.supportsFirmwareAck ? "حزم مؤكدة" : "متوافق Legacy JSON"} • MTU ${_bleConnection!.negotiatedMtu} (حتى ${_bleConnection!.maxWriteSize} بايت)'
                                  : 'Mode: ${_bleConnection!.supportsFirmwareAck ? "Framed ACK" : "Legacy JSON"} • MTU ${_bleConnection!.negotiatedMtu} (max ${_bleConnection!.maxWriteSize} B)',
                              style: AppTextStyles.labelSm.copyWith(
                                color: subColor,
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _disconnectBle,
                      child: Text(isAr ? 'قطع' : 'Disconnect'),
                    ),
                  ],
                ),
                const Divider(height: 16),
                if (!_bleConnection!.provisioningSupported)
                  Container(
                    key: const Key('ble_firmware_unsupported_notice'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isAr
                          ? AppStrings.tr('تم الاتصال باللوحة عبر BLE، لكن البرنامج الثابت الحالي لا يوفر خدمة تهيئة Wi-Fi المطلوبة (${Esp32ConnectivityService.provisioningServiceUuid}). يرجى تحديث Firmware وحدة ESP32 أولاً.')
                          : 'BLE link established, but this ESP32 firmware does not expose the AgriTech Wi-Fi provisioning service (${Esp32ConnectivityService.provisioningServiceUuid}). Update ESP32 firmware first.',
                      style: AppTextStyles.bodySm.copyWith(
                        color: const Color(0xFF92400E),
                      ),
                    ),
                  )
                else ...[
                  Text(
                    isAr
                        ? AppStrings.tr('إرسال إعدادات شبكة Wi-Fi ومفتاح الجهاز للوحدة')
                        : 'Provision Wi-Fi Credentials & Device Key to ESP32',
                    style: AppTextStyles.labelMd.copyWith(
                      color: textColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Builder(
                    builder: (context) {
                      final devices = AppStateScope.of(context).iotDevices;
                      if (devices.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            isAr
                                ? AppStrings.tr('ملاحظة: سجل وحدة ESP32 في صفحة حساسات الحقول أولاً ليتم إصدار وإرسال مفتاح X-Device-Key تلقائياً.')
                                : 'Tip: Register an ESP32 board under Field Sensors first so X-Device-Key is issued and sent automatically.',
                            style: AppTextStyles.labelSm.copyWith(
                              color: Colors.orange.shade800,
                            ),
                          ),
                        );
                      }
                      final validId = devices.any((d) => d.id == _selectedDeviceId)
                          ? _selectedDeviceId
                          : devices.first.id;
                      if (_selectedDeviceId != validId) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) setState(() => _selectedDeviceId = validId);
                        });
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DropdownButtonFormField<int>(
                          value: validId,
                          decoration: InputDecoration(
                            labelText: isAr
                                ? AppStrings.tr('وحدة ESP32 المسجلة (لإصدار المفتاح تلقائياً)')
                                : 'Registered ESP32 Board (auto-issues key)',
                          ),
                          items: devices
                              .map(
                                (d) => DropdownMenuItem<int>(
                                  value: d.id,
                                  child: Text(d.displayName(isAr)),
                                ),
                              )
                              .toList(),
                          onChanged: (val) => setState(() {
                            if (_selectedDeviceId != val) {
                              _selectedDeviceId = val;
                              _pendingProvisionKey = null;
                              _pendingProvisionDeviceId = null;
                              _issueNewDeviceKey = false;
                            }
                          }),
                        ),
                      );
                    },
                  ),
                  TextField(
                    key: const Key('ble_wifi_ssid_input'),
                    controller: _wifiSsidCtrl,
                    decoration: InputDecoration(
                      labelText: isAr ? 'اسم شبكة Wi-Fi (SSID)' : 'Wi-Fi SSID',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('ble_wifi_password_input'),
                    controller: _wifiPassCtrl,
                    obscureText: _obscureWifiPassword,
                    decoration: InputDecoration(
                      labelText: isAr ? 'كلمة مرور Wi-Fi' : 'Wi-Fi Password',
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureWifiPassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(
                          () => _obscureWifiPassword = !_obscureWifiPassword,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_selectedDeviceId != null)
                    CheckboxListTile(
                      key: const Key('ble_rotate_key_checkbox'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _issueNewDeviceKey,
                      onChanged: (v) =>
                          setState(() => _issueNewDeviceKey = v == true),
                      title: Text(
                        isAr
                            ? 'إصدار مفتاح جهاز جديد (لا يُلغى المفتاح السابق قبل نجاح توثيق اللوحة)'
                            : 'Issue a new device key (previous key stays active until board authenticates)',
                        style: AppTextStyles.labelSm.copyWith(
                          color: textColor,
                          height: 1.35,
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    isAr
                        ? AppStrings.tr('ملاحظة أمنية: يتم نقل بيانات Wi-Fi والمفتاح مباشرة عبر BLE حسب الوضع الذي تدعمه اللوحة (Legacy JSON أو حزم مؤكدة)، ولا يُسجل أي منهما في السجلات.')
                        : 'Security note: Wi-Fi credentials and device key transfer directly over BLE in the mode supported by your board (Legacy JSON or Framed ACK) and are never logged.',
                    style: AppTextStyles.labelSm.copyWith(color: subColor),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    key: const Key('ble_provision_wifi_button'),
                    onPressed: _isProvisioning ? null : _sendWifiProvisioning,
                    icon: const Icon(Icons.send_outlined, size: 18),
                    label: Text(
                      _isProvisioning
                          ? (isAr ? 'جاري الإرسال...' : 'Sending...')
                          : (isAr
                                ? 'إرسال إعدادات Wi-Fi للوحة'
                                : 'Send Wi-Fi Config to Board'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        // Discovered devices list
        if (_discoveredDevices.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            isAr
                ? AppStrings.tr('الأجهزة المكتشفة (${_discoveredDevices.length})')
                : 'Discovered Devices (${_discoveredDevices.length})',
            style: AppTextStyles.labelLg.copyWith(
              color: textColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (!_discoveredDevices.any((d) => d.looksLikeEsp32)) ...[
            Container(
              key: const Key('ble_no_esp32_hint'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                isAr
                    ? 'لم يتم العثور على وحدة باسم AgriTech أو ESP32 بين الأجهزة القريبة. القائمة أدناه تعرض أجهزة بلوتوث أخرى مجاورة؛ تأكد من تشغيل لوحة ESP32 وقربها من الهاتف قبل الضغط على اتصال.'
                    : 'No AgriTech/ESP32 board was identified nearby. The list below shows other nearby BLE devices; verify the ESP32 is powered on and close to your phone before connecting.',
                style: AppTextStyles.labelSm.copyWith(
                  color: const Color(0xFF92400E),
                  height: 1.4,
                ),
              ),
            ),
          ],
          for (final dev in _discoveredDevices)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: dev.looksLikeEsp32
                      ? AppColors.primaryContainer
                      : borderColor,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    dev.looksLikeEsp32 ? Icons.memory : Icons.bluetooth,
                    color: dev.looksLikeEsp32
                        ? AppColors.primaryContainer
                        : subColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                dev.name.isNotEmpty
                                    ? dev.name
                                    : (isAr ? 'جهاز غير مسمى' : 'Unnamed BLE'),
                                style: AppTextStyles.labelMd.copyWith(
                                  color: textColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (dev.looksLikeEsp32) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.badgeSoftGreen,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  'ESP32',
                                  style: AppTextStyles.labelSm.copyWith(
                                    color: AppColors.primaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          '${dev.id} • RSSI ${dev.rssi} dBm',
                          style: AppTextStyles.labelSm.copyWith(
                            color: subColor,
                          ),
                        ),
                        if (dev.rssi < -85 || !dev.looksLikeEsp32)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              !dev.looksLikeEsp32 && dev.rssi < -85
                                  ? (isAr
                                        ? 'جهاز غير معروف • إشارة ضعيفة'
                                        : 'Unrecognized BLE • Weak signal')
                                  : dev.rssi < -85
                                      ? (isAr
                                            ? 'إشارة ضعيفة — اقترب من الوحدة'
                                            : 'Weak signal — move closer')
                                      : (isAr
                                            ? 'ليس معرفاً كوحدة ESP32'
                                            : 'Not identified as ESP32'),
                              style: AppTextStyles.labelSm.copyWith(
                                color: const Color(0xFFB45309),
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(80, 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    onPressed: _isConnecting ? null : () => _connectBle(dev),
                    child: Text(isAr ? 'اتصال' : 'Connect'),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildWifiSection({
    required AppState appState,
    required bool isAr,
    required Color cardBg,
    required Color textColor,
    required Color subColor,
    required Color borderColor,
  }) {
    final net = _netState;
    final devices = appState.iotDevices;
    final validDeviceId =
        devices.any((d) => d.id == _selectedDeviceId) ? _selectedDeviceId : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Real Phone Network State (Wi-Fi vs Validated Internet vs API)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.wifi, color: AppColors.primaryContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isAr
                          ? AppStrings.tr('حالة الشبكة والوصول للخادم')
                          : 'Network & Backend Reachability',
                      style: AppTextStyles.labelLg.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isAr ? 'تحديث' : 'Refresh',
                    onPressed: _isCheckingNetwork ? null : _refreshNetworkStatus,
                    icon: Icon(Icons.refresh, color: subColor, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_isCheckingNetwork || net == null)
                const LinearProgressIndicator(minHeight: 3)
              else ...[
                _StatusRow(
                  label: isAr ? 'اتصال Wi-Fi محلي' : 'Local Wi-Fi Link',
                  value: net.hasWifiTransport
                      ? (isAr ? 'متصل بشبكة Wi-Fi' : 'Connected to Wi-Fi')
                      : (isAr ? 'غير متصل بـ Wi-Fi' : 'No Wi-Fi Link'),
                  positive: net.hasWifiTransport,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? 'إنترنت فعّال' : 'Validated Internet',
                  value: net.hasValidatedInternet
                      ? (isAr ? 'متوفر' : 'Available')
                      : (isAr ? 'غير متوفر' : 'Unavailable'),
                  positive: net.hasValidatedInternet,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? 'خادم AgriTech' : 'AgriTech Backend API',
                  value: _backendReachable == true
                      ? (isAr ? 'يمكن الوصول إليه' : 'Reachable')
                      : (isAr ? 'غير متاح حالياً' : 'Unreachable'),
                  positive: _backendReachable == true,
                  textColor: textColor,
                  subColor: subColor,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Local ESP32 SoftAP / LAN HTTP JSON Probe (optional — separate from Laravel!)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isAr
                    ? AppStrings.tr('اختبار الوصول المحلي إلى ESP32 (اختياري عبر SoftAP / LAN)')
                    : 'Local ESP32 Connectivity Check (Optional SoftAP / LAN)',
                style: AppTextStyles.labelMd.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isAr
                      ? 'العنوان 192.168.4.1 يعمل فقط عند اتصال الهاتف مباشرة بشبكة اللوحة (AgriTech-ESP32-Setup). فشل هذا الاختبار أثناء اتصال هاتفك بالراوتر المنزلي طبيعي ولا يعني تعذر اتصال ESP32 بخادم AgriTech.'
                      : '192.168.4.1 is reachable only when your phone joins the ESP32 SoftAP (AgriTech-ESP32-Setup) directly. A timeout while your phone is on the home router is expected and does NOT mean the ESP32 cannot reach the Laravel backend.',
                  style: AppTextStyles.labelSm.copyWith(
                    color: const Color(0xFF92400E),
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      key: const Key('wifi_local_host_input'),
                      controller: _localHostCtrl,
                      decoration: InputDecoration(
                        labelText: isAr ? 'عنوان IP' : 'Host / IP',
                        hintText: '192.168.4.1',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _localPortCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isAr ? 'المنفذ' : 'Port',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('wifi_probe_esp32_button'),
                onPressed: _isProbingLocal ? null : _probeLocalEsp32,
                icon: const Icon(Icons.network_check, size: 18),
                label: Text(
                  _isProbingLocal
                      ? (isAr ? 'جاري الفحص...' : 'Checking...')
                      : (isAr
                            ? 'فحص الاتصال المحلي باللوحة (HTTP)'
                            : 'Probe Local ESP32 Endpoint (HTTP)'),
                ),
              ),
              if (_probeResult != null) ...[
                const SizedBox(height: 10),
                _NoticeBox(
                  key: const Key('wifi_probe_result_box'),
                  isError: !_probeResult!.reachable || !_probeResult!.isHttpJsonValid,
                  message: _probeResult!.reachable && _probeResult!.isHttpJsonValid
                      ? (isAr
                            ? 'تم التحقق من استجابة ${_probeResult!.deviceName ?? "ESP32"} محلياً (${_probeResult!.latencyMs} مللي ثانية) • Wi-Fi: ${_probeResult!.wifiConnected == true ? "متصل (${_probeResult!.staIp ?? "-"})" : "غير متصل"} • قراءات مخزنة: ${_probeResult!.bufferedReadings ?? 0} • توثيق الخادم: ${_probeResult!.authOk == true ? "ناجح" : "قيد الانتظار"}'
                            : 'Verified ${_probeResult!.deviceName ?? "ESP32"} HTTP JSON at ${_probeResult!.host}:${_probeResult!.port} (${_probeResult!.latencyMs} ms) • Wi-Fi: ${_probeResult!.wifiConnected == true ? "connected (${_probeResult!.staIp ?? "-"})" : "disconnected"} • Buffered: ${_probeResult!.bufferedReadings ?? 0} • Backend Auth: ${_probeResult!.authOk == true ? "OK" : "pending"}')
                      : _probeResult!.reachable
                          ? (isAr
                                ? 'استجاب المنفذ ${_probeResult!.host}:${_probeResult!.port} عبر TCP لكنه لم يُرجع بيانات JSON الخاصة بوحدة AgriTech ESP32.'
                                : 'TCP connected to ${_probeResult!.host}:${_probeResult!.port}, but it did not return valid AgriTech ESP32 JSON.')
                          : (isAr
                                ? 'تعذر الوصول محلياً إلى ${_probeResult!.host}:${_probeResult!.port} (${_probeResult!.errorMessage ?? "لا توجد استجابة"}). تأكد من اتصال الهاتف مباشرة بشبكة AgriTech-ESP32-Setup لاختبار SoftAP، أو استخدم قسم التحقق من الخادم أدناه.'
                                : 'Local probe to ${_probeResult!.host}:${_probeResult!.port} failed (${_probeResult!.errorMessage ?? "No response"}). Connect directly to AgriTech-ESP32-Setup to probe SoftAP, or use the independent backend check below.'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. Server-Verified Controller Telemetry Status
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isAr
                    ? AppStrings.tr('التحقق من اتصال وحدة ESP32 بالخادم')
                    : 'Verify Controller Check-In on Server',
                style: AppTextStyles.labelMd.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (devices.isEmpty)
                Text(
                  isAr
                      ? AppStrings.tr('لا توجد وحدات ESP32 مسجلة لحسابك بعد. قم بتسجيل وحدة من شاشة تسجيل الحساسات.')
                      : 'No ESP32 controllers registered yet. Register one from the Register Sensor screen.',
                  style: AppTextStyles.bodySm.copyWith(color: subColor),
                )
              else ...[
                DropdownButtonFormField<int>(
                  key: const Key('wifi_device_dropdown'),
                  value: validDeviceId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText:
                        isAr ? 'وحدة ESP32 المسجلة' : 'Registered Controller',
                  ),
                  items: devices
                      .map(
                        (d) => DropdownMenuItem<int>(
                          value: d.id,
                          child: Text(
                            '${d.deviceCode} — ${d.displayName(isAr)}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() {
                    if (_selectedDeviceId != v) {
                      _selectedDeviceId = v;
                      _serverDeviceStatus = null;
                      _pendingProvisionKey = null;
                      _pendingProvisionDeviceId = null;
                    }
                  }),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  key: const Key('wifi_verify_device_status_button'),
                  onPressed: _isCheckingDeviceStatus
                      ? null
                      : _verifyControllerServerStatus,
                  icon: const Icon(Icons.cloud_done_outlined, size: 18),
                  label: Text(
                    _isCheckingDeviceStatus
                        ? (isAr ? 'جاري التحقق...' : 'Verifying...')
                        : (isAr
                              ? 'التحقق من حالة الاتصال الفعلية'
                              : 'Verify Real Server Status'),
                  ),
                ),
              ],
              if (_wifiError != null) ...[
                const SizedBox(height: 10),
                _NoticeBox(isError: true, message: _wifiError!),
              ],
              if (_serverDeviceStatus != null) ...[
                const SizedBox(height: 12),
                _StatusRow(
                  label: isAr ? '1. تسجيل الوحدة في الخادم' : '1. Device Registered',
                  value: isAr ? 'مسجلة (${_serverDeviceStatus!.deviceCode})' : 'Registered',
                  positive: true,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? '2. حالة اتصال/كتابة BLE' : '2. BLE Connection / Write',
                  value: (_bleProvDeviceId == _serverDeviceStatus!.deviceId)
                      ? switch (_bleProvState) {
                          _BleProvState.verified => isAr
                              ? 'مؤكدة من اللوحة (${_bleProvMeta ?? 'OK'})'
                              : 'Verified (${_bleProvMeta ?? 'OK'})',
                          _BleProvState.writeCompletedLegacy => isAr
                              ? 'اكتملت الكتابة (Legacy — دون تأكيد داخلي)'
                              : 'Write completed (Legacy — no firmware ACK)',
                          _BleProvState.inProgress => isAr
                              ? 'جاري الإرسال...'
                              : 'In progress...',
                          _BleProvState.failed => isAr
                              ? 'فشلت (${_bleProvErrorCode ?? 'ERROR'})'
                              : 'Failed (${_bleProvErrorCode ?? 'ERROR'})',
                          _BleProvState.notAttempted => _bleConnection?.connected == true
                              ? (isAr ? 'متصل عبر BLE (لم تُرسل الإعدادات بعد)' : 'BLE connected (config not sent)')
                              : (isAr ? 'لم تُنفذ في هذه الجلسة' : 'Not executed this session'),
                        }
                      : (_bleConnection?.connected == true
                            ? (isAr ? 'متصل عبر BLE (لم تُرسل الإعدادات بعد)' : 'BLE connected (config not sent)')
                            : (isAr ? 'لم تُنفذ في هذه الجلسة' : 'Not executed this session')),
                  positive: _bleProvDeviceId == _serverDeviceStatus!.deviceId &&
                      (_bleProvState == _BleProvState.verified ||
                          _bleProvState == _BleProvState.writeCompletedLegacy),
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? '3. اتصال ESP32 بشبكة Wi-Fi' : '3. ESP32 Wi-Fi Link',
                  value: (_probeResult?.wifiConnected == true ||
                          (_bleProvDeviceId == _serverDeviceStatus!.deviceId &&
                              _bleProvState == _BleProvState.verified &&
                              _lastBleWifiConnected) ||
                          _serverDeviceStatus!.lastSeenAt != null)
                      ? (isAr ? 'متصل' : 'Connected')
                      : (isAr ? 'غير مؤكد بعد' : 'Not confirmed yet'),
                  positive: _probeResult?.wifiConnected == true ||
                      (_bleProvDeviceId == _serverDeviceStatus!.deviceId &&
                          _bleProvState == _BleProvState.verified &&
                          _lastBleWifiConnected) ||
                      _serverDeviceStatus!.lastSeenAt != null,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? '4. توثيق X-Device-Key مع Laravel' : '4. Laravel Key Auth',
                  value: _serverDeviceStatus!.hasConfirmedKey
                      ? (isAr ? 'مُوثّق وفعّال' : 'Authenticated')
                      : _serverDeviceStatus!.hasActiveKey
                          ? (isAr ? 'صادر (لم يوثق بعد)' : 'Issued (unconfirmed)')
                          : (isAr ? 'غير مُصدر بعد' : 'Not provisioned'),
                  positive: _serverDeviceStatus!.hasConfirmedKey,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? '5. نبضة الاتصال (Heartbeat)' : '5. Device Heartbeat',
                  value: _serverDeviceStatus!.lastSeenAt != null
                      ? _formatTs(_serverDeviceStatus!.lastSeenAt!)
                      : (isAr ? 'لم يُستقبل بعد' : 'Not received yet'),
                  positive: _serverDeviceStatus!.lastSeenAt != null,
                  textColor: textColor,
                  subColor: subColor,
                ),
                _StatusRow(
                  label: isAr ? '6. استلام قراءات الحساسات' : '6. Sensor Readings',
                  value: _serverDeviceStatus!.readingsCount > 0
                      ? (isAr
                            ? '${_serverDeviceStatus!.readingsCount} قراءة • ${_serverDeviceStatus!.connectedSensorCount}/${_serverDeviceStatus!.sensorCount}'
                            : '${_serverDeviceStatus!.readingsCount} read(s) • ${_serverDeviceStatus!.connectedSensorCount}/${_serverDeviceStatus!.sensorCount}')
                      : (isAr
                            ? '0 قراءة • ${_serverDeviceStatus!.connectedSensorCount}/${_serverDeviceStatus!.sensorCount}'
                            : '0 readings • ${_serverDeviceStatus!.connectedSensorCount}/${_serverDeviceStatus!.sensorCount}'),
                  positive: _serverDeviceStatus!.readingsCount > 0,
                  textColor: textColor,
                  subColor: subColor,
                ),
                if (_serverDeviceStatus!.lastReadingAt != null)
                  _StatusRow(
                    label: isAr ? 'آخر قراءة مستلمة' : 'Last Reading At',
                    value: _formatTs(_serverDeviceStatus!.lastReadingAt!),
                    positive: true,
                    textColor: textColor,
                    subColor: subColor,
                  ),
                _StatusRow(
                  label: isAr ? 'الحالة الإجمالية بالخادم' : 'Overall Server State',
                  value: _serverDeviceStatus!.effectiveConnectionState == 'connected'
                      ? (isAr ? 'متصل' : 'Connected')
                      : _serverDeviceStatus!.effectiveConnectionState == 'disconnected'
                          ? (isAr ? 'منقطع الاتصال' : 'Disconnected')
                          : (isAr ? 'لم يتصل بالخادم بعد' : 'Not Connected Yet'),
                  positive: _serverDeviceStatus!.effectiveConnectionState == 'connected',
                  textColor: textColor,
                  subColor: subColor,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _formatTs(DateTime dt) {
    final local = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : AppColors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelMd.copyWith(
                  color: selected ? Colors.white : AppColors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.value,
    required this.positive,
    required this.textColor,
    required this.subColor,
  });

  final String label;
  final String value;
  final bool positive;
  final Color textColor;
  final Color subColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodySm.copyWith(color: subColor),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: positive
                    ? AppColors.badgeSoftGreen
                    : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: AppTextStyles.labelSm.copyWith(
                  color: positive
                      ? AppColors.primaryContainer
                      : const Color(0xFFB45309),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({
    super.key,
    required this.isError,
    required this.message,
  });

  final bool isError;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError
            ? AppColors.errorSoftBackground
            : AppColors.badgeSoftGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.info_outline,
            size: 18,
            color: isError ? AppColors.error : AppColors.primaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.bodySm.copyWith(
                color: isError ? AppColors.error : AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
