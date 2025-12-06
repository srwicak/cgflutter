import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Widget untuk step-by-step flow guidance dengan overflow protection
class SafeRecordingFlowGuide extends StatelessWidget {
  final int currentStep;
  final bool isSessionValidated;
  final bool isDeviceConnected;
  final VoidCallback? onScanQR;
  final VoidCallback? onScanDevice;
  final String? healthcareProvider;
  final int? maxDuration;

  const SafeRecordingFlowGuide({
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmallScreen = constraints.maxWidth < 360;
        final isVerySmallScreen = constraints.maxWidth < 320;
        
        return Container(
          margin: EdgeInsets.all(isSmallScreen ? 8 : 16),
          padding: EdgeInsets.all(isVerySmallScreen ? 12 : 20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(25), // withValues(alpha: 0.1) diganti
                blurRadius: 8,
                spreadRadius: 1,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Recording Setup',
                  style: GoogleFonts.poppins(
                    fontSize: isSmallScreen ? 18 : 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF134E4A),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              
              // Step 1: QR Validation
              _buildSafeStep(
                step: 1,
                title: 'Validate Session',
                description: 'Scan QR code from healthcare provider',
                status: isSessionValidated ? StepStatus.completed : StepStatus.current,
                onAction: onScanQR,
                actionText: 'Scan QR Code',
                additionalInfo: isSessionValidated && healthcareProvider != null
                    ? 'Validated with $healthcareProvider (${maxDuration}min max)'
                    : null,
                isSmallScreen: isSmallScreen,
              ),
              
              const SizedBox(height: 12),
              
              // Step 2: Device Connection
              _buildSafeStep(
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
                isSmallScreen: isSmallScreen,
              ),
              
              const SizedBox(height: 12),
              
              // Step 3: Ready to Record
              _buildSafeStep(
                step: 3,
                title: 'Start Recording',
                description: 'Everything ready for heart monitoring',
                status: !isSessionValidated || !isDeviceConnected
                    ? StepStatus.disabled
                    : StepStatus.ready,
                isSmallScreen: isSmallScreen,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSafeStep({
    required int step,
    required String title,
    required String description,
    required StepStatus status,
    VoidCallback? onAction,
    String? actionText,
    String? additionalInfo,
    required bool isSmallScreen,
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
          width: isSmallScreen ? 28 : 32,
          height: isSmallScreen ? 28 : 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: getStatusColor().withAlpha(25), // withValues(alpha: 0.1) diganti
            border: Border.all(
              color: getStatusColor(),
              width: 2,
            ),
          ),
          child: Icon(
            getStatusIcon(),
            size: isSmallScreen ? 16 : 20,
            color: getStatusColor(),
          ),
        ),
        const SizedBox(width: 12),
        
        // Step content
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: isSmallScreen ? 14 : 16,
                    fontWeight: FontWeight.w600,
                    color: getStatusColor(),
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: Text(
                  description,
                  style: GoogleFonts.poppins(
                    fontSize: isSmallScreen ? 12 : 14,
                    color: Colors.grey[600],
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ),
              if (additionalInfo != null) ...[
                const SizedBox(height: 4),
                Flexible(
                  child: Text(
                    additionalInfo,
                    style: GoogleFonts.poppins(
                      fontSize: isSmallScreen ? 10 : 12,
                      color: Colors.green[700],
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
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
                    label: Text(
                      actionText,
                      style: GoogleFonts.poppins(
                        fontSize: isSmallScreen ? 12 : 14,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: getStatusColor(),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(
                        vertical: isSmallScreen ? 6 : 8,
                        horizontal: isSmallScreen ? 8 : 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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