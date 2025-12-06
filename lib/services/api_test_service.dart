import 'package:dio/dio.dart';
import '../config/app_config.dart';

class ApiTestService {
  final Dio _dio;
  
  ApiTestService({Dio? dio}) : _dio = dio ?? Dio();
  
  // Test basic connectivity
  Future<ApiTestResult> testConnection() async {
    try {
      print('🧪 Testing connection to: ${AppConfig.baseUrl}');
      
      // Test root endpoint
      final response = await _dio.get(
        AppConfig.baseUrl,
        options: Options(
          receiveTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 10),
        ),
      );
      
      print('✅ Connection test response: ${response.statusCode}');
      print('📊 Response data: ${response.data}');
      
      return ApiTestResult.success(
        'Connected successfully',
        statusCode: response.statusCode,
        responseData: response.data,
      );
    } on DioException catch (e) {
      print('❌ Connection test failed: ${e.type}');
      print('📡 Status: ${e.response?.statusCode}');
      print('📄 Error: ${e.message}');
      
      String errorMessage;
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        errorMessage = 'Connection timeout. Check your network or server URL';
      } else if (e.type == DioExceptionType.connectionError) {
        errorMessage = 'Cannot connect to server. Check server URL and network';
      } else if (e.type == DioExceptionType.badResponse) {
        errorMessage = 'Server responded with error: ${e.response?.statusCode}';
      } else {
        errorMessage = 'Connection error: ${e.message}';
      }
      
      return ApiTestResult.error(errorMessage);
    } catch (e) {
      print('❌ Unexpected error: $e');
      return ApiTestResult.error('Unexpected error: $e');
    }
  }
  
  // Test auth endpoints
  Future<ApiTestResult> testAuthEndpoints() async {
    try {
      print('🧪 Testing auth endpoints...');
      
      // Test login endpoint (with dummy data)
      final loginResponse = await _dio.post(
        '${AppConfig.baseUrl}/auth/login',
        data: {
          'auth': {
            'email': 'test@example.com',
            'password': 'wrongpassword',
          }
        },
        options: Options(
          validateStatus: (status) => true, // Accept all status codes
          receiveTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 10),
        ),
      );
      
      print('✅ Login endpoint test: ${loginResponse.statusCode}');
      print('📊 Login response: ${loginResponse.data}');
      
      // Test register endpoint (with dummy data)
      final registerResponse = await _dio.post(
        '${AppConfig.baseUrl}/auth/register',
        data: {
          'email': 'test@example.com',
          'password': 'password123',
          'name': 'Test User',
          'phone': '1234567890',
        },
        options: Options(
          validateStatus: (status) => true, // Accept all status codes
          receiveTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 10),
        ),
      );
      
      print('✅ Register endpoint test: ${registerResponse.statusCode}');
      print('📊 Register response: ${registerResponse.data}');
      
      return ApiTestResult.success(
        'Auth endpoints are accessible',
        statusCode: loginResponse.statusCode,
        responseData: {
          'login_status': loginResponse.statusCode,
          'register_status': registerResponse.statusCode,
          'login_response': loginResponse.data,
          'register_response': registerResponse.data,
        },
      );
    } on DioException catch (e) {
      print('❌ Auth endpoint test failed: ${e.type}');
      print('📡 Status: ${e.response?.statusCode}');
      print('📄 Error: ${e.message}');
      
      return ApiTestResult.error('Auth endpoint test failed: ${e.message}');
    } catch (e) {
      print('❌ Unexpected error in auth test: $e');
      return ApiTestResult.error('Unexpected error: $e');
    }
  }
  
  // Get current server info
  Future<Map<String, dynamic>> getServerInfo() async {
    return {
      'base_url': AppConfig.baseUrl,
      'timeout': AppConfig.requestTimeout.inSeconds,
      'debug_mode': AppConfig.debugMode,
    };
  }
}

class ApiTestResult {
  final bool success;
  final String message;
  final int? statusCode;
  final dynamic responseData;
  
  ApiTestResult.success(this.message, {this.statusCode, this.responseData}) 
    : success = true;
    
  ApiTestResult.error(this.message, {this.statusCode, this.responseData})
    : success = false;
}