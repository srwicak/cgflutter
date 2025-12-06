import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_test_service.dart';

class DebugConnectionScreen extends StatefulWidget {
  const DebugConnectionScreen({super.key});

  @override
  State<DebugConnectionScreen> createState() => _DebugConnectionScreenState();
}

class _DebugConnectionScreenState extends State<DebugConnectionScreen> {
  final ApiTestService _testService = ApiTestService();
  bool _isTesting = false;
  String _testResult = '';
  Map<String, dynamic>? _serverInfo;

  @override
  void initState() {
    super.initState();
    _loadServerInfo();
  }

  Future<void> _loadServerInfo() async {
    final info = await _testService.getServerInfo();
    setState(() {
      _serverInfo = info;
    });
  }

  Future<void> _testConnection() async {
    setState(() {
      _isTesting = true;
      _testResult = 'Testing connection...';
    });

    try {
      final result = await _testService.testConnection();
      
      setState(() {
        _testResult = '''Connection Test Result:
✅ Success: ${result.success}
📧 Message: ${result.message}
📊 Status Code: ${result.statusCode}
📄 Response: ${result.responseData}
''';
      });
    } catch (e) {
      setState(() {
        _testResult = '❌ Connection test failed: $e';
      });
    } finally {
      setState(() {
        _isTesting = false;
      });
    }
  }

  Future<void> _testAuthEndpoints() async {
    setState(() {
      _isTesting = true;
      _testResult = 'Testing auth endpoints...';
    });

    try {
      final result = await _testService.testAuthEndpoints();
      
      setState(() {
        _testResult = '''Auth Endpoints Test Result:
✅ Success: ${result.success}
📧 Message: ${result.message}
📊 Status Code: ${result.statusCode}
📄 Response Data: ${result.responseData}
''';
      });
    } catch (e) {
      setState(() {
        _testResult = '❌ Auth endpoints test failed: $e';
      });
    } finally {
      setState(() {
        _isTesting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Debug Connection',
          style: GoogleFonts.poppins(),
        ),
        backgroundColor: const Color(0xFF0D9488),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Server Info Card
            if (_serverInfo != null) ...[
              _buildServerInfoCard(),
              const SizedBox(height: 16),
            ],

            // Test Buttons
            _buildTestButtons(),
            const SizedBox(height: 16),

            // Test Results
            Expanded(
              child: _buildTestResults(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServerInfoCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Server Configuration',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF134E4A),
              ),
            ),
            const SizedBox(height: 12),
            _buildInfoRow('Base URL', _serverInfo!['base_url'] ?? 'Unknown'),
            _buildInfoRow('Timeout', '${_serverInfo!['timeout']} seconds'),
            _buildInfoRow('Debug Mode', _serverInfo!['debug_mode'].toString()),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w500,
              color: Colors.grey[700],
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                color: Colors.grey[600],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestButtons() {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isTesting ? null : _testConnection,
            icon: const Icon(Icons.network_check),
            label: Text(
              'Test Basic Connection',
              style: GoogleFonts.poppins(),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isTesting ? null : _testAuthEndpoints,
            icon: const Icon(Icons.vpn_key),
            label: Text(
              'Test Auth Endpoints',
              style: GoogleFonts.poppins(),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF115E59),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTestResults() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Test Results',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF134E4A),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  _testResult.isEmpty ? 'No tests run yet. Tap a button to start testing.' : _testResult,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[700],
                  ),
                ),
              ),
            ),
            if (_isTesting) ...[
              const SizedBox(height: 16),
              const Center(
                child: CircularProgressIndicator(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}