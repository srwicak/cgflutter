import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';

// Services
import 'services/auth_service.dart';
import 'services/qr_validation_service.dart';
import 'services/security_manager.dart';
import 'services/ble_logger.dart';
import 'services/device_history.dart';
import 'services/bonded_devices.dart';
import 'services/background_recording_service.dart';
import 'services/ble_recording_service.dart';
import 'services/notification_service.dart';
import 'services/recording_service.dart';
import 'services/recording_health_monitor.dart';

// Widgets
import 'widgets/radar_scan.dart';
import 'widgets/qr_scanner.dart';

// Screens
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/debug_connection_screen.dart';
import 'screens/device_scan_screen.dart';
import 'screens/history_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Set preferred orientations
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  // Initialize notification service
  await NotificationService.initialize();
  
  // Note: Background service akan diinisialisasi saat pertama kali digunakan
  // untuk menghindari notification muncul sebelum recording dimulai
  
  runApp(const CardioGuardianApp());
}

class CardioGuardianApp extends StatelessWidget {
  const CardioGuardianApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider(create: (_) => AuthService()),
        Provider(create: (_) => QRValidationService()),
        Provider(create: (_) => SecurityManager()),
      ],
      child: MaterialApp(
        title: 'CardioGuardian',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF0D9488),
            brightness: Brightness.light,
          ),
          textTheme: GoogleFonts.poppinsTextTheme(),
          appBarTheme: AppBarTheme(
            elevation: 0,
            centerTitle: true,
            backgroundColor: Colors.transparent,
            foregroundColor: const Color(0xFF0D9488),
            titleTextStyle: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF0D9488),
            ),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ),
        initialRoute: '/',
        routes: {
          '/': (context) => const AuthWrapper(),
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/forgot-password': (context) => const ForgotPasswordScreen(),
          '/debug-connection': (context) => const DebugConnectionScreen(),
          '/home': (context) => const LoggerPage(),
        },
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: Provider.of<AuthService>(context, listen: false).isLoggedIn(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }
        
        if (snapshot.data == true) {
          return const LoggerPage();
        } else {
          return const LoginScreen();
        }
      },
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _rotateAnimation;

  @override
  void initState() {
    super.initState();
    
    // Make splash fullscreen
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    
    _rotateAnimation = Tween<double>(begin: 0, end: 2 * 3.14159).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _controller.forward();
    
    // Navigate after animation
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    });
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF0D9488),
              const Color(0xFF115E59),
              const Color(0xFF134E4A),
            ],
          ),
        ),
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ScaleTransition(
                    scale: _scaleAnimation,
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withOpacity(0.9),
                              Colors.white.withOpacity(0.7),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 30,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        child: Center(
                          child: AnimatedBuilder(
                            animation: _rotateAnimation,
                            builder: (context, child) {
                              return Transform.rotate(
                                angle: _rotateAnimation.value,
                                child: Icon(
                                  Icons.monitor_heart,
                                  size: 60,
                                  color: const Color(0xFF0D9488),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Text(
                      'CardioGuardian',
                      style: GoogleFonts.poppins(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Text(
                      'Your Heart Health Companion',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: Colors.white.withOpacity(0.8),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class LoggerPage extends StatefulWidget {
  const LoggerPage({super.key});

  @override
  State<LoggerPage> createState() => _LoggerPageState();
}

class _LoggerPageState extends State<LoggerPage> with TickerProviderStateMixin {
  // Existing services
  final _bleLogger = BleLogger();
  final _history = DeviceHistory();
  final _devices = <DiscoveredDevice>[];
  StreamSubscription? _scanUiSub;
  String? _selectedDeviceId;
  String? _selectedDeviceName;
  static const List<String> _namePrefixes = ['cardioguardian', 'cadioguardian'];

  // New services
  late AuthService _authService;
  late QRValidationService _qrValidationService;
  late SecurityManager _securityManager;
  
  // Authentication state
  User? _currentUser;
  
  // QR Code state
  String? _currentSessionId;
  String? _uploadToken;
  String? _qrCodeCode;
  QRValidationData? _qrValidationData;
  bool _isSessionValidated = false;
  int? _maxRecordingDuration;
  DateTime? _sessionStartTime;
  
  // Recording state
  bool _logging = false;
  int _sampleCount = 0;
  int _totalSamplesReceived = 0; // Total samples dari BLE
  final double _rateHz = 0;
  final int _rateCount = 0;
  DateTime? _rateStart;
  VoidCallback? _cancelNotify;
  
  // UI animations
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _initializeServices();
    _initializeBLE();
    
    // Setup pulse animation for heart icon
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  void _initializeServices() {
    _authService = Provider.of<AuthService>(context, listen: false);
    _qrValidationService = Provider.of<QRValidationService>(context, listen: false);
    _securityManager = Provider.of<SecurityManager>(context, listen: false);
    
    // Setup security callbacks
    _securityManager.onInactivityPause = _pauseRecording;
    _securityManager.onAutoStop = _autoStopRecording;
    _securityManager.onTimeWarning = _showTimeWarning;
    
    // Setup health monitor callbacks
    RecordingHealthMonitor.onAlert = (message, type) {
      if (!mounted) return;
      
      Color bgColor;
      IconData icon;
      
      switch (type) {
        case AlertType.success:
          bgColor = Colors.green;
          icon = Icons.check_circle;
          break;
        case AlertType.warning:
          bgColor = Colors.orange;
          icon = Icons.warning;
          break;
        case AlertType.error:
          bgColor = Colors.red;
          icon = Icons.error;
          break;
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: bgColor,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
        ),
      );
    };
    
    _loadCurrentUser();
  }

  void _initializeBLE() {
    _scanUiSub = _bleLogger.scanStream.listen((d) {
      final name = (d.name).toLowerCase();
      final matchesPrefix = _namePrefixes.any((p) => name.startsWith(p));
      if (!matchesPrefix) return;
      final exists = _devices.any((e) => e.id == d.id);
      if (!exists) setState(() => _devices.add(d));
    });
  }

  Future<void> _loadCurrentUser() async {
    final user = await _authService.getCurrentUser();
    if (mounted) {
      setState(() {
        _currentUser = user;
      });
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _scanUiSub?.cancel();
    _bleLogger.stopScan();
    _bleLogger.disconnect();
    _securityManager.stopRecordingSecurity();
    super.dispose();
  }

  Future<void> _logout() async {
    await _authService.logout();
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  Future<void> _scanQRCode() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => QRScannerWidget(
          onCodeScanned: (code) async {
            Navigator.of(context).pop(true);
            await _validateQRCode(code);
          },
          onCancel: () => Navigator.of(context).pop(false),
        ),
      ),
    );
    
    if (result != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('QR code scanning cancelled')),
      );
    }
  }

  Future<void> _validateQRCode(String code) async {
    try {
      print('🎯 QR Validation: Memulai validasi QR Code');
      print('📱 QR Code input: ${code.substring(0, code.length > 50 ? 50 : code.length)}...');
      
      final result = await _qrValidationService.validateQRCode(code);
      
      print('✅ QR Validation: Dapat response dari service');
      print('📊 QR Validation: Success = ${result.success}, Error = ${result.error}');
      
      if (result.success && result.data != null) {
        print('🎉 QR Validation: QR Code valid!');
        print('📋 Session Info: ${result.data!.sessionInfo.durationMinutes} minutes');
        print('🏥 Provider: ${result.data!.healthcareProvider.name}');
        
        setState(() {
          _qrCodeCode = code;
          _qrValidationData = result.data;
          _isSessionValidated = true;
          _maxRecordingDuration = result.data!.sessionInfo.durationMinutes;
        });
        
        // Create session
        await _createSession(result.data!);

        // Navigate to Device Scan screen automatically after validation
        final qrSessionData = {
          'session_id': result.data!.qrCode.id,
          'max_duration_seconds': result.data!.sessionInfo.durationMinutes * 60,
        };
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => DeviceScanScreen(
                qrCode: code,
                qrSessionData: qrSessionData,
              ),
            ),
          );
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Session validated with ${result.data!.healthcareProvider.name}. '
              'Max duration: $_maxRecordingDuration minutes',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        print('❌ QR Validation: QR Code tidak valid - ${result.error}');
        if (mounted) {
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
                    result.error ?? 'QR Code tidak valid',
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
                    Navigator.of(context).pop();
                  },
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      print('💥 QR Validation: Error saat validasi QR Code');
      print('📄 Error: $e');
      print('📍 StackTrace: $stackTrace');
      if (mounted) {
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
                  'Terjadi kesalahan saat memvalidasi QR Code.',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pastikan Anda terhubung ke internet dan coba lagi.',
                  style: TextStyle(fontSize: 14, color: Colors.grey[800]),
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
                          'Jika masalah berlanjut, hubungi tenaga medis di fasilitas kesehatan Anda.',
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
                  Navigator.of(context).pop();
                },
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _createSession(QRValidationData data) async {
    if (_selectedDeviceId == null) return;
    
    final result = await _qrValidationService.createSession(
      qrCodeId: data.qrCode.id,
      deviceId: _selectedDeviceId!,
      deviceName: _selectedDeviceName ?? 'Unknown Device',
    );
    
    if (result.success) {
      setState(() {
        _currentSessionId = result.session?.id;
        _uploadToken = result.uploadToken;
      });
    }
  }

  // Enhanced start logging dengan BLE recording
  Future<void> _startLogging() async {
    if (!_isSessionValidated) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please scan QR code first to validate session'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_selectedDeviceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please select a device first'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    
    if (_currentSessionId == null || _uploadToken == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Session not properly initialized'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    
    // Start security monitoring
    _securityManager.startRecordingSecurity(
      maxDurationMinutes: _maxRecordingDuration ?? 60,
      onSecurityBreach: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Security alert: Inactivity detected'),
            backgroundColor: Colors.orange,
          ),
        );
      },
    );
    
    _sessionStartTime = DateTime.now();
    
    // Setup callback untuk update sample count dari BLE service
    BleRecordingService.onSampleCountUpdate = (totalSamples) {
      if (mounted) {
        setState(() {
          _totalSamplesReceived = totalSamples;
        });
      }
    };
    
    // Start BLE recording with background service
    final success = await BleRecordingService.startBleRecording(
      deviceId: _selectedDeviceId!,
      sessionId: _currentSessionId!,
      maxDurationSeconds: (_maxRecordingDuration ?? 60) * 60, // Convert minutes to seconds
      uploadToken: _uploadToken!,
    );
    
    if (success) {
      setState(() {
        _logging = true;
        _sampleCount = 0;
        _totalSamplesReceived = 0;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('BLE recording started successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to start BLE recording'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Enhanced stop logging dengan security confirmation
  Future<void> _stopLogging() async {
    if (!await _securityManager.confirmStopRecording(context)) {
      return; // User cancelled
    }

    // Validate recording duration
    if (_sessionStartTime != null && _maxRecordingDuration != null) {
      final isValid = _securityManager.isRecordingTimeValid(DateTime.now());
      
      if (!isValid) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Recording duration exceeded maximum allowed time'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }

    // Stop security monitoring
    _securityManager.stopRecordingSecurity();
    
    // Get total samples from BLE service before stopping
    final totalSamples = BleRecordingService.totalSamplesReceived;
    final duration = _sessionStartTime != null 
        ? DateTime.now().difference(_sessionStartTime!).inSeconds 
        : 0;
    
    // Stop BLE recording
    await BleRecordingService.stopBleRecording();
    
    // Send stop recording to backend with summary
    if (_currentSessionId != null) {
      await _stopRecordingOnServer(totalSamples, duration);
    }
    
    setState(() => _logging = false);
    _cancelNotify?.call();
    _cancelNotify = null;
  }

  Future<void> _stopRecordingOnServer(int totalSamples, int durationSeconds) async {
    if (_currentSessionId == null) return;
    
    try {
      final recordingService = RecordingService();
      final summary = {
        'duration': durationSeconds,
        'data_points': totalSamples,
        'average_temperature': 25.0,
        'min_temperature': 24.5,
        'max_temperature': 25.5,
      };
      
      final result = await recordingService.stopRecording(
        recordingId: _currentSessionId!,
        summary: summary,
      );
      
      if (result['success'] == true) {
        print('✅ Recording stopped on server with $totalSamples samples, duration: ${durationSeconds}s');
      } else {
        print('❌ Failed to stop recording on server');
      }
    } catch (e) {
      print('❌ Error stopping recording on server: $e');
    }
  }

  void _pauseRecording() {
    if (_logging) {
      _stopLogging();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Recording paused due to inactivity'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  void _autoStopRecording() {
    if (_logging) {
      _stopLogging();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Recording automatically stopped - session time expired'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showTimeWarning(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.blue,
      ),
    );
  }

  Future<void> _requestPermissions() async {
    final req = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    
    if (req.values.any((s) => s.isDenied || s.isPermanentlyDenied)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bluetooth permissions needed')),
        );
      }
    }
  }

  Future<void> _startScan() async {
    setState(() {
      _devices.clear();
      _selectedDeviceId = null;
      _selectedDeviceName = null;
    });
    await _bleLogger.startScan();
  }

  Future<void> _stopScan() => _bleLogger.stopScan();

  Future<void> _connect(dynamic d) async {
    if (d is DiscoveredDevice) {
      await _connectDiscovered(d);
    } else if (d is KnownDevice) {
      await _connectKnownDevice(d);
    } else if (d is BondedDevice) {
      await _connectBondedDevice(d);
    }
  }
  
  Future<void> _connectDiscovered(DiscoveredDevice d) async {
    await _stopScan();
    setState(() {
      _selectedDeviceId = d.id;
      _selectedDeviceName = d.name.isNotEmpty ? d.name : d.id;
    });
    
    try {
      final upd = await _bleLogger.connect(d.id);
      if (upd.connectionState == DeviceConnectionState.connected) {
        await _history.addOrUpdate(id: d.id, name: _selectedDeviceName!);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Connected to $_selectedDeviceName')),
          );
        }
      } else {
        throw Exception('Failed to connect: ${upd.connectionState}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Connection error: $e')));
      }
    }
  }
  
  Future<void> _connectKnownDevice(KnownDevice d) async {
    await _stopScan();
    setState(() {
      _selectedDeviceId = d.id;
      _selectedDeviceName = d.name.isNotEmpty ? d.name : d.id;
    });
    
    try {
      final upd = await _bleLogger.connect(d.id);
      if (upd.connectionState == DeviceConnectionState.connected) {
        await _history.addOrUpdate(id: d.id, name: _selectedDeviceName!);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Connected to $_selectedDeviceName')),
          );
        }
      } else {
        throw Exception('Failed to connect: ${upd.connectionState}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Connection error: $e')));
      }
    }
  }
  
  Future<void> _connectBondedDevice(BondedDevice d) async {
    await _stopScan();
    setState(() {
      _selectedDeviceId = d.id;
      _selectedDeviceName = d.name.isNotEmpty ? d.name : d.id;
    });
    
    try {
      final upd = await _bleLogger.connect(d.id);
      if (upd.connectionState == DeviceConnectionState.connected) {
        await _history.addOrUpdate(id: d.id, name: _selectedDeviceName!);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Connected to $_selectedDeviceName')),
          );
        }
      } else {
        throw Exception('Failed to connect: ${upd.connectionState}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Connection error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF14B8A6)],
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              // App Bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Selamat Datang,',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.white.withOpacity(0.9),
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          Text(
                            _currentUser?.name ?? 'User',
                            style: GoogleFonts.poppins(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          onPressed: _logout,
                          icon: const Icon(Icons.logout_rounded, color: Colors.white),
                          tooltip: 'Logout',
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Main Content
              SliverPadding(
                padding: const EdgeInsets.all(24),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SizedBox(height: 20),

                    // Hero Card - Start Monitoring
                    _buildHeroCard(),

                    const SizedBox(height: 24),

                    // Quick Actions Grid
                    _buildQuickActionsGrid(),

                    const SizedBox(height: 24),

                    // Info Card
                    _buildInfoCard(),

                    const SizedBox(height: 20),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  // Hero Card - Main Action
  Widget _buildHeroCard() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFF0FDFA)],
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 30,
            spreadRadius: 0,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: _scanQRCode,
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                // Animated Heart Icon
                ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF0D9488), Color(0xFF14B8A6)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0D9488).withOpacity(0.4),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.favorite_rounded,
                      size: 50,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Mulai Monitoring',
                  style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF0F766E),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Scan QR Code untuk memulai pengujian jantung',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[600],
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: Color(0xFF0D9488),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Ketuk untuk Scan',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF0D9488),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  // Quick Actions Grid
  Widget _buildQuickActionsGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 16),
          child: Text(
            'Aksi Cepat',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.history_rounded,
                title: 'Riwayat',
                subtitle: 'Lihat data lama',
                gradient: const LinearGradient(
                  colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const HistoryScreen()),
                  );
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildQuickActionCard(
                icon: Icons.info_outline_rounded,
                title: 'Bantuan',
                subtitle: 'Panduan app',
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
                ),
                onTap: () {
                  _showHelpDialog();
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Gradient gradient,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: gradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Info Card
  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.lightbulb_outline_rounded,
              color: Colors.amber,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tips',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pastikan Bluetooth aktif sebelum memulai monitoring',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.white.withOpacity(0.9),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.help_outline_rounded, color: Color(0xFF0D9488)),
            const SizedBox(width: 12),
            Text(
              'Panduan Aplikasi',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0F766E),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHelpItem(
                '1',
                'Scan QR Code',
                'Ketuk tombol "Mulai Monitoring" untuk scan QR code dari perangkat',
              ),
              const SizedBox(height: 16),
              _buildHelpItem(
                '2',
                'Hubungkan Perangkat',
                'Aplikasi akan otomatis mencari dan terhubung ke perangkat Bluetooth',
              ),
              const SizedBox(height: 16),
              _buildHelpItem(
                '3',
                'Mulai Recording',
                'Setelah terhubung, mulai recording data jantung Anda',
              ),
              const SizedBox(height: 16),
              _buildHelpItem(
                '4',
                'Lihat Riwayat',
                'Akses riwayat recording melalui menu "Riwayat"',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Mengerti',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF0D9488),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpItem(String number, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(0xFF0D9488).withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0D9488),
                fontSize: 16,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.grey[800],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
  
  int _getCurrentStep() {
    if (!_isSessionValidated) return 1;
    if (_selectedDeviceId == null) return 2;
    return 3;
  }
  
  Widget _buildDynamicStepIndicators() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStepIndicator(
            icon: Icons.qr_code,
            label: 'Scan QR',
            isActive: _getCurrentStep() == 1,
            isCompleted: _isSessionValidated,
          ),
          Icon(
            Icons.arrow_forward_ios,
            size: 16,
            color: _isSessionValidated ? const Color(0xFF0D9488) : Colors.grey[400],
          ),
          _buildStepIndicator(
            icon: Icons.bluetooth,
            label: 'Connect',
            isActive: _getCurrentStep() == 2,
            isCompleted: _selectedDeviceId != null,
          ),
          Icon(
            Icons.arrow_forward_ios,
            size: 16,
            color: _selectedDeviceId != null ? const Color(0xFF0D9488) : Colors.grey[400],
          ),
          _buildStepIndicator(
            icon: Icons.favorite,
            label: 'Record',
            isActive: _getCurrentStep() == 3,
            isCompleted: false,
          ),
        ],
      ),
    );
  }
  
  Widget _buildQRStepContent() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmallScreen = constraints.maxHeight < 600;
        final iconSize = isSmallScreen ? 80.0 : 120.0;
        final titleSize = isSmallScreen ? 20.0 : 24.0;
        final subtitleSize = isSmallScreen ? 14.0 : 16.0;
        final spacing = isSmallScreen ? 16.0 : 32.0;
        final padding = isSmallScreen ? 16.0 : 24.0;
        
        return SingleChildScrollView(
          child: Container(
            padding: EdgeInsets.all(padding),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Welcome section
                if (_currentUser != null) ...[
                  _buildWelcomeSection(),
                  SizedBox(height: spacing),
                ],
                
                Icon(
                  Icons.qr_code_scanner,
                  size: iconSize,
                  color: const Color(0xFF0D9488).withAlpha(76), // withValues(alpha: 0.3) diganti
                ),
                SizedBox(height: spacing),
                Text(
                  'Ready to Scan QR Code',
                  style: GoogleFonts.poppins(
                    fontSize: titleSize,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF134E4A),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Scan the QR code provided by your healthcare provider to validate your recording session',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: subtitleSize,
                    color: Colors.grey[600],
                  ),
                ),
                SizedBox(height: spacing),
                
                // Step indicators
                _buildDynamicStepIndicators(),
                SizedBox(height: spacing),
                
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _scanQRCode,
                    icon: const Icon(Icons.qr_code_scanner, size: 24),
                    label: Text(
                      'Scan QR Code',
                      style: GoogleFonts.poppins(fontSize: subtitleSize),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: isSmallScreen ? 12 : 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                
                SizedBox(height: spacing),
                
                // Help section
                _buildHelpSection(),
              ],
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildDeviceStepContent() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Progress header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF0D9488).withValues(alpha: 0.1),
                  Colors.white,
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFF0D9488).withValues(alpha: 0.2),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_circle,
                    color: const Color(0xFF0D9488),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Session Validated!',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF134E4A),
                        ),
                      ),
                      Text(
                        'Now connect your CardioGuardian device',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          
          // Step indicators
          _buildDynamicStepIndicators(),
          const SizedBox(height: 24),
          
          // Header
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _startScan,
                  icon: const Icon(Icons.bluetooth_searching),
                  label: const Text('Scan for Devices'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _stopScan,
                child: const Text('Stop'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Device scanning area
          Expanded(child: _buildScanRadar()),
          
          // Instructions
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Look for devices starting with "cardioguardian" or "cadioguardian". Tap on the device to connect.',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.blue[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildRecordingStepContent() {
    return _buildConnectedPanel();
  }

  Widget _buildWelcomeSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0D9488).withValues(alpha: 0.1),
            Colors.white,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0D9488).withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xFF0D9488),
            radius: 24,
            child: Text(
              _currentUser!.name.substring(0, 1).toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, ${_currentUser!.name}!',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF134E4A),
                  ),
                ),
                Text(
                  'Let\'s start your heart monitoring session',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildStepIndicators() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStepIndicator(
            icon: Icons.qr_code,
            label: 'Scan QR',
            isActive: true,
            isCompleted: false,
          ),
          Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
          _buildStepIndicator(
            icon: Icons.bluetooth,
            label: 'Connect',
            isActive: false,
            isCompleted: false,
          ),
          Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
          _buildStepIndicator(
            icon: Icons.favorite,
            label: 'Record',
            isActive: false,
            isCompleted: false,
          ),
        ],
      ),
    );
  }
  
  // Use dynamic step indicators instead
  
  Widget _buildStepIndicator({
    required IconData icon,
    required String label,
    required bool isActive,
    required bool isCompleted,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive
                ? const Color(0xFF0D9488).withValues(alpha: 0.1)
                : Colors.grey.withValues(alpha: 0.1),
            border: Border.all(
              color: isActive
                  ? const Color(0xFF0D9488)
                  : Colors.grey.withValues(alpha: 0.3),
              width: 2,
            ),
          ),
          child: Icon(
            icon,
            size: 24,
            color: isActive ? const Color(0xFF0D9488) : Colors.grey,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: isActive ? const Color(0xFF0D9488) : Colors.grey,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ],
    );
  }
  
  Widget _buildHelpSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.help_outline, color: Colors.orange, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Need help?',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[800],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ask your healthcare provider for the QR code to start your heart monitoring session.',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.orange[700],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQRValidationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.qr_code, color: Colors.orange, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Session Not Validated',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[800],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Scan QR code to validate your recording session',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.orange[700],
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: _scanQRCode,
            icon: const Icon(Icons.qr_code_scanner, size: 16),
            label: const Text('Scan'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValidatedSessionCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.verified, color: Colors.green, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Session Validated',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.green[800],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Provider: ${_qrValidationData?.healthcareProvider.name ?? "Unknown"}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.green[700],
                  ),
                ),
                Text(
                  'Max duration: $_maxRecordingDuration minutes',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.green[700],
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: _scanQRCode,
            icon: const Icon(Icons.qr_code_scanner, size: 16),
            label: const Text('Re-scan'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanRadar() {
    return Stack(
      children: [
        Positioned.fill(
          child: RadarScan(
            devices: _devices,
            scanning: _bleLogger.isScanning,
            onTapDevice: (d) => _connect(d),
          ),
        ),
        Positioned(
          left: 12,
          bottom: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.7),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _bleLogger.isScanning
                  ? 'Scanning... tap device to connect'
                  : 'Tap Scan to start',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConnectedPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Device info
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.bluetooth_connected,
                  color: Color(0xFF0D9488),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedDeviceName ?? 'Unknown Device',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF134E4A),
                      ),
                    ),
                    Text(
                      _selectedDeviceId!,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  await _bleLogger.disconnect();
                  setState(() {
                    _selectedDeviceId = null;
                    _selectedDeviceName = null;
                    _isSessionValidated = false;
                    _qrValidationData = null;
                    _currentSessionId = null;
                    _uploadToken = null;
                  });
                },
                icon: const Icon(Icons.link_off, size: 16),
                label: const Text('Disconnect'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          
          // Recording controls
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_logging || !_isSessionValidated) ? null : _startLogging,
                  icon: const Icon(Icons.fiber_manual_record, color: Colors.red, size: 20),
                  label: const Text('Start Recording'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: _logging ? _stopLogging : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: BorderSide(color: Colors.red),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Stop Recording'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Recording Health Status (tampil saat recording)
          if (_logging) _buildHealthStatusCard(),
          
          if (_logging) const SizedBox(height: 16),
          
          // Stats
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Samples',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    Text(
                      '$_sampleCount',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF134E4A),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Rate',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    Text(
                      '${_rateHz.toStringAsFixed(1)} Hz',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF134E4A),
                      ),
                    ),
                  ],
                ),
                if (_logging && _securityManager.getRemainingTime() != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Time Remaining',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                      Text(
                        '${_securityManager.getRemainingTime()!.inMinutes}:${(_securityManager.getRemainingTime()!.inSeconds % 60).toString().padLeft(2, '0')}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: FutureBuilder(
        future: _history.load(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          
          final items = snap.data ?? const [];
          if (items.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.history,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No device history',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            );
          }
          
          return RefreshIndicator(
            onRefresh: () async => setState(() {}),
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final d = items[i];
                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.bluetooth, color: Color(0xFF0D9488)),
                    ),
                    title: Text(
                      d.name,
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.id,
                          style: TextStyle(fontSize: 12),
                        ),
                        Text(
                          'Last seen: ${d.lastSeen.toLocal().toString().substring(0, 16)}',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.grey),
                      onPressed: () async {
                        await _history.remove(d.id);
                        if (mounted) setState(() {});
                      },
                    ),
                    onTap: () => _connect(d),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
  
  Widget _buildHealthStatusCard() {
    final status = RecordingHealthMonitor.getStatus();
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: status.isHealthy ? Colors.green[50] : Colors.red[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: status.isHealthy ? Colors.green : Colors.red,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: status.getStatusColor(),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  status.isHealthy ? Icons.check : Icons.warning,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recording Status',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status.getStatusMessage(),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: status.getStatusColor(),
                      ),
                    ),
                  ],
                ),
              ),
              if (status.isHealthy)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.fiber_manual_record, color: Colors.white, size: 12),
                      SizedBox(width: 6),
                      Text(
                        'LIVE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          
          // Detail info
          if (!status.isHealthy) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!status.isBluetoothConnected)
                    _buildHealthDetailRow(
                      Icons.bluetooth_disabled,
                      'Bluetooth disconnected',
                      Colors.red,
                    ),
                  if (status.timeSinceLastData != null && 
                      status.timeSinceLastData!.inSeconds > 5)
                    _buildHealthDetailRow(
                      Icons.signal_wifi_statusbar_connected_no_internet_4,
                      'No data for ${status.timeSinceLastData!.inSeconds}s',
                      Colors.orange,
                    ),
                  if (status.isFlatline)
                    _buildHealthDetailRow(
                      Icons.show_chart,
                      'Signal flatline detected',
                      Colors.orange,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '💡 Check if device is properly attached and within range',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[700],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }
  
  Widget _buildHealthDetailRow(IconData icon, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBondedTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: FutureBuilder(
        future: () async {
          await _requestPermissions();
          final list = await BondedDevicesService.getBondedDevices();
          return list.where((b) => b.isBleCapable).toList(growable: false);
        }(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          
          final items = snap.data ?? const [];
          if (items.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.link,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No bonded devices found',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            );
          }
          
          return RefreshIndicator(
            onRefresh: () async => setState(() {}),
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final d = items[i];
                final typeLabel = d.type == 2 ? 'LE' : (d.type == 3 ? 'DUAL' : '');
                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.link, color: Color(0xFF0D9488)),
                    ),
                    title: Text(
                      d.name,
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    subtitle: Text(
                      '${d.id}${typeLabel.isNotEmpty ? '  ($typeLabel)' : ''}',
                      style: TextStyle(fontSize: 12),
                    ),
                    onTap: () => _connect(d),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

// Upload Progress Dialog
class UploadProgressDialog extends StatelessWidget {
  final VoidCallback? onCancel;

  const UploadProgressDialog({super.key, this.onCancel});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Uploading recording...',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please wait while we upload your data',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            if (onCancel != null) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: onCancel,
                child: const Text('Cancel'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Recording Complete Dialog
class RecordingCompleteDialog extends StatelessWidget {
  final String sessionId;
  final VoidCallback onDone;

  const RecordingCompleteDialog({
    super.key,
    required this.sessionId,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              const Color(0xFF0D9488).withOpacity(0.05),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Success Icon
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle,
                size: 50,
                color: const Color(0xFF0D9488),
              ),
            ),
            const SizedBox(height: 20),
            
            // Title
            Text(
              'Rekaman Berhasil!',
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0D9488),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            
            // Description
            Text(
              'Data ECG Anda telah berhasil direkam dan diunggah ke server.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[700],
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            
            // Session Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.medical_services, 
                        color: const Color(0xFF0D9488), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Session ID:',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sessionId,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            
            // Information Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: Colors.blue[700], size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Langkah Selanjutnya',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue[900],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Data ECG Anda akan segera ditinjau oleh tim medis. Hasil analisis akan tersedia dalam 24-48 jam.',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.blue[800],
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            
            // Action Buttons
            Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: onDone,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    child: Text(
                      'Kembali ke Beranda',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      // TODO: Navigate to history/results page
                      onDone();
                    },
                    icon: Icon(Icons.history, color: const Color(0xFF0D9488)),
                    label: Text(
                      'Lihat Riwayat',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF0D9488),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: const Color(0xFF0D9488), width: 2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Offline Recording Complete Dialog
class OfflineRecordingCompleteDialog extends StatelessWidget {
  final String filePath;
  final VoidCallback onDone;
  final VoidCallback onShare;

  const OfflineRecordingCompleteDialog({
    super.key,
    required this.filePath,
    required this.onDone,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final fileName = filePath.split(Platform.pathSeparator).last;
    
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              Colors.orange.withOpacity(0.05),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Success Icon
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle,
                size: 50,
                color: Colors.orange[700],
              ),
            ),
            const SizedBox(height: 20),
            
            // Title
            Text(
              'Rekaman Tersimpan!',
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.orange[700],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            
            // Description
            Text(
              'Data ECG Anda telah berhasil direkam dan disimpan secara lokal.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[700],
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            
            // File Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.insert_drive_file, 
                        color: Colors.orange[700], size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'File tersimpan:',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    fileName,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            
            // Warning Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange[200]!),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber, color: Colors.orange[700], size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mode Offline',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.orange[900],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Rekaman ini belum dikirim ke server. Silakan scan QR Code untuk mengunggah data.',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.orange[800],
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            
            // Action Buttons
            Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onShare,
                    icon: Icon(Icons.share),
                    label: Text(
                      'Bagikan File',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: onDone,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: Colors.orange[700]!, width: 2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Kembali',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange[700],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}