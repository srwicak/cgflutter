import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/app_config.dart';

class AuthService {
  final Dio _dio;
  final FlutterSecureStorage _secureStorage;
  
  // Base URL dari config
  static String get _baseUrl => AppConfig.baseUrl;
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  
  AuthService({Dio? dio})
    : _dio = dio ?? Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
        sendTimeout: const Duration(seconds: 60),
      )),
      _secureStorage = const FlutterSecureStorage();

  // Login user
  Future<AuthResult> login(String email, String password) async {
    try {
      print('📝 Login attempt to: $_baseUrl/auth/login');
      print('📧 Email: $email');
      print('🌐 Checking connection...');
      
      final response = await _dio.post(
        '$_baseUrl/auth/login',
        data: {
          'email': email,
          'password': password,
        },
        options: Options(
          validateStatus: (status) => status! < 500,
        ),
      );

      print('✅ Login response: ${response.statusCode}');
      print('📊 Response data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        print('🎯 Parsing successful response...');
        print('📋 Full response data: ${response.data}');
        
        // Coba berbagai struktur response yang mungkin
        final responseData = response.data;
        
        String? token;
        Map<String, dynamic>? userData;
        
        // Struktur 1: { data: { token: ..., user: ... } }
        if (responseData['data'] != null) {
          token = responseData['data']['token'];
          userData = responseData['data']['user'];
        }
        // Struktur 2: { token: ..., user: ... } (langsung)
        else if (responseData['token'] != null) {
          token = responseData['token'];
          userData = responseData['user'];
        }
        // Struktur 3: response langsung adalah user data
        else {
          token = responseData['token'] ?? responseData['auth_token'];
          userData = responseData;
        }
        
        print('🔑 Token: $token');
        print('👤 User data: $userData');
        
        if (token != null && userData != null) {
          await _secureStorage.write(key: _tokenKey, value: token);
          await _secureStorage.write(key: _userKey, value: json.encode(userData));
          
          return AuthResult.success(User.fromJson(userData));
        } else {
          print('❌ Token atau user data tidak ditemukan');
          return AuthResult.error('Format response tidak valid. Token atau data user tidak ditemukan');
        }
      } else if (response.statusCode == 401) {
        return AuthResult.error('Email atau password salah');
      } else if (response.statusCode == 422) {
        final errors = response.data['errors'] as Map<String, dynamic>?;
        if (errors != null && errors.isNotEmpty) {
          final firstError = errors.values.first;
          if (firstError is List && firstError.isNotEmpty) {
            return AuthResult.error(firstError.first.toString());
          }
        }
        return AuthResult.error('Validasi gagal. Periksa kembali data Anda');
      } else {
        return AuthResult.error('Login gagal. Silakan coba lagi');
      }
    } on DioException catch (e) {
      print('❌ Register error: ${e.type}');
      print('📡 Status: ${e.response?.statusCode}');
      print('📄 Response: ${e.response?.data}');
      
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return AuthResult.error('Koneksi timeout (15 detik). Periksa koneksi internet Anda atau coba lagi');
      } else if (e.type == DioExceptionType.connectionError) {
        return AuthResult.error('Tidak dapat terhubung ke server. Periksa koneksi internet');
      } else if (e.type == DioExceptionType.badResponse) {
        if (e.response?.statusCode == 401) {
          return AuthResult.error('Email atau password salah');
        } else if (e.response?.statusCode == 422) {
          return AuthResult.error('Data yang Anda masukkan tidak valid');
        }
        return AuthResult.error('Terjadi kesalahan pada server');
      } else if (e.type == DioExceptionType.cancel) {
        return AuthResult.error('Request dibatalkan');
      } else {
        return AuthResult.error('Terjadi kesalahan. Silakan coba lagi');
      }
    } catch (e) {
      return AuthResult.error('Terjadi kesalahan yang tidak terduga');
    }
  }

  // Register new user
  Future<AuthResult> register({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    try {
      print('📝 Register attempt to: $_baseUrl/auth/register');
      print('📧 Email: $email');
      print('👤 Name: $name');
      
      final response = await _dio.post(
        '$_baseUrl/auth/register',
        data: {
          'auth': {
            'email': email,
            'password': password,
            'name': name,
            'phone': phone,
          }
        },
        options: Options(
          validateStatus: (status) => status! < 500,
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: const Duration(seconds: 15),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      );

      print('✅ Register response: ${response.statusCode}');
      print('📊 Response data: ${response.data}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        print('🎯 Parsing successful register response...');
        print('📋 Full response data: ${response.data}');
        print('📊 Response runtime type: ${response.data.runtimeType}');
        
        try {
          // Coba berbagai struktur response yang mungkin
          final responseData = response.data;
          
          String? token;
          Map<String, dynamic>? userData;
          
          print('🔍 Checking response structure...');
          
          // Struktur 1: { success: true, data: { token: ..., user: ... } }
          if (responseData is Map<String, dynamic>) {
            if (responseData['data'] != null && responseData['data'] is Map<String, dynamic>) {
              token = responseData['data']['token']?.toString();
              userData = responseData['data']['user'] as Map<String, dynamic>?;
              print('✅ Struktur 1 - data.user: $userData, data.token: $token');
            }
            // Struktur 2: { token: ..., user: ... } (langsung)
            else if (responseData['token'] != null) {
              token = responseData['token']?.toString();
              userData = responseData['user'] as Map<String, dynamic>?;
              print('✅ Struktur 2 - user: $userData, token: $token');
            }
            // Struktur 3: coba ambil langsung
            else {
              token = responseData['token']?.toString() ?? responseData['auth_token']?.toString();
              userData = responseData as Map<String, dynamic>?;
              print('✅ Struktur 3 - direct: $userData, token: $token');
            }
          } else {
            print('❌ Response data bukan Map<String, dynamic>');
            return AuthResult.error('Format response tidak valid: ${response.data}');
          }
          
          print('🔑 Final Token: $token');
          print('👤 Final User data: $userData');
          
          if (token != null && token.isNotEmpty && userData != null) {
            await _secureStorage.write(key: _tokenKey, value: token);
            await _secureStorage.write(key: _userKey, value: json.encode(userData));
            
            final user = User.fromJson(userData);
            print('✅ User created successfully: ${user.name} (${user.email})');
            return AuthResult.success(user);
          } else {
            print('❌ Token atau user data tidak valid');
            return AuthResult.error('Format response tidak valid. Token: $token, UserData: $userData');
          }
        } catch (e) {
          print('💥 Error parsing response: $e');
          print('📄 Stack trace: ${StackTrace.current}');
          return AuthResult.error('Error parsing response: $e');
        }
      } else if (response.statusCode == 422) {
        final errors = response.data['errors'] as Map<String, dynamic>?;
        if (errors != null && errors.isNotEmpty) {
          final errorMessages = <String>[];
          errors.forEach((key, value) {
            if (value is List && value.isNotEmpty) {
              errorMessages.add('$key: ${value.first}');
            }
          });
          if (errorMessages.isNotEmpty) {
            return AuthResult.error(errorMessages.join('\n'));
          }
        }
        return AuthResult.error('Data yang Anda masukkan tidak valid');
      } else {
        return AuthResult.error('Registrasi gagal. Silakan coba lagi');
      }
    } on DioException catch (e) {
      print('❌ Register error: ${e.type}');
      print('📡 Status: ${e.response?.statusCode}');
      print('📄 Response: ${e.response?.data}');
      
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return AuthResult.error('Koneksi timeout. Periksa koneksi internet Anda');
      } else if (e.type == DioExceptionType.connectionError) {
        return AuthResult.error('Tidak dapat terhubung ke server. Periksa koneksi internet');
      } else if (e.type == DioExceptionType.badResponse) {
        if (e.response?.statusCode == 422) {
          return AuthResult.error('Data yang Anda masukkan tidak valid');
        }
        return AuthResult.error('Terjadi kesalahan pada server');
      } else if (e.type == DioExceptionType.cancel) {
        return AuthResult.error('Request dibatalkan');
      } else {
        return AuthResult.error('Terjadi kesalahan. Silakan coba lagi');
      }
    } catch (e) {
      return AuthResult.error('Terjadi kesalahan yang tidak terduga');
    }
  }

  // Get current user
  Future<User?> getCurrentUser() async {
    try {
      final userData = await _secureStorage.read(key: _userKey);
      if (userData == null) return null;
      
      return User.fromJson(json.decode(userData));
    } catch (e) {
      return null;
    }
  }

  // Get auth token
  Future<String?> getToken() async {
    return await _secureStorage.read(key: _tokenKey);
  }

  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  // Logout user
  Future<void> logout() async {
    try {
      final token = await getToken();
      if (token != null) {
        await _dio.post(
          '$_baseUrl/auth/logout',
          options: Options(
            headers: {'Authorization': 'Bearer $token'},
          ),
        );
      }
    } catch (e) {
      // Ignore logout errors
    } finally {
      await _secureStorage.delete(key: _tokenKey);
      await _secureStorage.delete(key: _userKey);
    }
  }

  // Forgot password
  Future<AuthResult> forgotPassword(String email) async {
    try {
      final response = await _dio.post(
        '$_baseUrl/auth/forgot_password',
        data: {'email': email},
        options: Options(
          validateStatus: (status) => status! < 500,
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 30),
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return AuthResult.success(null);
      } else if (response.statusCode == 404) {
        return AuthResult.error('Email tidak ditemukan dalam sistem kami');
      } else if (response.statusCode == 422) {
        return AuthResult.error('Format email tidak valid');
      } else {
        return AuthResult.error('Gagal mengirim email reset. Silakan coba lagi');
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return AuthResult.error('Koneksi timeout. Periksa koneksi internet Anda');
      } else if (e.type == DioExceptionType.connectionError) {
        return AuthResult.error('Tidak dapat terhubung ke server. Periksa koneksi internet');
      } else if (e.type == DioExceptionType.badResponse) {
        if (e.response?.statusCode == 404) {
          return AuthResult.error('Email tidak ditemukan dalam sistem kami');
        } else if (e.response?.statusCode == 422) {
          return AuthResult.error('Format email tidak valid');
        }
        return AuthResult.error('Terjadi kesalahan pada server');
      } else if (e.type == DioExceptionType.cancel) {
        return AuthResult.error('Request dibatalkan');
      } else {
        return AuthResult.error('Terjadi kesalahan. Silakan coba lagi');
      }
    } catch (e) {
      return AuthResult.error('Terjadi kesalahan yang tidak terduga');
    }
  }
}

// Data models
class User {
  final String id;
  final String email;
  final String name;
  final String? phone;
  final String? patientIdentifier; // Nanoid 12 karakter untuk identifikasi pasien
  final DateTime? createdAt;

  User({
    required this.id,
    required this.email,
    required this.name,
    this.phone,
    this.patientIdentifier,
    this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id']?.toString() ?? '', // Konversi ke String, handle null
      email: json['email']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      phone: json['phone']?.toString(),
      patientIdentifier: json['patient_identifier']?.toString(),
      createdAt: json['created_at'] != null 
        ? DateTime.tryParse(json['created_at'].toString()) 
        : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'phone': phone,
      'patient_identifier': patientIdentifier,
      'created_at': createdAt?.toIso8601String(),
    };
  }
}

class AuthResult {
  final bool success;
  final User? user;
  final String? error;

  AuthResult.success(this.user) 
    : success = true, error = null;

  AuthResult.error(this.error)
    : success = false, user = null;
}