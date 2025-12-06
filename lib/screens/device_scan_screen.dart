import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cardioguardian/widgets/radar_scan.dart';
import 'package:cardioguardian/screens/recording_screen.dart';

class DeviceScanScreen extends StatefulWidget {
  final String qrCode;
  final Map<String, dynamic> qrSessionData;

  const DeviceScanScreen({
    super.key,
    required this.qrCode,
    required this.qrSessionData,
  });

  @override
  _DeviceScanScreenState createState() => _DeviceScanScreenState();
}

class _DeviceScanScreenState extends State<DeviceScanScreen> {
  final FlutterReactiveBle _ble = FlutterReactiveBle();
  StreamSubscription<DiscoveredDevice>? _scanSubscription;
  final List<DiscoveredDevice> _discoveredDevices = [];
  bool _isScanning = false;
  bool _hasBluetoothPermission = false;
  String? _errorMessage;
  DiscoveredDevice? _selectedDevice;

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndStartScan();
  }

  @override
  void dispose() {
    _scanSubscription?.cancel();
    super.dispose();
  }

  Future<void> _checkPermissionsAndStartScan() async {
    print('📍 Device Scan: Checking permissions...');

    // Check Bluetooth permission
    bool bluetoothGranted = false;
    bool locationGranted = false;

    if (await Permission.bluetoothScan.status.isDenied) {
      final result = await Permission.bluetoothScan.request();
      bluetoothGranted = result.isGranted;
    } else {
      bluetoothGranted = await Permission.bluetoothScan.isGranted;
    }

    if (await Permission.bluetoothConnect.status.isDenied) {
      await Permission.bluetoothConnect.request();
    }

    // For Android, we need location permission for BLE scanning
    if (await Permission.locationWhenInUse.status.isDenied) {
      final result = await Permission.locationWhenInUse.request();
      locationGranted = result.isGranted;
    } else {
      locationGranted = await Permission.locationWhenInUse.isGranted;
    }

    if (bluetoothGranted && locationGranted) {
      print('✅ Device Scan: Permissions granted');
      setState(() {
        _hasBluetoothPermission = true;
      });
      _startScan();
    } else {
      print('❌ Device Scan: Permissions denied');
      setState(() {
        _hasBluetoothPermission = false;
        _errorMessage =
            'Bluetooth dan Location permission diperlukan untuk scan device';
      });
    }
  }

  void _startScan() {
    print('🔍 Device Scan: Starting BLE scan...');
    setState(() {
      _isScanning = true;
      _discoveredDevices.clear();
      _errorMessage = null;
    });

    _scanSubscription?.cancel();
    _scanSubscription = _ble
        .scanForDevices(withServices: [], scanMode: ScanMode.lowLatency)
        .listen(
          (device) {
            // Filter hanya device yang mengandung "cardioguardian" (case-insensitive)
            final isCardioGuardian = device.name.toLowerCase().contains(
              'cardioguardian',
            );

            // Hanya proses device CardioGuardian
            if (isCardioGuardian) {
              print(
                '✅ Found CardioGuardian device: ${device.name} (${device.id})',
              );

              // Cek apakah device sudah ada di list
              final index = _discoveredDevices.indexWhere(
                (d) => d.id == device.id,
              );
              if (index >= 0) {
                // Update RSSI if device already exists
                setState(() {
                  _discoveredDevices[index] = device;
                });
              } else {
                // Add new device
                setState(() {
                  _discoveredDevices.add(device);
                });
              }
            }
          },
          onError: (error) {
            print('❌ Device Scan Error: $error');
            setState(() {
              _errorMessage = 'Error scanning: $error';
              _isScanning = false;
            });
          },
        );

    // Auto stop scan after 30 seconds
    Future.delayed(const Duration(seconds: 30), () {
      if (_isScanning) {
        _stopScan();
      }
    });
  }

  void _stopScan() {
    print('🛑 Device Scan: Stopping scan...');
    _scanSubscription?.cancel();
    setState(() {
      _isScanning = false;
    });
  }

  void _onDeviceSelected(DiscoveredDevice device) {
    print('✅ Device selected: ${device.name} (${device.id})');
    setState(() {
      _selectedDevice = device;
    });

    // Stop scanning
    _stopScan();

    // Show confirmation dialog
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Connect to ${device.name}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Device ID: ${device.id}'),
            const SizedBox(height: 8),
            Text('Signal Strength: ${device.rssi} dBm'),
            const SizedBox(height: 16),
            const Text(
              'Lanjutkan untuk memulai recording?',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _selectedDevice = null;
              });
              _startScan(); // Resume scanning
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _navigateToRecording(device);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700]),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }

  void _navigateToRecording(DiscoveredDevice device) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => RecordingScreen(
          qrCode: widget.qrCode,
          qrSessionData: widget.qrSessionData,
          deviceId: device.id,
          deviceData: {
            'name': device.name,
            'rssi': device.rssi,
            'id': device.id,
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasBluetoothPermission) {
      return _buildPermissionDenied();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan CardioGuardian Device'),
        backgroundColor: Colors.green[800],
        foregroundColor: Colors.white,
        actions: [
          if (_isScanning)
            IconButton(
              icon: const Icon(Icons.stop),
              onPressed: _stopScan,
              tooltip: 'Stop Scan',
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _startScan,
              tooltip: 'Start Scan',
            ),
        ],
      ),
      body: Column(
        children: [
          // QR Session Info Card
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue[200]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Session Info',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[800],
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Session ID: ${widget.qrSessionData['session_id'] ?? 'N/A'}',
                  style: const TextStyle(fontSize: 12),
                ),
                if (widget.qrSessionData['patient_identifier'] != null)
                  Text(
                    'Patient: ${widget.qrSessionData['patient_identifier']}',
                    style: const TextStyle(fontSize: 12),
                  ),
                if (widget.qrSessionData['max_duration_seconds'] != null)
                  Text(
                    'Max Duration: ${(widget.qrSessionData['max_duration_seconds'] / 60).round()} menit',
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),

          // Scan Status
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    if (_isScanning)
                      Container(
                        width: 12,
                        height: 12,
                        margin: const EdgeInsets.only(right: 8),
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.green,
                          ),
                        ),
                      )
                    else
                      Icon(
                        Icons.bluetooth_disabled,
                        color: Colors.grey[600],
                        size: 16,
                      ),
                    const SizedBox(width: 8),
                    Text(
                      _isScanning ? 'Scanning...' : 'Scan Stopped',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _isScanning
                            ? Colors.green[700]
                            : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
                Text(
                  'Found: ${_discoveredDevices.length} devices',
                  style: TextStyle(color: Colors.grey[700], fontSize: 14),
                ),
              ],
            ),
          ),

          // Radar Scan Widget
          Expanded(
            child: _discoveredDevices.isEmpty && !_isScanning
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.bluetooth_searching,
                          size: 80,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Tidak ada device ditemukan',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pastikan Bluetooth menyala dan\ndevice CardioGuardian aktif',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[500],
                          ),
                        ),
                        const SizedBox(height: 24),
                        ElevatedButton.icon(
                          onPressed: _startScan,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Scan Ulang'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green[700],
                          ),
                        ),
                      ],
                    ),
                  )
                : RadarScan(
                    devices: _discoveredDevices,
                    scanning: _isScanning,
                    onTapDevice: _onDeviceSelected,
                  ),
          ),

          // Device List (Optional)
          if (_discoveredDevices.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                border: Border(top: BorderSide(color: Colors.grey[300]!)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Devices Found:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._discoveredDevices.map((device) {
                    // Semua device di list sudah pasti CardioGuardian (sudah difilter)
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.green[300]!,
                          width: 2,
                        ),
                      ),
                      child: ListTile(
                        dense: true,
                        leading: Icon(
                          Icons.favorite,
                          color: Colors.green[700],
                        ),
                        title: Text(
                          device.name.isNotEmpty
                              ? device.name
                              : 'Unnamed Device',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green[900],
                          ),
                        ),
                        subtitle: Text(
                          'RSSI: ${device.rssi} dBm • ${device.id.substring(0, 17)}...',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: ElevatedButton(
                          onPressed: () => _onDeviceSelected(device),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green[700],
                          ),
                          child: const Text('Connect'),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),

          if (_errorMessage != null)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red[200]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red[600]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: Colors.red[700]),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPermissionDenied() {
    return Scaffold(
      backgroundColor: const Color(0xFF0B2A2A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      Colors.orange.withOpacity(0.2),
                      Colors.orange.withOpacity(0.1),
                    ],
                  ),
                ),
                child: const Icon(
                  Icons.bluetooth_disabled,
                  size: 60,
                  color: Colors.orange,
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'Bluetooth Permission Required',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                'This app needs Bluetooth and Location access to scan for CardioGuardian devices.',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Container(
                width: 200,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(25),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00FFB3), Color(0xFF007A6E)],
                  ),
                ),
                child: ElevatedButton(
                  onPressed: _checkPermissionsAndStartScan,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: const Text(
                    'Grant Permission',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'Back',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.7),
                    fontSize: 16,
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.withOpacity(0.5)),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
