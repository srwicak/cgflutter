import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../config/app_config.dart';

class NetworkTestScreen extends StatefulWidget {
  const NetworkTestScreen({super.key});

  @override
  State<NetworkTestScreen> createState() => _NetworkTestScreenState();
}

class _NetworkTestScreenState extends State<NetworkTestScreen> {
  bool _testing = false;
  final List<String> _logs = [];
  bool _serverOnline = false;

  @override
  void initState() {
    super.initState();
    _testConnection();
  }

  void _addLog(String message) {
    setState(() {
      _logs.add('${DateTime.now().toString().substring(11, 19)} - $message');
    });
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _logs.clear();
      _serverOnline = false;
    });

    _addLog('🚀 Memulai test koneksi...');
    _addLog('📍 Target: ${AppConfig.baseUrl}');

    try {
      // Test 1: Ping ke base URL
      _addLog('1️⃣ Test ping ke server...');
      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ));

      final response = await dio.get(
        '${AppConfig.baseUrl}/health',
        options: Options(
          validateStatus: (status) => true, // Accept any status
        ),
      );

      if (response.statusCode != null) {
        _addLog('✅ Server merespon! Status: ${response.statusCode}');
        _addLog('📦 Response: ${response.data}');
        setState(() {
          _serverOnline = true;
        });
      } else {
        _addLog('⚠️ Server merespon tapi tidak ada status code');
      }

      // Test 2: Test auth endpoint
      _addLog('2️⃣ Test auth endpoint...');
      final authResponse = await dio.get(
        '${AppConfig.baseUrl}/auth/test',
        options: Options(
          validateStatus: (status) => true,
        ),
      );

      _addLog('📡 Auth endpoint status: ${authResponse.statusCode}');

    } on DioException catch (e) {
      _addLog('❌ Error: ${e.type}');
      _addLog('💬 Message: ${e.message}');

      if (e.type == DioExceptionType.connectionTimeout) {
        _addLog('⏱️ Connection timeout - Server tidak merespon dalam 10 detik');
        _addLog('💡 Pastikan:');
        _addLog('   - Server Rails sudah jalan (rails s)');
        _addLog('   - IP address benar');
        _addLog('   - Firewall tidak memblokir');
      } else if (e.type == DioExceptionType.connectionError) {
        _addLog('🔌 Connection error - Tidak bisa connect ke server');
        _addLog('💡 Cek:');
        _addLog('   - HP dan PC di WiFi yang sama');
        _addLog('   - IP address: ${AppConfig.baseUrl}');
        _addLog('   - Server Rails aktif');
      }
    } catch (e) {
      _addLog('💥 Unexpected error: $e');
    } finally {
      setState(() {
        _testing = false;
      });
      _addLog('🏁 Test selesai');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Network Test'),
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _testing ? null : _testConnection,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          // Status Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            color: _serverOnline ? Colors.green[50] : Colors.red[50],
            child: Column(
              children: [
                Icon(
                  _serverOnline ? Icons.check_circle : Icons.error,
                  size: 64,
                  color: _serverOnline ? Colors.green : Colors.red,
                ),
                const SizedBox(height: 12),
                Text(
                  _serverOnline ? 'Server Online ✅' : 'Server Offline ❌',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: _serverOnline ? Colors.green[800] : Colors.red[800],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Target: ${AppConfig.baseUrl}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ),
          ),

          // Logs
          Expanded(
            child: Container(
              color: Colors.grey[900],
              child: _testing
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Testing connection...',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _logs.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            _logs[index],
                            style: const TextStyle(
                              color: Colors.white,
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),

          // Action buttons
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _testing ? null : _testConnection,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.wifi_find),
                    label: const Text('Test Ulang'),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Tips:\n'
                  '1. Pastikan server Rails jalan: rails s\n'
                  '2. Cek IP di terminal Rails\n'
                  '3. HP & PC harus di WiFi yang sama',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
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
}
