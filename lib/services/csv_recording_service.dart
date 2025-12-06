import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path/path.dart' as path;

/// Service untuk menyimpan recording data ke CSV file
class CsvRecordingService {
  static File? _currentCsvFile;
  static String? _currentSessionId;
  static int _totalSamplesWritten = 0;
  static DateTime? _recordingStartTime;

  /// Mulai sesi recording baru - buat file CSV baru
  static Future<String?> startRecordingSession(String sessionId) async {
    try {
      _currentSessionId = sessionId;
      _totalSamplesWritten = 0;
      _recordingStartTime = DateTime.now();

      // Get directory untuk simpan file
      final directory = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final filename = 'ecg_recording_${sessionId}_$timestamp.csv';
      final filePath = path.join(directory.path, filename);

      _currentCsvFile = File(filePath);

      // Tulis header CSV
      final headers = [
        'sample_index',
        'timestamp',
        'value_mv',
        'batch_sequence',
        'elapsed_seconds',
      ];
      
      final csv = const ListToCsvConverter().convert([headers]);
      await _currentCsvFile!.writeAsString(csv, mode: FileMode.write);

      print('📄 CSV file created: $filePath');
      return filePath;
    } catch (e) {
      print('❌ Error creating CSV file: $e');
      return null;
    }
  }

  /// Append batch data ke CSV file
  static Future<bool> appendBatchData({
    required int batchSequence,
    required List<double> samples,
    required DateTime startTimestamp,
    required DateTime endTimestamp,
  }) async {
    if (_currentCsvFile == null || _currentSessionId == null) {
      print('❌ No active CSV recording session');
      return false;
    }

    try {
      final rows = <List<dynamic>>[];
      
      // Hitung elapsed time dari start recording
      final recordingStart = _recordingStartTime ?? startTimestamp;
      
      // Calculate time increment per sample (assuming 500 Hz = 0.002 seconds per sample)
      const sampleRate = 500.0;
      const timeIncrementSeconds = 1.0 / sampleRate;
      
      // Starting elapsed seconds untuk batch ini
      final batchStartElapsed = startTimestamp.difference(recordingStart).inMilliseconds / 1000.0;

      for (int i = 0; i < samples.length; i++) {
        final sampleIndex = _totalSamplesWritten + i;
        final elapsedSeconds = batchStartElapsed + (i * timeIncrementSeconds);
        
        // Timestamp untuk sample ini
        final sampleTimestamp = startTimestamp.add(
          Duration(microseconds: (i * timeIncrementSeconds * 1000000).round()),
        );

        rows.add([
          sampleIndex,
          sampleTimestamp.toIso8601String(),
          samples[i].toStringAsFixed(6),
          batchSequence,
          elapsedSeconds.toStringAsFixed(6),
        ]);
      }

      // Convert ke CSV dan append
      final csv = const ListToCsvConverter().convert(rows);
      await _currentCsvFile!.writeAsString(csv, mode: FileMode.append);

      _totalSamplesWritten += samples.length;

      print('📝 Appended ${samples.length} samples to CSV (total: $_totalSamplesWritten)');
      return true;
    } catch (e) {
      print('❌ Error appending to CSV: $e');
      return false;
    }
  }

  /// Selesai recording - return file path untuk di-share
  static Future<String?> finishRecording() async {
    if (_currentCsvFile == null) {
      print('❌ No active CSV recording to finish');
      return null;
    }

    final filePath = _currentCsvFile!.path;
    
    print('✅ CSV recording finished');
    print('📊 Total samples written: $_totalSamplesWritten');
    print('📄 File: $filePath');
    print('📦 File size: ${await _currentCsvFile!.length()} bytes');

    // Reset state
    _currentCsvFile = null;
    _currentSessionId = null;
    _totalSamplesWritten = 0;
    _recordingStartTime = null;

    return filePath;
  }

  /// Share CSV file menggunakan share dialog
  static Future<bool> shareRecording(String filePath) async {
    try {
      final file = File(filePath);
      
      if (!await file.exists()) {
        print('❌ File not found: $filePath');
        return false;
      }

      final xFile = XFile(filePath);
      final result = await Share.shareXFiles(
        [xFile],
        subject: 'ECG Recording - ${path.basename(filePath)}',
        text: 'ECG recording data from CardioGuardian app',
      );

      print('✅ Share result: ${result.status}');
      return result.status == ShareResultStatus.success;
    } catch (e) {
      print('❌ Error sharing CSV: $e');
      return false;
    }
  }

  /// Get current CSV file path (jika ada recording aktif)
  static String? getCurrentFilePath() {
    return _currentCsvFile?.path;
  }

  /// Get total samples written sejauh ini
  static int getTotalSamplesWritten() {
    return _totalSamplesWritten;
  }

  /// Check apakah sedang ada recording aktif
  static bool get isRecording => _currentCsvFile != null;

  /// Get list semua file CSV recording yang pernah dibuat
  static Future<List<String>> getAllRecordingFiles() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final files = directory
          .listSync()
          .where((item) => item is File && item.path.endsWith('.csv'))
          .map((item) => item.path)
          .toList();
      
      // Sort by modification time (newest first)
      files.sort((a, b) {
        final aTime = File(a).lastModifiedSync();
        final bTime = File(b).lastModifiedSync();
        return bTime.compareTo(aTime);
      });

      return files;
    } catch (e) {
      print('❌ Error getting recording files: $e');
      return [];
    }
  }
}
