import 'package:flutter/foundation.dart';

class AppConfig {
  // Base URL untuk API
  // Untuk Android emulator: http://10.0.2.2:3000
  // Untuk iOS simulator: http://localhost:3000
  // Untuk device fisik: ganti dengan IP LAN komputer Anda
  static String get baseUrl {
    if (kDebugMode) {
      // Di development, gunakan localhost untuk iOS dan 10.0.2.2 untuk Android
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return 'http://localhost:3000/api';
      } else {
        // Untuk Android device fisik, ganti dengan IP komputer Anda
        // Untuk Android emulator, gunakan 10.0.2.2
        // return 'http://10.115.72.147:3000/api'; // Ganti dengan IP komputer jika perlu
        // return 'http://192.168.100.11:3000/api'; // Ganti dengan IP komputer jika perlu
        return 'https://unas-telemedicine.net/api'; // Ganti dengan IP komputer jika perlu
      }
    } else {
      // Di production, gunakan URL production
      return const String.fromEnvironment('API_BASE_URL', defaultValue: 'https://unas-telemedicine.net/api');
    }
  }
  
  // Timeout untuk request
  static const Duration requestTimeout = Duration(seconds: 60);
  static const Duration connectTimeout = Duration(seconds: 30);
  
  // Enable/disable debug mode
  static const bool debugMode = kDebugMode;
}