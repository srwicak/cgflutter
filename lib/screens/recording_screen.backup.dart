import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cardioguardian/services/recording_service.dart';
import 'package:cardioguardian/services/ble_recording_service.dart';

class RecordingScreen extends StatefulWidget {
  final String qrCode;
  final Map<String, dynamic> qrSessionData;
  final String deviceId;
  final Map<String, dynamic> deviceData;

  const RecordingScreen({
    super.key,
    required this.qrCode,
    required this.qrSessionData,
    required this.deviceId,
    required this.deviceData,
  });

  @override
  _RecordingScreenState createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> {
  final RecordingService _recordingService = RecordingService();
  bool _isRecording = false;
  bool _isLoading = false;
  String? _recordingId;
  String? _errorMessage;
  int _dataPoints = 0;
  Timer? _dataTimer;
  Timer? _durationTimer;
  int _elapsedSeconds = 0;
  int _totalSamples = 0; // Total samples dari BLE
  int? _maxDurationSeconds;

  @override
  void dispose() {
    _dataTimer?.cancel();
    _durationTimer?.cancel();
    BleRecordingService.onSampleCountUpdate = null;
    super.dispose();
  }

  Future<void> _startRecording() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Ambil max duration dari QR session data
    _maxDurationSeconds = widget.qrSessionData['max_duration_seconds'] as int?;

    try {
      final result = await _recordingService.startRecording(
        deviceId: widget.deviceId,
        qrSessionId: widget.qrSessionData['session_id'] ?? 'default_session',
        location: 'Mobile Recording',
        notes: 'Recording dari mobile app',
      );

      if (result['success'] == true) {
        // Extract recording_id safely
        final recordingId = result['recording_id']?.toString();
        final uploadToken = result['upload_token']?.toString();
        
        if (recordingId == null) {
          setState(() {
            _errorMessage = 'Recording ID tidak ditemukan dalam response';
          });
          return;
        }

        setState(() {
          _isRecording = true;
          _recordingId = recordingId;
          _dataPoints = 0;
          _totalSamples = 0;
          _elapsedSeconds = 0;
        });

        // Start BLE recording service dengan upload token
        if (uploadToken != null && uploadToken.isNotEmpty) {
          final bleSuccess = await BleRecordingService.startBleRecording(
            deviceId: widget.deviceId,
            sessionId: recordingId,
            maxDurationSeconds: _maxDurationSeconds ?? 3600,
            uploadToken: uploadToken,
          );

          if (!bleSuccess) {
            setState(() {
              _errorMessage = 'Gagal memulai BLE recording';
              _isRecording = false;
            });
            return;
          }
        } else {
          setState(() {
            _errorMessage = 'Upload token tidak tersedia';
            _isRecording = false;
          });
          return;
        }

        // Timer untuk tracking durasi dan warning (bukan untuk kirim data lagi)
        _durationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          setState(() {
            _elapsedSeconds++;
          });

          // Warning jika mendekati batas waktu (5 menit sebelum habis)
          if (_maxDurationSeconds != null) {
            final remainingSeconds = _maxDurationSeconds! - _elapsedSeconds;
            if (remainingSeconds == 300) {
              // 5 menit
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('⚠️ Sisa waktu recording: 5 menit'),
                  backgroundColor: Colors.orange,
                ),
              );
            } else if (remainingSeconds == 60) {
              // 1 menit
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('⚠️ Sisa waktu recording: 1 menit'),
                  backgroundColor: Colors.red,
                ),
              );
            } else if (remainingSeconds <= 0) {
              // Habis
              _stopRecording();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('⏰ Waktu recording habis, otomatis dihentikan'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        });
      } else {
        setState(() {
          _errorMessage = result['message'] ?? 'Gagal memulai recording';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _stopRecording() async {
    if (_recordingId == null) return;

    setState(() {
      _isLoading = true;
    });

    // Hentikan timer
    _dataTimer?.cancel();
    _durationTimer?.cancel();

    // Stop BLE recording service
    await BleRecordingService.stopBleRecording();

    try {
      final summary = {
        'duration': _elapsedSeconds,
        'total_batches': (_totalSamples / 5000).ceil(),
        'total_samples': _totalSamples,
      };

      final result = await _recordingService.stopRecording(
        recordingId: _recordingId!,
        summary: summary,
      );

      if (result['success'] == true) {
        setState(() {
          _isRecording = false;
          _recordingId = null;
          _elapsedSeconds = 0;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Recording selesai! Total samples: ${_totalSamples.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        setState(() {
          _errorMessage = result['message'] ?? 'Gagal mengakhiri recording';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recording Data'),
        backgroundColor: Colors.orange[800],
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Info Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Icon(
                      _isRecording ? Icons.mic : Icons.mic_off,
                      size: 80,
                      color: _isRecording ? Colors.red[800] : Colors.grey[600],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _isRecording ? 'Recording Aktif' : 'Recording Nonaktif',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: _isRecording
                            ? Colors.red[800]
                            : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Total Samples: ${_totalSamples.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}',
                      style: const TextStyle(fontSize: 16),
                    ),
                    if (_totalSamples > 0) ...[
                    if (_isRecording) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Durasi: ${_formatDuration(_elapsedSeconds)}',
                        style: const TextStyle(fontSize: 16),
                      ),
                      if (_maxDurationSeconds != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Sisa Waktu: ${_formatDuration(_maxDurationSeconds! - _elapsedSeconds)}',
                          style: TextStyle(
                            fontSize: 16,
                            color:
                                (_maxDurationSeconds! - _elapsedSeconds) <= 300
                                ? Colors.orange
                                : Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                    if (_recordingId != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Recording ID: ${_recordingId!.length > 8 ? '${_recordingId!.substring(0, 8)}...' : _recordingId!}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Device Info Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.device_hub, color: Colors.blue[600]),
                        const SizedBox(width: 8),
                        Text(
                          'Info Device',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Colors.grey[800],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text('Device ID: ${widget.deviceId}'),
                    Text('QR Code: ${widget.qrCode.length > 8 ? '${widget.qrCode.substring(0, 8)}...' : widget.qrCode}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Control Button
            SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading
                    ? null
                    : (_isRecording ? _stopRecording : _startRecording),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isRecording
                      ? Colors.red[800]
                      : Colors.green[800],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 4,
                ),
                child: _isLoading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          ),
                          SizedBox(width: 12),
                          Text('Processing...'),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(_isRecording ? Icons.stop : Icons.play_arrow),
                          const SizedBox(width: 8),
                          Text(
                            _isRecording ? 'Stop Recording' : 'Start Recording',
                            style: const TextStyle(fontSize: 16),
                          ),
                        ],
                      ),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red[600]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(color: Colors.red[700]),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    );
  }
}
