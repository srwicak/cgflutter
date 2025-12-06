import 'package:flutter/material.dart';

class RecordingSummaryScreen extends StatelessWidget {
  final String recordingId;
  final int totalSamples;
  final int durationSeconds;
  final int totalBatches;
  final double? averageSampleRate; // Average Hz dari semua batch
  final VoidCallback? onNavigateToHome;
  final VoidCallback? onNavigateToHistory;

  const RecordingSummaryScreen({
    super.key,
    required this.recordingId,
    required this.totalSamples,
    required this.durationSeconds,
    required this.totalBatches,
    this.averageSampleRate,
    this.onNavigateToHome,
    this.onNavigateToHistory,
  });

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  String _formatNumber(int number) {
    return number
        .toString()
        .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
(Match m) => '${m[1]},');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recording Selesai'),
        backgroundColor: Colors.green[800],
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Success Icon
            Center(
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle,
                  size: 80,
                  color: Colors.green[600],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Success Message
            Text(
              'Recording Berhasil!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.green[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Data ECG Anda telah berhasil direkam dan disimpan',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 32),

            // Statistics Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.bar_chart, color: Colors.blue[600], size: 28),
                        const SizedBox(width: 12),
                        const Text(
                          'Statistik Recording',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    _buildStatRow(
                      'Total Samples',
                      _formatNumber(totalSamples),
                      Icons.timeline,
                      Colors.purple,
                    ),
                    const Divider(height: 32),

                    _buildStatRow(
                      'Durasi Recording',
                      _formatDuration(durationSeconds),
                      Icons.timer,
                      Colors.orange,
                    ),
                    const Divider(height: 32),

                    _buildStatRow(
                      'Total Batch Terkirim',
                      _formatNumber(totalBatches),
                      Icons.cloud_upload,
                      Colors.green,
                    ),
                    const Divider(height: 32),

                    _buildStatRow(
                      'Sample Rate',
                      averageSampleRate != null 
                          ? '${averageSampleRate!.toStringAsFixed(1)} Hz'
                          : '~400 Hz (estimated)',
                      Icons.speed,
                      Colors.blue,
                    ),
                    const Divider(height: 32),

                    _buildStatRow(
                      'Recording ID',
                      recordingId.length > 12
                          ? '${recordingId.substring(0, 12)}...'
                          : recordingId,
                      Icons.fingerprint,
                      Colors.teal,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Action Buttons
            ElevatedButton(
              onPressed: () {
                if (onNavigateToHome != null) {
                  // Use callback if provided
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  onNavigateToHome!();
                } else {
                  // Fallback to default navigation
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/',
                    (route) => false,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[700],
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.home),
                  SizedBox(width: 8),
                  Text(
                    'Kembali ke Home',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            OutlinedButton(
              onPressed: () {
                if (onNavigateToHistory != null) {
                  // Use callback if provided
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  onNavigateToHistory!();
                } else {
                  // Fallback to default navigation to home
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/',
                    (route) => false,
                  );
                }
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.blue[700],
                side: BorderSide(color: Colors.blue[700]!, width: 2),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history),
                  SizedBox(width: 8),
                  Text(
                    'Lihat Riwayat Recording',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(
      String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
