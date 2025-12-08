import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cardioguardian/services/recording_service.dart';
import 'package:cardioguardian/services/ble_recording_service.dart';
import 'package:cardioguardian/services/recording_health_monitor.dart';
import 'package:cardioguardian/screens/recording_summary_screen.dart';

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
  bool _isStartingRecording = false; // Guard untuk prevent duplicate calls
  String? _recordingId;
  String? _errorMessage;
  int _dataPoints = 0;
  Timer? _dataTimer;
  Timer? _durationTimer;
  Timer? _healthCheckTimer;
  int _elapsedSeconds = 0;
  int _totalSamples = 0; // Total samples dari BLE
  int? _maxDurationSeconds;
  String? _healthWarning; // Warning message untuk ditampilkan
  bool _isHealthy = true; // Status kesehatan recording

  @override
  void initState() {
    super.initState();
    // Setup callback untuk update sample count dari BLE
    BleRecordingService.onSampleCountUpdate = (totalSamples) {
      if (mounted) {
        setState(() {
          _totalSamples = totalSamples;
        });
      }
    };
    
    // Setup callback untuk health monitoring alerts
    RecordingHealthMonitor.onAlert = (message, type) {
      if (mounted) {
        setState(() {
          if (type == AlertType.success) {
            _healthWarning = null;
            _isHealthy = true;
          } else {
            _healthWarning = message;
            _isHealthy = type != AlertType.error;
          }
        });
      }
    };
  }

  @override
  void dispose() {
    _dataTimer?.cancel();
    _durationTimer?.cancel();
    _healthCheckTimer?.cancel();
    BleRecordingService.onSampleCountUpdate = null;
    RecordingHealthMonitor.onAlert = null;
    super.dispose();
  }

  Future<void> _startRecording() async {
    // Guard: Prevent duplicate calls
    if (_isStartingRecording || _isRecording) {
      print('⚠️ Recording sudah dimulai atau sedang diproses, abaikan request');
      return;
    }

    setState(() {
      _isLoading = true;
      _isStartingRecording = true;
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
            _errorMessage = 'Upload token tidak tersedia dari server';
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

        // Timer untuk update health status UI setiap 2 detik
        _healthCheckTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
          if (mounted && _isRecording) {
            final status = RecordingHealthMonitor.getStatus();
            setState(() {
              _isHealthy = status.isHealthy;
              if (!status.isHealthy) {
                _healthWarning = status.getStatusMessage();
              } else {
                _healthWarning = null;
              }
            });
          }
        });
      } else {
        final errorMessage = result['message'] ?? 'Gagal memulai recording';
        setState(() {
          _errorMessage = errorMessage;
        });
        
        // Show error dialog untuk kesalahan yang perlu perhatian user
        if (mounted && errorMessage.toLowerCase().contains('qr')) {
          _showErrorDialog(
            'QR Code Bermasalah',
            errorMessage,
            showRetryButton: false,
          );
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isStartingRecording = false;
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
    _healthCheckTimer?.cancel();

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
        final totalBatches = (_totalSamples / 4000).ceil(); // 4000 samples per batch @ 400 Hz
        final recordingIdFinal = _recordingId!;
        final totalSamplesFinal = _totalSamples;
        final durationFinal = _elapsedSeconds;
        
        // Hitung average sample rate dari total samples / duration
        final averageHz = durationFinal > 0 
            ? (totalSamplesFinal / durationFinal).toDouble() 
            : null;

        setState(() {
          _isRecording = false;
          _elapsedSeconds = 0;
        });

        if (mounted) {
          // Navigate ke summary screen with navigation callbacks
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => RecordingSummaryScreen(
                recordingId: recordingIdFinal,
                totalSamples: totalSamplesFinal,
                durationSeconds: durationFinal,
                totalBatches: totalBatches,
                averageSampleRate: averageHz, // Pass actual Hz
                onNavigateToHome: () {
                  // Navigate to home - which is the first route
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/',
                    (route) => false,
                  );
                },
                onNavigateToHistory: () {
                  // Navigate to home and switch to history tab
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/',
                    (route) => false,
                  );
                  // Note: Tab switching will need to be handled by the main app
                  // if it has a global key or state management for tabs
                },
              ),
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

  void _showErrorDialog(String title, String message, {bool showRetryButton = true}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red[600]),
            const SizedBox(width: 8),
            Expanded(child: Text(title)),
          ],
        ),
        content: Text(message),
        actions: [
          if (showRetryButton)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _startRecording();
              },
              child: const Text('Coba Lagi'),
            ),
          TextButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              // Kembali ke DashboardScreen dengan clear semua screen
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/',
                (route) => false,
              );
            },
            child: const Text('Kembali ke Dashboard'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recording Data'),
        backgroundColor: Colors.orange[800],
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            if (_isRecording) {
              final shouldPop = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Recording Aktif'),
                  content: const Text('Recording sedang berjalan. Yakin ingin keluar?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Batal'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Ya, Keluar'),
                    ),
                  ],
                ),
              );
              if (shouldPop == true && mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/',
                  (route) => false,
                );
              }
            } else {
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/',
                (route) => false,
              );
            }
          },
        ),
      ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // HEALTH WARNING BANNER - Tampil saat ada masalah
              if (_isRecording && _healthWarning != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _isHealthy ? Colors.orange[50] : Colors.red[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isHealthy ? Colors.orange[600]! : Colors.red[600]!,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isHealthy ? Icons.warning_amber : Icons.error_outline,
                        color: _isHealthy ? Colors.orange[700] : Colors.red[700],
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isHealthy ? 'PERINGATAN' : 'KONEKSI TERPUTUS',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: _isHealthy ? Colors.orange[900] : Colors.red[900],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _healthWarning!,
                              style: TextStyle(
                                fontSize: 14,
                                color: _isHealthy ? Colors.orange[800] : Colors.red[800],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              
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
                      color: _isRecording 
                          ? (_isHealthy ? Colors.red[800] : Colors.orange[600])
                          : Colors.grey[600],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _isRecording ? 'Recording Aktif' : 'Recording Nonaktif',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: _isRecording
                            ? (_isHealthy ? Colors.red[800] : Colors.orange[600])
                            : Colors.grey[600],
                      ),
                    ),
                    // Status indicator untuk recording
                    if (_isRecording) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _isHealthy ? Colors.green[100] : Colors.orange[100],
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _isHealthy ? Colors.green[600]! : Colors.orange[600]!,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _isHealthy ? Icons.check_circle : Icons.warning,
                              size: 16,
                              color: _isHealthy ? Colors.green[700] : Colors.orange[700],
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _isHealthy ? 'Koneksi Stabil' : 'Koneksi Bermasalah',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _isHealthy ? Colors.green[900] : Colors.orange[900],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Total Samples: ${_totalSamples.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    if (_totalSamples > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Batches: ${(_totalSamples / 5000).ceil()}',
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      ),
                    ],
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
                onPressed: (_isLoading || _isStartingRecording)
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
              onPressed: () {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/',
                  (route) => false,
                );
              },
              child: const Text('Kembali ke Dashboard'),
            ),
          ],
        ),
      ),
    );
  }
}
