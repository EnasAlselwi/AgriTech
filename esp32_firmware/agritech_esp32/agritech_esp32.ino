#include <WiFi.h>
#include <HTTPClient.h>
#include <Preferences.h>
#include <LittleFS.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <ArduinoJson.h>
#include <DHT.h>

// =============================================================================
// AgriTech ESP32 Firmware — Matches Your Tested Hardware Pins
// - DHT22 air temp/humidity on GPIO 21
// - Analog soil moisture (YL-69 / capacitive) on GPIO 34 (12-bit ADC: 0..4095)
// - BLE Wi-Fi + API URL + X-Device-Key Provisioning (persisted in NVS)
// - Wi-Fi HTTP ingestion + Heartbeat + Offline RAM buffer -> /batch
// =============================================================================

// Hardware Pins
#define DHTPIN 21
#define DHTTYPE DHT22
#define SOIL_PIN 34

// BLE Name & UUIDs (match Esp32ConnectivityChannelHandler.kt)
#define BLE_DEVICE_NAME          "AgriTech-ESP32-01"
#define PROVISIONING_SERVICE_UUID "4fafc201-1fb5-459e-8fcc-c5c9c331914b"
#define PROVISIONING_CHAR_UUID    "beb5483e-36e1-4688-b7f5-ea07361b26a8"

// Timing & Flash Offline Queue
// Production intervals: sample every 5 min (300s), batch-upload every 30 min (1800s).
// Critical thresholds loaded dynamically from server /device/config trigger immediate upload.
static const unsigned long SAMPLE_INTERVAL_MS    = 300000;  // 5 minutes
static const unsigned long UPLOAD_INTERVAL_MS    = 1800000; // 30 minutes
static const unsigned long HEARTBEAT_INTERVAL_MS = 60000;
static const unsigned long WIFI_RETRY_MS         = 15000;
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

// Optional SoftAP fallback so the app Wi-Fi tab can probe 192.168.4.1:80
static const char* SOFTAP_SSID = "AgriTech-ESP32-Setup";
WiFiServer localProbeServer(80);

DHT dht(DHTPIN, DHTTYPE);
Preferences prefs;

// Persisted configuration
String wifiSsid   = "";
String wifiPass   = "";
String apiBaseUrl = "http://192.168.8.161:8000/api/v1";
String deviceKey  = "";
String dhtSerial  = "";
String soilSerial = "";

bool configUpdated = false;
bool bleConnected  = false;
unsigned long lastSampleMs    = 0;
unsigned long lastUploadMs    = 0;
unsigned long lastHeartbeatMs = 0;
unsigned long lastWifiTryMs   = 0;
unsigned long bootCount       = 0;
unsigned long eventSeq        = 0;
RemoteRule activeRules[MAX_CONFIG_RULES];
int activeRuleCount           = 0;
bool ntpConfigured            = false;

bool fsReady = false;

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
        // Drop oldest line so flash stays bounded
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
    Serial.printf("[FS] Saved offline reading to flash (%d/%d)\n", existing + 1, MAX_BUFFERED_READINGS);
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
    Serial.printf("  SSID       : %s\n", wifiSsid.isEmpty() ? "(not set)" : wifiSsid.c_str());
    Serial.printf("  API        : %s\n", apiBaseUrl.c_str());
    Serial.printf("  Key        : %s\n", deviceKey.isEmpty() ? "(not set)" : "(configured)");
    Serial.printf("  DHT22 SN   : %s\n", dhtSerial.isEmpty() ? "(pending server sync)" : dhtSerial.c_str());
    Serial.printf("  YL-69 SN   : %s\n", soilSerial.isEmpty() ? "(pending server sync)" : soilSerial.c_str());
}

void saveConfig() {
    prefs.begin("agritech", false);
    prefs.putString("ssid", wifiSsid);
    prefs.putString("pass", wifiPass);
    prefs.putString("api_url", apiBaseUrl);
    prefs.putString("dev_key", deviceKey);
    prefs.putString("dht_sn", dhtSerial);
    prefs.putString("soil_sn", soilSerial);
    prefs.end();
    Serial.println("[NVS] Configuration saved.");
}

class ProvisionCallbacks : public BLECharacteristicCallbacks {
    void onWrite(BLECharacteristic* pChar) override {
        String raw = String(pChar->getValue().c_str());
        if (raw.isEmpty()) return;

        JsonDocument doc;
        DeserializationError err = deserializeJson(doc, raw);
        if (err) {
            Serial.printf("[BLE] Invalid JSON payload: %s\n", err.c_str());
            return;
        }

        if (doc["ssid"].is<const char*>()) {
            wifiSsid = String(doc["ssid"].as<const char*>());
            wifiSsid.trim();
        }
        if (doc["password"].is<const char*>()) {
            wifiPass = String(doc["password"].as<const char*>());
        }
        if (doc["api_base_url"].is<const char*>()) {
            String url = String(doc["api_base_url"].as<const char*>());
            url.trim();
            if (!url.isEmpty()) {
                while (url.endsWith("/")) url.remove(url.length() - 1);
                if (!url.endsWith("/api/v1")) url += "/api/v1";
                apiBaseUrl = url;
            }
        }
        if (doc["device_key"].is<const char*>()) {
            String key = String(doc["device_key"].as<const char*>());
            key.trim();
            if (!key.isEmpty() && key != deviceKey) {
                deviceKey = key;
                dhtSerial = "";
                soilSerial = "";
            }
        }

        saveConfig();
        configUpdated = true;
        Serial.println("[BLE] Provisioning payload received (credentials hidden).");
    }
};

class ServerCallbacks : public BLEServerCallbacks {
    void onConnect(BLEServer*) override {
        bleConnected = true;
        Serial.println("[BLE] Phone connected.");
    }
    void onDisconnect(BLEServer*) override {
        bleConnected = false;
        Serial.println("[BLE] Phone disconnected. Restarting advertising...");
        BLEDevice::startAdvertising();
    }
};

void startBleProvisioning() {
    BLEDevice::init(BLE_DEVICE_NAME);
    BLEServer* server = BLEDevice::createServer();
    server->setCallbacks(new ServerCallbacks());

    BLEService* service = server->createService(PROVISIONING_SERVICE_UUID);
    BLECharacteristic* provChar = service->createCharacteristic(
        PROVISIONING_CHAR_UUID,
        BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_READ
    );
    provChar->setCallbacks(new ProvisionCallbacks());
    provChar->addDescriptor(new BLE2902());
    provChar->setValue("ready");

    service->start();
    BLEAdvertising* adv = BLEDevice::getAdvertising();
    adv->addServiceUUID(PROVISIONING_SERVICE_UUID);
    adv->setScanResponse(true);
    adv->setMinPreferred(0x06); // helps Android/iPhone BLE discovery & handshake
    adv->setMinPreferred(0x12);
    BLEDevice::startAdvertising();
    Serial.printf("[BLE] Advertising as '%s'\n", BLE_DEVICE_NAME);
}

void ensureWifiConnected() {
    if (wifiSsid.isEmpty()) return;
    if (WiFi.status() == WL_CONNECTED && !configUpdated) return;

    unsigned long now = millis();
    if (!configUpdated && (now - lastWifiTryMs < WIFI_RETRY_MS)) return;

    configUpdated = false;
    lastWifiTryMs = now;

    Serial.printf("[WiFi] Connecting to '%s'...\n", wifiSsid.c_str());
    WiFi.disconnect(false);
    WiFi.begin(wifiSsid.c_str(), wifiPass.c_str());

    unsigned long start = millis();
    while (WiFi.status() != WL_CONNECTED && millis() - start < 10000) {
        delay(250);
    }

    if (WiFi.status() == WL_CONNECTED) {
        Serial.printf("[WiFi] Connected! IP: %s\n", WiFi.localIP().toString().c_str());
        if (!ntpConfigured) {
            configTime(0, 0, "pool.ntp.org", "time.nist.gov");
            ntpConfigured = true;
        }
        sendHeartbeat();
        syncDeviceConfig();
        flushBuffer();
    } else {
        Serial.println("[WiFi] Connection failed; will retry later.");
    }
}

void handleLocalProbeClient() {
    WiFiClient client = localProbeServer.available();
    if (!client) return;
    client.println("HTTP/1.1 200 OK");
    client.println("Content-Type: application/json");
    client.println("Connection: close");
    client.println();
    client.print("{\"device\":\"");
    client.print(BLE_DEVICE_NAME);
    client.print("\",\"wifi_connected\":");
    client.print(WiFi.status() == WL_CONNECTED ? "true" : "false");
    client.print(",\"buffered_readings\":");
    client.print(countQueuedReadings());
    client.println("}");
    client.stop();
}

void sendHeartbeat() {
    if (WiFi.status() != WL_CONNECTED || deviceKey.isEmpty()) return;

    HTTPClient http;
    http.begin(apiBaseUrl + "/device/heartbeat");
    http.addHeader("Content-Type", "application/json");
    http.addHeader("Accept", "application/json");
    http.addHeader("X-Device-Key", deviceKey);

    int code = http.POST("{}");
    Serial.printf("[HTTP] Heartbeat -> %d\n", code);
    http.end();
    lastHeartbeatMs = millis();
}

bool postReadingJson(const String& jsonBody) {
    if (WiFi.status() != WL_CONNECTED || deviceKey.isEmpty()) return false;

    HTTPClient http;
    http.begin(apiBaseUrl + "/device/readings");
    http.addHeader("Content-Type", "application/json");
    http.addHeader("Accept", "application/json");
    http.addHeader("X-Device-Key", deviceKey);

    int code = http.POST(jsonBody);
    Serial.printf("[HTTP] POST /device/readings -> %d\n", code);
    http.end();
    return (code == 200 || code == 201);
}

void flushBuffer() {
    if (!fsReady || !LittleFS.exists(OFFLINE_QUEUE_PATH)) return;
    if (WiFi.status() != WL_CONNECTED || deviceKey.isEmpty()) return;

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

    HTTPClient http;
    http.begin(apiBaseUrl + "/sensor-readings/batch");
    http.addHeader("Content-Type", "application/json");
    http.addHeader("Accept", "application/json");
    http.addHeader("X-Device-Key", deviceKey);

    int code = http.POST(body);
    String respBody = http.getString();
    Serial.printf("[HTTP] Flash batch flush (%d/%d items) -> %d\n", sentCount, totalLines, code);
    http.end();

    bool confirmed = false;
    if (code == 200 || code == 201) {
        JsonDocument respDoc;
        if (!deserializeJson(respDoc, respBody) && respDoc["success"].as<bool>()) {
            confirmed = true;
        }
    }

    if (confirmed) {
        LittleFS.remove(OFFLINE_QUEUE_PATH);
        if (totalLines > sentCount) {
            LittleFS.rename(OFFLINE_QUEUE_TMP_PATH, OFFLINE_QUEUE_PATH);
        } else {
            LittleFS.remove(OFFLINE_QUEUE_TMP_PATH);
        }
        lastUploadMs = millis();
    } else {
        LittleFS.remove(OFFLINE_QUEUE_TMP_PATH);
        Serial.println("[HTTP] Batch flush not confirmed by server; retaining queued readings.");
    }
}

void syncDeviceConfig() {
    if (WiFi.status() != WL_CONNECTED || deviceKey.isEmpty()) return;

    HTTPClient http;
    http.begin(apiBaseUrl + "/device/config");
    http.addHeader("Accept", "application/json");
    http.addHeader("X-Device-Key", deviceKey);

    int code = http.GET();
    if (code != 200) {
        Serial.printf("[CFG] GET /device/config -> %d\n", code);
        http.end();
        return;
    }

    String payload = http.getString();
    http.end();

    JsonDocument doc;
    if (deserializeJson(doc, payload)) {
        Serial.println("[CFG] Invalid JSON from /device/config");
        return;
    }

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
        saveConfig();
        Serial.printf("[CFG] Synced sensors -> DHT22: '%s' | YL-69: '%s'\n",
            dhtSerial.isEmpty() ? "(none)" : dhtSerial.c_str(),
            soilSerial.isEmpty() ? "(none)" : soilSerial.c_str());
    }

    // Load server-approved active agricultural rules (never hardcode thresholds locally).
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
    // 1. Read DHT22 (GPIO 21) — retry once if Wi-Fi/BLE interrupts caused NaN
    float humidity = dht.readHumidity();
    float temperature = dht.readTemperature();
    if (isnan(humidity) || isnan(temperature)) {
        delay(2100);
        humidity = dht.readHumidity(true);
        temperature = dht.readTemperature(false, true);
    }

    // 2. Read analog soil moisture raw 12-bit ADC (GPIO 34: 0..4095)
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
        String soilEvtId = makeClientEventId("soil");
        JsonDocument soilDoc;
        soilDoc["serial_number"] = soilSerial;
        soilDoc["client_event_id"] = soilEvtId;
        soilDoc["soil_moisture_raw_adc"] = soilValue;
        if (!ts.isEmpty()) soilDoc["reading_timestamp"] = ts;
        String soilBody;
        serializeJson(soilDoc, soilBody);
        // Always buffer locally; uploaded on 30-min cadence (or immediate retry if online flush due).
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
        Serial.printf("[FS] LittleFS ready. Queued offline readings: %d\n", countQueuedReadings());
    } else {
        Serial.println("[FS] LittleFS mount failed!");
    }

    loadConfig();

    // Run AP+STA so local TCP probe (192.168.4.1:80) works even before Wi-Fi provisioning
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

    if (WiFi.status() == WL_CONNECTED && (now - lastUploadMs >= UPLOAD_INTERVAL_MS)) {
        lastUploadMs = now;
        flushBuffer();
    }

    delay(50);
}
