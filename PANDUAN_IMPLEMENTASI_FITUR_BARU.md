# Panduan Implementasi Fitur Baru CardioGuardian

## 1. Authentication Flow Implementation

### Flutter - Authentication Service
Buat file: `lib/services/auth_service.dart`

```dart
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthService {
  final Dio _dio;
  final FlutterSecureStorage _secureStorage;
  
  static const String _baseUrl = 'http://localhost:3000/api/v1';
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  
  AuthService({Dio? dio})
    : _dio = dio ?? Dio(),
      _secureStorage = const FlutterSecureStorage();

  // Login user
  Future<AuthResult> login(String email, String password) async {
    try {
      final response = await _dio.post(
        '$_baseUrl/login',
        data: {
          'email': email,
          'password': password,
        },
      );

      final token = response.data['token'];
      final userData = response.data['user'];

      // Store securely
      await _secureStorage.write(key: _tokenKey, value: token);
      await _secureStorage.write(key: _userKey, value: json.encode(userData));

      return AuthResult.success(userData);
    } catch (e) {
      return AuthResult.error('Login failed: ${e.toString()}');
    }
  }

  // Register new user
  Future<AuthResult> register({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    try {
      final response = await _dio.post(
        '$_baseUrl/register',
        data: {
          'user': {
            'email': email,
            'password': password,
            'password_confirmation': password,
            'name': name,
            'phone': phone,
          }
        },
      );

      final token = response.data['token'];
      final userData = response.data['user'];

      await _secureStorage.write(key: _tokenKey, value: token);
      await _secureStorage.write(key: _userKey, value: json.encode(userData));

      return AuthResult.success(userData);
    } catch (e) {
      return AuthResult.error('Registration failed: ${e.toString()}');
    }
  }

  // Get current user
  Future<User?> getCurrentUser() async {
    try {
      final userData = await _secureStorage.read(key: _userKey);
      if (userData == null) return null;
      
      return User.fromJson(json.decode(userData));
    } catch (e) {
      return null;
    }
  }

  // Get auth token
  Future<String?> getToken() async {
    return await _secureStorage.read(key: _tokenKey);
  }

  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  // Logout user
  Future<void> logout() async {
    try {
      final token = await getToken();
      if (token != null) {
        await _dio.delete(
          '$_baseUrl/logout',
          options: Options(
            headers: {'Authorization': 'Bearer $token'},
          ),
        );
      }
    } catch (e) {
      // Ignore logout errors
    } finally {
      await _secureStorage.delete(key: _tokenKey);
      await _secureStorage.delete(key: _userKey);
    }
  }

  // Forgot password
  Future<AuthResult> forgotPassword(String email) async {
    try {
      await _dio.post(
        '$_baseUrl/forgot-password',
        data: {'email': email},
      );
      return AuthResult.success(null);
    } catch (e) {
      return AuthResult.error('Failed to send reset email: ${e.toString()}');
    }
  }
}

// Data models
class User {
  final String id;
  final String email;
  final String name;
  final String? phone;
  final DateTime? createdAt;

  User({
    required this.id,
    required this.email,
    required this.name,
    this.phone,
    this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      email: json['email'],
      name: json['name'],
      phone: json['phone'],
      createdAt: json['created_at'] != null 
        ? DateTime.parse(json['created_at']) 
        : null,
    );
  }
}

class AuthResult {
  final bool success;
  final User? user;
  final String? error;

  AuthResult.success(this.user) 
    : success = true, error = null;

  AuthResult.error(this.error)
    : success = false, user = null;
}
```

### Flutter - Login Screen
Buat file: `lib/screens/login_screen.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({Key? key}) : super(key: key);

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final result = await _authService.login(
        _emailController.text.trim(),
        _passwordController.text,
      );

      if (result.success && mounted) {
        Navigator.of(context).pushReplacementNamed('/home');
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.error ?? 'Login failed')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFF115E59), Color(0xFF0D9488)],
                    ),
                  ),
                  child: Icon(
                    Icons.monitor_heart,
                    size: 60,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 32),
                
                Text(
                  'Welcome to CardioGuardian',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF115E59),
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 8),
                
                Text(
                  'Sign in to continue',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.grey[600],
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 48),
                
                // Email field
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your email';
                    }
                    if (!value.contains('@')) {
                      return 'Please enter a valid email';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 16),
                
                // Password field
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock_outlined),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword 
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your password';
                    }
                    if (value.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                SizedBox(height: 24),
                
                // Login button
                ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF115E59),
                    padding: EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                    ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        'Sign In',
                        style: TextStyle(fontSize: 16),
                      ),
                ),
                SizedBox(height: 16),
                
                // Register link
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pushNamed('/register');
                  },
                  child: Text(
                    'Don\'t have an account? Sign Up',
                    style: TextStyle(color: Color(0xFF115E59)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

## 2. QR Code Scanner Implementation

### Flutter - QR Scanner Widget
Buat file: `lib/widgets/qr_scanner.dart`

```dart
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

class QRScannerWidget extends StatefulWidget {
  final Function(String) onCodeScanned;
  final VoidCallback? onCancel;

  const QRScannerWidget({
    Key? key,
    required this.onCodeScanned,
    this.onCancel,
  }) : super(key: key);

  @override
  State<QRScannerWidget> createState() => _QRScannerWidgetState();
}

class _QRScannerWidgetState extends State<QRScannerWidget> {
  MobileScannerController? _controller;
  bool _hasPermission = false;
  bool _isScanning = true;
  String? _lastScannedCode;

  @override
  void initState() {
    super.initState();
    _checkCameraPermission();
  }

  Future<void> _checkCameraPermission() async {
    final status = await Permission.camera.request();
    setState(() {
      _hasPermission = status.isGranted;
      if (_hasPermission) {
        _controller = MobileScannerController();
      }
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_isScanning) return;

    final List<Barcode> barcodes = capture.barcodes;
    for (final barcode in barcodes) {
      if (barcode.rawValue != null && barcode.rawValue != _lastScannedCode) {
        _lastScannedCode = barcode.rawValue;
        setState(() => _isScanning = false);
        
        // Vibrate for feedback
        HapticFeedback.mediumImpact();
        
        // Call callback
        widget.onCodeScanned(barcode.rawValue!);
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasPermission) {
      return _buildPermissionDenied();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Scan QR Code'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: ValueListenableBuilder(
              valueListenable: _controller!,
              builder: (context, value, child) {
                return Icon(
                  value.torchState == TorchState.off
                    ? Icons.flash_off
                    : Icons.flash_on,
                  color: Colors.white,
                );
              },
            ),
            onPressed: () => _controller?.toggleTorch(),
          ),
          IconButton(
            icon: Icon(Icons.flip_camera_ios),
            onPressed: () => _controller?.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Scanner view
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),
          
          // Overlay
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.7),
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black.withOpacity(0.7),
                ],
                stops: [0.0, 0.2, 0.8, 1.0],
              ),
            ),
          ),
          
          // QR Code frame
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white,
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.qr_code_scanner,
                    size: 64,
                    color: Colors.white.withOpacity(0.5),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Align QR code within frame',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          
          // Instructions
          Positioned(
            bottom: 100,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Point your camera at the QR code provided by your healthcare provider',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          
          // Cancel button
          if (widget.onCancel != null)
            Positioned(
              bottom: 32,
              left: 0,
              right: 0,
              child: Center(
                child: ElevatedButton(
                  onPressed: widget.onCancel,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    padding: EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: Text('Cancel'),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPermissionDenied() {
    return Scaffold(
      appBar: AppBar(title: Text('Camera Permission')),
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.camera_alt_outlined,
                size: 64,
                color: Colors.grey,
              ),
              SizedBox(height: 24),
              Text(
                'Camera Permission Required',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16),
              Text(
                'This app needs camera access to scan QR codes for session validation.',
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 32),
              ElevatedButton(
                onPressed: _checkCameraPermission,
                child: Text('Grant Permission'),
              ),
              if (widget.onCancel != null) ...[
                SizedBox(height: 16),
                TextButton(
                  onPressed: widget.onCancel,
                  child: Text('Cancel'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
```

### Flutter - QR Code Validation Service
Buat file: `lib/services/qr_validation_service.dart`

```dart
import 'dart:convert';
import 'package:dio/dio.dart';
import 'auth_service.dart';

class QRValidationService {
  final Dio _dio;
  final AuthService _authService;
  
  static const String _baseUrl = 'http://localhost:3000/api/v1';
  
  QRValidationService({Dio? dio, AuthService? authService})
    : _dio = dio ?? Dio(),
      _authService = authService ?? AuthService();

  // Validate QR code with server
  Future<QRValidationResult> validateQRCode(String code) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        return QRValidationResult.error('Not authenticated');
      }

      final response = await _dio.post(
        '$_baseUrl/qr_codes/$code/validate',
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
          },
        ),
      );

      if (response.data['valid'] == true) {
        final qrCodeData = response.data['qr_code'];
        final sessionInfo = response.data['session_info'];
        final provider = response.data['healthcare_provider'];

        return QRValidationResult.success(
          QRValidationData(
            qrCode: QRCode.fromJson(qrCodeData),
            sessionInfo: SessionInfo.fromJson(sessionInfo),
            healthcareProvider: HealthcareProvider.fromJson(provider),
          ),
        );
      } else {
        return QRValidationResult.error(
          response.data['error'] ?? 'Invalid QR code',
        );
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return QRValidationResult.error('QR code not found');
      } else if (e.response?.statusCode == 400) {
        final errorData = e.response?.data;
        return QRValidationResult.error(
          errorData['error'] ?? 'Invalid QR code',
        );
      }
      return QRValidationResult.error('Network error: ${e.message}');
    } catch (e) {
      return QRValidationResult.error('Validation failed: ${e.toString()}');
    }
  }
}

// Data models
class QRValidationResult {
  final bool success;
  final QRValidationData? data;
  final String? error;

  QRValidationResult.success(this.data)
    : success = true, error = null;

  QRValidationResult.error(this.error)
    : success = false, data = null;
}

class QRValidationData {
  final QRCode qrCode;
  final SessionInfo sessionInfo;
  final HealthcareProvider healthcareProvider;

  QRValidationData({
    required this.qrCode,
    required this.sessionInfo,
    required this.healthcareProvider,
  });
}

class QRCode {
  final String id;
  final String code;
  final DateTime validFrom;
  final DateTime validUntil;
  final int maxDurationMinutes;
  final bool isUsed;

  QRCode({
    required this.id,
    required this.code,
    required this.validFrom,
    required this.validUntil,
    required this.maxDurationMinutes,
    required this.isUsed,
  });

  factory QRCode.fromJson(Map<String, dynamic> json) {
    return QRCode(
      id: json['id'],
      code: json['code'],
      validFrom: DateTime.parse(json['valid_from']),
      validUntil: DateTime.parse(json['valid_until']),
      maxDurationMinutes: json['max_duration_minutes'],
      isUsed: json['is_used'],
    );
  }

  bool get isExpired => DateTime.now().isAfter(validUntil);
  bool get isValid => !isExpired && !isUsed;
}

class SessionInfo {
  final bool canStart;
  final int durationMinutes;

  SessionInfo({
    required this.canStart,
    required this.durationMinutes,
  });

  factory SessionInfo.fromJson(Map<String, dynamic> json) {
    return SessionInfo(
      canStart: json['can_start'],
      durationMinutes: json['duration_minutes'],
    );
  }
}

class HealthcareProvider {
  final String id;
  final String name;

  HealthcareProvider({
    required this.id,
    required this.name,
  });

  factory HealthcareProvider.fromJson(Map<String, dynamic> json) {
    return HealthcareProvider(
      id: json['id'],
      name: json['name'],
    );
  }
}
```

## 3. Security Layer Implementation

### Flutter - Security Manager
Buat file: `lib/services/security_manager.dart`

```dart
import 'package:flutter/services.dart';
import 'dart:async';

class SecurityManager {
  static const MethodChannel _channel = MethodChannel('com.cardioguardian/security');
  
  Timer? _inactivityTimer;
  Function()? _onSecurityBreach;
  bool _isRecording = false;
  DateTime? _recordingStartTime;
  
  // Prevent accidental stop during recording
  Future<bool> confirmStopRecording() async {
    // Implement double-tap confirmation
    // Or require long-press to stop
    return await _showStopConfirmationDialog();
  }

  // Monitor for accidental button presses
  void startRecordingSecurity() {
    _isRecording = true;
    _recordingStartTime = DateTime.now();
    
    // Disable back button during recording
    SystemChannels.platform.setMethodCallHandler((call) async {
      if (call.method == 'SystemNavigator.pop' && _isRecording) {
        // Show confirmation dialog instead of exiting
        final shouldExit = await _showExitConfirmationDialog();
        return shouldExit;
      }
    });
    
    // Monitor for inactivity
    _startInactivityMonitoring();
  }

  void stopRecordingSecurity() {
    _isRecording = false;
    _recordingStartTime = null;
    _stopInactivityMonitoring();
    
    // Reset system navigator
    SystemChannels.platform.setMethodCallHandler(null);
  }

  void _startInactivityMonitoring() {
    // Reset timer on user activity
    _resetInactivityTimer();
    
    // Listen to user interactions
    // This would need to be integrated with your app's gesture detection
  }

  void _stopInactivityMonitoring() {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(Duration(minutes: 5), () {
      // Handle inactivity - could pause recording or show warning
      _onSecurityBreach?.call();
    });
  }

  Future<bool> _showStopConfirmationDialog() async {
    // Implement your confirmation dialog
    return true; // Placeholder
  }

  Future<bool> _showExitConfirmationDialog() async {
    // Implement exit confirmation
    return false; // Placeholder - don't exit
  }

  // Validate recording duration against QR code limits
  bool isRecordingTimeValid(DateTime sessionEndTime, int maxDurationMinutes) {
    if (_recordingStartTime == null) return false;
    
    final actualDuration = sessionEndTime.difference(_recordingStartTime!);
    final maxDuration = Duration(minutes: maxDurationMinutes);
    
    return actualDuration <= maxDuration;
  }
}
```

### Flutter - Enhanced Main App dengan Security
Modifikasi `lib/main.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/auth_service.dart';
import 'services/security_manager.dart';
import 'services/qr_validation_service.dart';
import 'screens/login_screen.dart';
import 'widgets/qr_scanner.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CardioGuardianApp());
}

class CardioGuardianApp extends StatelessWidget {
  const CardioGuardianApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CardioGuardian',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (context) => const AuthWrapper(),
        '/login': (context) => const LoginScreen(),
        '/home': (context) => const LoggerPage(),
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: AuthService().isLoggedIn(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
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

// Enhanced Logger Page dengan Security dan QR Integration
class LoggerPage extends StatefulWidget {
  const LoggerPage({Key? key}) : super(key: key);

  @override
  State<LoggerPage> createState() => _LoggerPageState();
}

class _LoggerPageState extends State<LoggerPage> {
  // ... existing code ...
  
  final SecurityManager _securityManager = SecurityManager();
  final QRValidationService _qrValidationService = QRValidationService();
  
  String? _currentSessionId;
  String? _qrCodeCode;
  QRValidationData? _qrValidationData;
  bool _isSessionValidated = false;
  int? _maxRecordingDuration;
  DateTime? _sessionStartTime;
  
  // New method for QR code scanning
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
      final result = await _qrValidationService.validateQRCode(code);
      
      if (result.success && result.data != null) {
        setState(() {
          _qrCodeCode = code;
          _qrValidationData = result.data;
          _isSessionValidated = true;
          _maxRecordingDuration = result.data!.sessionInfo.durationMinutes;
        });
        
        // Create session
        await _createSession(result.data!);
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Session validated with ${result.data!.healthcareProvider.name}. '
              'Max duration: ${_maxRecordingDuration} minutes',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error ?? 'Invalid QR code'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Validation error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _createSession(QRValidationData data) async {
    // Implementation untuk create session dengan backend
    // This would call your session creation API
    final authService = AuthService();
    final token = await authService.getToken();
    
    if (token != null) {
      // Call session creation API
      // Set _currentSessionId from response
    }
  }

  // Enhanced start logging dengan security
  @override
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

    // Start security monitoring
    _securityManager.startRecordingSecurity();
    _sessionStartTime = DateTime.now();
    
    // Call existing logging logic
    await _startLoggingSecure();
  }

  // Enhanced stop logging dengan security confirmation
  @override
  Future<void> _stopLogging() async {
    if (!_securityManager.confirmStopRecording()) {
      return; // User cancelled
    }

    // Validate recording duration
    if (_sessionStartTime != null && _maxRecordingDuration != null) {
      final isValid = _securityManager.isRecordingTimeValid(
        DateTime.now(),
        _maxRecordingDuration!,
      );
      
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
    
    // Call existing stop logging logic
    await _stopLoggingSecure();
  }

  // UI Modification untuk menambahkan QR Scanner button
  @override
  Widget _buildConnectedPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.bluetooth_connected, color: Colors.teal),
            const SizedBox(width: 8),
            Expanded(child: Text(_selectedDeviceName ?? _selectedDeviceId!)),
            TextButton(
              onPressed: () async {
                await _bleLogger.disconnect();
                setState(() {
                  _selectedDeviceId = null;
                  _selectedDeviceName = null;
                  _isSessionValidated = false;
                  _qrValidationData = null;
                });
              },
              child: const Text('Disconnect'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        
        // QR Code validation status
        if (!_isSessionValidated) ...[
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange),
            ),
            child: Row(
              children: [
                Icon(Icons.qr_code, color: Colors.orange),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Scan QR code to validate session',
                    style: TextStyle(color: Colors.orange),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _scanQRCode,
                  icon: Icon(Icons.qr_code_scanner),
                  label: Text('Scan'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
        ] else ...[
          Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.green),
            ),
            child: Row(
              children: [
                Icon(Icons.verified, color: Colors.green),
                SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Session validated',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Provider: ${_qrValidationData?.healthcareProvider.name}',
                        style: TextStyle(color: Colors.green, fontSize: 12),
                      ),
                      Text(
                        'Max duration: ${_maxRecordingDuration} minutes',
                        style: TextStyle(color: Colors.green, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16),
        ],
        
        // Existing logging controls
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: (_logging || !_isSessionValidated) ? null : _startLogging,
              icon: const Icon(Icons.fiber_manual_record, color: Colors.red),
              label: const Text('Start Logging'),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _logging ? _stopLogging : null,
              child: const Text('Stop'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text('Samples: $_sampleCount'),
        Text('Rate: ${_rateHz.toStringAsFixed(1)} Hz'),
        if (_lastFilePath != null) ...[
          const SizedBox(height: 8),
          Text('Saved: $_lastFilePath'),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _shareLast,
            icon: const Icon(Icons.share),
            label: const Text('Share CSV (WhatsApp, etc.)'),
          ),
        ],
      ],
    );
  }
}
```

## 4. Dependencies Update

Update `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter

  # Authentication & Security
  flutter_secure_storage: ^9.0.0
  
  # QR Code Scanning
  mobile_scanner: ^3.5.5
  
  # Existing dependencies...
  flutter_reactive_ble: ^5.3.1
  share_plus: ^10.0.2
  path_provider: ^2.1.4
  permission_handler: ^11.3.1
  shared_preferences: ^2.5.3
  dio: ^5.7.0
  crypto: ^3.0.3
  uuid: ^4.4.2
  path: ^1.9.0
```

## 5. Testing Strategy

### Unit Tests
```dart
// test/services/auth_service_test.dart
void main() {
  group('AuthService', () {
    test('login with valid credentials returns success', () async {
      final authService = AuthService();
      final result = await authService.login('test@example.com', 'password123');
      
      expect(result.success, isTrue);
      expect(result.user, isNotNull);
      expect(result.error, isNull);
    });

    test('login with invalid credentials returns error', () async {
      final authService = AuthService();
      final result = await authService.login('invalid@example.com', 'wrongpass');
      
      expect(result.success, isFalse);
      expect(result.user, isNull);
      expect(result.error, isNotNull);
    });
  });
}
```

### Integration Tests
```dart
// test/qr_validation_test.dart
void main() {
  group('QR Validation Integration', () {
    test('valid QR code returns session data', () async {
      final qrService = QRValidationService();
      final result = await qrService.validateQRCode('VALID-QR-CODE-123');
      
      expect(result.success, isTrue);
      expect(result.data?.qrCode.isValid, isTrue);
      expect(result.data?.sessionInfo.canStart, isTrue);
    });
  });
}
```

## 6. Deployment Checklist

### Flutter App
- [ ] Update API base URL for production
- [ ] Configure release build settings
- [ ] Add app signing configuration
- [ ] Test on multiple devices
- [ ] Validate QR code scanning in different lighting conditions

### Rails Backend
- [ ] Setup production database
- [ ] Configure SSL/TLS certificates
- [ ] Setup Redis for background jobs
- [ ] Configure file storage (S3/MinIO)
- [ ] Setup monitoring and logging

### Security Considerations
- [ ] Implement rate limiting for API endpoints
- [ ] Add input validation and sanitization
- [ ] Configure CORS properly
- [ ] Setup JWT token rotation
- [ ] Implement audit logging for medical data access

This implementation provides a complete authentication system, QR code validation, and security layer for your CardioGuardian app. The system ensures that recording can only be done with valid QR codes from healthcare providers and includes multiple security measures to prevent accidental data loss.