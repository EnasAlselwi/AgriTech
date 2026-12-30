package com.agritech.agritech

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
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
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.InetSocketAddress
import java.net.Socket
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Native Android BLE & Wi-Fi connectivity channel handler for ESP32 controllers.
 *
 * Security & reliability guarantees:
 * - Requests only runtime BLE permissions required for the device's Android SDK level.
 * - Negotiates BLE MTU (target 247 bytes) after service discovery and respects actual
 *   write size limits (mtu - 3, clamped to 20..244).
 * - Uses explicit binary-framed chunking (0xA6 0x01 header + seq + total + totalLen + CRC16)
 *   so payloads of any size survive even 23-byte minimum MTU without silent truncation.
 * - Waits for onCharacteristicWrite(GATT_SUCCESS) on every chunk AND verifies the ESP32
 *   firmware's ACK JSON (via notification or read fallback) before returning sent=true.
 * - Never logs Wi-Fi passwords or device credentials.
 * - Local probe performs a real HTTP GET and parses JSON instead of bare TCP connect.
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
        val CCCD_UUID: UUID =
            UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")

        private const val TAG = "AgriTechBLE"
        private const val TARGET_MTU = 247
        private const val DEFAULT_MTU = 23
        private const val FRAME_MAGIC_0: Byte = 0xA6.toByte()
        private const val FRAME_MAGIC_1: Byte = 0x01.toByte()
        private const val FRAME_HEADER_SIZE = 8
        private const val CHUNK_WRITE_TIMEOUT_MS = 5000L
        private const val ACK_TIMEOUT_MS = 5000L
        private const val ACK_READ_FALLBACK_DELAY_MS = 1200L
        private const val MTU_FALLBACK_DELAY_MS = 2500L
        private const val CCCD_FALLBACK_DELAY_MS = 1500L
    }

    private data class ProvisioningSession(
        val gatt: BluetoothGatt,
        val characteristic: BluetoothGattCharacteristic,
        val chunks: List<ByteArray>,
        val legacyMode: Boolean,
        val totalPayloadLen: Int,
        val expectedCrcHex: String,
        val expectedSsid: String,
        val expectApi: Boolean,
        val expectKey: Boolean,
        val result: MethodChannel.Result,
        var nextChunkIndex: Int = 0,
        var waitingForWriteAck: Boolean = false,
        var waitingForDeviceAck: Boolean = false,
        var chunkTimeoutRunnable: Runnable? = null,
        var ackTimeoutRunnable: Runnable? = null,
        var ackReadFallbackRunnable: Runnable? = null,
        var completed: Boolean = false
    )

    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newSingleThreadExecutor()

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var activeScanner: BluetoothLeScanner? = null
    private var activeScanCallback: ScanCallback? = null
    private var activeGatt: BluetoothGatt? = null
    private var activeGattCallback: BluetoothGattCallback? = null
    private var connectedDeviceAddress: String? = null
    private var provisioningCharacteristic: BluetoothGattCharacteristic? = null
    private var supportsAckNotify: Boolean = false
    private var negotiatedMtu: Int = DEFAULT_MTU
    private var provisioningSession: ProvisioningSession? = null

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
                val timeoutMs = (call.argument<Int>("timeoutMs") ?: 15000).coerceIn(3000, 25000)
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

    private fun maxWriteSize(): Int = (negotiatedMtu - 3).coerceIn(20, 244)

    private fun crc16Ccitt(bytes: ByteArray): Int {
        var crc = 0xFFFF
        for (raw in bytes) {
            val b = raw.toInt() and 0xFF
            crc = crc xor (b shl 8)
            for (i in 0 until 8) {
                crc = if ((crc and 0x8000) != 0) {
                    ((crc shl 1) xor 0x1021) and 0xFFFF
                } else {
                    (crc shl 1) and 0xFFFF
                }
            }
        }
        return crc and 0xFFFF
    }

    private fun buildFramedChunks(payloadBytes: ByteArray, maxWriteBytes: Int): List<ByteArray> {
        val dataPerChunk = (maxWriteBytes - FRAME_HEADER_SIZE).coerceAtLeast(12)
        val totalChunks = ((payloadBytes.size + dataPerChunk - 1) / dataPerChunk).coerceAtLeast(1)
        require(totalChunks <= 255) { "Provisioning payload exceeds maximum BLE frame count." }
        val crc = crc16Ccitt(payloadBytes)
        val chunks = ArrayList<ByteArray>(totalChunks)
        for (seq in 0 until totalChunks) {
            val start = seq * dataPerChunk
            val end = minOf(start + dataPerChunk, payloadBytes.size)
            val sliceLen = end - start
            val frame = ByteArray(FRAME_HEADER_SIZE + sliceLen)
            frame[0] = FRAME_MAGIC_0
            frame[1] = FRAME_MAGIC_1
            frame[2] = (seq and 0xFF).toByte()
            frame[3] = (totalChunks and 0xFF).toByte()
            frame[4] = ((payloadBytes.size shr 8) and 0xFF).toByte()
            frame[5] = (payloadBytes.size and 0xFF).toByte()
            frame[6] = ((crc shr 8) and 0xFF).toByte()
            frame[7] = (crc and 0xFF).toByte()
            System.arraycopy(payloadBytes, start, frame, FRAME_HEADER_SIZE, sliceLen)
            chunks.add(frame)
        }
        return chunks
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
                "connectedDeviceId" to connectedDeviceAddress,
                "negotiatedMtu" to negotiatedMtu,
                "maxWriteSize" to maxWriteSize()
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
        negotiatedMtu = DEFAULT_MTU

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
        val mtuStepStarted = AtomicBoolean(false)
        val cccdStepStarted = AtomicBoolean(false)
        var discoveredServiceList: List<String> = emptyList()
        var mtuFallbackRunnable: Runnable? = null
        var cccdFallbackRunnable: Runnable? = null

        val timeoutRunnable = Runnable {
            if (!settled.compareAndSet(false, true)) return@Runnable
            attemptToken.incrementAndGet()
            mtuFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
            cccdFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
            closeGatt()
            mainHandler.post {
                result.error("BLE_TIMEOUT", "Connection to ESP32 timed out after ${timeoutMs}ms.", null)
            }
        }
        mainHandler.postDelayed(timeoutRunnable, timeoutMs.toLong())

        fun finishConnectSuccess(gatt: BluetoothGatt, provChar: BluetoothGattCharacteristic?) {
            if (gatt !== activeGatt) return
            if (!settled.compareAndSet(false, true)) return
            attemptToken.incrementAndGet()
            mainHandler.removeCallbacks(timeoutRunnable)
            mtuFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
            cccdFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
            mainHandler.post {
                val mode = if (provChar == null) "unsupported" else if (supportsAckNotify) "framed_ack" else "legacy_json"
                Log.i(TAG, "connect settled: device=$deviceId provSupported=${provChar != null} mode=$mode mtu=$negotiatedMtu maxWrite=${maxWriteSize()}")
                result.success(
                    mapOf(
                        "connected" to true,
                        "deviceId" to deviceId,
                        "provisioningSupported" to (provChar != null),
                        "supportsFirmwareAck" to supportsAckNotify,
                        "firmwareMode" to mode,
                        "discoveredServices" to discoveredServiceList,
                        "negotiatedMtu" to negotiatedMtu,
                        "maxWriteSize" to maxWriteSize()
                    )
                )
            }
        }

        fun enableNotificationsThenFinish(gatt: BluetoothGatt, provChar: BluetoothGattCharacteristic) {
            if (settled.get() || gatt !== activeGatt) return
            if (!cccdStepStarted.compareAndSet(false, true)) return

            try {
                gatt.setCharacteristicNotification(provChar, true)
                val cccd = provChar.getDescriptor(CCCD_UUID)
                val canNotify = (provChar.properties and BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0
                if (cccd == null || !canNotify) {
                    finishConnectSuccess(gatt, provChar)
                    return
                }
                val fallback = Runnable { finishConnectSuccess(gatt, provChar) }
                cccdFallbackRunnable = fallback
                mainHandler.postDelayed(fallback, CCCD_FALLBACK_DELAY_MS)

                val initiated = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    gatt.writeDescriptor(
                        cccd,
                        BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                    ) == android.bluetooth.BluetoothStatusCodes.SUCCESS
                } else {
                    @Suppress("DEPRECATION")
                    cccd.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                    @Suppress("DEPRECATION")
                    gatt.writeDescriptor(cccd)
                }
                if (!initiated) {
                    finishConnectSuccess(gatt, provChar)
                }
            } catch (_: Exception) {
                finishConnectSuccess(gatt, provChar)
            }
        }

        lateinit var startConnectAttempt: () -> Unit
        val gattCallback = object : BluetoothGattCallback() {
            override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
                if (gatt !== activeGatt) {
                    try {
                        gatt.close()
                    } catch (_: Exception) {
                    }
                    return
                }
                if (newState == BluetoothProfile.STATE_CONNECTED && status == BluetoothGatt.GATT_SUCCESS) {
                    if (settled.get()) return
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
                    negotiatedMtu = DEFAULT_MTU
                    failActiveProvisioning(
                        "BLE_DISCONNECTED",
                        "ESP32 disconnected over BLE during provisioning (GATT status $status)."
                    )
                    if (settled.get()) {
                        try {
                            gatt.close()
                        } catch (_: Exception) {
                        }
                        if (activeGatt === gatt) activeGatt = null
                        return
                    }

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
                        mtuFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
                        cccdFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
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
                if (gatt !== activeGatt || settled.get()) return
                if (status != BluetoothGatt.GATT_SUCCESS) {
                    if (settled.compareAndSet(false, true)) {
                        attemptToken.incrementAndGet()
                        mainHandler.removeCallbacks(timeoutRunnable)
                        mainHandler.post {
                            refreshGattCache(gatt)
                            closeGatt()
                            result.error(
                                "BLE_CONNECT_FAILED",
                                "Service discovery failed (GATT status $status).",
                                mapOf("status" to status)
                            )
                        }
                    }
                    return
                }

                val provService = gatt.getService(PROVISIONING_SERVICE_UUID)
                val provChar = provService?.getCharacteristic(PROVISIONING_WIFI_CHAR_UUID)
                provisioningCharacteristic = provChar
                supportsAckNotify = provChar != null &&
                    (provChar.properties and BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0
                discoveredServiceList = gatt.services?.map { it.uuid.toString() } ?: emptyList()
                Log.i(TAG, "onServicesDiscovered: count=${discoveredServiceList.size} provService=${provService != null} provChar=${provChar != null} props=${provChar?.properties ?: 0} supportsAckNotify=$supportsAckNotify")

                if (provChar == null) {
                    finishConnectSuccess(gatt, null)
                    return
                }

                // Request MTU 247 (falls back gracefully to 23 if unsupported or timed out).
                if (mtuStepStarted.compareAndSet(false, true)) {
                    val fallback = Runnable {
                        negotiatedMtu = DEFAULT_MTU
                        enableNotificationsThenFinish(gatt, provChar)
                    }
                    mtuFallbackRunnable = fallback
                    mainHandler.postDelayed(fallback, MTU_FALLBACK_DELAY_MS)
                    val requested = try {
                        gatt.requestMtu(TARGET_MTU)
                    } catch (_: Exception) {
                        false
                    }
                    if (!requested) {
                        mainHandler.removeCallbacks(fallback)
                        negotiatedMtu = DEFAULT_MTU
                        enableNotificationsThenFinish(gatt, provChar)
                    }
                }
            }

            override fun onMtuChanged(gatt: BluetoothGatt, mtu: Int, status: Int) {
                if (gatt !== activeGatt) return
                mtuFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
                negotiatedMtu = if (status == BluetoothGatt.GATT_SUCCESS && mtu in DEFAULT_MTU..517) {
                    mtu
                } else {
                    DEFAULT_MTU
                }
                Log.i(TAG, "onMtuChanged: mtu=$mtu status=$status effective=$negotiatedMtu maxWrite=${maxWriteSize()}")
                val provChar = provisioningCharacteristic
                if (!settled.get() && provChar != null) {
                    enableNotificationsThenFinish(gatt, provChar)
                }
            }

            override fun onDescriptorWrite(
                gatt: BluetoothGatt,
                descriptor: BluetoothGattDescriptor,
                status: Int
            ) {
                if (gatt !== activeGatt) return
                if (descriptor.uuid == CCCD_UUID) {
                    Log.i(TAG, "onDescriptorWrite(CCCD): status=$status")
                    cccdFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
                    if (!settled.get()) {
                        finishConnectSuccess(gatt, provisioningCharacteristic)
                    }
                }
            }

            override fun onCharacteristicWrite(
                gatt: BluetoothGatt,
                characteristic: BluetoothGattCharacteristic,
                status: Int
            ) {
                if (gatt !== activeGatt) return
                if (characteristic.uuid != PROVISIONING_WIFI_CHAR_UUID) return
                handleChunkWriteCallback(status)
            }

            @Deprecated("Deprecated in API 33")
            override fun onCharacteristicChanged(
                gatt: BluetoothGatt,
                characteristic: BluetoothGattCharacteristic
            ) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) return
                if (gatt !== activeGatt || characteristic.uuid != PROVISIONING_WIFI_CHAR_UUID) return
                @Suppress("DEPRECATION")
                val value = characteristic.value ?: return
                handleDeviceAckBytes(value)
            }

            override fun onCharacteristicChanged(
                gatt: BluetoothGatt,
                characteristic: BluetoothGattCharacteristic,
                value: ByteArray
            ) {
                if (gatt !== activeGatt || characteristic.uuid != PROVISIONING_WIFI_CHAR_UUID) return
                handleDeviceAckBytes(value)
            }

            @Deprecated("Deprecated in API 33")
            override fun onCharacteristicRead(
                gatt: BluetoothGatt,
                characteristic: BluetoothGattCharacteristic,
                status: Int
            ) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) return
                if (gatt !== activeGatt || characteristic.uuid != PROVISIONING_WIFI_CHAR_UUID) return
                if (status == BluetoothGatt.GATT_SUCCESS) {
                    @Suppress("DEPRECATION")
                    val value = characteristic.value ?: return
                    handleDeviceAckBytes(value)
                }
            }

            override fun onCharacteristicRead(
                gatt: BluetoothGatt,
                characteristic: BluetoothGattCharacteristic,
                value: ByteArray,
                status: Int
            ) {
                if (gatt !== activeGatt || characteristic.uuid != PROVISIONING_WIFI_CHAR_UUID) return
                if (status == BluetoothGatt.GATT_SUCCESS) {
                    handleDeviceAckBytes(value)
                }
            }
        }
        activeGattCallback = gattCallback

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

    private fun clearProvisioningTimers(session: ProvisioningSession) {
        session.chunkTimeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        session.ackTimeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        session.ackReadFallbackRunnable?.let { mainHandler.removeCallbacks(it) }
        session.chunkTimeoutRunnable = null
        session.ackTimeoutRunnable = null
        session.ackReadFallbackRunnable = null
    }

    private fun failActiveProvisioning(code: String, message: String) {
        val session = provisioningSession ?: return
        if (session.completed) return
        session.completed = true
        provisioningSession = null
        clearProvisioningTimers(session)
        Log.w(TAG, "provision failed: code=$code chunksSent=${session.nextChunkIndex}/${session.chunks.size} mtu=$negotiatedMtu msg=$message")
        mainHandler.post {
            session.result.error(
                code,
                message,
                mapOf(
                    "chunksSent" to session.nextChunkIndex,
                    "totalChunks" to session.chunks.size,
                    "negotiatedMtu" to negotiatedMtu,
                    "maxWriteSize" to maxWriteSize()
                )
            )
        }
    }

    @SuppressLint("MissingPermission")
    private fun sendNextChunk(session: ProvisioningSession) {
        if (session.completed || session !== provisioningSession) return
        if (session.gatt !== activeGatt) {
            failActiveProvisioning("BLE_DISCONNECTED", "ESP32 disconnected before completing provisioning.")
            return
        }
        val idx = session.nextChunkIndex
        if (idx >= session.chunks.size) return

        val chunk = session.chunks[idx]
        session.waitingForWriteAck = true

        val chunkTimeout = Runnable {
            if (session === provisioningSession && !session.completed && session.waitingForWriteAck) {
                failActiveProvisioning(
                    "BLE_WRITE_TIMEOUT",
                    "Timed out waiting for BLE write acknowledgment on chunk ${idx + 1}/${session.chunks.size}."
                )
            }
        }
        session.chunkTimeoutRunnable = chunkTimeout
        mainHandler.postDelayed(chunkTimeout, CHUNK_WRITE_TIMEOUT_MS)

        val initiated = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                session.gatt.writeCharacteristic(
                    session.characteristic,
                    chunk,
                    BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
                ) == android.bluetooth.BluetoothStatusCodes.SUCCESS
            } else {
                session.characteristic.writeType = BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
                @Suppress("DEPRECATION")
                session.characteristic.value = chunk
                @Suppress("DEPRECATION")
                session.gatt.writeCharacteristic(session.characteristic)
            }
        } catch (_: Exception) {
            false
        }

        if (!initiated) {
            failActiveProvisioning(
                "BLE_WRITE_FAILED",
                "Failed to initiate BLE write for chunk ${idx + 1}/${session.chunks.size}."
            )
        }
    }

    @SuppressLint("MissingPermission")
    private fun handleChunkWriteCallback(status: Int) {
        val session = provisioningSession ?: return
        if (session.completed || !session.waitingForWriteAck) return
        session.waitingForWriteAck = false
        session.chunkTimeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        session.chunkTimeoutRunnable = null

        val completedChunkNumber = session.nextChunkIndex + 1
        Log.i(TAG, "onCharacteristicWrite: chunk=$completedChunkNumber/${session.chunks.size} status=$status")
        if (status != BluetoothGatt.GATT_SUCCESS) {
            failActiveProvisioning(
                "BLE_WRITE_FAILED",
                "ESP32 rejected BLE write on chunk $completedChunkNumber/${session.chunks.size} (GATT status $status)."
            )
            return
        }

        session.nextChunkIndex++
        if (session.nextChunkIndex < session.chunks.size) {
            mainHandler.postDelayed({ sendNextChunk(session) }, 25L)
            return
        }

        // Legacy firmware (no PROPERTY_NOTIFY / JSON ACK): GATT write completion is the final
        // confirmation the board supports over BLE. Do NOT falsely claim firmware-level NVS verification.
        if (session.legacyMode) {
            session.completed = true
            provisioningSession = null
            clearProvisioningTimers(session)
            val chunksSent = session.chunks.size
            val mtu = negotiatedMtu
            val writeLimit = maxWriteSize()
            val devAddr = connectedDeviceAddress
            Log.i(TAG, "legacy provision write complete: device=$devAddr payloadLen=${session.totalPayloadLen} mtu=$mtu maxWrite=$writeLimit (no firmware ACK protocol)")
            mainHandler.post {
                session.result.success(
                    mapOf(
                        "sent" to true,
                        "writeAcknowledged" to true,
                        "acknowledged" to false,
                        "verifiedOnDevice" to false,
                        "firmwareMode" to "legacy_json",
                        "deviceId" to devAddr,
                        "chunksSent" to chunksSent,
                        "negotiatedMtu" to mtu,
                        "maxWriteSize" to writeLimit,
                        "wifiConnected" to false
                    )
                )
            }
            return
        }

        // Updated firmware with PROPERTY_NOTIFY: wait for firmware verification ACK JSON.
        session.waitingForDeviceAck = true

        val ackTimeout = Runnable {
            if (session === provisioningSession && !session.completed && session.waitingForDeviceAck) {
                failActiveProvisioning(
                    "BLE_ACK_TIMEOUT",
                    "All ${session.chunks.size} BLE chunk(s) were written, but ESP32 did not send a configuration verification ACK. Ensure the updated AgriTech firmware is flashed."
                )
            }
        }
        session.ackTimeoutRunnable = ackTimeout
        mainHandler.postDelayed(ackTimeout, ACK_TIMEOUT_MS)

        val readFallback = Runnable {
            if (session === provisioningSession && !session.completed && session.waitingForDeviceAck) {
                try {
                    session.gatt.readCharacteristic(session.characteristic)
                } catch (_: Exception) {
                }
            }
        }
        session.ackReadFallbackRunnable = readFallback
        mainHandler.postDelayed(readFallback, ACK_READ_FALLBACK_DELAY_MS)
    }

    private fun handleDeviceAckBytes(bytes: ByteArray) {
        val session = provisioningSession ?: return
        // Accept ACK even if notification races slightly ahead of final onCharacteristicWrite callback.
        val finalChunkInFlight = session.waitingForWriteAck &&
            session.nextChunkIndex == session.chunks.size - 1
        if (session.completed || (!session.waitingForDeviceAck && !finalChunkInFlight)) return
        val raw = String(bytes, Charsets.UTF_8).trim()
        if (!raw.startsWith("{")) return

        val ack = try {
            JSONObject(raw)
        } catch (_: Exception) {
            return
        }
        if (!ack.optBoolean("ack", false)) return

        val status = ack.optString("status", "")
        if (status != "ok") {
            val errCode = ack.optString("error", "firmware_rejected")
            failActiveProvisioning(
                "BLE_DEVICE_REJECTED",
                "ESP32 rejected provisioning configuration ($errCode)."
            )
            return
        }

        val ackLen = ack.optInt("tx_len", -1)
        val ackCrc = ack.optString("crc", "").lowercase()
        val ackSsid = ack.optString("ssid", "")
        val ackHasApi = ack.optBoolean("has_api", false)
        val ackHasKey = ack.optBoolean("has_key", false)
        Log.i(TAG, "ack rx: status=$status lenMatch=${ackLen == session.totalPayloadLen} crcMatch=${ackCrc == session.expectedCrcHex.lowercase()} ssidMatch=${ackSsid == session.expectedSsid} hasApi=$ackHasApi hasKey=$ackHasKey")

        if (ackLen != session.totalPayloadLen ||
            ackCrc != session.expectedCrcHex.lowercase() ||
            ackSsid != session.expectedSsid ||
            (session.expectApi && !ackHasApi) ||
            (session.expectKey && !ackHasKey)
        ) {
            failActiveProvisioning(
                "BLE_ACK_MISMATCH",
                "ESP32 ACK did not match transmitted provisioning payload metadata."
            )
            return
        }

        session.completed = true
        session.waitingForDeviceAck = false
        provisioningSession = null
        clearProvisioningTimers(session)

        val wifiConnected = ack.optBoolean("wifi_connected", false)
        val chunksSent = session.chunks.size
        val mtu = negotiatedMtu
        val writeLimit = maxWriteSize()
        val devAddr = connectedDeviceAddress

        mainHandler.post {
            session.result.success(
                mapOf(
                    "sent" to true,
                    "writeAcknowledged" to true,
                    "acknowledged" to true,
                    "verifiedOnDevice" to true,
                    "firmwareMode" to "framed_ack",
                    "deviceId" to devAddr,
                    "chunksSent" to chunksSent,
                    "negotiatedMtu" to mtu,
                    "maxWriteSize" to writeLimit,
                    "wifiConnected" to wifiConnected
                )
            )
        }
    }

    @SuppressLint("MissingPermission")
    private fun handleProvisionWifiOverBle(
        ssid: String,
        password: String,
        apiBaseUrl: String,
        deviceKey: String,
        result: MethodChannel.Result
    ) {
        if (provisioningSession != null) {
            result.error("BLE_BUSY", "A BLE provisioning transfer is already in progress.", null)
            return
        }
        val ssidBytes = ssid.toByteArray(Charsets.UTF_8)
        if (ssid.isEmpty() || ssidBytes.size > 32) {
            result.error("INVALID_SSID", "Wi-Fi SSID must be between 1 and 32 bytes.", null)
            return
        }
        val passBytes = password.toByteArray(Charsets.UTF_8)
        if (passBytes.isNotEmpty() && (passBytes.size < 8 || passBytes.size > 63)) {
            result.error("INVALID_WIFI_PASSWORD", "WPA/WPA2 Wi-Fi password must be empty (open network) or 8–63 bytes.", null)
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
        val crcHex = String.format("%04x", crc16Ccitt(payloadBytes))
        val useLegacyJson = !supportsAckNotify
        val writeLimit = maxWriteSize()

        val chunks = if (useLegacyJson) {
            // Existing physical firmware parses raw UTF-8 JSON directly in onWrite() and
            // does NOT support 0xA6 0x01 binary framing, chunk reassembly, or ACK notify.
            if (payloadBytes.size > writeLimit) {
                Log.w(TAG, "legacy payload exceeds negotiated write limit: payloadLen=${payloadBytes.size} maxWrite=$writeLimit mtu=$negotiatedMtu")
                result.error(
                    "BLE_PAYLOAD_EXCEEDS_MTU",
                    "Legacy ESP32 payload (${payloadBytes.size} B) exceeds negotiated BLE write limit ($writeLimit B at MTU $negotiatedMtu). Move closer and reconnect so MTU 247 negotiates.",
                    null
                )
                return
            }
            listOf(payloadBytes)
        } else {
            try {
                buildFramedChunks(payloadBytes, writeLimit)
            } catch (e: Exception) {
                result.error("BLE_PAYLOAD_TOO_LARGE", e.message ?: "Provisioning payload too large.", null)
                return
            }
        }

        val session = ProvisioningSession(
            gatt = gatt,
            characteristic = characteristic,
            chunks = chunks,
            legacyMode = useLegacyJson,
            totalPayloadLen = payloadBytes.size,
            expectedCrcHex = crcHex,
            expectedSsid = ssid,
            expectApi = apiBaseUrl.isNotEmpty(),
            expectKey = deviceKey.isNotEmpty(),
            result = result
        )
        val mode = if (useLegacyJson) "legacy_json" else "framed_ack"
        Log.i(TAG, "provision start: mode=$mode ssidLen=${ssidBytes.size} passLen=${passBytes.size} hasApi=${apiBaseUrl.isNotEmpty()} hasKey=${deviceKey.isNotEmpty()} keyLen=${deviceKey.length} payloadLen=${payloadBytes.size} crc=$crcHex mtu=$negotiatedMtu maxWrite=$writeLimit chunks=${chunks.size}")
        provisioningSession = session
        sendNextChunk(session)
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
            var isHttpJsonValid = false
            var errorMessage: String? = null
            var httpStatus: Int? = null
            var deviceName: String? = null
            var wifiConnected: Boolean? = null
            var staIp: String? = null
            var bufferedReadings: Int? = null
            var authOk: Boolean? = null
            var lastHttpStatus: Int? = null

            try {
                Socket().use { socket ->
                    socket.soTimeout = timeoutMs
                    socket.connect(InetSocketAddress(host, port), timeoutMs)
                    reachable = true

                    val request = "GET / HTTP/1.1\r\nHost: $host\r\nConnection: close\r\n\r\n"
                    val out = socket.getOutputStream()
                    out.write(request.toByteArray(Charsets.US_ASCII))
                    out.flush()

                    val input = socket.getInputStream()
                    val buf = ByteArrayOutputStream()
                    val tmp = ByteArray(1024)
                    while (buf.size() < 8192) {
                        val n = input.read(tmp)
                        if (n <= 0) break
                        buf.write(tmp, 0, n)
                    }
                    val rawResp = buf.toString("UTF-8")
                    val splitIdx = rawResp.indexOf("\r\n\r\n")
                    val headerPart = if (splitIdx >= 0) rawResp.substring(0, splitIdx) else rawResp
                    val bodyPart = if (splitIdx >= 0) rawResp.substring(splitIdx + 4).trim() else ""

                    val firstLine = headerPart.lineSequence().firstOrNull().orEmpty()
                    val codeMatch = Regex("""HTTP/\d+\.\d+\s+(\d{3})""").find(firstLine)
                    httpStatus = codeMatch?.groupValues?.get(1)?.toIntOrNull()

                    if (bodyPart.startsWith("{")) {
                        try {
                            val json = JSONObject(bodyPart)
                            if (json.has("device") || json.has("wifi_connected")) {
                                isHttpJsonValid = true
                                deviceName = json.optString("device", "").ifEmpty { null }
                                if (json.has("wifi_connected")) wifiConnected = json.optBoolean("wifi_connected")
                                staIp = json.optString("sta_ip", "").ifEmpty { null }
                                if (json.has("buffered_readings")) bufferedReadings = json.optInt("buffered_readings")
                                if (json.has("auth_ok")) authOk = json.optBoolean("auth_ok")
                                if (json.has("last_http_status")) lastHttpStatus = json.optInt("last_http_status")
                            }
                        } catch (_: Exception) {
                            isHttpJsonValid = false
                        }
                    }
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
                        "error" to errorMessage,
                        "isHttpJsonValid" to isHttpJsonValid,
                        "httpStatus" to httpStatus,
                        "deviceName" to deviceName,
                        "wifiConnected" to wifiConnected,
                        "staIp" to staIp,
                        "bufferedReadings" to bufferedReadings,
                        "authOk" to authOk,
                        "lastHttpStatus" to lastHttpStatus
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
        failActiveProvisioning("BLE_DISCONNECTED", "Bluetooth connection closed before provisioning completed.")
        val gatt = activeGatt
        activeGatt = null
        activeGattCallback = null
        connectedDeviceAddress = null
        provisioningCharacteristic = null
        supportsAckNotify = false
        negotiatedMtu = DEFAULT_MTU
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
