import 'dart:async';
import 'package:flutter/material.dart';
import 'package:vibration/vibration.dart';
import 'package:audioplayers/audioplayers.dart';
import 'notification_service.dart';

/// Service untuk monitor kesehatan recording:
/// - Deteksi Bluetooth terputus
/// - Deteksi data kosong/flatline (perangkat lepas dari tubuh)
class RecordingHealthMonitor {
  static Timer? _healthCheckTimer;
  static DateTime? _lastDataReceivedTime;
  static double? _lastSampleValue;
  static int _flatlineCount = 0;
  static bool _isBluetoothConnected = true;
  static bool _hasShownDisconnectAlert = false;
  static final AudioPlayer _audioPlayer = AudioPlayer();
  static bool _hasShownFlatlineAlert = false;
  
  // Callbacks untuk UI
  static Function(String message, AlertType type)? onAlert;
  
  // Thresholds
  static const Duration _dataTimeoutDuration = Duration(seconds: 15); // 15 detik tidak ada data = masalah (BLE bisa lambat)
  static const int _flatlineThreshold = 50; // 50 sample berturut-turut dengan nilai hampir sama = flatline
  static const double _flatlineVarianceThreshold = 0.01; // Variasi < 0.01 mV = dianggap flatline
  
  /// Mulai monitoring kesehatan recording
  static void startMonitoring() {
    stopMonitoring(); // Stop existing monitoring
    
    _lastDataReceivedTime = DateTime.now();
    _flatlineCount = 0;
    _lastSampleValue = null;
    _isBluetoothConnected = true;
    _hasShownDisconnectAlert = false;
    _hasShownFlatlineAlert = false;
    
    // Check health setiap 2 detik
    _healthCheckTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      _checkRecordingHealth();
    });
    
    print('✅ Recording Health Monitor: Started');
  }
  
  /// Stop monitoring
  static void stopMonitoring() {
    _healthCheckTimer?.cancel();
    _healthCheckTimer = null;
    _lastDataReceivedTime = null;
    _flatlineCount = 0;
    _lastSampleValue = null;
    _hasShownDisconnectAlert = false;
    _hasShownFlatlineAlert = false;
    _audioPlayer.stop(); // Stop any playing audio
    print('🛑 Recording Health Monitor: Stopped');
  }
  
  /// Update saat menerima data baru dari BLE
  static void onDataReceived(double sampleValue) {
    _lastDataReceivedTime = DateTime.now();
    _isBluetoothConnected = true;
    
    // Reset disconnect alert flag saat data diterima
    if (_hasShownDisconnectAlert) {
      _hasShownDisconnectAlert = false;
      print('✅ Connection restored!');
      _showAlert(
        'Connection Restored',
        'Data is being received again.',
        AlertType.success,
      );
    }
    
    // Check untuk flatline
    _checkFlatline(sampleValue);
  }
  
  /// Update status koneksi Bluetooth
  static void onBluetoothConnectionChanged(bool isConnected) {
    _isBluetoothConnected = isConnected;
    
    if (!isConnected && !_hasShownDisconnectAlert) {
      _hasShownDisconnectAlert = true;
      print('❌ Bluetooth disconnected!');
      _showAlert(
        'Bluetooth Disconnected',
        'Connection to the device has been lost. Please check the device.',
        AlertType.error,
      );
      _triggerVibration([500, 200, 500]); // Long-short-long pattern
    }
  }
  
  /// Check kesehatan recording
  static void _checkRecordingHealth() {
    // Check 1: Apakah masih menerima data?
    if (_lastDataReceivedTime != null) {
      final timeSinceLastData = DateTime.now().difference(_lastDataReceivedTime!);
      
      if (timeSinceLastData > _dataTimeoutDuration && !_hasShownDisconnectAlert) {
        _hasShownDisconnectAlert = true;
        print('⚠️ No data received for ${timeSinceLastData.inSeconds} seconds');
        _showAlert(
          'No Data Received',
          'Device may be disconnected or too far away.',
          AlertType.warning,
        );
        _triggerVibration([300, 100, 300, 100, 300]); // Triple beep
      }
    }
    
    // Check 2: Bluetooth connection status
    if (!_isBluetoothConnected && !_hasShownDisconnectAlert) {
      _hasShownDisconnectAlert = true;
      print('❌ Bluetooth connection lost');
      _showAlert(
        'Connection Lost',
        'Bluetooth connection to the device has been lost.',
        AlertType.error,
      );
      _triggerVibration([500, 200, 500]);
    }
  }
  
  /// Check untuk flatline (data kosong/perangkat lepas)
  static void _checkFlatline(double currentValue) {
    if (_lastSampleValue == null) {
      _lastSampleValue = currentValue;
      return;
    }
    
    // Hitung variance dengan sample sebelumnya
    final variance = (currentValue - _lastSampleValue!).abs();
    
    if (variance < _flatlineVarianceThreshold) {
      _flatlineCount++;
      
      // Jika sudah mencapai threshold dan belum alert
      if (_flatlineCount >= _flatlineThreshold && !_hasShownFlatlineAlert) {
        _hasShownFlatlineAlert = true;
        print('⚠️ Flatline detected! Last ${_flatlineCount} samples are almost identical');
        print('   Value: ${currentValue.toStringAsFixed(3)} mV, Variance: ${variance.toStringAsFixed(4)} mV');
        
        _showAlert(
          'Device May Be Detached',
          'ECG signal is flat. Please check if the device is properly attached to the body.',
          AlertType.warning,
        );
        _triggerVibration([200, 100, 200, 100, 200, 100, 200]); // Multiple short beeps
      }
    } else {
      // Data normal, reset counter
      if (_flatlineCount > 0) {
        print('✅ Signal variance restored: ${variance.toStringAsFixed(4)} mV');
      }
      
      _flatlineCount = 0;
      
      // Reset flatline alert flag jika signal sudah normal lagi
      if (_hasShownFlatlineAlert) {
        _hasShownFlatlineAlert = false;
        print('✅ ECG signal restored!');
        _showAlert(
          'Signal Restored',
          'ECG signal is back to normal.',
          AlertType.success,
        );
      }
    }
    
    _lastSampleValue = currentValue;
  }
  
  /// Show alert dengan notification dan callback
  static void _showAlert(String title, String message, AlertType type) {
    // Show local notification dengan prioritas tinggi
    NotificationService.showNotification(
      id: type == AlertType.error 
          ? 999 // Error ID
          : (type == AlertType.warning ? 998 : 997), // Warning/Success ID
      title: title,
      body: message,
      isUrgent: type != AlertType.success, // Urgent untuk warning dan error
    );
    
    // Play audio alert
    if (type != AlertType.success) {
      _playAlertSound(type);
    }
    
    // Trigger callback untuk UI
    if (onAlert != null) {
      onAlert!(message, type);
    }
    
    print('🔔 Alert: $title - $message');
  }
  
  /// Play alert sound berdasarkan tipe
  static Future<void> _playAlertSound(AlertType type) async {
    try {
      // Stop any currently playing audio
      await _audioPlayer.stop();
      
      // Use system sounds (beep) dengan frequency berbeda
      // Untuk Android: gunakan volume tinggi untuk alert
      await _audioPlayer.setVolume(1.0);
      
      // Generate beep menggunakan URL data dengan frekuensi berbeda
      // Menggunakan data URL untuk sine wave beep (440 Hz = A note)
      const String beepUrl = 'https://www.soundjay.com/buttons/sounds/beep-01a.mp3';
      
      // Error: 3 beeps (lebih mendesak)
      // Warning: 2 beeps
      final int beepCount = type == AlertType.error ? 3 : 2;
      
      for (int i = 0; i < beepCount; i++) {
        try {
          await _audioPlayer.play(UrlSource(beepUrl), volume: 1.0);
          await Future.delayed(const Duration(milliseconds: 400));
          await _audioPlayer.stop();
          if (i < beepCount - 1) {
            await Future.delayed(const Duration(milliseconds: 150));
          }
        } catch (e) {
          print('⚠️ Beep $i failed: $e');
        }
      }
    } catch (e) {
      print('⚠️ Audio alert error: $e');
      // Fallback ke vibration saja jika audio gagal
    }
  }
  
  /// Trigger vibration pattern
  static Future<void> _triggerVibration(List<int> pattern) async {
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        await Vibration.vibrate(pattern: pattern);
      }
    } catch (e) {
      print('⚠️ Vibration error: $e');
    }
  }
  
  /// Get current status
  static RecordingHealthStatus getStatus() {
    final timeSinceLastData = _lastDataReceivedTime != null
        ? DateTime.now().difference(_lastDataReceivedTime!)
        : null;
    
    return RecordingHealthStatus(
      isBluetoothConnected: _isBluetoothConnected,
      lastDataReceivedTime: _lastDataReceivedTime,
      timeSinceLastData: timeSinceLastData,
      isFlatline: _flatlineCount >= _flatlineThreshold,
      flatlineCount: _flatlineCount,
      isHealthy: _isBluetoothConnected && 
                 (timeSinceLastData == null || timeSinceLastData < _dataTimeoutDuration) &&
                 _flatlineCount < _flatlineThreshold,
    );
  }
}

enum AlertType {
  success,
  warning,
  error,
}

class RecordingHealthStatus {
  final bool isBluetoothConnected;
  final DateTime? lastDataReceivedTime;
  final Duration? timeSinceLastData;
  final bool isFlatline;
  final int flatlineCount;
  final bool isHealthy;
  
  RecordingHealthStatus({
    required this.isBluetoothConnected,
    required this.lastDataReceivedTime,
    required this.timeSinceLastData,
    required this.isFlatline,
    required this.flatlineCount,
    required this.isHealthy,
  });
  
  String getStatusMessage() {
    if (!isBluetoothConnected) {
      return '⚠️ Bluetooth Disconnected';
    }
    
    if (timeSinceLastData != null && timeSinceLastData!.inSeconds > 5) {
      return '⚠️ No Data (${timeSinceLastData!.inSeconds}s)';
    }
    
    if (isFlatline) {
      return '⚠️ Signal Flatline';
    }
    
    return '✅ Recording';
  }
  
  Color getStatusColor() {
    if (!isHealthy) {
      return Colors.red;
    }
    return Colors.green;
  }
}
