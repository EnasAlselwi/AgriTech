package com.agritech.agritech

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.net.InetSocketAddress
import java.net.Socket
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Native Android BLE & Wi-Fi connectivity channel handler for ESP32 controllers.
 *
 * Security & honesty rules:
 * - Requests only runtime BLE permissions required for the device's Android SDK level.
 * - Never fakes a BLE connection or Wi-Fi provisioning result.
 * - Never logs Wi-Fi passwords or device credentials.
 * - Distinguishes local Wi-Fi transport from validated internet access.
 */
class Esp32ConnectivityChannelHandler(
    private val activity: Activity
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.agritech.agritech/esp32_connectivity"
        const val REQ_BLE_PERMISSIONS = 7101

        // Expected AgriTech ESP32 BLE Wi-Fi provisioning GATT service & characteristic UUIDs
        val PROVISIONING_SERVICE_UUID: UUID =
            UUID.fromString("4fafc201-1fb5-459e-8fcc-c5c9c331914b")
        val PROVISIONING_WIFI_CHAR_UUID: UUID =
            UUID.fromString("beb5483e-36e1-4688-b7f5-ea07361b26a8")
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newSingleThreadExecutor()

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var activeScanner: BluetoothLeScanner? = null
    private var activeScanCallback: ScanCallback? = null
    private var activeGatt: BluetoothGatt? = null
    private var connectedDeviceAddress: String? = null
    private var provisioningCharacteristic: BluetoothGattCharacteristic? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkBluetoothStatus" -> handleCheckBluetoothStatus(result)
            "requestBluetoothPermissions" -> handleRequestPermissions(result)
            "openDeviceSettings" -> {
                val type = call.argument<String>("type")?.trim().orEmpty()
                handleOpenDeviceSettings(type, result)
            }
            "scanBleDevices" -> {
                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 6000).coerceIn(1500, 15000)
                handleScanBleDevices(timeoutMs, result)
            }
            "stopBleScan" -> {
                stopActiveScan()
                result.success(true)
            }
            "connectBleDevice" -> {
                val deviceId = call.argument<String>("deviceId")?.trim().orEmpty()
                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 10000).coerceIn(3000, 20000)
                if (deviceId.isEmpty()) {
                    result.error("INVALID_ARGUMENT", "Device address is required.", null)
                } else {
                    handleConnectBle(deviceId, timeoutMs, result)
                }
            }
            "disconnectBleDevice" -> {
                closeGatt()
                result.success(true)
            }
            "provisionWifiOverBle" -> {
                val ssid = call.argument<String>("ssid")?.trim().orEmpty()
                val password = call.argument<String>("password") ?: ""
                val apiBaseUrl = call.argument<String>("apiBaseUrl")?.trim().orEmpty()
                val deviceKey = call.argument<String>("deviceKey")?.trim().orEmpty()
                handleProvisionWifiOverBle(ssid, password, apiBaseUrl, deviceKey, result)
            }
            "getNetworkStatus" -> handleGetNetworkStatus(result)
            "probeLocalEsp32" -> {
                val host = call.argument<String>("host")?.trim().orEmpty()
                val port = call.argument<Int>("port") ?: 80
                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 3000).coerceIn(500, 10000)
                handleProbeLocalEsp32(host, port, timeoutMs, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun requiredBlePermissions(): Array<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT
            )
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    private fun hasBlePermissions(): Boolean {
        return requiredBlePermissions().all { perm ->
            ContextCompat.checkSelfPermission(activity, perm) == PackageManager.PERMISSION_GRANTED
        }
    }

    private fun getBluetoothAdapter(): BluetoothAdapter? {
        val manager = activity.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return manager?.adapter
    }

    private fun isLocationRequiredForBleScan(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.S
    }

    private fun isLocationServiceEnabled(): Boolean {
        val manager = activity.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            ?: return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                manager.isLocationEnabled
            } else {
                manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                    manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun handleOpenDeviceSettings(type: String, result: MethodChannel.Result) {
        val intent = when (type) {
            "bluetooth" -> Intent(Settings.ACTION_BLUETOOTH_SETTINGS)
            "location" -> Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
            "app" -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.fromParts("package", activity.packageName, null)
            }
            else -> {
                result.error("INVALID_SETTINGS_TYPE", "Unsupported settings type: $type", null)
                return
            }
        }
        try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("OPEN_SETTINGS_FAILED", e.message ?: "Unable to open device settings.", null)
        }
    }

    private fun handleCheckBluetoothStatus(result: MethodChannel.Result) {
        val hasBleFeature = activity.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)
        val adapter = getBluetoothAdapter()
        val enabled = try {
            adapter?.isEnabled == true
        } catch (_: SecurityException) {
            false
        }
        result.success(
            mapOf(
                "supported" to (hasBleFeature && adapter != null),
                "enabled" to enabled,
                "permissionsGranted" to hasBlePermissions(),
                "locationEnabled" to isLocationServiceEnabled(),
                "locationRequiredForBleScan" to isLocationRequiredForBleScan(),
                "sdkInt" to Build.VERSION.SDK_INT,
                "connectedDeviceId" to connectedDeviceAddress
            )
        )
    }

    private fun handleRequestPermissions(result: MethodChannel.Result) {
        if (hasBlePermissions()) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("PERMISSION_BUSY", "A permission request is already in progress.", null)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(activity, requiredBlePermissions(), REQ_BLE_PERMISSIONS)
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQ_BLE_PERMISSIONS) return false
        val pending = pendingPermissionResult
        pendingPermissionResult = null
        val granted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        pending?.success(granted)
        return true
    }

    @SuppressLint("MissingPermission")
    private fun handleScanBleDevices(timeoutMs: Int, result: MethodChannel.Result) {
        if (!hasBlePermissions()) {
            result.error("BLE_PERMISSION_DENIED", "Bluetooth permissions are required to scan for ESP32 devices.", null)
            return
        }
        val adapter = getBluetoothAdapter()
        if (adapter == null) {
            result.error("BLE_UNSUPPORTED", "Bluetooth LE is not supported on this device.", null)
            return
        }
        if (!adapter.isEnabled) {
            result.error("BLE_DISABLED", "Bluetooth is disabled. Enable Bluetooth and retry.", null)
            return
        }
        if (isLocationRequiredForBleScan() && !isLocationServiceEnabled()) {
            result.error(
                "BLE_LOCATION_DISABLED",
                "Location services must be enabled to scan for BLE devices on this Android version.",
                null
            )
            return
        }

        val scanner = adapter.bluetoothLeScanner
        if (scanner == null) {
            result.error("BLE_SCANNER_UNAVAILABLE", "Bluetooth LE scanner is unavailable.", null)
            return
        }

        stopActiveScan()
        val discovered = LinkedHashMap<String, Map<String, Any?>>()
        var finished = false

        val callback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, scanResult: ScanResult) {
                val device = scanResult.device ?: return
                val address = device.address ?: return
                val advName = scanResult.scanRecord?.deviceName
                val devName = try {
                    device.name
                } catch (_: SecurityException) {
                    null
                }
                val resolvedName = (advName ?: devName ?: "").trim()
                val existing = discovered[address]
                val existingName = (existing?.get("name") as? String)?.trim().orEmpty()
                val finalName = if (resolvedName.isNotEmpty()) resolvedName else existingName
                val newUuids = scanResult.scanRecord?.serviceUuids?.map { it.uuid.toString() } ?: emptyList()
                @Suppress("UNCHECKED_CAST")
                val existingUuids = (existing?.get("serviceUuids") as? List<String>) ?: emptyList()
                val mergedUuids = (existingUuids + newUuids).distinct()

                discovered[address] = mapOf(
                    "id" to address,
                    "name" to finalName,
                    "rssi" to scanResult.rssi,
                    "serviceUuids" to mergedUuids
                )
            }

            override fun onScanFailed(errorCode: Int) {
                if (finished) return
                finished = true
                stopActiveScan()
                mainHandler.post {
                    result.error("BLE_SCAN_FAILED", "BLE scan failed with error code $errorCode.", null)
                }
            }
        }

        activeScanner = scanner
        activeScanCallback = callback

        try {
            val settings = ScanSettings.Builder()
                .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                .build()
            scanner.startScan(null, settings, callback)
        } catch (e: Exception) {
            stopActiveScan()
            result.error("BLE_SCAN_ERROR", e.message ?: "Failed to start BLE scan.", null)
            return
        }

        mainHandler.postDelayed({
            if (finished) return@postDelayed
            finished = true
            stopActiveScan()
            result.success(discovered.values.toList())
        }, timeoutMs.toLong())
    }

    @SuppressLint("MissingPermission")
    private fun stopActiveScan() {
        try {
            val cb = activeScanCallback
            if (cb != null) {
                activeScanner?.stopScan(cb)
            }
        } catch (_: Exception) {
        }
        activeScanCallback = null
        activeScanner = null
    }

    @SuppressLint("MissingPermission")
    private fun handleConnectBle(deviceId: String, timeoutMs: Int, result: MethodChannel.Result) {
        if (!hasBlePermissions()) {
            result.error("BLE_PERMISSION_DENIED", "Bluetooth connect permission is not granted.", null)
            return
        }
        val adapter = getBluetoothAdapter()
        if (adapter == null || !adapter.isEnabled) {
            result.error("BLE_DISABLED", "Bluetooth is disabled or unavailable.", null)
            return
        }

        stopActiveScan()
        closeGatt()

        val remoteDevice: BluetoothDevice = try {
            adapter.getRemoteDevice(deviceId)
        } catch (e: IllegalArgumentException) {
            result.error("INVALID_BLE_ADDRESS", "Invalid Bluetooth device address.", null)
            return
        }

        val settled = AtomicBoolean(false)
        val retriesUsed = AtomicInteger(0)
        val maxRetries = 2
        val attemptToken = AtomicInteger(0)
        val timeoutRunnable = Runnable {
            if (!settled.compareAndSet(false, true)) return@Runnable
            attemptToken.incrementAndGet()
            closeGatt()
            mainHandler.post {
                result.error("BLE_TIMEOUT", "Connection to ESP32 timed out after ${timeoutMs}ms.", null)
            }
        }
        mainHandler.postDelayed(timeoutRunnable, timeoutMs.toLong())

        lateinit var startConnectAttempt: () -> Unit
        val gattCallback = object : BluetoothGattCallback() {
            override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
                if (gatt !== activeGatt || settled.get()) {
                    try {
                        gatt.close()
                    } catch (_: Exception) {
                    }
                    return
                }
                if (newState == BluetoothProfile.STATE_CONNECTED && status == BluetoothGatt.GATT_SUCCESS) {
                    connectedDeviceAddress = deviceId
                    val token = attemptToken.get()
                    mainHandler.postDelayed({
                        if (settled.get() || attemptToken.get() != token || gatt !== activeGatt) {
                            return@postDelayed
                        }
                        try {
                            val started = gatt.discoverServices()
                            if (!started && settled.compareAndSet(false, true)) {
                                mainHandler.removeCallbacks(timeoutRunnable)
                                closeGatt()
                                result.error(
                                    "BLE_CONNECT_FAILED",
                                    "Failed to start GATT service discovery.",
                                    mapOf("status" to status)
                                )
                            }
                        } catch (e: Exception) {
                            if (settled.compareAndSet(false, true)) {
                                mainHandler.removeCallbacks(timeoutRunnable)
                                closeGatt()
                                result.error(
                                    "BLE_CONNECT_FAILED",
                                    e.message ?: "Failed to discover GATT services.",
                                    mapOf("status" to status)
                                )
                            }
                        }
                    }, 300)
                } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                    connectedDeviceAddress = null
                    provisioningCharacteristic = null
                    if (settled.get()) return

                    if (status == 133 && retriesUsed.get() < maxRetries) {
                        val attempt = retriesUsed.incrementAndGet()
                        attemptToken.incrementAndGet()
                        val retryDelayMs = 650L * attempt
                        mainHandler.post {
                            if (settled.get()) return@post
                            refreshGattCache(gatt)
                            closeGatt()
                            mainHandler.postDelayed({
                                if (!settled.get()) startConnectAttempt()
                            }, retryDelayMs)
                        }
                        return
                    }

                    if (settled.compareAndSet(false, true)) {
                        attemptToken.incrementAndGet()
                        mainHandler.removeCallbacks(timeoutRunnable)
                        mainHandler.post {
                            if (status == 133) refreshGattCache(gatt)
                            closeGatt()
                            result.error(
                                "BLE_CONNECT_FAILED",
                                "Device disconnected during handshake (GATT status $status).",
                                mapOf("status" to status)
                            )
                        }
                    }
                }
            }

            override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
                if (gatt !== activeGatt) return
                if (!settled.compareAndSet(false, true)) return
                attemptToken.incrementAndGet()
                mainHandler.removeCallbacks(timeoutRunnable)

                if (status != BluetoothGatt.GATT_SUCCESS) {
                    mainHandler.post {
                        refreshGattCache(gatt)
                        closeGatt()
                        result.error(
                            "BLE_CONNECT_FAILED",
                            "Service discovery failed (GATT status $status).",
                            mapOf("status" to status)
                        )
                    }
                    return
                }

                val provService = gatt.getService(PROVISIONING_SERVICE_UUID)
                val provChar = provService?.getCharacteristic(PROVISIONING_WIFI_CHAR_UUID)
                provisioningCharacteristic = provChar

                val serviceUuids = gatt.services?.map { it.uuid.toString() } ?: emptyList()
                mainHandler.post {
                    result.success(
                        mapOf(
                            "connected" to true,
                            "deviceId" to deviceId,
                            "provisioningSupported" to (provChar != null),
                            "discoveredServices" to serviceUuids
                        )
                    )
                }
            }
        }

        startConnectAttempt = {
            if (!settled.get()) {
                attemptToken.incrementAndGet()
                activeGatt = try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        remoteDevice.connectGatt(
                            activity,
                            false,
                            gattCallback,
                            BluetoothDevice.TRANSPORT_LE
                        )
                    } else {
                        remoteDevice.connectGatt(activity, false, gattCallback)
                    }
                } catch (e: Exception) {
                    if (settled.compareAndSet(false, true)) {
                        mainHandler.removeCallbacks(timeoutRunnable)
                        result.error(
                            "BLE_CONNECT_FAILED",
                            e.message ?: "Failed to initiate BLE GATT connection.",
                            null
                        )
                    }
                    null
                }
            }
        }

        mainHandler.postDelayed({
            if (!settled.get()) startConnectAttempt()
        }, 250)
    }

    @SuppressLint("MissingPermission")
    private fun handleProvisionWifiOverBle(
        ssid: String,
        password: String,
        apiBaseUrl: String,
        deviceKey: String,
        result: MethodChannel.Result
    ) {
        if (ssid.isEmpty()) {
            result.error("INVALID_SSID", "Wi-Fi SSID is required.", null)
            return
        }
        val gatt = activeGatt
        if (gatt == null || connectedDeviceAddress == null) {
            result.error("BLE_NOT_CONNECTED", "No ESP32 device is currently connected over BLE.", null)
            return
        }
        val characteristic = provisioningCharacteristic
        if (characteristic == null) {
            result.error(
                "FIRMWARE_PROTOCOL_UNSUPPORTED",
                "Connected ESP32 firmware does not expose the AgriTech BLE Wi-Fi provisioning characteristic ($PROVISIONING_WIFI_CHAR_UUID).",
                null
            )
            return
        }

        val payloadJson = JSONObject().apply {
            put("ssid", ssid)
            put("password", password)
            if (apiBaseUrl.isNotEmpty()) {
                put("api_base_url", apiBaseUrl)
            }
            if (deviceKey.isNotEmpty()) {
                put("device_key", deviceKey)
            }
        }.toString()
        val payloadBytes = payloadJson.toByteArray(Charsets.UTF_8)

        val initiated = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                gatt.writeCharacteristic(
                    characteristic,
                    payloadBytes,
                    BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
                ) == android.bluetooth.BluetoothStatusCodes.SUCCESS
            } else {
                @Suppress("DEPRECATION")
                characteristic.value = payloadBytes
                @Suppress("DEPRECATION")
                gatt.writeCharacteristic(characteristic)
            }
        } catch (e: Exception) {
            false
        }

        if (initiated) {
            result.success(
                mapOf(
                    "sent" to true,
                    "deviceId" to connectedDeviceAddress
                )
            )
        } else {
            result.error(
                "BLE_WRITE_FAILED",
                "Failed to write Wi-Fi provisioning payload to the connected ESP32 characteristic.",
                null
            )
        }
    }

    private fun handleGetNetworkStatus(result: MethodChannel.Result) {
        val cm = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        if (cm == null) {
            result.success(
                mapOf(
                    "hasWifiTransport" to false,
                    "hasCellularTransport" to false,
                    "hasValidatedInternet" to false
                )
            )
            return
        }
        val activeNetwork = cm.activeNetwork
        val caps = if (activeNetwork != null) cm.getNetworkCapabilities(activeNetwork) else null
        val hasWifi = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        val hasCellular = caps?.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) == true
        val hasInternet = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)

        result.success(
            mapOf(
                "hasWifiTransport" to hasWifi,
                "hasCellularTransport" to hasCellular,
                "hasValidatedInternet" to hasInternet
            )
        )
    }

    private fun handleProbeLocalEsp32(host: String, port: Int, timeoutMs: Int, result: MethodChannel.Result) {
        if (host.isEmpty()) {
            result.error("INVALID_HOST", "Controller IP address or host is required.", null)
            return
        }
        ioExecutor.execute {
            val start = System.currentTimeMillis()
            var reachable = false
            var errorMessage: String? = null
            try {
                Socket().use { socket ->
                    socket.connect(InetSocketAddress(host, port), timeoutMs)
                    reachable = true
                }
            } catch (e: Exception) {
                errorMessage = e.message ?: "Controller unreachable on local network."
            }
            val latencyMs = (System.currentTimeMillis() - start).toInt()
            mainHandler.post {
                result.success(
                    mapOf(
                        "reachable" to reachable,
                        "host" to host,
                        "port" to port,
                        "latencyMs" to latencyMs,
                        "error" to errorMessage
                    )
                )
            }
        }
    }

    private fun refreshGattCache(gatt: BluetoothGatt) {
        try {
            val method = gatt.javaClass.getMethod("refresh")
            method.invoke(gatt)
        } catch (_: Exception) {
        }
    }

    @SuppressLint("MissingPermission")
    fun closeGatt() {
        val gatt = activeGatt
        activeGatt = null
        connectedDeviceAddress = null
        provisioningCharacteristic = null
        if (gatt != null) {
            try {
                gatt.disconnect()
            } catch (_: Exception) {
            }
            try {
                gatt.close()
            } catch (_: Exception) {
            }
        }
    }

    fun dispose() {
        stopActiveScan()
        closeGatt()
        ioExecutor.shutdownNow()
    }
}
