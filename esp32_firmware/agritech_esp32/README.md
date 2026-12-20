# AgriTech ESP32 Firmware

Ready-to-flash Arduino sketch matching your tested wiring:
- **DHT22** → `GPIO 21` (`temperature_c`, `air_humidity_percent`)
- **Soil Moisture (YL-69 / Analog)** → `GPIO 34` (12-bit raw ADC `0..4095`, never converted to `%`)

## Arduino IDE Setup
1. **Board:** `ESP32 Dev Module` (via Espressif ESP32 board package).
2. **Libraries (Library Manager):**
   - `DHT sensor library` by Adafruit
   - `Adafruit Unified Sensor`
   - `ArduinoJson` (v7.x)
3. **Upload** `agritech_esp32.ino` and open **Serial Monitor** at `115200` baud.

## Provisioning from the AgriTech Mobile App
1. In the app, go to **المراقبة → ربط ESP32** (or **حساسات الحقول**).
2. Register your ESP32 board (e.g. `ESP32-HARAZ-01`) and attach both sensors using exact matching serial numbers:
   - `DHT22` → `DHT22-001`
   - `YL-69` → `YL69-001`
3. Open the **BLE** tab, scan for **`AgriTech-ESP32-01`**, connect, enter your **Wi-Fi SSID**, **Wi-Fi Password**, and **API URL** (e.g. `http://192.168.43.148:8000/api/v1`), select your registered board, and tap **Send**.
4. The app automatically issues a fresh `X-Device-Key` from Laravel (`POST /api/v1/devices/{id}/provision-key`) and sends it alongside your Wi-Fi credentials over BLE. The ESP32 saves everything in NVS (`Preferences`) and connects automatically even after power loss!
