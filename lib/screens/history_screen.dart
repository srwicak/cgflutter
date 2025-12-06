import 'package:flutter/material.dart';
import 'package:cardioguardian/services/recording_service.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  _HistoryScreenState createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final RecordingService _recordingService = RecordingService();
  List<dynamic> _recordings = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadRecordingHistory();
  }

  Future<void> _loadRecordingHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _recordingService.getRecordingHistory();
      
      if (result['success'] == true) {
        setState(() {
          _recordings = result['recordings'] ?? [];
        });
      } else {
        setState(() {
          _errorMessage = result['message'] ?? 'Gagal memuat history';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History Recording'),
        backgroundColor: Colors.purple[800],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadRecordingHistory,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? _buildErrorWidget()
              : _recordings.isEmpty
                  ? _buildEmptyWidget()
                  : _buildRecordingsList(),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Colors.red[600],
          ),
          const SizedBox(height: 16),
          Text(
            _errorMessage!,
            style: TextStyle(
              fontSize: 16,
              color: Colors.red[700],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadRecordingHistory,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[600],
              foregroundColor: Colors.white,
            ),
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.history,
            size: 64,
            color: Colors.grey[600],
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada data recording',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Mulai recording untuk melihat history di sini',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingsList() {
    return RefreshIndicator(
      onRefresh: _loadRecordingHistory,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _recordings.length,
        itemBuilder: (context, index) {
          final recording = _recordings[index];
          return _buildRecordingCard(recording);
        },
      ),
    );
  }

  Widget _buildRecordingCard(Map<String, dynamic> recording) {
    final startTime = recording['start_time'] ?? 'Unknown';
    final endTime = recording['end_time'];
    final duration = recording['duration'] ?? 0;
    final dataPoints = recording['data_points'] ?? 0;
    final location = recording['location'] ?? 'Unknown Location';
    
    // Status review dokter
    final reviewedByDoctor = recording['reviewed_by_doctor'] ?? false;
    final doctorName = recording['doctor_name'];
    final hasNotes = recording['has_notes'] ?? false;
    final reviewedAt = recording['reviewed_at'];
    
    final isCompleted = endTime != null;
    final statusColor = isCompleted ? Colors.green : Colors.orange;
    final statusText = isCompleted ? 'Selesai' : 'Aktif';
    final statusIcon = isCompleted ? Icons.check_circle : Icons.play_circle;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 16, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        statusText,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _showRecordingDetails(recording),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Start: ${_formatDateTime(startTime)}',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
            if (endTime != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.schedule, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'End: ${_formatDateTime(endTime)}',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.location_on, size: 16, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    location,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Status Review Dokter
            if (isCompleted) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: reviewedByDoctor ? Colors.green[50] : Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: reviewedByDoctor 
                        ? Colors.green.withOpacity(0.3) 
                        : Colors.orange.withOpacity(0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          reviewedByDoctor ? Icons.verified : Icons.pending,
                          size: 20,
                          color: reviewedByDoctor ? Colors.green[700] : Colors.orange[700],
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            reviewedByDoctor 
                                ? 'Sudah Dilihat Dokter' 
                                : 'Menunggu Review Dokter',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: reviewedByDoctor ? Colors.green[700] : Colors.orange[700],
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (reviewedByDoctor) ...[
                      const SizedBox(height: 8),
                      if (doctorName != null)
                        Row(
                          children: [
                            Icon(Icons.person, size: 16, color: Colors.grey[600]),
                            const SizedBox(width: 4),
                            Text(
                              'Dr. $doctorName',
                              style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                            ),
                            if (reviewedAt != null) ...[
                              const SizedBox(width: 8),
                              Icon(Icons.access_time, size: 16, color: Colors.grey[600]),
                              const SizedBox(width: 4),
                              Text(
                                _formatDateTime(reviewedAt),
                                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                              ),
                            ],
                          ],
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            hasNotes ? Icons.note_alt : Icons.note_outlined,
                            size: 16,
                            color: hasNotes ? Colors.blue[700] : Colors.grey[600],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            hasNotes ? 'Ada Catatan Dokter' : 'Belum Ada Catatan',
                            style: TextStyle(
                              fontSize: 12,
                              color: hasNotes ? Colors.blue[700] : Colors.grey[600],
                              fontWeight: hasNotes ? FontWeight.w600 : FontWeight.normal,
                            ),
                          ),
                          if (hasNotes) ...[
                            const Spacer(),
                            TextButton(
                              onPressed: () => _showDoctorNotes(recording),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text('Lihat', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Stats
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatItem('Durasi', _formatDuration(duration)),
                  _buildStatItem('Data Points', dataPoints.toString()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  void _showDoctorNotes(Map<String, dynamic> recording) {
    final doctorNotes = recording['doctor_notes'] ?? 'Tidak ada catatan';
    final diagnosis = recording['diagnosis'];
    final doctorName = recording['doctor_name'] ?? 'Dokter';
    final reviewedAt = recording['reviewed_at'];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.medical_information, color: Colors.blue[700]),
            const SizedBox(width: 8),
            const Text('Catatan Dokter'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reviewedAt != null) ...[
                Text(
                  'Direview: ${_formatDateTime(reviewedAt)}',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                'Oleh: Dr. $doctorName',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.grey[700]),
              ),
              const Divider(height: 24),
              if (diagnosis != null) ...[
                Text(
                  'Diagnosa:',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  diagnosis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                'Catatan:',
                style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                doctorNotes,
                style: const TextStyle(fontSize: 14),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showRecordingDetails(Map<String, dynamic> recording) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Detail Recording'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Recording ID', recording['id']?.toString() ?? 'Unknown'),
              _buildDetailRow('Start Time', _formatDateTime(recording['start_time'] ?? 'Unknown')),
              _buildDetailRow('End Time', _formatDateTime(recording['end_time'] ?? 'Belum selesai')),
              _buildDetailRow('Duration', _formatDuration(recording['duration'] ?? 0)),
              _buildDetailRow('Data Points', recording['data_points']?.toString() ?? '0'),
              _buildDetailRow('Location', recording['location'] ?? 'Unknown'),
              _buildDetailRow('Device ID', recording['device_id']?.toString() ?? 'Unknown'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _formatDateTime(String dateTimeStr) {
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateTimeStr;
    }
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    if (minutes > 0) {
      return '${minutes}m ${remainingSeconds}s';
    } else {
      return '${remainingSeconds}s';
    }
  }
}