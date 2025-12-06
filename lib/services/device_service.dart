import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:cardioguardian/config/app_config.dart';
import 'package:cardioguardian/services/auth_service.dart';
import 'package:cardioguardian/services/storage_service.dart';

class DeviceService {
  final Dio _dio;
  final AuthService _authService;
  final StorageService _storageService;

  DeviceService()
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
          print('❌ Device Service Error: ${error.message}');
          if (error.response != null) {
            print('Response data: ${error.response?.data}');
            print('Status code: ${error.response?.statusCode}');
          }
          return handler.next(error);
        },
      ),
    );
  }

  /// Spesifikasi Payload untuk scan device
  /// Format payload yang dikirim ke Rails API:
  /// {
  ///   "device": {
  ///     "device_id": "string_device_id_dari_scan",
  ///     "user_id": "id_user_yang_login",
  ///     "qr_session_id": "session_id_dari_qr_code_validation",
  ///     "device_info": {
  ///       "platform": "android/ios",
  ///       "app_version": "1.0.0",
  ///       "device_model": "model_perangkat",
  ///       "bluetooth_address": "mac_address_jika_tersedia"
  ///     }
  ///   }
  /// }
  Future<Map<String, dynamic>> scanDevice({
    required String deviceId,
    required String qrSessionId,
    String? bluetoothAddress,
  }) async {
    try {
      final user = await _authService.getCurrentUser();
      final deviceInfo = await _getDeviceInfo(bluetoothAddress);
      
      final payload = {
        'device': {
          'device_id': deviceId,
          'user_id': user?.id ?? '',
          'qr_session_id': qrSessionId,
          'device_info': deviceInfo,
        }
      };

      print('📱 Mengirim payload scan device:');
      print('URL: ${AppConfig.baseUrl}/devices/scan');
      print('Payload: ${jsonEncode(payload)}');

      final response = await _dio.post(
        '${AppConfig.baseUrl}/devices/scan',
        data: payload,
      );

      print('✅ Response scan device: ${response.data}');
      
      if (response.statusCode == 200 && response.data != null) {
        return {
          'success': true,
          'data': response.data,
          'message': 'Device berhasil discan',
        };
      } else {
        return {
          'success': false,
          'message': 'Gagal scan device',
        };
      }
    } catch (e) {
      print('❌ Error scanning device: $e');
      return {
        'success': false,
        'message': 'Gagal scan device: ${e.toString()}',
      };
    }
  }

  /// Fungsi untuk mendapatkan daftar device yang terhubung
  Future<Map<String, dynamic>> getConnectedDevices() async {
    try {
      final user = await _authService.getCurrentUser();
      
      final response = await _dio.get(
        '${AppConfig.baseUrl}/devices',
        queryParameters: {'user_id': user?.id},
      );

      print('✅ Response get devices: ${response.data}');
      
      if (response.statusCode == 200 && response.data != null) {
        return {
          'success': true,
          'devices': response.data['devices'] ?? [],
        };
      } else {
        return {
          'success': false,
          'message': 'Gagal mendapatkan daftar device',
        };
      }
    } catch (e) {
      print('❌ Error getting devices: $e');
      return {
        'success': false,
        'message': 'Gagal mendapatkan daftar device: ${e.toString()}',
      };
    }
  }

  /// Fungsi untuk menghubungkan ke device
  Future<Map<String, dynamic>> connectToDevice(String deviceId) async {
    try {
      final payload = {
        'device_id': deviceId,
      };

      print('📱 Mencoba connect ke device: $deviceId');

      final response = await _dio.post(
        '${AppConfig.baseUrl}/devices/connect',
        data: payload,
      );

      print('✅ Response connect device: ${response.data}');
      
      if (response.statusCode == 200 && response.data != null) {
        return {
          'success': true,
          'data': response.data,
          'message': 'Berhasil terhubung ke device',
        };
      } else {
        return {
          'success': false,
          'message': 'Gagal terhubung ke device',
        };
      }
    } catch (e) {
      print('❌ Error connecting to device: $e');
      return {
        'success': false,
        'message': 'Gagal terhubung ke device: ${e.toString()}',
      };
    }
  }

  /// Fungsi untuk mendapatkan informasi device
  Future<Map<String, String>> _getDeviceInfo(String? bluetoothAddress) async {
    return {
      'platform': 'android',
      'app_version': '1.0.0',
      'device_model': 'Mobile Device',
      'bluetooth_address': bluetoothAddress ?? '',
    };
  }
}