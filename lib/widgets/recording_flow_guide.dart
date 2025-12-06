import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Widget untuk step-by-step flow guidance
class RecordingFlowGuide extends StatelessWidget {
  final int currentStep;
  final bool isSessionValidated;
  final bool isDeviceConnected;
  final VoidCallback? onScanQR;
  final VoidCallback? onScanDevice;
  final String? healthcareProvider;
  final int? maxDuration;

  const RecordingFlowGuide({
    super.key,
    required this.currentStep,
    required this.isSessionValidated,
    required this.isDeviceConnected,
    this.onScanQR,
    this.onScanDevice,
    this.healthcareProvider,
    this.maxDuration,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recording Setup',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF134E4A),
            ),
          ),
          const SizedBox(height: 16),
          
          // Step 1: QR Validation
          _buildStep(
            step: 1,
            title: 'Validate Session',
            description: 'Scan QR code from healthcare provider',
            status: isSessionValidated ? StepStatus.completed : StepStatus.current,
            onAction: onScanQR,
            actionText: 'Scan QR Code',
            additionalInfo: isSessionValidated && healthcareProvider != null
                ? 'Validated with $healthcareProvider (${maxDuration}min max)'
                : null,
          ),
          
          const SizedBox(height: 16),
          
          // Step 2: Device Connection
          _buildStep(
            step: 2,
            title: 'Connect Device',
            description: 'Find and connect to CardioGuardian device',
            status: !isSessionValidated
                ? StepStatus.disabled
                : isDeviceConnected
                    ? StepStatus.completed
                    : StepStatus.current,
            onAction: isSessionValidated ? onScanDevice : null,
            actionText: 'Scan Devices',
          ),
          
          const SizedBox(height: 16),
          
          // Step 3: Ready to Record
          _buildStep(
            step: 3,
            title: 'Start Recording',
            description: 'Everything ready for heart monitoring',
            status: !isSessionValidated || !isDeviceConnected
                ? StepStatus.disabled
                : StepStatus.ready,
          ),
        ],
      ),
    );
  }

  Widget _buildStep({
    required int step,
    required String title,
    required String description,
    required StepStatus status,
    VoidCallback? onAction,
    String? actionText,
    String? additionalInfo,
  }) {
    Color getStatusColor() {
      switch (status) {
        case StepStatus.completed:
          return Colors.green;
        case StepStatus.current:
          return const Color(0xFF0D9488);
        case StepStatus.ready:
          return Colors.blue;
        case StepStatus.disabled:
          return Colors.grey;
      }
    }

    IconData getStatusIcon() {
      switch (status) {
        case StepStatus.completed:
          return Icons.check_circle;
        case StepStatus.current:
          return Icons.radio_button_checked;
        case StepStatus.ready:
          return Icons.play_circle;
        case StepStatus.disabled:
          return Icons.radio_button_unchecked;
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Step indicator
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: getStatusColor().withValues(alpha: 0.1),
            border: Border.all(
              color: getStatusColor(),
              width: 2,
            ),
          ),
          child: Icon(
            getStatusIcon(),
            size: 20,
            color: getStatusColor(),
          ),
        ),
        const SizedBox(width: 16),
        
        // Step content
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: getStatusColor(),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
              if (additionalInfo != null) ...[
                const SizedBox(height: 4),
                Text(
                  additionalInfo,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.green[700],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              if (onAction != null && actionText != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onAction,
                    icon: const Icon(Icons.qr_code_scanner, size: 16),
                    label: Text(actionText),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: getStatusColor(),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

enum StepStatus {
  completed,    // Step selesai
  current,      // Step aktif sekarang
  ready,        // Step siap dilakukan
  disabled,     // Step belum bisa dilakukan
}