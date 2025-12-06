# Panduan Endpoint API dan Autentikasi untuk CardioGuardian

## Overview
API ini menggunakan RESTful design dengan JWT authentication. Semua endpoint yang memerlukan autentikasi harus menyertakan Bearer token di header.

## Base URL
```
Development:  http://localhost:3000/api/v1
Staging:      https://api-staging.cardioguardian.com/api/v1  
Production:   https://api.cardioguardian.com/api/v1
```

## Authentication Headers
```http
Authorization: Bearer <jwt_token>
Content-Type: application/json
```

## Error Response Format
```json
{
  "error": "Error message",
  "code": "ERROR_CODE",
  "details": {
    "field": ["error details"]
  }
}
```

## Authentication Endpoints

### 1. User Registration
**POST** `/register`

**Request Body:**
```json
{
  "user": {
    "email": "patient@example.com",
    "password": "securePassword123",
    "password_confirmation": "securePassword123",
    "name": "John Doe",
    "phone": "+6281234567890"
  }
}
```

**Response Success (201):**
```json
{
  "user": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "email": "patient@example.com",
    "name": "John Doe",
    "phone": "+6281234567890"
  },
  "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
}
```

**Response Error (422):**
```json
{
  "errors": {
    "email": ["has already been taken"],
    "password": ["is too short (minimum is 8 characters)"]
  }
}
```

### 2. User Login
**POST** `/login`

**Request Body:**
```json
{
  "email": "patient@example.com",
  "password": "securePassword123"
}
```

**Response Success (200):**
```json
{
  "user": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "email": "patient@example.com",
    "name": "John Doe",
    "phone": "+6281234567890"
  },
  "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
}
```

**Response Error (401):**
```json
{
  "error": "Invalid credentials"
}
```

### 3. Forgot Password
**POST** `/forgot-password`

**Request Body:**
```json
{
  "email": "patient@example.com"
}
```

**Response Success (200):**
```json
{
  "message": "Password reset instructions have been sent to your email"
}
```

### 4. Logout
**DELETE** `/logout`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Response Success (200):**
```json
{
  "message": "Logged out successfully"
}
```

## QR Code Endpoints

### 1. Validate QR Code
**POST** `/qr_codes/:code/validate`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Response Success (200):**
```json
{
  "valid": true,
  "qr_code": {
    "id": "660e8400-e29b-41d4-a716-446655440001",
    "code": "CG-2024-ABC123XYZ",
    "valid_from": "2024-01-15T08:00:00Z",
    "valid_until": "2024-01-15T18:00:00Z",
    "max_duration_minutes": 60,
    "is_used": false
  },
  "session_info": {
    "can_start": true,
    "duration_minutes": 60,
    "healthcare_provider": {
      "id": "770e8400-e29b-41d4-a716-446655440002",
      "name": "Dr. Smith Cardiology Center"
    }
  }
}
```

**Response Error (400):**
```json
{
  "valid": false,
  "error": "QR code has expired",
  "code": "QR_EXPIRED"
}
```

**Error Codes:**
- `QR_EXPIRED`: QR code sudah kadaluarsa
- `QR_USED`: QR code sudah digunakan
- `QR_INVALID`: QR code tidak valid
- `QR_NOT_FOUND`: QR code tidak ditemukan

### 2. Generate QR Code (Healthcare Provider)
**POST** `/qr_codes`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Request Body:**
```json
{
  "duration_minutes": 60,
  "valid_until": "2024-01-15T18:00:00Z"
}
```

**Response Success (201):**
```json
{
  "qr_code": {
    "id": "660e8400-e29b-41d4-a716-446655440001",
    "code": "CG-2024-ABC123XYZ",
    "valid_from": "2024-01-15T08:00:00Z",
    "valid_until": "2024-01-15T18:00:00Z",
    "max_duration_minutes": 60,
    "is_used": false
  },
  "png_url": "https://api.cardioguardian.com/api/v1/qr_codes/CG-2024-ABC123XYZ/png"
}
```

### 3. Get QR Code PNG
**GET** `/qr_codes/:code/png`

**Response:** Binary PNG image data

## Session Management Endpoints

### 1. Create Session
**POST** `/sessions`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Request Body:**
```json
{
  "qr_code_code": "CG-2024-ABC123XYZ",
  "device_id": "ESP32-001",
  "device_name": "CardioGuardian-001"
}
```

**Response Success (201):**
```json
{
  "session": {
    "id": "880e8400-e29b-41d4-a716-446655440003",
    "user_id": "550e8400-e29b-41d4-a716-446655440000",
    "qr_code_id": "660e8400-e29b-41d4-a716-446655440001",
    "status": "ready",
    "started_at": null,
    "ended_at": null,
    "duration_minutes": 60,
    "created_at": "2024-01-15T08:30:00Z"
  },
  "upload_credentials": {
    "session_id": "880e8400-e29b-41d4-a716-446655440003",
    "upload_token": "upload_token_xyz123"
  }
}
```

### 2. Start Recording
**POST** `/sessions/:id/start`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Response Success (200):**
```json
{
  "session": {
    "id": "880e8400-e29b-41d4-a716-446655440003",
    "status": "recording",
    "started_at": "2024-01-15T08:35:00Z",
    "estimated_end_at": "2024-01-15T09:35:00Z",
    "duration_remaining_minutes": 60
  }
}
```

### 3. End Recording
**POST** `/sessions/:id/end`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Request Body:**
```json
{
  "final_sample_count": 360000,
  "local_file_path": "/storage/recordings/session_880e8400.csv"
}
```

**Response Success (200):**
```json
{
  "session": {
    "id": "880e8400-e29b-41d4-a716-446655440003",
    "status": "completed",
    "started_at": "2024-01-15T08:35:00Z",
    "ended_at": "2024-01-15T09:30:00Z",
    "duration_minutes": 55,
    "sample_count": 360000
  },
  "upload_info": {
    "total_files": 1,
    "estimated_upload_time": "2 minutes",
    "upload_endpoint": "https://api.cardioguardian.com/api/v1/uploads"
  }
}
```

### 4. Get Session Status
**GET** `/sessions/:id/status`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Response Success (200):**
```json
{
  "session": {
    "id": "880e8400-e29b-41d4-a716-446655440003",
    "status": "recording",
    "started_at": "2024-01-15T08:35:00Z",
    "duration_remaining_minutes": 45,
    "sample_count": 270000,
    "upload_progress": {
      "total_files": 1,
      "uploaded_files": 0,
      "upload_progress_percent": 0
    }
  }
}
```

### 5. List User Sessions
**GET** `/sessions`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Query Parameters:**
- `status`: Filter by status (pending, recording, completed, failed)
- `page`: Page number (default: 1)
- `per_page`: Items per page (default: 20)

**Response Success (200):**
```json
{
  "sessions": [
    {
      "id": "880e8400-e29b-41d4-a716-446655440003",
      "status": "completed",
      "started_at": "2024-01-15T08:35:00Z",
      "ended_at": "2024-01-15T09:30:00Z",
      "duration_minutes": 55,
      "sample_count": 360000,
      "healthcare_provider": {
        "id": "770e8400-e29b-41d4-a716-446655440002",
        "name": "Dr. Smith Cardiology Center"
      }
    }
  ],
  "meta": {
    "current_page": 1,
    "total_pages": 1,
    "total_count": 1,
    "per_page": 20
  }
}
```

## Upload Endpoints (Chunked Upload)

### 1. Initialize Upload
**POST** `/uploads/init`

**Headers:**
```http
Authorization: Bearer <jwt_token>
X-Session-Id: 880e8400-e29b-41d4-a716-446655440003
```

**Request Body:**
```json
{
  "sessionId": "880e8400-e29b-41d4-a716-446655440003",
  "fileName": "biopotential_2024-01-15.csv",
  "fileSize": 15728640,
  "chunkSize": 2097152,
  "totalChunks": 8,
  "fileSha256": "sha256hashofthefile..."
}
```

**Response Success (201):**
```json
{
  "uploadId": "990e8400-e29b-41d4-a716-446655440004",
  "sessionId": "880e8400-e29b-41d4-a716-446655440003",
  "status": "initialized",
  "chunkUrls": [
    "https://api.cardioguardian.com/api/v1/uploads/chunk"
  ]
}
```

### 2. Upload Chunk
**PUT** `/uploads/chunk`

**Headers:**
```http
Authorization: Bearer <jwt_token>
Content-Type: application/octet-stream
Upload-Id: 990e8400-e29b-41d4-a716-446655440004
Session-Id: 880e8400-e29b-41d4-a716-446655440003
Chunk-Index: 0
Chunk-Size: 2097152
Chunk-Sha256: sha256hashofchunk...
```

**Request Body:** Binary chunk data

**Response Success (200):**
```json
{
  "ok": true,
  "chunk_index": 0,
  "upload_id": "990e8400-e29b-41d4-a716-446655440004"
}
```

### 3. Complete Upload
**POST** `/uploads/complete`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Request Body:**
```json
{
  "uploadId": "990e8400-e29b-41d4-a716-446655440004",
  "sessionId": "880e8400-e29b-41d4-a716-446655440003"
}
```

**Response Success (200):**
```json
{
  "upload": {
    "id": "990e8400-e29b-41d4-a716-446655440004",
    "status": "completed",
    "file_url": "https://storage.cardioguardian.com/uploads/880e8400/biopotential_2024-01-15.csv",
    "file_size": 15728640,
    "checksum_verified": true
  }
}
```

## User Profile Endpoints

### 1. Get Profile
**GET** `/profile`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Response Success (200):**
```json
{
  "user": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "email": "patient@example.com",
    "name": "John Doe",
    "phone": "+6281234567890",
    "created_at": "2024-01-01T00:00:00Z",
    "total_sessions": 15,
    "last_session": "2024-01-15T09:30:00Z"
  }
}
```

### 2. Update Profile
**PUT** `/profile`

**Headers:**
```http
Authorization: Bearer <jwt_token>
```

**Request Body:**
```json
{
  "user": {
    "name": "John Doe Updated",
    "phone": "+6289876543210"
  }
}
```

**Response Success (200):**
```json
{
  "user": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "email": "patient@example.com",
    "name": "John Doe Updated",
    "phone": "+6289876543210"
  }
}
```

## Error Handling

### Common Error Codes
```json
{
  "TOKEN_EXPIRED": "JWT token has expired",
  "INVALID_TOKEN": "Invalid JWT token",
  "UNAUTHORIZED": "Authentication required",
  "FORBIDDEN": "Access denied",
  "NOT_FOUND": "Resource not found",
  "VALIDATION_ERROR": "Input validation failed",
  "RATE_LIMIT_EXCEEDED": "Too many requests",
  "SERVER_ERROR": "Internal server error"
}
```

### Rate Limiting
- Authentication endpoints: 5 requests per minute per IP
- Upload endpoints: 10 requests per minute per user
- Other endpoints: 100 requests per minute per user

### HTTP Status Codes
- `200 OK`: Success
- `201 Created`: Resource created successfully
- `400 Bad Request`: Invalid request parameters
- `401 Unauthorized`: Authentication required or failed
- `403 Forbidden`: Access denied
- `404 Not Found`: Resource not found
- `422 Unprocessable Entity`: Validation errors
- `429 Too Many Requests`: Rate limit exceeded
- `500 Internal Server Error`: Server error

## WebSocket Support (Optional)

Untuk real-time upload progress, gunakan WebSocket:

**Connect to:** `wss://api.cardioguardian.com/cable`

**Subscribe to channel:** `UploadChannel` dengan parameter:
```json
{
  "channel": "UploadChannel",
  "session_id": "880e8400-e29b-41d4-a716-446655440003"
}
```

**Events:**
- `upload_progress`: Progress update setiap chunk
- `upload_completed`: Upload selesai
- `upload_failed`: Upload gagal
- `session_ended`: Session berakhir