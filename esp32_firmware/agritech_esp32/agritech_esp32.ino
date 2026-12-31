#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <Preferences.h>
#include <LittleFS.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <ArduinoJson.h>
#include <DHT.h>
#include "certs.h"

// =============================================================================
// AgriTech ESP32 Firmware
// - DHT22 air temp/humidity on GPIO 21
// - Analog soil moisture (YL-69 / capacitive) on GPIO 34 (12-bit ADC: 0..4095)
// - Framed/chunked BLE provisioning with CRC16-CCITT + NVS read-back verify + ACK notify
// - Non-blocking WIFI_AP_STA state machine with disconnect reason diagnostics
// - Authenticated Laravel HTTPS (Root CA verified TLS) telemetry + LittleFS offline queue -> /batch
// =============================================================================

// Hardware Pins
#define DHTPIN 21
#define DHTTYPE DHT22
#define SOIL_PIN 34

// BLE Name & UUIDs (must match Esp32ConnectivityChannelHandler.kt)
#define BLE_DEVICE_NAME           "AgriTech-ESP32-01"
#define PROVISIONING_SERVICE_UUID "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define PROVISIONING_CHAR_UUID    "beb5483e-36e1-4688-b7f5-ea07361b26a8"

// Binary chunk frame header (matches Esp32ConnectivityChannelHandler.kt)
static const uint8_t FRAME_MAGIC_0      = 0xA6;
static const uint8_t FRAME_MAGIC_1      = 0x01;
static const size_t  FRAME_HEADER_SIZE  = 8;
static const size_t  MAX_PROV_PAYLOAD   = 1024;

// Timing & Flash Offline Queue
static const unsigned long SAMPLE_INTERVAL_MS    = 300000;  // 5 minutes
static const unsigned long UPLOAD_INTERVAL_MS    = 1800000; // 30 minutes
static const unsigned long UPLOAD_RETRY_MS       = 30000;   // bounded offline flush retry
static const unsigned long HEARTBEAT_INTERVAL_MS = 60000;   // 60 seconds
static const unsigned long WIFI_ATTEMPT_TIMEOUT  = 15000;   // 15 seconds per attempt
static const unsigned long WIFI_RETRY_BASE_MS    = 15000;
static const unsigned long WIFI_RETRY_MAX_MS     = 60000;
static const time_t MIN_VALID_EPOCH              = 1704067200; // 2024-01-01T00:00:00Z
static const char* OFFLINE_QUEUE_PATH            = "/offline_queue.jsonl";
static const char* OFFLINE_QUEUE_TMP_PATH        = "/offline_queue.tmp";
static const int MAX_BUFFERED_READINGS           = 200;
static const int BATCH_FLUSH_CHUNK_SIZE          = 25;
static const int MAX_CONFIG_RULES                = 12;

struct RemoteRule {
    String metricType;
    String conditionType;
    float minThreshold;
    float maxThreshold;
};

// SoftAP fallback so the app Wi-Fi tab can probe 192.168.4.1:80 when phone joins SoftAP
static const char* SOFTAP_SSID = "AgriTech-ESP32-Setup";
WiFiServer localProbeServer(80);

DHT dht(DHTPIN, DHTTYPE);
Preferences prefs;
BLECharacteristic* gProvChar = nullptr;

// Persisted configuration (NEVER log wifiPass or deviceKey)
String wifiSsid   = "";
String wifiPass   = "";
String apiBaseUrl = "https://agritech-production-0e5a1363.up.railway.app/api/v1";
String deviceKey  = "";
String dhtSerial  = "";
String soilSerial = "";

// Runtime flags (volatile where touched by BLE/Wi-Fi callbacks)
volatile bool configUpdated     = false;
volatile bool wifiJustConnected = false;
volatile bool wifiDisconnectedEvent = false;
volatile uint8_t lastDisconnectReason = 0;
volatile bool bleConnected      = false;

bool wifiAttemptInProgress = false;
unsigned long wifiAttemptStartMs = 0;
unsigned long wifiBackoffMs      = WIFI_RETRY_BASE_MS;
unsigned long lastWifiTryMs      = 0;

unsigned long lastSampleMs    = 0;
unsigned long lastUploadMs    = 0;
unsigned long lastUploadTryMs = 0;
unsigned long lastHeartbeatMs = 0;
unsigned long bootCount       = 0;
unsigned long eventSeq        = 0;
RemoteRule activeRules[MAX_CONFIG_RULES];
int activeRuleCount           = 0;
bool ntpConfigured            = false;
bool fsReady                  = false;
int  cachedQueueCount         = 0;

// Backend verification telemetry (exposed safely via local HTTP probe; no secrets)
int  lastHttpStatus  = 0;
bool lastHeartbeatOk = false;
bool lastConfigSyncOk = false;
bool authOk          = false;
bool wifiScanLogged  = false;

// Deferred BLE ACK notification (avoids racing inside onWrite callback)
volatile bool pendingProvAck = false;
String pendingProvAckJson    = "";

// BLE chunk reassembly state
uint8_t  rxBuffer[MAX_PROV_PAYLOAD + 1];
size_t   rxBytesReceived = 0;
size_t   rxExpectedLen   = 0;
uint8_t  rxExpectedTotal = 0;
uint8_t  rxNextSeq       = 0;
uint16_t rxExpectedCrc   = 0;
bool     rxActive        = false;

// Forward declarations
void sendHeartbeat();
void syncDeviceConfig();
void flushBuffer();
void handleLocalProbeClient();

bool isHttpsUrl(const String& url) {
    return url.startsWith("https://");
}

bool ensureNtpClockForTls(unsigned long maxWaitMs = 0) {
    if (time(nullptr) >= MIN_VALID_EPOCH) {
        return true;
    }
    if (!ntpConfigured && WiFi.status() == WL_CONNECTED) {
        configTime(0, 0, "pool.ntp.org", "time.nist.gov");
        ntpConfigured = true;
        Serial.println("[NTP] Started UTC time sync for TLS certificate verification...");
    }
    if (maxWaitMs == 0) {
        return false;
    }
    unsigned long startMs = millis();
    while (millis() - startMs < maxWaitMs) {
        if (time(nullptr) >= MIN_VALID_EPOCH) {
            Serial.printf("[NTP] Clock synced: %s\n", currentIsoTimestampOrEmpty().c_str());
            return true;
        }
        handleLocalProbeClient();
        delay(100);
    }
    return (time(nullptr) >= MIN_VALID_EPOCH);
}

bool beginApiHttp(
    HTTPClient& http,
    WiFiClientSecure& tlsClient,
    WiFiClient& plainClient,
    const String& url,
    uint16_t timeoutMs
) {
    if (isHttpsUrl(url)) {
        if (!ensureNtpClockForTls(0)) {
            Serial.println("[TLS] System clock not synced via NTP yet; deferring HTTPS request.");
            return false;
        }
        tlsClient.setCACert(AGRITECH_ROOT_CA_PEM);
        tlsClient.setHandshakeTimeout(10);
        if (!http.begin(tlsClient, url)) {
            Serial.println("[TLS] HTTPClient::begin() failed for HTTPS endpoint.");
            return false;
        }
        http.setConnectTimeout(8000);
        http.setTimeout(timeoutMs);
        return true;
    }
    if (!http.begin(plainClient, url)) {
        Serial.println("[HTTP] HTTPClient::begin() failed for HTTP endpoint.");
        return false;
    }
    http.setConnectTimeout(4000);
    http.setTimeout(timeoutMs);
    return true;
}

void logTlsErrorIfAny(const char* tag, WiFiClientSecure& tlsClient, bool isHttps, int code) {
    if (!isHttps || code > 0) return;
    char errBuf[128];
    int tlsErr = tlsClient.lastError(errBuf, sizeof(errBuf));
    if (tlsErr != 0) {
        Serial.printf("[%s] TLS error %d: %s\n", tag, tlsErr, errBuf);
    }
}

uint16_t computeCrc16Ccitt(const uint8_t* data, size_t len) {
    uint16_t crc = 0xFFFF;
    for (size_t i = 0; i < len; i++) {
        crc ^= (uint16_t)data[i] << 8;
        for (int b = 0; b < 8; b++) {
            if (crc & 0x8000) {
                crc = (uint16_t)((crc << 1) ^ 0x1021);
            } else {
                crc = (uint16_t)(crc << 1);
            }
        }
    }
    return crc;
}

const char* wifiReasonToText(uint8_t reason) {
    switch (reason) {
        case 0:   return "NONE";
        case 2:   return "AUTH_EXPIRE";
        case 4:   return "ASSOC_EXPIRE";
        case 8:   return "ASSOC_LEAVE";
        case 15:  return "4WAY_HANDSHAKE_TIMEOUT (check Wi-Fi password/WPA mode)";
        case 16:  return "GROUP_KEY_UPDATE_TIMEOUT";
        case 200: return "BEACON_TIMEOUT";
        case 201: return "NO_AP_FOUND (SSID unreachable or not 2.4GHz)";
        case 202: return "AUTH_FAIL (incorrect credentials or rejected by AP)";
        case 203: return "ASSOC_FAIL";
        case 204: return "HANDSHAKE_TIMEOUT (check password/signal/PMF)";
        case 205: return "CONNECTION_FAIL";
        case 208: return "AP_TSF_RESET";
        default:  return "OTHER_REASON";
    }
}

void onWifiEvent(WiFiEvent_t event, WiFiEventInfo_t info) {
    if (event == ARDUINO_EVENT_WIFI_STA_GOT_IP) {
        wifiJustConnected = true;
        wifiAttemptInProgress = false;
        wifiBackoffMs = WIFI_RETRY_BASE_MS;
        lastDisconnectReason = 0;
    } else if (event == ARDUINO_EVENT_WIFI_STA_DISCONNECTED) {
        lastDisconnectReason = info.wifi_sta_disconnected.reason;
        wifiDisconnectedEvent = true;
        wifiAttemptInProgress = false;
    }
}

String makeClientEventId(const char* prefix) {
    eventSeq++;
    uint64_t chip = ESP.getEfuseMac();
    uint32_t rnd = esp_random();
    char buf[64];
    snprintf(
        buf,
        sizeof(buf),
        "%s-%llx-b%lu-s%lu-%08lx",
        prefix,
        (unsigned long long)(chip & 0xFFFFFF),
        bootCount,
        eventSeq,
        (unsigned long)rnd
    );
    return String(buf);
}

String currentIsoTimestampOrEmpty() {
    time_t now = time(nullptr);
    if (now < MIN_VALID_EPOCH) {
        return "";
    }
    struct tm timeinfo;
    gmtime_r(&now, &timeinfo);
    char buf[32];
    strftime(buf, sizeof(buf), "%Y-%m-%dT%H:%M:%SZ", &timeinfo);
    return String(buf);
}

bool breachesActiveRule(const String& metricType, float value) {
    for (int i = 0; i < activeRuleCount; i++) {
        if (activeRules[i].metricType != metricType) continue;
        const String& cond = activeRules[i].conditionType;
        if (cond == "outside_range" && (value < activeRules[i].minThreshold || value > activeRules[i].maxThreshold)) return true;
        if (cond == "below_min" && value < activeRules[i].minThreshold) return true;
        if (cond == "above_max" && value > activeRules[i].maxThreshold) return true;
        if (cond == "within_range" && value >= activeRules[i].minThreshold && value <= activeRules[i].maxThreshold) return true;
    }
    return false;
}

int countQueuedReadings() {
    if (!fsReady || !LittleFS.exists(OFFLINE_QUEUE_PATH)) return 0;
    File f = LittleFS.open(OFFLINE_QUEUE_PATH, FILE_READ);
    if (!f) return 0;
    int count = 0;
    while (f.available()) {
        String line = f.readStringUntil('\n');
        line.trim();
        if (!line.isEmpty()) count++;
    }
    f.close();
    return count;
}

void pushBufferJson(const String& jsonLine) {
    if (!fsReady) {
        Serial.println("[FS] LittleFS not mounted; cannot persist offline reading.");
        return;
    }

    int existing = countQueuedReadings();
    if (existing >= MAX_BUFFERED_READINGS) {
        File src = LittleFS.open(OFFLINE_QUEUE_PATH, FILE_READ);
        File dst = LittleFS.open(OFFLINE_QUEUE_TMP_PATH, FILE_WRITE);
        if (src && dst) {
            bool skipped = false;
            while (src.available()) {
                String line = src.readStringUntil('\n');
                line.trim();
                if (line.isEmpty()) continue;
                if (!skipped) {
                    skipped = true;
                    continue;
                }
                dst.println(line);
            }
            src.close();
            dst.close();
            LittleFS.remove(OFFLINE_QUEUE_PATH);
            LittleFS.rename(OFFLINE_QUEUE_TMP_PATH, OFFLINE_QUEUE_PATH);
            existing--;
        } else {
            if (src) src.close();
            if (dst) dst.close();
        }
    }

    File f = LittleFS.open(OFFLINE_QUEUE_PATH, FILE_APPEND);
    if (!f) {
        Serial.println("[FS] Failed to open offline queue for append.");
        return;
    }
    f.println(jsonLine);
    f.close();
    cachedQueueCount = existing + 1;
    Serial.printf("[FS] Saved offline reading to flash (%d/%d)\n", cachedQueueCount, MAX_BUFFERED_READINGS);
}

void loadConfig() {
    prefs.begin("agritech", false);
    bootCount = prefs.getULong("boot_cnt", 0) + 1;
    prefs.putULong("boot_cnt", bootCount);
    wifiSsid   = prefs.getString("ssid", "");
    wifiPass   = prefs.getString("pass", "");
    apiBaseUrl = prefs.getString("api_url", apiBaseUrl);
    deviceKey  = prefs.getString("dev_key", "");
    dhtSerial  = prefs.getString("dht_sn", "");
    soilSerial = prefs.getString("soil_sn", "");
    prefs.end();

    Serial.println("[NVS] Loaded config:");
    Serial.printf("  SSID       : %s (len=%u)\n", wifiSsid.isEmpty() ? "(not set)" : wifiSsid.c_str(), (unsigned)wifiSsid.length());
    Serial.printf("  Pass       : %s (len=%u)\n", wifiPass.isEmpty() ? "(open/empty)" : "(configured)", (unsigned)wifiPass.length());
    Serial.printf("  API        : %s\n", apiBaseUrl.c_str());
    Serial.printf("  Key        : %s\n", deviceKey.isEmpty() ? "(not set)" : "(configured)");
    Serial.printf("  DHT22 SN   : %s\n", dhtSerial.isEmpty() ? "(pending server sync)" : dhtSerial.c_str());
    Serial.printf("  YL-69 SN   : %s\n", soilSerial.isEmpty() ? "(pending server sync)" : soilSerial.c_str());
}

bool saveConfigAndVerify() {
    prefs.begin("agritech", false);
    prefs.putString("ssid", wifiSsid);
    prefs.putString("pass", wifiPass);
    prefs.putString("api_url", apiBaseUrl);
    prefs.putString("dev_key", deviceKey);
    prefs.putString("dht_sn", dhtSerial);
    prefs.putString("soil_sn", soilSerial);
    prefs.end();

    // Read-back verification (never logs secrets)
    prefs.begin("agritech", true);
    bool ok = (prefs.getString("ssid", "") == wifiSsid)
        && (prefs.getString("pass", "") == wifiPass)
        && (prefs.getString("api_url", "") == apiBaseUrl)
        && (prefs.getString("dev_key", "") == deviceKey)
        && (prefs.getString("dht_sn", "") == dhtSerial)
        && (prefs.getString("soil_sn", "") == soilSerial);
    prefs.end();

    Serial.printf("[NVS] Configuration saved (verify=%s).\n", ok ? "OK" : "FAILED");
    return ok;
}

void resetRxBuffer() {
    rxBytesReceived = 0;
    rxExpectedLen   = 0;
    rxExpectedTotal = 0;
    rxNextSeq       = 0;
    rxExpectedCrc   = 0;
    rxActive        = false;
}

void queueProvAck(BLECharacteristic* pChar, const String& out) {
    // Store value immediately so read fallback always sees latest status,
    // and dispatch notify() cleanly from loop() after onWrite returns.
    pChar->setValue(out.c_str());
    pendingProvAckJson = out;
    pendingProvAck = true;
}

void sendProvAckError(BLECharacteristic* pChar, const char* errCode) {
    JsonDocument doc;
    doc["ack"] = true;
    doc["status"] = "error";
    doc["error"] = errCode;
    String out;
    serializeJson(doc, out);
    queueProvAck(pChar, out);
    Serial.printf("[BLE] Provisioning rejected: %s\n", errCode);
}

void sendProvAckOk(BLECharacteristic* pChar, size_t txLen, uint16_t crc, const String& ssid, bool hasApi, bool hasKey) {
    char crcBuf[8];
    snprintf(crcBuf, sizeof(crcBuf), "%04x", crc);

    JsonDocument doc;
    doc["ack"] = true;
    doc["status"] = "ok";
    doc["tx_len"] = (unsigned)txLen;
    doc["crc"] = crcBuf;
    doc["ssid"] = ssid;
    doc["has_pass"] = !wifiPass.isEmpty();
    doc["has_api"] = hasApi;
    doc["has_key"] = hasKey;
    doc["wifi_connected"] = (WiFi.status() == WL_CONNECTED);

    String out;
    serializeJson(doc, out);
    queueProvAck(pChar, out);
    Serial.printf("[BLE] Provisioning ACK queued (len=%u, crc=%s, ssid=%s, has_key=%s)\n",
        (unsigned)txLen, crcBuf, ssid.c_str(), hasKey ? "true" : "false");
}

void processCompleteProvisionJson(BLECharacteristic* pChar, const uint8_t* bytes, size_t len, uint16_t crc) {
    JsonDocument doc;
    DeserializationError err = deserializeJson(doc, bytes, len);
    if (err) {
        sendProvAckError(pChar, "invalid_json");
        return;
    }

    if (!doc["ssid"].is<const char*>()) {
        sendProvAckError(pChar, "missing_ssid");
        return;
    }
    String nextSsid = String(doc["ssid"].as<const char*>());
    nextSsid.trim();
    if (nextSsid.isEmpty() || nextSsid.length() > 32) {
        sendProvAckError(pChar, "invalid_ssid_length");
        return;
    }

    String nextPass = wifiPass;
    if (doc["password"].is<const char*>()) {
        nextPass = String(doc["password"].as<const char*>());
    }
    if (!nextPass.isEmpty() && (nextPass.length() < 8 || nextPass.length() > 63)) {
        sendProvAckError(pChar, "invalid_password_length");
        return;
    }

    bool hasApi = false;
    String nextApi = apiBaseUrl;
    if (doc["api_base_url"].is<const char*>()) {
        String url = String(doc["api_base_url"].as<const char*>());
        url.trim();
        if (!url.isEmpty()) {
            if (!url.startsWith("http://") && !url.startsWith("https://")) {
                sendProvAckError(pChar, "invalid_api_url");
                return;
            }
            while (url.endsWith("/")) url.remove(url.length() - 1);
            if (!url.endsWith("/api/v1")) url += "/api/v1";
            nextApi = url;
            hasApi = true;
        }
    }

    bool hasKey = false;
    String nextKey = deviceKey;
    if (doc["device_key"].is<const char*>()) {
        String key = String(doc["device_key"].as<const char*>());
        key.trim();
        if (!key.isEmpty()) {
            nextKey = key;
            hasKey = true;
        }
    }

    bool authChanged = (nextKey != deviceKey) || (nextApi != apiBaseUrl);

    wifiSsid   = nextSsid;
    wifiPass   = nextPass;
    apiBaseUrl = nextApi;
    deviceKey  = nextKey;
    // Preserve dhtSerial and soilSerial across provisioning/key updates;
    // syncDeviceConfig() refreshes them authoritatively once Wi-Fi + Laravel succeed.

    if (!saveConfigAndVerify()) {
        sendProvAckError(pChar, "nvs_verify_failed");
        return;
    }

    if (authChanged) {
        authOk = false;
        lastHeartbeatOk = false;
        lastConfigSyncOk = false;
    }
    wifiScanLogged = false;
    wifiBackoffMs = WIFI_RETRY_BASE_MS;
    configUpdated = true;
    Serial.printf("[BLE] Config validated & saved: ssidLen=%u passLen=%u apiValid=%s hasKey=%s keyLen=%u\n",
        (unsigned)nextSsid.length(),
        (unsigned)nextPass.length(),
        hasApi ? "true" : "false",
        hasKey ? "true" : "false",
        (unsigned)nextKey.length());
    sendProvAckOk(pChar, len, crc, nextSsid, hasApi, hasKey);
}

class ProvisionCallbacks : public BLECharacteristicCallbacks {
    void onWrite(BLECharacteristic* pChar) override {
        const uint8_t* data = pChar->getData();
        size_t len = pChar->getLength();
        if (data == nullptr || len == 0) return;

        // Primary path: binary-framed chunked protocol (0xA6 0x01 + seq + total + totalLen + crc16)
        if (len >= FRAME_HEADER_SIZE && data[0] == FRAME_MAGIC_0 && data[1] == FRAME_MAGIC_1) {
            uint8_t seq = data[2];
            uint8_t total = data[3];
            uint16_t totalLen = ((uint16_t)data[4] << 8) | data[5];
            uint16_t crc = ((uint16_t)data[6] << 8) | data[7];
            const uint8_t* slice = data + FRAME_HEADER_SIZE;
            size_t sliceLen = len - FRAME_HEADER_SIZE;

            if (total == 0 || seq >= total || totalLen == 0 || totalLen > MAX_PROV_PAYLOAD) {
                resetRxBuffer();
                sendProvAckError(pChar, "invalid_frame_header");
                return;
            }

            if (seq == 0) {
                resetRxBuffer();
                rxActive = true;
                rxExpectedTotal = total;
                rxExpectedLen = totalLen;
                rxExpectedCrc = crc;
                rxNextSeq = 0;
            } else if (!rxActive || seq != rxNextSeq || total != rxExpectedTotal || totalLen != rxExpectedLen || crc != rxExpectedCrc) {
                resetRxBuffer();
                sendProvAckError(pChar, "chunk_sequence_mismatch");
                return;
            }

            if (rxBytesReceived + sliceLen > rxExpectedLen) {
                resetRxBuffer();
                sendProvAckError(pChar, "payload_overflow");
                return;
            }

            memcpy(rxBuffer + rxBytesReceived, slice, sliceLen);
            rxBytesReceived += sliceLen;
            rxNextSeq++;
            Serial.printf("[BLE] Chunk rx seq=%u/%u sliceLen=%u totalRx=%u/%u\n",
                (unsigned)(seq + 1), (unsigned)total, (unsigned)sliceLen,
                (unsigned)rxBytesReceived, (unsigned)rxExpectedLen);

            if (rxNextSeq == rxExpectedTotal) {
                size_t finalLen = rxBytesReceived;
                uint16_t expectedCrc = rxExpectedCrc;
                rxBuffer[finalLen] = '\0';
                resetRxBuffer();

                if (finalLen != totalLen) {
                    Serial.printf("[BLE] Reassembly length FAIL: got=%u expected=%u\n",
                        (unsigned)finalLen, (unsigned)totalLen);
                    sendProvAckError(pChar, "payload_length_mismatch");
                    return;
                }
                uint16_t actualCrc = computeCrc16Ccitt(rxBuffer, finalLen);
                if (actualCrc != expectedCrc) {
                    Serial.printf("[BLE] CRC16 verify FAIL: got=%04x expected=%04x\n", actualCrc, expectedCrc);
                    sendProvAckError(pChar, "crc_mismatch");
                    return;
                }
                Serial.printf("[BLE] CRC16 verify OK (%04x), len=%u\n", actualCrc, (unsigned)finalLen);
                processCompleteProvisionJson(pChar, rxBuffer, finalLen, actualCrc);
            }
            return;
        }

        // Legacy fallback only if an unframed complete JSON object arrives directly
        if (data[0] == '{' && len <= MAX_PROV_PAYLOAD) {
            uint16_t crc = computeCrc16Ccitt(data, len);
            processCompleteProvisionJson(pChar, data, len, crc);
            return;
        }

        resetRxBuffer();
        sendProvAckError(pChar, "unframed_or_truncated_payload");
    }
};

class ServerCallbacks : public BLEServerCallbacks {
    void onConnect(BLEServer*) override {
        bleConnected = true;
        resetRxBuffer();
        Serial.println("[BLE] Phone connected.");
    }
    void onDisconnect(BLEServer*) override {
        bleConnected = false;
        resetRxBuffer();
        Serial.println("[BLE] Phone disconnected. Restarting advertising...");
        BLEDevice::startAdvertising();
    }
};

void startBleProvisioning() {
    BLEDevice::init(BLE_DEVICE_NAME);
    BLEDevice::setMTU(247);

    BLEServer* server = BLEDevice::createServer();
    server->setCallbacks(new ServerCallbacks());

    BLEService* service = server->createService(PROVISIONING_SERVICE_UUID);
    gProvChar = service->createCharacteristic(
        PROVISIONING_CHAR_UUID,
        BLECharacteristic::PROPERTY_WRITE
            | BLECharacteristic::PROPERTY_READ
            | BLECharacteristic::PROPERTY_NOTIFY
    );
    gProvChar->setCallbacks(new ProvisionCallbacks());
    gProvChar->addDescriptor(new BLE2902());
    gProvChar->setValue("ready");

    service->start();
    BLEAdvertising* adv = BLEDevice::getAdvertising();
    adv->addServiceUUID(PROVISIONING_SERVICE_UUID);
    adv->setScanResponse(true);
    adv->setMinPreferred(0x06);
    adv->setMinPreferred(0x12);
    BLEDevice::startAdvertising();
    Serial.printf("[BLE] Advertising as '%s' (MTU target 247)\n", BLE_DEVICE_NAME);
}

const char* wifiAuthModeText(wifi_auth_mode_t mode) {
    switch (mode) {
        case WIFI_AUTH_OPEN:            return "OPEN";
        case WIFI_AUTH_WEP:             return "WEP";
        case WIFI_AUTH_WPA_PSK:         return "WPA_PSK";
        case WIFI_AUTH_WPA2_PSK:        return "WPA2_PSK";
        case WIFI_AUTH_WPA_WPA2_PSK:    return "WPA_WPA2_PSK";
        case WIFI_AUTH_WPA3_PSK:        return "WPA3_PSK";
        case WIFI_AUTH_WPA2_WPA3_PSK:   return "WPA2_WPA3_PSK";
        default:                        return "OTHER";
    }
}

void logWifiDiagnosticScan() {
    if (wifiSsid.isEmpty() || rxActive) return;
    int n = WiFi.scanNetworks(false, true);
    bool found = false;
    for (int i = 0; i < n; i++) {
        if (WiFi.SSID(i) == wifiSsid) {
            Serial.printf("[WiFi] Scan: SSID '%s' VISIBLE | RSSI=%d dBm | Ch=%d | Auth=%s\n",
                wifiSsid.c_str(), WiFi.RSSI(i), WiFi.channel(i), wifiAuthModeText(WiFi.encryptionType(i)));
            found = true;
            break;
        }
    }
    if (!found) {
        Serial.printf("[WiFi] Scan: SSID '%s' NOT FOUND among %d networks (verify 2.4GHz band/range)\n",
            wifiSsid.c_str(), n);
    }
    WiFi.scanDelete();
}

void logWifiFailure(const char* prefix) {
    wl_status_t st = WiFi.status();
    uint8_t reason = lastDisconnectReason;
    Serial.printf("%s mode=%d status=%d reason=%u (%s)\n",
        prefix, (int)WiFi.getMode(), (int)st, (unsigned)reason, wifiReasonToText(reason));
}

void ensureWifiConnected() {
    unsigned long now = millis();

    if (wifiDisconnectedEvent) {
        wifiDisconnectedEvent = false;
        logWifiFailure("[WiFi] Disconnected event:");
    }

    if (wifiJustConnected) {
        wifiJustConnected = false;
        Serial.printf("[WiFi] Connected! IP: %s | GW: %s | RSSI: %d dBm | Ch: %d\n",
            WiFi.localIP().toString().c_str(),
            WiFi.gatewayIP().toString().c_str(),
            WiFi.RSSI(),
            WiFi.channel());
        if (!ntpConfigured) {
            configTime(0, 0, "pool.ntp.org", "time.nist.gov");
            ntpConfigured = true;
            Serial.println("[NTP] Started UTC time sync for TLS certificate verification...");
        }
        if (isHttpsUrl(apiBaseUrl)) {
            ensureNtpClockForTls(8000);
        }
        sendHeartbeat();
        syncDeviceConfig();
        flushBuffer();
        return;
    }

    if (wifiSsid.isEmpty()) return;
    if (!wifiPass.isEmpty() && (wifiPass.length() < 8 || wifiPass.length() > 63)) {
        if (configUpdated) {
            configUpdated = false;
            Serial.printf("[WiFi] Invalid stored password length (%u); skipping connect.\n", (unsigned)wifiPass.length());
        }
        return;
    }

    if (WiFi.status() == WL_CONNECTED && !configUpdated) return;

    if (wifiAttemptInProgress) {
        if (now - wifiAttemptStartMs >= WIFI_ATTEMPT_TIMEOUT) {
            wifiAttemptInProgress = false;
            logWifiFailure("[WiFi] Connection attempt timed out:");
            if (!wifiScanLogged) {
                wifiScanLogged = true;
                logWifiDiagnosticScan();
            }
            wifiBackoffMs = min(wifiBackoffMs * 2, WIFI_RETRY_MAX_MS);
            lastWifiTryMs = now;
        }
        return;
    }

    if (!configUpdated && lastWifiTryMs > 0 && (now - lastWifiTryMs < wifiBackoffMs)) {
        return;
    }

    configUpdated = false;
    lastWifiTryMs = now;
    wifiAttemptStartMs = now;
    wifiAttemptInProgress = true;

    Serial.printf("[WiFi] Connecting to '%s' (pass_len=%u, backoff=%lus)...\n",
        wifiSsid.c_str(),
        (unsigned)wifiPass.length(),
        wifiBackoffMs / 1000UL);
    WiFi.disconnect(false);
    WiFi.begin(wifiSsid.c_str(), wifiPass.c_str());
}

void handleLocalProbeClient() {
    WiFiClient client = localProbeServer.available();
    if (!client) return;

    // Briefly drain incoming HTTP request bytes so Android receives full response cleanly.
    unsigned long waitStart = millis();
    while (client.connected() && !client.available() && (millis() - waitStart < 150)) {
        delay(5);
    }
    while (client.available()) {
        client.read();
    }

    bool connected = (WiFi.status() == WL_CONNECTED);
    String staIp = connected ? WiFi.localIP().toString() : "";

    JsonDocument doc;
    doc["device"] = BLE_DEVICE_NAME;
    doc["wifi_connected"] = connected;
    if (!staIp.isEmpty()) doc["sta_ip"] = staIp;
    doc["wifi_status"] = (int)WiFi.status();
    doc["wifi_reason"] = (unsigned)lastDisconnectReason;
    doc["buffered_readings"] = countQueuedReadings();
    doc["dht_assigned"] = !dhtSerial.isEmpty();
    doc["soil_assigned"] = !soilSerial.isEmpty();
    doc["api_configured"] = !apiBaseUrl.isEmpty();
    doc["auth_ok"] = authOk;
    doc["last_heartbeat_ok"] = lastHeartbeatOk;
    doc["last_http_status"] = lastHttpStatus;

    String body;
    serializeJson(doc, body);

    client.println("HTTP/1.1 200 OK");
    client.println("Content-Type: application/json");
    client.println("Connection: close");
    client.print("Content-Length: ");
    client.println(body.length());
    client.println();
    client.print(body);
    client.flush();
    delay(10);
    client.stop();
}

void logHttpFailure(const char* tag, int code, const String& body) {
    String snippet = body;
    snippet.replace("\n", " ");
    snippet.replace("\r", " ");
    if (snippet.length() > 140) snippet = snippet.substring(0, 140);
    Serial.printf("[%s] HTTP %d body='%s'\n", tag, code, snippet.c_str());
}

void sendHeartbeat() {
    if (WiFi.status() != WL_CONNECTED || deviceKey.isEmpty()) return;

    String url = apiBaseUrl + "/device/heartbeat";
    bool useTls = isHttpsUrl(url);
    WiFiClientSecure tlsClient;
    WiFiClient plainClient;
    HTTPClient http;
    if (!beginApiHttp(http, tlsClient, plainClient, url, 10000)) return;
    http.addHeader("Content-Type", "application/json");
    http.addHeader("Accept", "application/json");
    http.addHeader("X-Device-Key", deviceKey);

    int code = http.POST("{}");
    String respBody = (code > 0) ? http.getString() : "";
    logTlsErrorIfAny("HTTP Heartbeat", tlsClient, useTls, code);
    http.end();

    lastHttpStatus = code;
    lastHeartbeatMs = millis();

    bool ok = false;
    if (code == 200 || code == 201) {
        JsonDocument respDoc;
        if (!deserializeJson(respDoc, respBody) && respDoc["success"].as<bool>()) {
            ok = true;
        }
    }

    lastHeartbeatOk = ok;
    if (ok) {
        authOk = true;
        Serial.printf("[HTTP] Heartbeat -> %d (OK)\n", code);
    } else {
        if (code == 401 || code == 403) authOk = false;
        logHttpFailure("HTTP Heartbeat", code, respBody);
    }
}

bool postReadingJson(const String& jsonBody) {
    if (WiFi.status() != WL_CONNECTED || deviceKey.isEmpty()) return false;

    String url = apiBaseUrl + "/device/readings";
    bool useTls = isHttpsUrl(url);
    WiFiClientSecure tlsClient;
    WiFiClient plainClient;
    HTTPClient http;
    if (!beginApiHttp(http, tlsClient, plainClient, url, 10000)) return false;
    http.addHeader("Content-Type", "application/json");
    http.addHeader("Accept", "application/json");
    http.addHeader("X-Device-Key", deviceKey);

    int code = http.POST(jsonBody);
    String respBody = (code > 0) ? http.getString() : "";
    logTlsErrorIfAny("HTTP Reading", tlsClient, useTls, code);
    http.end();

    lastHttpStatus = code;
    bool ok = false;
    if (code == 200 || code == 201) {
        JsonDocument respDoc;
        if (!deserializeJson(respDoc, respBody) && respDoc["success"].as<bool>()) {
            ok = true;
            authOk = true;
        }
    }
    if (!ok) {
        if (code == 401 || code == 403) authOk = false;
        logHttpFailure("HTTP Reading", code, respBody);
    } else {
        Serial.printf("[HTTP] POST /device/readings -> %d (OK)\n", code);
    }
    return ok;
}

void flushBuffer() {
    if (!fsReady || !LittleFS.exists(OFFLINE_QUEUE_PATH)) return;
    if (WiFi.status() != WL_CONNECTED || deviceKey.isEmpty()) return;

    lastUploadTryMs = millis();

    File src = LittleFS.open(OFFLINE_QUEUE_PATH, FILE_READ);
    if (!src) return;

    String body = "{\"readings\":[";
    int sentCount = 0;
    int totalLines = 0;
    File remainder = LittleFS.open(OFFLINE_QUEUE_TMP_PATH, FILE_WRITE);

    while (src.available()) {
        String line = src.readStringUntil('\n');
        line.trim();
        if (line.isEmpty()) continue;
        totalLines++;

        if (sentCount < BATCH_FLUSH_CHUNK_SIZE) {
            if (sentCount > 0) body += ",";
            body += line;
            sentCount++;
        } else if (remainder) {
            remainder.println(line);
        }
    }
    src.close();
    if (remainder) remainder.close();

    if (sentCount == 0) {
        LittleFS.remove(OFFLINE_QUEUE_PATH);
        LittleFS.remove(OFFLINE_QUEUE_TMP_PATH);
        return;
    }

    body += "]}";

    String url = apiBaseUrl + "/sensor-readings/batch";
    bool useTls = isHttpsUrl(url);
    WiFiClientSecure tlsClient;
    WiFiClient plainClient;
    HTTPClient http;
    if (!beginApiHttp(http, tlsClient, plainClient, url, 12000)) {
        LittleFS.remove(OFFLINE_QUEUE_TMP_PATH);
        cachedQueueCount = totalLines;
        return;
    }
    http.addHeader("Content-Type", "application/json");
    http.addHeader("Accept", "application/json");
    http.addHeader("X-Device-Key", deviceKey);

    int code = http.POST(body);
    String respBody = (code > 0) ? http.getString() : "";
    logTlsErrorIfAny("HTTP Batch", tlsClient, useTls, code);
    http.end();

    lastHttpStatus = code;

    bool confirmed = false;
    if (code == 200 || code == 201) {
        JsonDocument respDoc;
        if (!deserializeJson(respDoc, respBody) && respDoc["success"].as<bool>()) {
            confirmed = true;
            authOk = true;
        }
    }

    if (confirmed) {
        LittleFS.remove(OFFLINE_QUEUE_PATH);
        if (totalLines > sentCount) {
            LittleFS.rename(OFFLINE_QUEUE_TMP_PATH, OFFLINE_QUEUE_PATH);
            cachedQueueCount = totalLines - sentCount;
        } else {
            LittleFS.remove(OFFLINE_QUEUE_TMP_PATH);
            cachedQueueCount = 0;
        }
        lastUploadMs = millis();
        Serial.printf("[HTTP] Flash batch flush (%d/%d items) -> %d (OK)\n", sentCount, totalLines, code);
    } else {
        LittleFS.remove(OFFLINE_QUEUE_TMP_PATH);
        cachedQueueCount = totalLines;
        if (code == 401 || code == 403) authOk = false;
        logHttpFailure("HTTP Batch", code, respBody);
        Serial.println("[HTTP] Batch flush not confirmed by server; retaining queued readings.");
    }
}

void syncDeviceConfig() {
    if (WiFi.status() != WL_CONNECTED || deviceKey.isEmpty()) return;

    String url = apiBaseUrl + "/device/config";
    bool useTls = isHttpsUrl(url);
    WiFiClientSecure tlsClient;
    WiFiClient plainClient;
    HTTPClient http;
    if (!beginApiHttp(http, tlsClient, plainClient, url, 10000)) return;
    http.addHeader("Accept", "application/json");
    http.addHeader("X-Device-Key", deviceKey);

    int code = http.GET();
    String payload = (code > 0) ? http.getString() : "";
    logTlsErrorIfAny("CFG", tlsClient, useTls, code);
    http.end();

    lastHttpStatus = code;
    if (code != 200) {
        lastConfigSyncOk = false;
        if (code == 401 || code == 403) authOk = false;
        logHttpFailure("CFG", code, payload);
        return;
    }

    JsonDocument doc;
    if (deserializeJson(doc, payload) || !doc["success"].as<bool>()) {
        lastConfigSyncOk = false;
        Serial.println("[CFG] Invalid JSON or success=false from /device/config");
        return;
    }

    authOk = true;
    lastConfigSyncOk = true;

    String nextDht = "";
    String nextSoil = "";
    JsonArray sensors = doc["data"]["sensors"].as<JsonArray>();
    for (JsonObject s : sensors) {
        String stype = String(s["sensor_type"] | "");
        String sn = String(s["serial_number"] | "");
        stype.toUpperCase();
        if (stype == "DHT22" && nextDht.isEmpty()) {
            nextDht = sn;
        } else if ((stype == "YL-69" || stype == "YL69" || stype == "SOIL") && nextSoil.isEmpty()) {
            nextSoil = sn;
        }
    }

    if (nextDht != dhtSerial || nextSoil != soilSerial) {
        dhtSerial = nextDht;
        soilSerial = nextSoil;
        saveConfigAndVerify();
        Serial.printf("[CFG] Synced sensors -> DHT22: '%s' | YL-69: '%s'\n",
            dhtSerial.isEmpty() ? "(none)" : dhtSerial.c_str(),
            soilSerial.isEmpty() ? "(none)" : soilSerial.c_str());
    }

    activeRuleCount = 0;
    JsonArray rules = doc["data"]["active_rules"].as<JsonArray>();
    for (JsonObject r : rules) {
        if (activeRuleCount >= MAX_CONFIG_RULES) break;
        activeRules[activeRuleCount].metricType = String(r["metric_type"] | "");
        activeRules[activeRuleCount].conditionType = String(r["condition_type"] | "within_range");
        activeRules[activeRuleCount].minThreshold = r["min_threshold"].as<float>();
        activeRules[activeRuleCount].maxThreshold = r["max_threshold"].as<float>();
        activeRuleCount++;
    }
}

void sampleAndUpload() {
    float humidity = dht.readHumidity();
    float temperature = dht.readTemperature();
    if (isnan(humidity) || isnan(temperature)) {
        delay(2100);
        humidity = dht.readHumidity(true);
        temperature = dht.readTemperature(false, true);
    }

    int soilValue = analogRead(SOIL_PIN);
    String ts = currentIsoTimestampOrEmpty();
    bool urgentAlert = false;

    Serial.println("\n--- Sensor Readings ---");
    if (isnan(humidity) || isnan(temperature)) {
        Serial.println("DHT22: Reading failed (no fabricated value sent)!");
    } else if (temperature < -40.0 || temperature > 80.0 || humidity < 0.0 || humidity > 100.0) {
        Serial.printf("DHT22: Out-of-range reading ignored (T=%.2f, H=%.2f)\n", temperature, humidity);
    } else if (dhtSerial.isEmpty()) {
        Serial.printf("Air Temperature: %.2f C | Air Humidity: %.2f %% [Waiting for DHT22 assignment in app]\n", temperature, humidity);
    } else {
        Serial.printf("Air Temperature: %.2f C | Air Humidity: %.2f %%\n", temperature, humidity);
        if (breachesActiveRule("temperature", temperature) || breachesActiveRule("air_humidity", humidity)) {
            urgentAlert = true;
            Serial.println("[ALERT] Server-configured DHT22 threshold triggered — sending immediately.");
        }
        String evtId = makeClientEventId("dht");
        JsonDocument doc;
        doc["serial_number"] = dhtSerial;
        doc["client_event_id"] = evtId;
        doc["temperature_c"] = temperature;
        doc["air_humidity_percent"] = humidity;
        if (!ts.isEmpty()) doc["reading_timestamp"] = ts;
        String body;
        serializeJson(doc, body);
        if (urgentAlert && postReadingJson(body)) {
            Serial.println("[HTTP] Urgent DHT22 reading delivered.");
        } else {
            pushBufferJson(body);
        }
    }

    if (soilValue < 0 || soilValue > 4095) {
        Serial.printf("YL-69: Out-of-range ADC reading ignored (%d)\n", soilValue);
    } else if (soilSerial.isEmpty()) {
        Serial.printf("Soil Moisture Raw ADC: %d (0-4095) [Waiting for YL-69 assignment in app]\n", soilValue);
    } else {
        Serial.printf("Soil Moisture Raw ADC: %d (0-4095)\n", soilValue);
        if (soilValue >= 4090) {
            Serial.println("[WARN] YL-69 raw ADC near 4095 rail max (dry air, open/disconnected AO wire, or 3.3V pull-up).");
        }
        String soilEvtId = makeClientEventId("soil");
        JsonDocument soilDoc;
        soilDoc["serial_number"] = soilSerial;
        soilDoc["client_event_id"] = soilEvtId;
        soilDoc["soil_moisture_raw_adc"] = soilValue;
        if (!ts.isEmpty()) soilDoc["reading_timestamp"] = ts;
        String soilBody;
        serializeJson(soilDoc, soilBody);
        pushBufferJson(soilBody);
    }
    Serial.println("--------------------------------");
}

void setup() {
    Serial.begin(115200);
    delay(500);
    Serial.println("\n=== AgriTech ESP32 Monitoring Node ===");

    dht.begin();
    analogReadResolution(12);

    fsReady = LittleFS.begin(true);
    if (fsReady) {
        cachedQueueCount = countQueuedReadings();
        Serial.printf("[FS] LittleFS ready. Queued offline readings: %d\n", cachedQueueCount);
    } else {
        Serial.println("[FS] LittleFS mount failed!");
    }

    loadConfig();

    WiFi.persistent(false);
    WiFi.setAutoReconnect(true);
    WiFi.onEvent(onWifiEvent);
    WiFi.mode(WIFI_AP_STA);
    WiFi.softAP(SOFTAP_SSID);
    localProbeServer.begin();
    Serial.printf("[SoftAP] Started '%s' (IP: %s)\n", SOFTAP_SSID, WiFi.softAPIP().toString().c_str());

    startBleProvisioning();
    ensureWifiConnected();
    lastSampleMs = millis();
    lastUploadMs = millis();
}

void loop() {
    if (pendingProvAck && gProvChar != nullptr) {
        pendingProvAck = false;
        gProvChar->setValue(pendingProvAckJson.c_str());
        gProvChar->notify();
    }

    handleLocalProbeClient();
    ensureWifiConnected();

    unsigned long now = millis();
    if (WiFi.status() == WL_CONNECTED && (now - lastHeartbeatMs >= HEARTBEAT_INTERVAL_MS)) {
        sendHeartbeat();
        syncDeviceConfig();
    }

    if (now - lastSampleMs >= SAMPLE_INTERVAL_MS) {
        lastSampleMs = now;
        sampleAndUpload();
    }

    if (WiFi.status() == WL_CONNECTED) {
        bool scheduledDue = (now - lastUploadMs >= UPLOAD_INTERVAL_MS);
        bool retryDue = (cachedQueueCount > 0) && (now - lastUploadTryMs >= UPLOAD_RETRY_MS);
        if (scheduledDue || retryDue) {
            lastUploadMs = now;
            flushBuffer();
        }
    }

    delay(50);
}
