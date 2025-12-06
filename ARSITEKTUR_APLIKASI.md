# Arsitektur Aplikasi CardioGuardian

## Overview
Aplikasi CardioGuardian adalah aplikasi Flutter untuk monitoring dan perekaman data biopotensial dari perangkat BLE (ESP32-S3 dengan AD8232/MAX30003) dengan fitur chunked upload ke server.

## Fitur Utama Saat Ini
1. **BLE Connection**: Scan dan koneksi ke perangkat CardioGuardian
2. **Data Logging**: Merekam data biopotensial ke file CSV
3. **Chunked Upload**: Upload file besar secara terpotong-potong ke server
4. **Local Storage**: Penyimpanan lokal untuk backup data

## Fitur yang Akan Ditambahkan
1. **Autentikasi User**: Login/register dengan backend Rails
2. **QR Code Scanner**: Validasi session dengan penyedia layanan kesehatan
3. **Session Management**: Sistem sesi recording berbasis QR code
4. **Security Layer**: Perlindungan terhadap perekaman yang tidak sah
5. **Offboarding**: Screen notifikasi setelah sesi selesai

## Arsitektur Teknis

### Frontend (Flutter)
```
lib/
├── main.dart                 # Entry point & routing
├── services/                 # Business logic
│   ├── ble_logger.dart      # BLE connection & data parsing
│   ├── chunked_uploader.dart  # Upload file terchunk
│   ├── upload_manager.dart    # Queue management
│   ├── csv_writer.dart        # Penyimpanan local CSV
│   └── [BARU] auth_service.dart    # Autentikasi
└── widgets/                  # UI Components
    ├── radar_scan.dart      # BLE device scanner
    └── [BARU] qr_scanner.dart      # QR code scanner
```

### Backend (Rails API)
```
app/
├── controllers/
│   ├── auth_controller.rb          # Login/register
│   ├── sessions_controller.rb      # Session management
│   ├── uploads_controller.rb       # File upload handling
│   └── qr_codes_controller.rb      # QR code generation
├── models/
│   ├── user.rb
│   ├── session.rb
│   ├── qr_code.rb
│   └── upload.rb
└── services/
    ├── session_validator.rb
    └── upload_processor.rb
```

### Database Design
```sql
-- Users table
CREATE TABLE users (
  id UUID PRIMARY KEY,
  email VARCHAR(255) UNIQUE NOT NULL,
  encrypted_password VARCHAR(255) NOT NULL,
  name VARCHAR(255),
  phone VARCHAR(20),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Sessions table (untuk recording sessions)
CREATE TABLE sessions (
  id UUID PRIMARY KEY,
  user_id UUID REFERENCES users(id),
  qr_code_id UUID REFERENCES qr_codes(id),
  status VARCHAR(50) DEFAULT 'pending',
  started_at TIMESTAMP,
  ended_at TIMESTAMP,
  duration_minutes INTEGER,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- QR Codes table (untuk validasi)
CREATE TABLE qr_codes (
  id UUID PRIMARY KEY,
  code VARCHAR(100) UNIQUE NOT NULL,
  healthcare_provider_id UUID,
  valid_from TIMESTAMP,
  valid_until TIMESTAMP,
  max_duration_minutes INTEGER DEFAULT 60,
  is_used BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Uploads table (untuk tracking file uploads)
CREATE TABLE uploads (
  id UUID PRIMARY KEY,
  session_id UUID REFERENCES sessions(id),
  filename VARCHAR(255),
  file_size BIGINT,
  chunk_size INTEGER,
  total_chunks INTEGER,
  uploaded_chunks INTEGER DEFAULT 0,
  status VARCHAR(50) DEFAULT 'pending',
  checksum VARCHAR(64),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

## Alur Kerja Aplikasi

### 1. User Authentication Flow
```
User Launch App → Login Screen → Input Credentials → Validate with Rails API → Store Token → Navigate to Home
```

### 2. Session Validation Flow
```
User Connected to Device → Scan QR Code → Validate QR with Backend → Check Session Validity → Start Recording
```

### 3. Data Recording & Upload Flow
```
Start Recording → Collect BLE Data → Save to Local CSV → Chunked Upload → Real-time Progress → Session Complete → Offboarding
```

## Security Considerations
1. **JWT Token**: Untuk autentikasi user
2. **QR Code Validation**: One-time use dengan expiry time
3. **Session-based Recording**: Hanya bisa record jika punya session valid
4. **Data Encryption**: File terenkripsi sebelum upload
5. **Rate Limiting**: Pembatasan upload frequency

## Technology Stack
- **Frontend**: Flutter 3.x, Dart
- **Backend**: Ruby on Rails 7.x API-only
- **Database**: PostgreSQL
- **File Storage**: AWS S3 / MinIO / Local storage
- **Authentication**: JWT (devise-jwt)
- **QR Code**: qr_code gem (Rails), qr_code_scanner (Flutter)

## Deployment Strategy
1. **Development**: Local development dengan Rails server di localhost:3000
2. **Staging**: VPS dengan Docker compose (Rails + PostgreSQL + MinIO)
3. **Production**: AWS/GCP dengan auto-scaling dan CDN untuk file uploads