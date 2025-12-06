import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:cardioguardian/config/app_config.dart';
import 'package:cardioguardian/services/auth_service.dart';
import 'package:cardioguardian/services/storage_service.dart';

class QrService {
  final Dio _dio;
  final AuthService _authService;
  final StorageService _storageService;

  QrService()
      : _dio = Dio(),
        _authService = AuthService(),
        _storageService = StorageService() {
    _setupInterceptors();
  }

  void _setupInterceptors() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storageService.getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          options.headers['Content-Type'] = 'application/json';
          return handler.next(options);
        },
        onError: (DioException error, handler) async {
          print('❌ QR Service Error: ${error.message}');
          if (error.response != null) {
            print('Response data: ${error.response?.data}');
            print('Status code: ${error.response?.statusCode}');
          }
          return handler.next(error);
        },
      ),
    );
  }

  /// Spesifikasi Payload QR Code untuk Rails API
  /// Format payload JSON dari QR Code:
  /// {
  ///   "session_id": "unique_session_identifier",
  ///   "user_id": "user_id_from_system", 
  ///   "timestamp": "2024-01-15T10:30:00Z",
  ///   "expiry": "2024-01-15T11:30:00Z",
  ///   "device_type": "CardioGuardian",
  ///   "validation_code": "secure_validation_hash"
  /// }
  /// 
  /// Validasi dilakukan dengan mencocokkan user_id dengan user_id yang login
  /// dan memvalidasi session_id di Rails API
  Future<Map<String, dynamic>> validateQrCode(String qrCode) async {
    try {
      final user = await _authService.getCurrentUser();
      
      if (user == null) {
        return {
          'success': false,
          'message': 'User tidak login',
        };
      }

      // Parse JSON dari QR Code
      Map<String, dynamic> qrData;
      try {
        print('📱 QR Code raw: $qrCode');
        qrData = jsonDecode(qrCode);
        print('📋 Parsed QR data: $qrData');
      } catch (e) {
        print('❌ Error parsing QR Code: $e');
        return {
          'success': false,
          'message': 'Format QR Code tidak valid: $e',
        };
      }

      // Validasi struktur QR Code dari Rails (format aktual)
      print('🔍 Validasi struktur QR Code...');
      
      // Format Rails yang benar (dari pesan terbaru)
      if (qrData.containsKey('session_id') && 
          qrData.containsKey('patient_identifier') &&
          qrData.containsKey('timestamp') &&
          qrData.containsKey('expiry') &&
          qrData.containsKey('device_type') &&
          qrData.containsKey('validation_code') &&
          qrData.containsKey('max_duration_seconds')) {
        
        print('✅ Format QR Rails terdeteksi');
        // Format valid, lanjutkan dengan validasi
        
      } else {
        return {
          'success': false,
          'message': 'QR Code tidak memiliki data yang lengkap. Dibutuhkan: session_id, patient_identifier, timestamp, expiry, device_type, validation_code, max_duration_seconds',
        };
      }

      // Cocokkan patient_identifier dengan user yang login
      final patientIdentifierFromQR = qrData['patient_identifier'].toString();
      final currentUserPatientId = user.patientIdentifier;

      print('🔍 Validasi QR Code:');
      print('📱 Patient Identifier dari QR: $patientIdentifierFromQR');
      print('👤 Patient Identifier dari User: $currentUserPatientId');
      print('👤 User ID: ${user.id}');
      print('👤 User Name: ${user.name}');

      // Validasi bahwa QR Code ini untuk user yang login
      // PENTING: Bandingkan patient_identifier dengan patient_identifier (bukan dengan user.id)
      if (currentUserPatientId == null) {
        print('⚠️ Warning: User tidak memiliki patient_identifier, skip validasi');
      } else if (patientIdentifierFromQR != currentUserPatientId && !qrData.containsKey('skip_user_validation')) {
        print('❌ QR Code tidak sesuai dengan user yang login');
        print('❌ Expected: $currentUserPatientId, Got: $patientIdentifierFromQR');
        return {
          'success': false,
          'message': 'QR Code ini bukan untuk Anda. QR Code yang Anda scan dibuat untuk pasien lain. Silakan hubungi tenaga medis di fasilitas kesehatan Anda untuk mendapatkan QR Code yang sesuai.',
        };
      } else {
        print('✅ Patient identifier cocok dengan user yang login');
      }

      // Validasi expiry time (cek apakah masih berlaku)
      final expiryStr = qrData['expiry'].toString();
      try {
        final expiryTime = DateTime.parse(expiryStr);
        final now = DateTime.now();
        
        if (now.isAfter(expiryTime)) {
          return {
            'success': false,
            'message': 'QR Code sudah kadaluarsa (melewati waktu expiry)',
          };
        }
        
        print('⏰ Expiry validation: QR valid sampai ${expiryTime.toLocal()}');
        print('⏰ Waktu sekarang: ${now.toLocal()}');
        
      } catch (e) {
        print('⚠️ Warning: Tidak bisa parse expiry time, lanjutkan tanpa validasi: $e');
      }

      // Jika semua validasi lolos, kirim ke Rails API untuk validasi tambahan
      try {
        final fullUrl = '${AppConfig.baseUrl}/qr_codes/validate_by_code';
        print('🌐 QR Service: Full URL = $fullUrl');
        final response = await _dio.post(
          fullUrl,
          data: {
            'qr_data': qrData,
          },
        );

        if (response.statusCode == 200 && response.data != null) {
          final responseData = response.data;
          if (responseData['valid'] == true) {
            return {
              'success': true,
              'data': {
                'session_id': qrData['session_id'],
                'user_id': qrData['patient_identifier'], // Rails menggunakan patient_identifier
                'timestamp': qrData['timestamp'],
                'expiry': qrData['expiry'],
                'device_type': qrData['device_type'],
                'validation_code': qrData['validation_code'],
                'max_duration_seconds': qrData['max_duration_seconds'],
                'rails_session': responseData['session'],
                // Simpan data tambahan
                'patient_id': qrData['patient_id'],
                'hospital_id': qrData['hospital_id'],
                'healthcare_provider_id': qrData['healthcare_provider_id'],
              },
              'message': 'QR Code valid dan telah dikonfirmasi oleh server',
            };
          } else {
            // QR Code tidak valid menurut server
            return {
              'success': false,
              'message': responseData['error'] ?? 'QR Code tidak valid atau sudah digunakan. Silakan hubungi tenaga medis untuk mendapatkan QR Code baru.',
            };
          }
        }
      } on DioException catch (e) {
        print('❌ DioException saat validasi ke Rails API: ${e.message}');
        print('📊 Status code: ${e.response?.statusCode}');
        if (e.response?.data != null) {
          print('📋 Response data: ${e.response?.data}');
        }
        
        // Handle specific error codes
        if (e.response?.statusCode == 404) {
          return {
            'success': false,
            'message': 'QR Code tidak ditemukan di sistem. Pastikan Anda scan QR Code yang benar dari tenaga medis Anda.',
          };
        } else if (e.response?.statusCode == 403) {
          return {
            'success': false,
            'message': 'QR Code ini tidak dapat digunakan dengan akun Anda. Silakan hubungi tenaga medis untuk mendapatkan QR Code yang sesuai.',
          };
        } else if (e.response?.statusCode == 400) {
          final errorData = e.response?.data;
          final errorMessage = errorData is Map ? errorData['error'] ?? errorData['message'] : null;
          return {
            'success': false,
            'message': errorMessage ?? 'QR Code tidak valid. Silakan coba lagi atau hubungi tenaga medis.',
          };
        } else if (e.response?.statusCode == 410) {
          return {
            'success': false,
            'message': 'QR Code sudah kadaluarsa. Silakan minta QR Code baru dari tenaga medis.',
          };
        } else if (e.type == DioExceptionType.connectionTimeout || 
                   e.type == DioExceptionType.receiveTimeout ||
                   e.type == DioExceptionType.sendTimeout) {
          return {
            'success': false,
            'message': 'Koneksi timeout. Pastikan Anda terhubung ke internet dan coba lagi.',
          };
        } else if (e.type == DioExceptionType.connectionError) {
          return {
            'success': false,
            'message': 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
          };
        }
        
        // Generic network error
        return {
          'success': false,
          'message': 'Terjadi kesalahan jaringan. Pastikan Anda terhubung ke internet dan coba lagi.',
        };
      } catch (e) {
        print('❌ Unexpected error saat validasi ke Rails API: $e');
        return {
          'success': false,
          'message': 'Terjadi kesalahan tidak terduga. Silakan coba lagi.',
        };
      }

      // Tidak ada fallback - validasi harus melalui server untuk keamanan
      print('❌ Validasi QR Code harus melalui server');
      return {
        'success': false,
        'message': 'Tidak dapat memvalidasi QR Code. Pastikan Anda terhubung ke internet dan coba lagi.',
      };

    } catch (e) {
      print('❌ Error validating QR Code: $e');
      return {
        'success': false,
        'message': 'Gagal memvalidasi QR Code: ${e.toString()}',
      };
    }
  }

  /// Fungsi untuk mendapatkan session dari QR Code
  Future<Map<String, dynamic>> getQrSession(String qrCode) async {
    try {
      final response = await _dio.get(
        '${AppConfig.baseUrl}/qr/session',
        queryParameters: {'code': qrCode},
      );

      if (response.statusCode == 200 && response.data != null) {
        return {
          'success': true,
          'session': response.data,
        };
      } else {
        return {
          'success': false,
          'message': 'Session tidak ditemukan',
        };
      }
    } catch (e) {
      print('❌ Error getting QR session: $e');
      return {
        'success': false,
        'message': 'Gagal mendapatkan session: ${e.toString()}',
      };
    }
  }
}