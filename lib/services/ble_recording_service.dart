import 'dart:async';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'ble_logger.dart';
import 'background_recording_service.dart';
import 'recording_service.dart';
import 'recording_health_monitor.dart';

/// Service untuk menghubungkan BLE dengan background recording
/// Mengambil data biopotential dari perangkat dan kirim ke server langsung
class BleRecordingService {
  static final FlutterReactiveBle _ble = FlutterReactiveBle();
  static BleLogger? _bleLogger;
  static String? _currentDeviceId;
  static String? _sessionId;
  static Function(int totalSamples)? onSampleCountUpdate;
  static RecordingService? _recordingService;

  // Buffer untuk menyimpan data biopotential sebelum dikirim (mV float values)
  static final List<double> _samplesBuffer = [];
  static int _totalSamplesReceived = 0;
  static Timer? _dataSendTimer;
  static DateTime? _batchStartTime;
  static int _batchSequence = 0;
  static const double _nominalSampleRate = 400.0; // 400 Hz nominal (Arduino target)
  static const int _samplesPerBatch = 4000; // 10 seconds at 400 Hz nominal

  /// Mulai recording dari perangkat BLE
  static Future<bool> startBleRecording({
    required String deviceId,
    required String sessionId,
    required int maxDurationSeconds,
    required String uploadToken,
  }) async {
    try {
      _currentDeviceId = deviceId;
      _sessionId = sessionId;
      
      // Initialize RecordingService untuk kirim data ke server
      _recordingService = RecordingService();

      print('🔍 Starting BLE recording for device: $deviceId');

      _bleLogger = BleLogger(ble: _ble);

      // Connect ke perangkat
      final connection = await _bleLogger!.connect(deviceId);
      if (connection.connectionState != DeviceConnectionState.connected) {
        print('❌ Failed to connect to device');
        return false;
      }

      print('✅ Connected to device: $deviceId');

      // Discover characteristic untuk notifikasi
      final characteristic = await _bleLogger!
          .discoverPreferredNotifyCharacteristic(deviceId);
      if (characteristic == null) {
        print('❌ No suitable notification characteristic found');
        await stopBleRecording();
        return false;
      }

      print('✅ Found notification characteristic: ${characteristic.$2}');

      // Subscribe ke notifikasi
      print('📡 Subscribing to notifications...');
      await _bleLogger!.startNotifications(
        deviceId: deviceId,
        serviceUuid: characteristic.$1,
        charUuid: characteristic.$2,
        onSample: _onBiopotentialSample,
      );
      
      print('✅ Successfully subscribed to BLE notifications');
      print('⏳ Waiting for data from device...');

      // Initialize background service jika belum (hanya saat pertama kali digunakan)
      await BackgroundRecordingService.initialize();
      
      // Mulai background recording service
      await BackgroundRecordingService.startRecording(
        sessionId: sessionId,
        deviceId: deviceId,
        maxDurationSeconds: maxDurationSeconds,
        uploadToken: uploadToken,
      );

      // Data langsung dikirim ke server, tidak perlu simpan CSV lokal

      // Setup timer untuk kirim data berkala (setiap 10 detik)
      _dataSendTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
        _sendBufferedData();
      });

      // Start health monitoring
      RecordingHealthMonitor.startMonitoring();
      
      // Listen untuk connection state changes
      _bleLogger!.connSub?.onError((error) {
        print('❌ BLE Connection Error: $error');
        RecordingHealthMonitor.onBluetoothConnectionChanged(false);
      });

      print('🎉 BLE recording started successfully');
      return true;
    } catch (e) {
      print('💥 Error starting BLE recording: $e');
      await stopBleRecording();
      return false;
    }
  }

  /// Callback saat menerima data biopotential dari BLE
  static void _onBiopotentialSample(
    int index,
    double biopotential,
    double? bpm,
  ) {
    // DEBUG: Log setiap sample yang masuk
    if (index % 10 == 0) { // Log setiap 10 samples
      print('📊 Sample #$index: ${biopotential.toStringAsFixed(3)} mV, BPM: ${bpm?.toStringAsFixed(1) ?? 'null'}');
    }
    
    // Simpan nilai mV float langsung dari Arduino (sudah ter-filter)
    _samplesBuffer.add(biopotential);
    _totalSamplesReceived++;
    
    // Update health monitor dengan data baru
    RecordingHealthMonitor.onDataReceived(biopotential);
    
    // Notify callback setiap sample untuk real-time update
    if (onSampleCountUpdate != null) {
      onSampleCountUpdate!(_totalSamplesReceived);
    }

    // Set batch start time jika ini sample pertama di batch
    if (_samplesBuffer.length == 1) {
      _batchStartTime = DateTime.now();
    }

    // Log setiap 100 samples untuk tidak terlalu verbose
    if (index % 100 == 0) {
      print(
        '📊 Received ECG sample #$index: ${biopotential.toStringAsFixed(3)} mV',
      );
      print(
        '📋 Buffer size: ${_samplesBuffer.length}/$_samplesPerBatch samples',
      );
      print(
        '📈 Total samples received: $_totalSamplesReceived',
      );
    }
  }

  /// Kirim data yang sudah terkumpul ke server Rails langsung dan simpan ke CSV
  static Future<void> _sendBufferedData() async {
    if (_samplesBuffer.isEmpty || _sessionId == null || _recordingService == null) return;

    // Kirim minimal 4000 samples atau apapun yang ada di buffer jika kurang
    // Ini penting untuk mengirim batch terakhir yang mungkin tidak mencapai 4000 samples
    final samplesToSendCount = _samplesBuffer.length >= _samplesPerBatch 
        ? _samplesPerBatch 
        : _samplesBuffer.length;
    
    if (samplesToSendCount < 50) {
      // Terlalu sedikit data, tunggu lebih banyak (turun ke 50 untuk faster send)
      print(
        '🕒 Buffer terlalu sedikit: ${_samplesBuffer.length} samples, menunggu lebih banyak...',
      );
      return;
    }

    try {
      final endTime = DateTime.now();
      final startTime =
          _batchStartTime ?? endTime.subtract(const Duration(seconds: 10));

      // Ambil samples yang akan dikirim
      final samplesToSend = _samplesBuffer.sublist(0, samplesToSendCount);

      // Hitung actual sample rate berdasarkan durasi dan jumlah samples
      final durationSeconds = endTime.difference(startTime).inMilliseconds / 1000.0;
      final actualSampleRate = durationSeconds > 0 
          ? samplesToSend.length / durationSeconds 
          : _nominalSampleRate;

      // VALIDASI: Cek Hz range dengan toleransi lebih longgar (100-800 Hz untuk cover BLE delay)
      if (actualSampleRate < 100 || actualSampleRate > 800) {
        print('⚠️ WARNING: Sampling rate di luar range normal');
        print('   Got: ${actualSampleRate.toStringAsFixed(1)} Hz');
        print('   Expected: 100-800 Hz');
        print('   Duration: ${durationSeconds.toStringAsFixed(3)}s');
        print('   Samples: ${samplesToSend.length}');
        print('   ⚠️  Batch akan tetap dikirim (avoid data loss)');
        // KIRIM TETAP - jangan buang data!
      }

      // WARNING: Jika Hz terlalu jauh dari target (±20%)
      if (actualSampleRate < 320 || actualSampleRate > 480) {
        print('⚠️  WARNING: Sampling rate deviation dari target 400 Hz');
        print('   Got: ${actualSampleRate.toStringAsFixed(1)} Hz');
        print('   Expected: ~400 Hz (±20% = 320-480 Hz)');
        print('   Batch akan tetap dikirim tapi ada warning');
      }

      // Siapkan batch data sesuai format Rails API
      final batchData = {
        'batch_sequence': _batchSequence,
        'start_timestamp': startTime.toUtc().toIso8601String(),
        'end_timestamp': endTime.toUtc().toIso8601String(),
        'sample_rate': actualSampleRate.roundToDouble(), // Actual Hz (bisa 398, 401, 405)
        'sample_count': samplesToSend.length, // Tambah field sample_count
        'unit': 'millivolts',
        'samples': samplesToSend,
      };

      // LOG: Detail batch info untuk debug (sesuai panduan BE)
      print('═══════════════════════════════════════');
      print('📊 BATCH INFO #$_batchSequence');
      print('═══════════════════════════════════════');
      print('🚀 Sending to Rails server...');
      print('   Sampling Rate: ${actualSampleRate.toStringAsFixed(2)} Hz');
      print('   Sample Count: ${samplesToSend.length}');
      print('   Duration: ${durationSeconds.toStringAsFixed(3)}s');
      print('   Start Time: ${startTime.toUtc().toIso8601String()}');
      print('   End Time: ${endTime.toUtc().toIso8601String()}');
      print('   First 3 samples: ${samplesToSend.take(3).map((v) => v.toStringAsFixed(3)).join(", ")}');
      print('   Last 3 samples: ${samplesToSend.skip(samplesToSend.length - 3).map((v) => v.toStringAsFixed(3)).join(", ")}');
      
      // Kirim data ke Rails server langsung dari main isolate
      int retryCount = 0;
      const maxRetries = 3;
      bool serverSuccess = false;

      while (!serverSuccess && retryCount < maxRetries) {
        final result = await _recordingService!.sendRecordingData(
          recordingId: _sessionId!,
          batchData: batchData,
        );

        if (result['success'] == true) {
          serverSuccess = true;
          print('✅ Server: Batch #$_batchSequence sent successfully');
          print('───────────────────────────────────────');
        } else {
          retryCount++;
          if (retryCount < maxRetries) {
            print('⚠️ Server: Retry $retryCount/$maxRetries for batch #$_batchSequence');
            await Future.delayed(Duration(seconds: 2 * retryCount));
          } else {
            print('❌ Server: Failed to send batch #$_batchSequence after $maxRetries retries');
            print('❌ Error: ${result['message']}');
          }
        }
      }

      // Kirim ke background service untuk notifikasi (opsional)
      await BackgroundRecordingService.sendBleData(batchData);

      print('✅ Batch #$_batchSequence completed successfully');
      print('═══════════════════════════════════════\n');

      // Remove samples yang sudah dikirim dari buffer
      _samplesBuffer.removeRange(0, samplesToSendCount);

      // Increment batch sequence
      _batchSequence++;

      // Reset batch start time jika buffer sudah kosong atau hampir kosong
      if (_samplesBuffer.length < 100) {
        _batchStartTime = null;
      }
    } catch (e) {
      print('💥 Error sending buffered data: $e');
      print('💥 Stack trace: ${StackTrace.current}');
    }
  }

  /// Hentikan BLE recording
  static Future<void> stopBleRecording() async {
    print('🛑 Stopping BLE recording...');
    print('📊 Total samples received: $_totalSamplesReceived');

    // Stop health monitoring
    RecordingHealthMonitor.stopMonitoring();

    // Kirim sisa data di buffer (paksa kirim apapun yang tersisa)
    if (_samplesBuffer.isNotEmpty && _sessionId != null) {
      try {
        final endTime = DateTime.now();
        final startTime =
            _batchStartTime ?? endTime.subtract(const Duration(seconds: 10));

        final samplesToSend = List<double>.from(_samplesBuffer);

        // Hitung actual sample rate untuk final batch
        final durationSeconds = endTime.difference(startTime).inMilliseconds / 1000.0;
        final actualSampleRate = durationSeconds > 0 
            ? samplesToSend.length / durationSeconds 
            : _nominalSampleRate;

        // VALIDASI final batch juga
        if (actualSampleRate < 200 || actualSampleRate > 600) {
          print('⚠️  Final batch Hz invalid: ${actualSampleRate.toStringAsFixed(1)} Hz');
          print('   Final batch akan tetap dikirim (untuk avoid data loss)');
        }

        final batchData = {
          'batch_sequence': _batchSequence,
          'start_timestamp': startTime.toUtc().toIso8601String(),
          'end_timestamp': endTime.toUtc().toIso8601String(),
          'sample_rate': actualSampleRate.roundToDouble(), // Actual Hz untuk final batch
          'sample_count': samplesToSend.length,
          'unit': 'millivolts',
          'samples': samplesToSend,
        };

        print('📊 Final batch: ${samplesToSend.length} samples, ${actualSampleRate.toStringAsFixed(2)} Hz');

        await BackgroundRecordingService.sendBleData(batchData);

        print(
          '📤 Sent final batch #$_batchSequence with ${samplesToSend.length} samples',
        );
        
        // Kirim final batch ke server Rails juga
        if (_recordingService != null && _sessionId != null) {
          try {
            final serverResult = await _recordingService!.sendRecordingData(
              recordingId: _sessionId!,
              batchData: batchData,
            );
            
            if (serverResult['success'] == true) {
              print('✅ Server: Final batch sent successfully');
            } else {
              print('⚠️ Server: Failed to send final batch - ${serverResult['message']}');
            }
          } catch (e) {
            print('💥 Error sending final batch to server: $e');
          }
        }
      } catch (e) {
        print('💥 Error sending final batch: $e');
      }
    }

    // Hentikan timer
    _dataSendTimer?.cancel();
    _dataSendTimer = null;

    // Hentikan background service
    await BackgroundRecordingService.stopRecording();
    
    print('🔔 Cancelling foreground notification...');
    // Cancel notification after a short delay to ensure service stopped
    await Future.delayed(const Duration(milliseconds: 300));

    // Disconnect dari BLE
    await _bleLogger?.disconnect();
    _bleLogger = null;

    // Clear state
    _currentDeviceId = null;
    _sessionId = null;
    _recordingService = null;
    _samplesBuffer.clear();
    _batchSequence = 0;
    _batchStartTime = null;
    _totalSamplesReceived = 0;

    print('✅ BLE recording stopped');
  }

  /// Cek apakah sedang recording
  static bool get isRecording => _currentDeviceId != null && _sessionId != null;
  
  /// Get total samples received
  static int get totalSamplesReceived => _totalSamplesReceived;
}
