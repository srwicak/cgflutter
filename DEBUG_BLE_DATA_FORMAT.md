# DEBUG: Format Data BLE yang Diterima

## Masalah Saat Ini
**Total samples = 0** - Tidak ada data yang masuk dari device BLE

## Logging yang Ditambahkan

### 1. Raw BLE Data (ble_logger.dart)
```
📥 BLE RAW DATA: [length] bytes
   Hex: [hex representation]
   ASCII: [ascii characters]
```

### 2. Sample Processing (ble_recording_service.dart)
```
📊 Sample #[index]: [value] mV, BPM: [bpm]
```

### 3. Connection Status
```
📡 Subscribing to notifications...
✅ Successfully subscribed to BLE notifications
⏳ Waiting for data from device...
```

## Format Data yang Didukung

### Mode 1: ASCII Text (Preferred untuk Arduino)
**Format per line:**
```
<biopotential_value>,<bpm_value>\n
```

**Contoh:**
```
0.234,75.5\n
-0.156,76.0\n
0.789,74.8\n
```

**Karakteristik:**
- Setiap line diakhiri `\n` (newline)
- Nilai biopotential dalam mV (float)
- BPM opsional (bisa kosong)
- Encoding: UTF-8/ASCII printable

### Mode 2: Binary (Little Endian)
**Format per packet (4 bytes):**
```
[Value_Lo] [Value_Hi] [BPM_Lo] [BPM_Hi]
```

**Contoh:**
```
0xEA 0x00 0x4B 0x00  = Value: 234, BPM: 75
0x9C 0xFF 0x4C 0x00  = Value: -100, BPM: 76
```

**Karakteristik:**
- 4 bytes per sample
- int16 little endian
- Signed value (-32768 to 32767)

## Auto-Detection
Sistem otomatis mendeteksi mode dari 3 paket pertama:
- Jika mayoritas bytes printable ASCII + ada digit → **ASCII mode**
- Jika tidak → **Binary mode**

## Cara Debug

### Step 1: Cek Apakah Data Masuk
Lihat log:
```
📥 BLE RAW DATA: X bytes
```

**Jika TIDAK ADA log ini:**
- Device tidak kirim notifikasi
- Characteristic UUID salah
- Device belum start streaming

### Step 2: Cek Format Data
Lihat log:
```
Hex: [hex values]
ASCII: [readable text]
```

**Untuk Arduino/ESP32:**
- Pastikan `Serial.println()` untuk USB debugging TIDAK digunakan untuk BLE
- Gunakan `pCharacteristic->setValue()` dan `pCharacteristic->notify()`
- Format: `"0.234,75.5\n"` (string dengan newline)

### Step 3: Cek Parsing
Lihat log:
```
📊 Sample #0: 0.234 mV, BPM: 75.5
```

**Jika ada parsing tapi tidak masuk buffer:**
- Callback `_onBiopotentialSample` dipanggil?
- Check log `📊 Sample #` setiap 10 samples

## Troubleshooting

### Q: "No data received for 15 seconds"
**Kemungkinan:**
1. Device tidak streaming data
2. Characteristic UUID tidak cocok
3. Notification tidak enabled di device

**Solusi:**
- Pastikan device GATT server aktif
- Enable notify property di characteristic
- Cek UUID service dan characteristic

### Q: Log "BLE RAW DATA" muncul tapi tidak ada "Sample #"
**Kemungkinan:**
1. Format data salah (tidak sesuai ASCII atau Binary)
2. Parsing gagal

**Solusi:**
- Lihat Hex dump
- Pastikan format ASCII: `"value,bpm\n"`
- Atau format Binary: 4 bytes int16 LE

### Q: Log "Sample #" muncul tapi Total Samples = 0
**Kemungkinan:**
1. `onSampleCountUpdate` callback tidak set
2. State management issue

**Solusi:**
- Pastikan `BleRecordingService.onSampleCountUpdate` di-set di `recording_screen.dart`
- Restart recording

## Expected Flow

```
1. Device Connected ✅
   └─> "Connected to device: [ID]"

2. Characteristic Found ✅
   └─> "Found notification characteristic: [UUID]"

3. Subscribed to Notifications ✅
   └─> "Successfully subscribed to BLE notifications"

4. Data Arrives 📥
   └─> "BLE RAW DATA: X bytes"
   
5. Data Parsed 📊
   └─> "Sample #0: 0.234 mV"
   
6. Buffer Updated 📈
   └─> "Total samples received: 1"
   
7. UI Updated 📱
   └─> Total Samples: 1 (di screen)
```

## Contoh Arduino Code (Referensi)

```cpp
// BLE Characteristic (notify enabled)
BLECharacteristic *pCharacteristic;

void loop() {
  // Read ECG value
  float biopotential = readECG(); // -3.3 to 3.3 mV
  float bpm = calculateBPM();     // 40-200
  
  // Format: ASCII text dengan newline
  String data = String(biopotential, 3) + "," + String(bpm, 1) + "\n";
  
  // Send via BLE
  pCharacteristic->setValue(data.c_str());
  pCharacteristic->notify();
  
  // Delay untuk target 400 Hz (2.5ms per sample)
  delayMicroseconds(2500);
}
```

## Next Steps

1. **Run app dengan logging**
2. **Mulai recording**
3. **Cek log terminal:**
   - Ada "BLE RAW DATA"? → Device streaming
   - Ada "Sample #"? → Parsing works
   - Ada "Total samples"? → Recording works
4. **Jika tidak ada "BLE RAW DATA":**
   - Problem di device side (tidak kirim data)
   - Check device firmware/code
