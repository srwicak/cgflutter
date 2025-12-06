# Spesifikasi Payload untuk Rails API

## 1. QR Code Validation

**Endpoint:** `POST /api/qr/validate`

**Payload:**
```json
{
  "qr_code": {
    "code": "string_qr_code_dari_scan",
    "user_id": "id_user_yang_login",
    "device_info": {
      "platform": "android/ios",
      "app_version": "1.0.0",
      "device_model": "model_perangkat"
    }
  }
}
```

**Response Sukses:**
```json
{
  "success": true,
  "session_id": "session_12345",
  "message": "QR Code valid",
  "data": {
    "session_id": "session_12345",
    "expires_at": "2024-01-01T13:00:00Z",
    "user_id": "user_123",
    "location": "Room A"
  }
}
```

## 2. Device Scan

**Endpoint:** `POST /api/devices/scan`

**Payload:**
```json
{
  "device": {
    "device_id": "string_device_id_dari_scan",
    "user_id": "id_user_yang_login",
    "qr_session_id": "session_id_dari_qr_code_validation",
    "device_info": {
      "platform": "android/ios",
      "app_version": "1.0.0",
      "device_model": "model_perangkat",
      "bluetooth_address": "mac_address_jika_tersedia"
    }
  }
}
```

**Response Sukses:**
```json
{
  "success": true,
  "message": "Device berhasil discan",
  "data": {
    "device_id": "DEV001",
    "connection_status": "connected",
    "signal_strength": -45,
    "battery_level": 85
  }
}
```

## 3. Start Recording

**Endpoint:** `POST /api/recordings/start`

**Payload:**
```json
{
  "recording": {
    "user_id": "id_user_yang_login",
    "device_id": "device_id_yang_terhubung",
    "qr_session_id": "session_id_dari_qr_code_validation",
    "start_time": "2024-01-01T12:00:00Z",
    "metadata": {
      "location": "lokasi_recording",
      "notes": "catatan_tambahan",
      "recording_type": "measurement/observation"
    }
  }
}
```

**Response Sukses:**
```json
{
  "success": true,
  "message": "Recording berhasil dimulai",
  "recording_id": "recording_12345",
  "data": {
    "recording_id": "recording_12345",
    "start_time": "2024-01-01T12:00:00Z",
    "status": "active"
  }
}
```

## 4. Send Recording Data

**Endpoint:** `POST /api/recordings/data`

**Payload:**
```json
{
  "recording_data": {
    "recording_id": "id_recording_yang_aktif",
    "timestamp": "2024-01-01T12:00:01Z",
    "sensor_data": {
      "temperature": 25.5,
      "humidity": 60.0,
      "pressure": 1013.25,
      "other_metrics": {}
    },
    "device_status": {
      "battery_level": 85,
      "signal_strength": -45,
      "connection_quality": "good"
    }
  }
}
```

**Response Sukses:**
```json
{
  "success": true,
  "message": "Data recording berhasil dikirim",
  "data": {
    "data_id": "data_12345",
    "timestamp": "2024-01-01T12:00:01Z",
    "recording_id": "recording_12345"
  }
}
```

## 5. Stop Recording

**Endpoint:** `POST /api/recordings/stop`

**Payload:**
```json
{
  "recording": {
    "recording_id": "id_recording_yang_aktif",
    "end_time": "2024-01-01T12:30:00Z",
    "summary": {
      "duration": 1800,
      "data_points": 3600,
      "average_temperature": 25.2,
      "min_temperature": 24.8,
      "max_temperature": 25.6
    }
  }
}
```

**Response Sukses:**
```json
{
  "success": true,
  "message": "Recording berhasil diakhiri",
  "data": {
    "recording_id": "recording_12345",
    "end_time": "2024-01-01T12:30:00Z",
    "status": "completed",
    "summary": {
      "duration": 1800,
      "data_points": 3600,
      "average_temperature": 25.2,
      "min_temperature": 24.8,
      "max_temperature": 25.6
    }
  }
}
```

## 6. Get Recording History

**Endpoint:** `GET /api/recordings?user_id={user_id}`

**Response Sukses:**
```json
{
  "success": true,
  "recordings": [
    {
      "id": "recording_12345",
      "user_id": "user_123",
      "device_id": "DEV001",
      "start_time": "2024-01-01T12:00:00Z",
      "end_time": "2024-01-01T12:30:00Z",
      "duration": 1800,
      "data_points": 3600,
      "location": "Room A",
      "average_temperature": 25.2,
      "status": "completed"
    }
  ]
}
```

## Alur Aplikasi Mobile

1. **Login** → **Dashboard** (profil user)
2. **Dashboard** → **Scan QR Code** (validasi kode QR)
3. **Scan QR Code** → **Scan Device** (jika QR valid)
4. **Scan Device** → **Recording** (jika device terhubung)
5. **Recording** → Start/Stop recording dan kirim data
6. **History** → Melihat semua recording yang pernah dilakukan

## Catatan Penting

- Semua request memerlukan Bearer token dari hasil login
- Gunakan format ISO 8601 untuk semua timestamp
- Session ID dari QR code validation digunakan untuk menghubungkan device dan recording
- Device info berisi informasi perangkat mobile yang digunakan
- Sensor data dapat dikirim secara real-time selama recording aktif