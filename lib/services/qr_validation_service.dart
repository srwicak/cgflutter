import 'dart:convert';
import 'package:dio/dio.dart';
import 'auth_service.dart';
import '../config/app_config.dart';

class QRValidationService {
  final Dio _dio;
  final AuthService _authService;
  
  QRValidationService({Dio? dio, AuthService? authService})
    : _dio = dio ?? Dio(),
      _authService = authService ?? AuthService();

  // Validate QR code with server
  Future<QRValidationResult> validateQRCode(String code) async {
    try {
      print('🔍 QR Validation Service: Starting validation');
      print('📱 QR Code input: ${code.substring(0, code.length > 50 ? 50 : code.length)}...');
      
      final token = await _authService.getToken();
      if (token == null) {
        print('❌ QR Validation Service: Not authenticated');
        return QRValidationResult.error('Not authenticated');
      }

      // Parse QR code JSON untuk validasi lokal
      Map<String, dynamic> qrData;
      try {
        qrData = jsonDecode(code);
        print('📋 QR Validation Service: Parsed data successfully');
        print('📊 QR Data: $qrData');
      } catch (e) {
        print('❌ QR Validation Service: Invalid JSON format - $e');
        return QRValidationResult.error('Invalid QR code format');
      }

      // Validasi format Rails
      if (!qrData.containsKey('session_id') || 
          !qrData.containsKey('patient_identifier') ||
          !qrData.containsKey('timestamp') ||
          !qrData.containsKey('expiry') ||
          !qrData.containsKey('device_type') ||
          !qrData.containsKey('validation_code') ||
          !qrData.containsKey('max_duration_seconds')) {
        print('❌ QR Validation Service: Missing required fields');
        return QRValidationResult.error('QR code format is incomplete');
      }

      // Validasi expiry time
      try {
        final expiryTime = DateTime.parse(qrData['expiry'].toString());
        if (DateTime.now().isAfter(expiryTime)) {
          print('❌ QR Validation Service: QR code expired at $expiryTime');
          return QRValidationResult.error('QR code has expired');
        }
        print('⏰ QR Validation Service: Expiry validation passed');
      } catch (e) {
        print('❌ QR Validation Service: Invalid expiry time - $e');
        return QRValidationResult.error('Invalid expiry time format');
      }

      print('🔄 QR Validation Service: Sending to Rails API...');
      final fullUrl = '${AppConfig.baseUrl}/qr_codes/validate_by_code';
      print('🌐 QR Validation Service: Full URL = $fullUrl');
      print('📦 QR Validation Service: Request data = ${jsonEncode({'qr_code': qrData})}');
      final response = await _dio.post(
        fullUrl,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
        data: {
          'qr_code': qrData,
        },
      );

      print('✅ QR Validation Service: Rails API response received');
      print('📊 Response status: ${response.statusCode}');
      print('📋 Response data: ${response.data}');

      if (response.statusCode == 200) {
        // Rails API mengembalikan 200 OK untuk QR code yang valid
        // Kita anggap valid dan buat data dummy untuk kompatibilitas
        print('🎉 QR Validation Service: QR code validated successfully');
        return QRValidationResult.success(
          QRValidationData(
            qrCode: QRCode(
              id: qrData['session_id'],
              code: code,
              validFrom: DateTime.parse(qrData['timestamp']),
              validUntil: DateTime.parse(qrData['expiry']),
              maxDurationMinutes: (qrData['max_duration_seconds'] as int) ~/ 60,
              isUsed: false,
            ),
            sessionInfo: SessionInfo(
              canStart: true,
              durationMinutes: (qrData['max_duration_seconds'] as int) ~/ 60,
            ),
            healthcareProvider: HealthcareProvider(
              id: 'rails_provider',
              name: 'Healthcare Provider',
            ),
          ),
        );
      } else {
        print('❌ QR Validation Service: Invalid response status ${response.statusCode}');
        return QRValidationResult.error(
          'Invalid QR code',
        );
      }
    } on DioException catch (e) {
      print('💥 QR Validation Service: DioException occurred');
      print('📄 Error: ${e.message}');
      print('� Error type: ${e.type}');
      print('📊 Status code: ${e.response?.statusCode}');
      if (e.response?.data != null) {
        print('📋 Response data: ${e.response?.data}');
      }
      
      // Handle specific HTTP status codes
      if (e.response?.statusCode == 404) {
        return QRValidationResult.error(
          'QR Code tidak ditemukan di sistem. Pastikan Anda scan QR Code yang benar dari tenaga medis Anda.',
        );
      } else if (e.response?.statusCode == 403) {
        return QRValidationResult.error(
          'QR Code ini tidak dapat digunakan dengan akun Anda. Silakan hubungi tenaga medis untuk mendapatkan QR Code yang sesuai.',
        );
      } else if (e.response?.statusCode == 400) {
        final errorData = e.response?.data;
        final errorMessage = errorData is Map ? errorData['error'] ?? errorData['message'] : null;
        return QRValidationResult.error(
          errorMessage ?? 'QR Code tidak valid. Silakan coba lagi atau hubungi tenaga medis.',
        );
      } else if (e.response?.statusCode == 410) {
        return QRValidationResult.error(
          'QR Code sudah kadaluarsa. Silakan minta QR Code baru dari tenaga medis.',
        );
      }
      
      // Handle connection errors
      if (e.type == DioExceptionType.connectionTimeout) {
        return QRValidationResult.error(
          'Koneksi timeout. Pastikan Anda terhubung ke internet dan coba lagi.',
        );
      } else if (e.type == DioExceptionType.receiveTimeout) {
        return QRValidationResult.error(
          'Server tidak merespons. Pastikan koneksi internet Anda stabil dan coba lagi.',
        );
      } else if (e.type == DioExceptionType.sendTimeout) {
        return QRValidationResult.error(
          'Gagal mengirim data. Periksa koneksi internet Anda dan coba lagi.',
        );
      } else if (e.type == DioExceptionType.connectionError) {
        return QRValidationResult.error(
          'Tidak dapat terhubung ke server. Periksa koneksi internet Anda atau server mungkin sedang offline.',
        );
      } else if (e.type == DioExceptionType.badResponse) {
        return QRValidationResult.error(
          'Server memberikan respons yang tidak valid. Silakan coba lagi nanti.',
        );
      } else if (e.type == DioExceptionType.cancel) {
        return QRValidationResult.error(
          'Validasi dibatalkan.',
        );
      }
      
      // Generic network error
      return QRValidationResult.error(
        'Terjadi kesalahan jaringan. Pastikan Anda terhubung ke internet dan coba lagi.',
      );
    } catch (e) {
      print('💥 QR Validation Service: Unexpected error - $e');
      return QRValidationResult.error(
        'Terjadi kesalahan tidak terduga. Silakan coba lagi atau hubungi tenaga medis jika masalah berlanjut.',
      );
    }
  }

  // Create session after QR validation
  Future<SessionResult> createSession({
    required String qrCodeId,
    required String deviceId,
    required String deviceName,
  }) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        return SessionResult.error('Not authenticated');
      }

      final response = await _dio.post(
        '${AppConfig.baseUrl}/recordings/start',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
          },
        ),
        data: {
          'qr_code_code': qrCodeId,
          'device_id': deviceId,
          'device_name': deviceName,
        },
      );

      final sessionData = response.data['session'];
      final uploadCredentials = response.data['upload_credentials'];

      return SessionResult.success(
        Session.fromJson(sessionData),
        uploadCredentials['upload_token'],
      );
    } catch (e) {
      return SessionResult.error('Failed to create session: ${e.toString()}');
    }
  }
}

// Data models
class QRValidationResult {
  final bool success;
  final QRValidationData? data;
  final String? error;

  QRValidationResult.success(this.data)
    : success = true, error = null;

  QRValidationResult.error(this.error)
    : success = false, data = null;
}

class QRValidationData {
  final QRCode qrCode;
  final SessionInfo sessionInfo;
  final HealthcareProvider healthcareProvider;

  QRValidationData({
    required this.qrCode,
    required this.sessionInfo,
    required this.healthcareProvider,
  });
}

class QRCode {
  final String id;
  final String code;
  final DateTime validFrom;
  final DateTime validUntil;
  final int maxDurationMinutes;
  final bool isUsed;

  QRCode({
    required this.id,
    required this.code,
    required this.validFrom,
    required this.validUntil,
    required this.maxDurationMinutes,
    required this.isUsed,
  });

  factory QRCode.fromJson(Map<String, dynamic> json) {
    return QRCode(
      id: json['id'],
      code: json['code'],
      validFrom: DateTime.parse(json['valid_from']),
      validUntil: DateTime.parse(json['valid_until']),
      maxDurationMinutes: json['max_duration_minutes'],
      isUsed: json['is_used'],
    );
  }

  bool get isExpired => DateTime.now().isAfter(validUntil);
  bool get isValid => !isExpired && !isUsed;
}

class SessionInfo {
  final bool canStart;
  final int durationMinutes;

  SessionInfo({
    required this.canStart,
    required this.durationMinutes,
  });

  factory SessionInfo.fromJson(Map<String, dynamic> json) {
    return SessionInfo(
      canStart: json['can_start'],
      durationMinutes: json['duration_minutes'],
    );
  }
}

class HealthcareProvider {
  final String id;
  final String name;

  HealthcareProvider({
    required this.id,
    required this.name,
  });

  factory HealthcareProvider.fromJson(Map<String, dynamic> json) {
    return HealthcareProvider(
      id: json['id'],
      name: json['name'],
    );
  }
}

class Session {
  final String id;
  final String userId;
  final String qrCodeId;
  final String status;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final int? durationMinutes;
  final DateTime createdAt;

  Session({
    required this.id,
    required this.userId,
    required this.qrCodeId,
    required this.status,
    this.startedAt,
    this.endedAt,
    this.durationMinutes,
    required this.createdAt,
  });

  factory Session.fromJson(Map<String, dynamic> json) {
    return Session(
      id: json['id'],
      userId: json['user_id'],
      qrCodeId: json['qr_code_id'],
      status: json['status'],
      startedAt: json['started_at'] != null 
        ? DateTime.parse(json['started_at']) 
        : null,
      endedAt: json['ended_at'] != null 
        ? DateTime.parse(json['ended_at']) 
        : null,
      durationMinutes: json['duration_minutes'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

class SessionResult {
  final bool success;
  final Session? session;
  final String? uploadToken;
  final String? error;

  SessionResult.success(this.session, this.uploadToken)
    : success = true, error = null;

  SessionResult.error(this.error)
    : success = false, session = null, uploadToken = null;
}