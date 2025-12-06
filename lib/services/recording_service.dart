import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:cardioguardian/config/app_config.dart';
import 'package:cardioguardian/services/auth_service.dart';
import 'package:cardioguardian/services/storage_service.dart';

class RecordingService {
  final Dio _dio;
  final AuthService _authService;
  final StorageService _storageService;

  RecordingService()
    : _dio = Dio(
        BaseOptions(
          baseUrl: AppConfig.baseUrl,
          connectTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
          sendTimeout: const Duration(seconds: 60),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      ),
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
          print('');
          print('=' * 80);
          print('🌐 RECORDING SERVICE REQUEST');
          print('=' * 80);
          print('📍 Method: ${options.method}');
          print('📍 URL: ${options.uri}');
          print('📍 Base URL: ${options.baseUrl}');
          print('📍 Path: ${options.path}');
          print('📤 Headers: ${options.headers}');
          if (options.data != null) {
            print('📦 Request Body: ${jsonEncode(options.data)}');
          }
          print('=' * 80);
          print('');
          return handler.next(options);
        },
        onResponse: (response, handler) async {
          print('');
          print('=' * 80);
          print('✅ RECORDING SERVICE RESPONSE');
          print('=' * 80);
          print('📍 URL: ${response.requestOptions.uri}');
          print('📊 Status Code: ${response.statusCode}');
          print('📥 Response Headers: ${response.headers}');
          print('📦 Response Body: ${jsonEncode(response.data)}');
          print('=' * 80);
          print('');
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          print('');
          print('=' * 80);
          print('❌ RECORDING SERVICE ERROR');
          print('=' * 80);
          print('❌ Error Type: ${error.type}');
          print('❌ Error Message: ${error.message}');
          print('📍 Request URL: ${error.requestOptions.uri}');
          print('📍 Request Method: ${error.requestOptions.method}');
          if (error.requestOptions.data != null) {
            print('📦 Request Body: ${jsonEncode(error.requestOptions.data)}');
          }
          if (error.response != null) {
            print('📊 Response Status: ${error.response?.statusCode}');
            print('📥 Response Headers: ${error.response?.headers}');
            print('📦 Response Data: ${error.response?.data}');
          } else {
            print('❌ No response received from server');
            print('❌ Possible causes:');
            print('   - Server not running');
            print('   - Network connection issue');
            print('   - Firewall blocking connection');
            print('   - Wrong IP address or port');
          }
          print('=' * 80);
          print('');
          return handler.next(error);
        },
      ),
    );
  }

  /// Spesifikasi Payload untuk memulai recording
  /// Format payload yang dikirim ke Rails API:
  /// {
  ///   "recording": {
  ///     "user_id": "id_user_yang_login",
  ///     "device_id": "device_id_yang_terhubung",
  ///     "qr_session_id": "session_id_dari_qr_code_validation",
  ///     "start_time": "2024-01-01T12:00:00Z",
  ///     "metadata": {
  ///       "location": "lokasi_recording",
  ///       "notes": "catatan_tambahan",
  ///       "recording_type": "measurement/observation"
  ///     }
  ///   }
  /// }
  Future<Map<String, dynamic>> startRecording({
    required String deviceId,
    required String qrSessionId,
    String? location,
    String? notes,
    String recordingType = 'measurement',
  }) async {
    try {
      final user = await _authService.getCurrentUser();
      final startTime = DateTime.now().toUtc().toIso8601String();

      final payload = {
        'recording': {
          'user_id': user?.id ?? '',
          'device_id': deviceId,
          'qr_session_id': qrSessionId,
          'start_time': startTime,
          'metadata': {
            'location': location ?? '',
            'notes': notes ?? '',
            'recording_type': recordingType,
          },
        },
      };

      print('📱 Memulai recording:');
      print('Timestamp: ${DateTime.now().toIso8601String()}');
      print('URL: ${AppConfig.baseUrl}/recordings/start');
      print('Payload: ${jsonEncode(payload)}');

      final response = await _dio.post(
        '/recordings/start',
        data: payload,
      );

      print('✅ Response start recording: ${response.data}');
      print('✅ Status Code: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (response.data != null) {
          // Extract recording_id dari response
          final recordingId = response.data['recording_id']?.toString() ?? 
                              response.data['data']?['recording_id']?.toString() ??
                              response.data['id']?.toString();
          
          final uploadToken = response.data['upload_token'] ?? 
                             response.data['data']?['upload_token'];
          
          return {
            'success': true,
            'data': response.data,
            'recording_id': recordingId,
            'upload_token': uploadToken,
            'message': 'Recording berhasil dimulai',
          };
        }
      }
      
      return {
        'success': false, 
        'message': 'Gagal memulai recording: Status ${response.statusCode}',
      };
    } on DioException catch (e) {
      print('❌ DioException starting recording: ${e.type}');
      print('❌ Message: ${e.message}');
      
      String errorMessage;
      if (e.type == DioExceptionType.connectionTimeout) {
        errorMessage = 'Connection timeout. Pastikan server Rails berjalan di ${AppConfig.baseUrl}';
      } else if (e.type == DioExceptionType.receiveTimeout) {
        errorMessage = 'Server terlalu lama merespons';
      } else if (e.type == DioExceptionType.connectionError) {
        errorMessage = 'Tidak dapat terhubung ke server. Cek IP: ${AppConfig.baseUrl}';
      } else if (e.response != null) {
        // Handle specific error codes
        if (e.response?.statusCode == 422) {
          final errorData = e.response?.data;
          if (errorData is Map && errorData['error'] != null) {
            errorMessage = errorData['error'].toString();
          } else {
            errorMessage = 'QR code sudah digunakan atau tidak valid';
          }
        } else {
          errorMessage = 'Server error: ${e.response?.statusCode} - ${e.response?.data}';
        }
      } else {
        errorMessage = 'Network error: ${e.message}';
      }
      
      return {
        'success': false,
        'message': errorMessage,
        'error_type': e.type.toString(),
      };
    } catch (e) {
      print('❌ Error starting recording: $e');
      return {
        'success': false,
        'message': 'Gagal memulai recording: ${e.toString()}',
      };
    }
  }

  /// Spesifikasi Payload untuk mengirim data recording
  /// Format payload yang dikirim ke Rails API (sesuai spec webapp):
  /// {
  ///   "recording_id": 1,
  ///   "batch_data": {
  ///     "batch_sequence": 0,
  ///     "start_timestamp": "2025-11-22T10:30:00.000Z",
  ///     "end_timestamp": "2025-11-22T10:30:10.000Z",
  ///     "sample_rate": 500.0,
  ///     "samples": [512, 515, 518, 520, ...]  // 5000 values for 10 seconds
  ///   }
  /// }
  Future<Map<String, dynamic>> sendRecordingData({
    required String recordingId,
    required Map<String, dynamic> batchData,
    int? batchSequence,
  }) async {
    try {
      // Ensure batch_data has all required fields
      final payload = {
        'recording_id': int.tryParse(recordingId) ?? recordingId,
        'batch_data': {
          'batch_sequence': batchSequence ?? batchData['batch_sequence'] ?? 0,
          'start_timestamp':
              batchData['start_timestamp'] ??
              DateTime.now().toUtc().toIso8601String(),
          'end_timestamp':
              batchData['end_timestamp'] ??
              DateTime.now().toUtc().toIso8601String(),
          'sample_rate': batchData['sample_rate'] ?? 400.0, // Default 400 Hz (Arduino target)
          'unit': batchData['unit'] ?? 'millivolts',
          'samples': batchData['samples'] ?? [],
        },
      };

      print('📱 Mengirim batch data recording:');
      print('URL: ${AppConfig.baseUrl}/recordings/data');
      print('Recording ID: $recordingId');
      final batchDataMap = payload['batch_data'] as Map<String, dynamic>;
      print('Batch sequence: ${batchDataMap['batch_sequence']}');
      print('Sample count: ${(batchDataMap['samples'] as List).length}');
      print('Start time: ${batchDataMap['start_timestamp']}');
      print('End time: ${batchDataMap['end_timestamp']}');
      print('Sample rate: ${batchDataMap['sample_rate']}');
      print('Unit: ${batchDataMap['unit']}');
      
      // Print sample data untuk debug (first 5 dan last 5)
      final samples = batchDataMap['samples'] as List;
      if (samples.isNotEmpty) {
        final firstSamples = samples.take(5).toList();
        final lastSamples = samples.length > 5 
            ? samples.skip(samples.length - 5).toList() 
            : [];
        print('First 5 samples: $firstSamples');
        if (lastSamples.isNotEmpty) {
          print('Last 5 samples: $lastSamples');
        }
      }

      final response = await _dio.post(
        '/recordings/data',
        data: payload,
      );

      print('✅ Response send recording data: ${response.data}');

      if (response.statusCode == 200 && response.data != null) {
        return {
          'success': true,
          'data': response.data,
          'message': 'Batch data berhasil dikirim',
        };
      } else {
        return {'success': false, 'message': 'Gagal mengirim batch data'};
      }
    } catch (e) {
      print('❌ Error sending batch data: $e');
      return {
        'success': false,
        'message': 'Gagal mengirim batch data: ${e.toString()}',
      };
    }
  }

  /// Spesifikasi Payload untuk mengakhiri recording
  /// Format payload yang dikirim ke Rails API:
  /// {
  ///   "recording": {
  ///     "recording_id": "id_recording_yang_aktif",
  ///     "end_time": "2024-01-01T12:30:00Z",
  ///     "summary": {
  ///       "duration": 1800,
  ///       "total_batches": 180,
  ///       "total_samples": 900000
  ///     }
  ///   }
  /// }
  Future<Map<String, dynamic>> stopRecording({
    required String recordingId,
    Map<String, dynamic>? summary,
  }) async {
    try {
      final endTime = DateTime.now().toUtc().toIso8601String();

      final payload = {
        'recording': {
          'recording_id': recordingId,
          'end_time': endTime,
          'summary': summary ?? {},
        },
      };

      print('📱 Mengakhiri recording:');
      print('URL: ${AppConfig.baseUrl}/recordings/stop');
      print('Payload: ${jsonEncode(payload)}');

      final response = await _dio.post(
        '/recordings/stop',
        data: payload,
      );

      print('✅ Response stop recording: ${response.data}');

      if (response.statusCode == 200 && response.data != null) {
        return {
          'success': true,
          'data': response.data,
          'message': 'Recording berhasil diakhiri',
        };
      } else {
        return {'success': false, 'message': 'Gagal mengakhiri recording'};
      }
    } catch (e) {
      print('❌ Error stopping recording: $e');
      return {
        'success': false,
        'message': 'Gagal mengakhiri recording: ${e.toString()}',
      };
    }
  }

  /// Fungsi untuk mendapatkan history recording
  Future<Map<String, dynamic>> getRecordingHistory() async {
    try {
      final user = await _authService.getCurrentUser();
      
      if (user == null) {
        return {
          'success': false,
          'message': 'User tidak ditemukan. Silakan login kembali.',
        };
      }

      print('📱 Getting recording history for user: ${user.id}');
      
      final response = await _dio.get(
        '/recordings',
        queryParameters: {
          'status': 'completed', // Hanya ambil recording yang sudah selesai
        },
      );

      print('✅ Response get recording history: ${response.data}');

      if (response.statusCode == 200 && response.data != null) {
        // API mengembalikan 'sessions' bukan 'recordings'
        final sessions = response.data['sessions'] ?? [];
        
        return {
          'success': true,
          'recordings': sessions, // Tetap gunakan key 'recordings' untuk kompatibilitas
          'meta': response.data['meta'],
        };
      } else {
        return {
          'success': false,
          'message': 'Gagal mendapatkan history recording',
        };
      }
    } on DioException catch (e) {
      print('❌ DioException getting recording history: ${e.type}');
      print('❌ Message: ${e.message}');
      
      String errorMessage;
      if (e.response?.statusCode == 401) {
        errorMessage = 'Sesi login expired. Silakan login kembali.';
      } else if (e.response != null) {
        errorMessage = 'Server error: ${e.response?.statusCode} - ${e.response?.data}';
      } else if (e.type == DioExceptionType.connectionError) {
        errorMessage = 'Tidak dapat terhubung ke server. Cek koneksi internet.';
      } else {
        errorMessage = 'Network error: ${e.message}';
      }
      
      return {
        'success': false,
        'message': errorMessage,
      };
    } catch (e) {
      print('❌ Error getting recording history: $e');
      return {
        'success': false,
        'message': 'Gagal mendapatkan history recording: ${e.toString()}',
      };
    }
  }
}
