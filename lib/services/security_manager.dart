import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

class SecurityManager {
  Timer? _inactivityTimer;
  Function()? _onSecurityBreach;
  bool _isRecording = false;
  DateTime? _recordingStartTime;
  DateTime? _sessionEndTime;
  int? _maxDurationMinutes;
  
  // Confirmation states
  bool _firstStopAttempt = true;
  DateTime? _firstStopTime;
  
  // Prevent accidental stop during recording
  Future<bool> confirmStopRecording(BuildContext context) async {
    if (!_isRecording) return true;
    
    // First attempt - show warning
    if (_firstStopAttempt) {
      _firstStopAttempt = false;
      _firstStopTime = DateTime.now();
      
      // Vibrate for feedback
      if (await Vibration.hasVibrator()) {
        Vibration.vibrate(duration: 200);
      }
      
      // Show confirmation dialog
      return await _showStopConfirmationDialog(context);
    }
    
    // Second attempt - require confirmation within 5 seconds
    final timeSinceFirstStop = DateTime.now().difference(_firstStopTime!);
    if (timeSinceFirstStop.inSeconds <= 5) {
      return await _showFinalStopConfirmationDialog(context);
    } else {
      // Reset if too much time passed
      _firstStopAttempt = true;
      _firstStopTime = null;
      return await confirmStopRecording(context);
    }
  }

  // Monitor for accidental button presses
  void startRecordingSecurity({
    required int maxDurationMinutes,
    Function()? onSecurityBreach,
  }) {
    _isRecording = true;
    _recordingStartTime = DateTime.now();
    _maxDurationMinutes = maxDurationMinutes;
    _sessionEndTime = _recordingStartTime!.add(Duration(minutes: maxDurationMinutes));
    _onSecurityBreach = onSecurityBreach;
    _firstStopAttempt = true;
    _firstStopTime = null;
    
    // Disable back button during recording
    SystemChannels.platform.setMethodCallHandler((call) async {
      if (call.method == 'SystemNavigator.pop' && _isRecording) {
        // Show confirmation dialog instead of exiting
        return false; // Prevent default back button behavior
      }
      return null;
    });
    
    // Monitor for inactivity
    _startInactivityMonitoring();
    
    // Monitor recording duration
    _startDurationMonitoring();
  }

  void stopRecordingSecurity() {
    _isRecording = false;
    _recordingStartTime = null;
    _sessionEndTime = null;
    _maxDurationMinutes = null;
    _firstStopAttempt = true;
    _firstStopTime = null;
    
    _stopInactivityMonitoring();
    _stopDurationMonitoring();
    
    // Reset system navigator
    SystemChannels.platform.setMethodCallHandler(null);
  }

  // Inactivity monitoring
  void _startInactivityMonitoring() {
    _resetInactivityTimer();
  }

  void _stopInactivityMonitoring() {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(const Duration(minutes: 2), () {
      // After 2 minutes of inactivity, trigger security breach
      _onSecurityBreach?.call();
      
      // Could pause recording or show warning
      if (_isRecording) {
        // Auto-pause recording
        _pauseRecordingDueToInactivity();
      }
    });
  }

  // Duration monitoring
  Timer? _durationTimer;
  
  void _startDurationMonitoring() {
    _durationTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (_isRecording && _sessionEndTime != null) {
        final remainingTime = _sessionEndTime!.difference(DateTime.now());
        
        if (remainingTime.inMinutes <= 5 && remainingTime.inMinutes > 0) {
          // Warning when 5 minutes left
          _showTimeWarning('${remainingTime.inMinutes} minutes remaining');
        } else if (remainingTime.inMinutes <= 1) {
          // Final warning
          _showTimeWarning('Less than 1 minute remaining');
        } else if (remainingTime.isNegative) {
          // Auto-stop when time is up
          _autoStopRecording();
          timer.cancel();
        }
      }
    });
  }

  void _stopDurationMonitoring() {
    _durationTimer?.cancel();
    _durationTimer = null;
  }

  void _pauseRecordingDueToInactivity() {
    // Implementation for pausing recording
    // This would integrate with your recording logic
    if (onInactivityPause != null) {
      onInactivityPause!();
    }
  }

  void _autoStopRecording() {
    // Auto-stop when session time expires
    if (onAutoStop != null) {
      onAutoStop!();
    }
  }

  void _showTimeWarning(String message) {
    if (onTimeWarning != null) {
      onTimeWarning!(message);
    }
  }

  // Validate recording duration against QR code limits
  bool isRecordingTimeValid(DateTime currentTime) {
    if (_recordingStartTime == null || _maxDurationMinutes == null) return true;
    
    final actualDuration = currentTime.difference(_recordingStartTime!);
    final maxDuration = Duration(minutes: _maxDurationMinutes!);
    
    return actualDuration <= maxDuration;
  }

  // Get remaining time
  Duration? getRemainingTime() {
    if (_sessionEndTime == null) return null;
    final remaining = _sessionEndTime!.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  // User activity detection
  void onUserActivity() {
    if (_isRecording) {
      _resetInactivityTimer();
    }
  }

  // Callbacks for integration
  VoidCallback? onInactivityPause;
  VoidCallback? onAutoStop;
  Function(String)? onTimeWarning;

  // Confirmation dialogs
  Future<bool> _showStopConfirmationDialog(BuildContext context) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.warning, color: Colors.orange),
              SizedBox(width: 8),
              Text('Confirm Stop Recording'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Are you sure you want to stop recording?'),
              SizedBox(height: 8),
              Text(
                'Tap STOP again within 5 seconds to confirm',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                // Reset state on cancel
                _firstStopAttempt = true;
                _firstStopTime = null;
                Navigator.of(context).pop(false);
              },
              child: Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: Text('STOP'),
            ),
          ],
        );
      },
    ) ?? false;
  }

  Future<bool> _showFinalStopConfirmationDialog(BuildContext context) async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.warning, color: Colors.red),
              SizedBox(width: 8),
              Text('Final Confirmation'),
            ],
          ),
          content: Text(
            'This will permanently stop the recording session. Are you absolutely sure?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                // Reset state on cancel
                _firstStopAttempt = true;
                _firstStopTime = null;
                Navigator.of(context).pop(false);
              },
              child: Text('CANCEL'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: Text('YES, STOP'),
            ),
          ],
        );
      },
    ) ?? false;
  }
}

// Extension for BuildContext to show security warnings
extension SecurityContext on BuildContext {
  void showSecurityWarning(String message) {
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.security, color: Colors.white),
            SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.orange,
        duration: Duration(seconds: 3),
      ),
    );
  }

  void showTimeWarning(String message) {
    ScaffoldMessenger.of(this).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.timer, color: Colors.white),
            SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.blue,
        duration: Duration(seconds: 5),
      ),
    );
  }
}