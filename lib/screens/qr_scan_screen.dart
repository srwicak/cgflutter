import 'package:flutter/material.dart';
import 'package:cardioguardian/services/qr_service.dart';
import 'package:cardioguardian/screens/device_scan_screen.dart';
import 'package:cardioguardian/widgets/qr_scanner.dart';

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  _QrScanScreenState createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final QrService _qrService = QrService();
  bool _isValidating = false;

  Future<void> _validateQrCode(String qrCode) async {
    final trimmedQrCode = qrCode.trim();

    print('🎯 QR Scan: Memulai validasi QR Code');
    print(
      '📱 QR Code input: ${trimmedQrCode.substring(0, trimmedQrCode.length > 50 ? 50 : trimmedQrCode.length)}...',
    );

    if (trimmedQrCode.isEmpty) {
      print('❌ QR Scan: QR Code kosong');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('QR Code tidak boleh kosong'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (_isValidating) {
      print('⏳ QR Scan: Sudah sedang validasi, skip');
      return;
    }

    setState(() {
      _isValidating = true;
    });

    // Show loading dialog
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  'Memvalidasi QR Code...',
                  style: TextStyle(color: Colors.grey[700]),
                ),
              ],
            ),
          ),
        ),
      );
    }

    try {
      print('🔄 QR Scan: Memanggil QR service...');
      final result = await _qrService.validateQrCode(trimmedQrCode);
      print('✅ QR Scan: Dapat response dari QR service');
      print(
        '📊 QR Scan: Success = ${result['success']}, Message = ${result['message']}',
      );

      // Close loading dialog
      if (mounted) {
        Navigator.of(context).pop();
      }

      if (result['success'] == true) {
        print('🎉 QR Scan: QR Code valid, navigasi ke device scan');
        // QR Code valid, lanjut ke scan device
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DeviceScanScreen(
                qrCode: trimmedQrCode,
                qrSessionData: result['data'],
              ),
            ),
          );
        }
      } else {
        print('❌ QR Scan: QR Code tidak valid');
        if (mounted) {
          // Tampilkan dialog error dengan pesan yang informatif
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red[700], size: 28),
                  const SizedBox(width: 12),
                  const Text('QR Code Tidak Valid'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result['message'] ?? 'QR Code tidak valid',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Jika Anda memerlukan bantuan, silakan hubungi tenaga medis di fasilitas kesehatan Anda.',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.blue[900],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop(); // Close dialog
                  },
                  child: const Text('Scan Ulang'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop(); // Close dialog
                    Navigator.of(context).pop(); // Back to dashboard
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey[600],
                  ),
                  child: const Text('Kembali'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      print('💥 QR Scan: Error saat validasi QR Code');
      print('📄 Error: $e');
      print('📍 StackTrace: $stackTrace');

      // Close loading dialog
      if (mounted) {
        Navigator.of(context).pop();
      }

      if (mounted) {
        // Tampilkan dialog error dengan informasi yang jelas
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red[700], size: 28),
                const SizedBox(width: 12),
                const Text('Terjadi Kesalahan'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Terjadi kesalahan saat memvalidasi QR Code. Kemungkinan penyebab:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                _buildErrorCause(
                  Icons.wifi_off,
                  'Tidak terhubung ke internet',
                ),
                _buildErrorCause(
                  Icons.qr_code_2,
                  'QR Code rusak atau tidak terbaca',
                ),
                _buildErrorCause(
                  Icons.person_off,
                  'QR Code bukan untuk akun Anda',
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Pastikan koneksi internet Anda stabil, lalu coba scan ulang. Jika masalah berlanjut, hubungi tenaga medis.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.blue[900],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(); // Close dialog
                },
                child: const Text('Scan Ulang'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(); // Close dialog
                  Navigator.of(context).pop(); // Back to dashboard
                },
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey[600],
                ),
                child: const Text('Kembali'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isValidating = false;
        });
      }
    }
  }

  Widget _buildErrorCause(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey[700]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14, color: Colors.grey[800]),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Langsung tampilkan QR Scanner
    return QRScannerWidget(
      onCodeScanned: (qrCode) {
        print(
          '📷 QR Scanner: Code scanned: ${qrCode.substring(0, qrCode.length > 50 ? 50 : qrCode.length)}...',
        );
        _validateQrCode(qrCode);
      },
      onCancel: () {
        Navigator.of(context).pop();
      },
    );
  }
}
