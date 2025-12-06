import 'dart:async';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'recording_service.dart';
import 'auth_service.dart';

class BackgroundRecordingService {
  static final FlutterBackgroundService _service = FlutterBackgroundService();
  static Timer? _dataCollectionTimer;
  static Timer? _uploadTimer;
  static DateTime? _recordingStartTime;
  static int? _maxDurationSeconds;
  static String? _sessionId;
  static String? _deviceId;
  static String? _uploadToken;

  static Future<void> initialize() async {
    final service = FlutterBackgroundService();

    await service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onStart,
        autoStart: false,
        isForegroundMode: true,
        notificationChannelId: 'cardioguardian_recording',
        initialNotificationTitle: 'CardioGuardian',
        initialNotificationContent: 'Recording in progress',
        foregroundServiceNotificationId: 888,
      ),
      iosConfiguration: IosConfiguration(
        autoStart: false,
        onForeground: onStart,
        onBackground: onIosBackground,
      ),
    );
  }

  @pragma('vm:entry-point')
  static Future<bool> onIosBackground(ServiceInstance service) async {
    return true;
  }

  @pragma('vm:entry-point')
  static void onStart(ServiceInstance service) async {
    if (service is AndroidServiceInstance) {
      service.on('setAsForeground').listen((event) {
        service.setAsForegroundService();
      });

      service.on('setAsBackground').listen((event) {
        service.setAsBackgroundService();
      });
    }

    service.on('stopService').listen((event) async {
      print('📢 Received stopService command');
      await _stopRecording();
      
      // Stop foreground service notification for Android
      if (service is AndroidServiceInstance) {
        await service.setAsBackgroundService();
      }
      
      service.stopSelf();
      print('✅ Service stopped completely');
    });

    // Handle start recording command
    service.on('startRecording').listen((event) async {
      if (event != null) {
        _sessionId = event['sessionId'];
        _deviceId = event['deviceId'];
        _maxDurationSeconds = event['maxDurationSeconds'];
        _uploadToken = event['uploadToken'];

        await _startBackgroundRecording(service);
      }
    });

    // Handle stop recording command
    service.on('stopRecording').listen((event) async {
      await _stopRecording();
    });

    // Handle data from BLE service
    service.on('sendBleData').listen((event) async {
      if (event != null && event['batchData'] != null) {
        await _collectAndSendDataWithSensorData(event['batchData']);
      }
    });
  }

  static Future<void> _startBackgroundRecording(ServiceInstance service) async {
    _recordingStartTime = DateTime.now();

    // Update notification
    if (service is AndroidServiceInstance) {
      service.setForegroundNotificationInfo(
        title: 'CardioGuardian Recording',
        content: 'Session: $_sessionId',
      );
    }

    // Start data collection timer (every 10 seconds)
    _dataCollectionTimer = Timer.periodic(const Duration(seconds: 10), (
      timer,
    ) async {
      await _collectAndSendData();
    });

    // Check recording duration
    Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (_recordingStartTime != null && _maxDurationSeconds != null) {
        final elapsed = DateTime.now()
            .difference(_recordingStartTime!)
            .inSeconds;
        final remaining = _maxDurationSeconds! - elapsed;

        if (remaining <= 0) {
          await _stopRecording();
          timer.cancel();
        } else {
          // Update notification with remaining time
          if (service is AndroidServiceInstance) {
            service.setForegroundNotificationInfo(
              title:
                  'Recording... ${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}',
              content: 'Session: $_sessionId',
            );
          }
        }
      }
    });
  }

  static Future<void> _collectAndSendDataWithSensorData(
    Map<String, dynamic> batchData,
  ) async {
    try {
      final authService = AuthService();
      final token = await authService.getToken();

      if (token == null || _sessionId == null || _deviceId == null) {
        print('❌ Background: Missing required data for recording');
        return;
      }

      final recordingService = RecordingService();

      // batchData sudah dalam format yang benar dari BLE service:
      // {
      //   "batch_sequence": 0,
      //   "start_timestamp": "2025-11-22T10:30:00.000Z",
      //   "end_timestamp": "2025-11-22T10:30:10.000Z",
      //   "sample_rate": 500.0,
      //   "unit": "millivolts",
      //   "samples": [2.134, 2.156, 2.178, ...]
      // }

      // Retry logic untuk handle network failures
      int retryCount = 0;
      const maxRetries = 3;
      bool success = false;

      while (!success && retryCount < maxRetries) {
        final result = await recordingService.sendRecordingData(
          recordingId: _sessionId!,
          batchData: batchData,
        );

        if (result['success'] == true) {
          success = true;
          final samples = batchData['samples'] as List? ?? [];
          print(
            '✅ Background: Batch data sent successfully at ${DateTime.now()}',
          );
          print(
            '📊 Batch #${batchData['batch_sequence']}: ${samples.length} samples',
          );
        } else {
          retryCount++;
          if (retryCount < maxRetries) {
            print(
              '⚠️ Background: Failed to send batch data, retry $retryCount/$maxRetries',
            );
            await Future.delayed(Duration(seconds: 2 * retryCount));
          } else {
            print('❌ Background: Failed to send batch data after $maxRetries retries');
            // TODO: Store failed batch in local storage for later retry
          }
        }
      }
    } catch (e) {
      print('💥 Background: Error sending batch data - $e');
      // TODO: Store failed batch in local storage for later retry
    }
  }

  static Future<void> _collectAndSendData() async {
    try {
      final authService = AuthService();
      final token = await authService.getToken();

      if (token == null || _sessionId == null || _deviceId == null) {
        print('❌ Background: Missing required data for recording');
        return;
      }

      // This function is now deprecated - data will come from BLE service via sendBleData
      // Keep it for backwards compatibility but don't send anything
      print(
        '⚠️ Background: _collectAndSendData called but no data to send (waiting for BLE data)',
      );
    } catch (e) {
      print('💥 Background: Error sending data - $e');
    }
  }

  static Future<void> _stopRecording() async {
    print('🛑 Background: Stopping recording service');

    _dataCollectionTimer?.cancel();
    _uploadTimer?.cancel();

    _recordingStartTime = null;
    _maxDurationSeconds = null;
    _sessionId = null;
    _deviceId = null;
    _uploadToken = null;
    
    print('✅ Background: All timers and data cleared');
  }

  // Public methods to control the service
  static Future<bool> startRecording({
    required String sessionId,
    required String deviceId,
    required int maxDurationSeconds,
    required String uploadToken,
  }) async {
    try {
      final isRunning = await _service.isRunning();
      if (!isRunning) {
        await _service.startService();
      }

      _service.invoke('startRecording', {
        'sessionId': sessionId,
        'deviceId': deviceId,
        'maxDurationSeconds': maxDurationSeconds,
        'uploadToken': uploadToken,
      });

      return true;
    } catch (e) {
      print('❌ Failed to start background recording: $e');
      return false;
    }
  }

  static Future<bool> stopRecording() async {
    try {
      print('🛑 Stopping background service...');
      
      // Invoke stop recording to cleanup timers
      _service.invoke('stopRecording');

      // Wait a bit for cleanup
      await Future.delayed(const Duration(milliseconds: 500));

      // Stop the service completely (this will remove notification)
      _service.invoke('stopService');
      
      print('✅ Background service stopped successfully');
      return true;
    } catch (e) {
      print('❌ Failed to stop background recording: $e');
      return false;
    }
  }

  static Future<bool> isRunning() async {
    return await _service.isRunning();
  }

  /// Send batch data directly to the background service
  static Future<void> sendBleData(Map<String, dynamic> batchData) async {
    try {
      final isRunning = await _service.isRunning();
      if (!isRunning) {
        print('❌ Background service not running, cannot send batch data');
        return;
      }

      _service.invoke('sendBleData', {'batchData': batchData});

      final samples = batchData['samples'] as List? ?? [];
      print(
        '📤 Batch data sent to background service: ${samples.length} samples',
      );
    } catch (e) {
      print('💥 Error sending batch data to background service: $e');
    }
  }
}
