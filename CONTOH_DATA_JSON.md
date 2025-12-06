# Contoh Data JSON yang Dikirim ke Server

## 1. Start Recording (Sekali di awal)

**Endpoint:** `POST http://192.168.100.11:3000/api/recordings/start`

```json
{
  "recording": {
    "user_id": "8",
    "device_id": "B8:F8:62:D8:6D:D1",
    "qr_session_id": "session_a27d31d92e6bf8adbf61c49a",
    "start_time": "2025-11-22T21:54:39.574613Z",
    "metadata": {
      "location": "Mobile Recording",
      "notes": "Recording dari mobile app",
      "recording_type": "measurement"
    }
  }
}
```

**Response dari Server:**
```json
{
  "success": true,
  "message": "Recording dimulai",
  "data": {
    "recording_id": 11,
    "session_id": "session_a27d31d92e6bf8adbf61c49a",
    "patient": {
      "id": 1,
      "name": "Ahmad Sudrajat",
      "patient_identifier": "f2wkYtlhVFGF"
    },
    "max_duration_seconds": 60,
    "sample_rate": 500.0,
    "started_at": "2025-11-22T21:54:39.574Z",
    "upload_token": "token_untuk_upload_batch"  // ⚠️ HARUS ADA!
  }
}
```

---

## 2. Send Batch Data (Setiap 10 detik)

**Endpoint:** `POST http://192.168.100.11:3000/api/recordings/data`

**Dikirim otomatis setiap 10 detik sekali** selama recording aktif.

### Batch #0 (Detik 0-10):
```json
{
  "recording_id": 11,
  "batch_data": {
    "batch_sequence": 0,
    "start_timestamp": "2025-11-22T21:54:39.574Z",
    "end_timestamp": "2025-11-22T21:54:49.574Z",
    "sample_rate": 500.0,
    "unit": "millivolts",
    "samples": [
      2.134,
      2.156,
      2.178,
      2.201,
      2.223,
      2.245,
      2.267,
      2.289,
      ...
      // Total 5000 samples (500 samples/detik × 10 detik)
    ]
  }
}
```

### Batch #1 (Detik 10-20):
```json
{
  "recording_id": 11,
  "batch_data": {
    "batch_sequence": 1,
    "start_timestamp": "2025-11-22T21:54:49.574Z",
    "end_timestamp": "2025-11-22T21:54:59.574Z",
    "sample_rate": 500.0,
    "unit": "millivolts",
    "samples": [
      2.311,
      2.334,
      2.356,
      2.378,
      ...
      // 5000 samples lagi
    ]
  }
}
```

### Batch #2 (Detik 20-30):
```json
{
  "recording_id": 11,
  "batch_data": {
    "batch_sequence": 2,
    "start_timestamp": "2025-11-22T21:54:59.574Z",
    "end_timestamp": "2025-11-22T21:55:09.574Z",
    "sample_rate": 500.0,
    "unit": "millivolts",
    "samples": [
      2.400,
      2.423,
      2.445,
      ...
      // 5000 samples
    ]
  }
}
```

**Catatan Penting:**
- `batch_sequence` increment dari 0, 1, 2, 3, ...
- `samples` adalah array 5000 nilai float dalam satuan **millivolts (mV)**
- Data dikirim **setiap 10 detik** sekali
- Total data per batch: ~40KB (5000 float × 8 bytes)

---

## 3. Stop Recording (Sekali di akhir)

**Endpoint:** `POST http://192.168.100.11:3000/api/recordings/stop`

```json
{
  "recording": {
    "recording_id": "11",
    "end_time": "2025-11-22T21:55:39.574Z",
    "summary": {
      "duration": 60,
      "total_batches": 6,
      "total_samples": 30000
    }
  }
}
```

**Response dari Server:**
```json
{
  "success": true,
  "message": "Recording berhasil diakhiri",
  "data": {
    "recording_id": 11,
    "duration": 60,
    "total_samples": 30000,
    "status": "completed"
  }
}
```

---

## Alur Lengkap Recording 60 Detik

```
T=0s   → POST /recordings/start (mulai recording)
T=10s  → POST /recordings/data (batch #0: samples 0-4999)
T=20s  → POST /recordings/data (batch #1: samples 5000-9999)
T=30s  → POST /recordings/data (batch #2: samples 10000-14999)
T=40s  → POST /recordings/data (batch #3: samples 15000-19999)
T=50s  → POST /recordings/data (batch #4: samples 20000-24999)
T=60s  → POST /recordings/data (batch #5: samples 25000-29999)
T=60s  → POST /recordings/stop (akhiri recording)
```

**Total data untuk 60 detik:**
- Total samples: 30,000 (500 samples/detik × 60 detik)
- Total batches: 6 (setiap batch 5000 samples)
- Total payload size: ~240KB

---

## Format Nilai Samples

Contoh 20 samples pertama dari ECG:
```json
"samples": [
  2.134,  // Sample #0 pada T=0.000s
  2.156,  // Sample #1 pada T=0.002s (1/500 detik)
  2.178,  // Sample #2 pada T=0.004s
  2.201,  // Sample #3 pada T=0.006s
  2.223,  // Sample #4 pada T=0.008s
  2.245,  // Sample #5 pada T=0.010s
  2.267,  // Sample #6 pada T=0.012s
  2.289,  // Sample #7 pada T=0.014s
  2.311,  // Sample #8 pada T=0.016s
  2.334,  // Sample #9 pada T=0.018s
  2.356,  // Sample #10 pada T=0.020s
  2.378,  // Sample #11 pada T=0.022s
  2.400,  // Sample #12 pada T=0.024s
  2.423,  // Sample #13 pada T=0.026s
  2.445,  // Sample #14 pada T=0.028s
  2.467,  // Sample #15 pada T=0.030s
  2.489,  // Sample #16 pada T=0.032s
  2.511,  // Sample #17 pada T=0.034s
  2.534,  // Sample #18 pada T=0.036s
  2.556   // Sample #19 pada T=0.038s
]
```

Nilai dalam **millivolts (mV)**, range normal ECG: **0.5 - 4.0 mV**
