import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

typedef SampleCallback = void Function(int index, double biopotential, double? bpm);

class BleLogger {
  final FlutterReactiveBle _ble;
  BleLogger({FlutterReactiveBle? ble}) : _ble = ble ?? FlutterReactiveBle();

  final StreamController<DiscoveredDevice> _scanCtrl =
      StreamController.broadcast();
  StreamSubscription<DiscoveredDevice>? _scanSub;
  Stream<DiscoveredDevice> get scanStream => _scanCtrl.stream;

  StreamSubscription<List<int>>? _notifySub;
  StreamSubscription<ConnectionStateUpdate>? _connSub;
  StreamSubscription<ConnectionStateUpdate>? get connSub => _connSub; // Expose untuk monitoring
  QualifiedCharacteristic? _char;

  bool get isScanning => _scanSub != null;

  Future<void> startScan({Uuid? service}) async {
    await stopScan();
    _scanSub = _ble
        .scanForDevices(withServices: service != null ? [service] : [])
        .listen(_scanCtrl.add, onError: (e, st) => _scanCtrl.addError(e, st));
  }

  Future<void> stopScan() async {
    await _scanSub?.cancel();
    _scanSub = null;
  }

  Future<ConnectionStateUpdate> connect(String deviceId) async {
    await disconnect();
    final completer = Completer<ConnectionStateUpdate>();
    _connSub = _ble
        .connectToDevice(
          id: deviceId,
          connectionTimeout: const Duration(seconds: 30),
        )
        .listen(
          (update) {
            if (!completer.isCompleted &&
                update.connectionState != DeviceConnectionState.connecting) {
              completer.complete(update);
              // Try to optimize link when connected (Android): high performance + larger MTU
              if (update.connectionState == DeviceConnectionState.connected) {
                // Fire-and-forget; ignore errors on platforms that don't support
                // these operations (iOS will throw for requestConnectionPriority).
                unawaited(_optimizeLink(deviceId));
              }
            }
          },
          onError: (e, st) {
            if (!completer.isCompleted) completer.completeError(e, st);
          },
        );
    return completer.future;
  }

  Future<void> _optimizeLink(String deviceId) async {
    try {
      await _ble.requestConnectionPriority(
        deviceId: deviceId,
        priority: ConnectionPriority.highPerformance,
      );
    } catch (_) {
      // iOS: not supported; ignore
    }
    try {
      // Request a larger MTU to allow more data per notification
      await _ble.requestMtu(deviceId: deviceId, mtu: 247);
    } catch (_) {
      // iOS/older Android may not support; ignore
    }
  }

  Future<void> disconnect() async {
    await _notifySub?.cancel();
    _notifySub = null;
    await _connSub?.cancel();
    _connSub = null;
    _char = null;
  }

  /// Subscribe to notifications and stream samples to [onSample].
  /// - ASCII stream: parses decimal numbers (e.g., 0.234, -0.74)
  /// - Binary stream: parses signed int16 little-endian and converts to double
  /// Returns a cancel function.
  Future<VoidCallback> startNotifications({
    required String deviceId,
    required Uuid serviceUuid,
    required Uuid charUuid,
    required SampleCallback onSample,
  }) async {
    _char = QualifiedCharacteristic(
      deviceId: deviceId,
      serviceId: serviceUuid,
      characteristicId: charUuid,
    );
    final char = _char!;
    int index = 0;
    // Buffers and mode detection
    final binaryBuffer = BytesBuilder();
    final asciiBuffer = StringBuffer();
    bool?
    asciiMode; // null=unknown, true=ASCII numeric lines, false=binary int16
    int packetCount = 0;
    int asciiLikePackets = 0;

    bool looksAsciiNumeric(List<int> bytes) {
      if (bytes.isEmpty) return false;
      int printable = 0;
      int digits = 0;
      for (final b in bytes) {
        // Allow common ASCII control chars for lines/tokens
        final isCtl =
            b == 9 /*\t*/ ||
            b == 10 /*\n*/ ||
            b == 13 /*\r*/ ||
            b == 32 /*space*/ ||
            b == 44 /*,*/;
        final isPrintable = b >= 0x20 && b <= 0x7E;
        if (isCtl || isPrintable) printable++;
        if (b >= 0x30 && b <= 0x39) digits++; // '0'..'9'
      }
      final ratio = printable / bytes.length;
      // Heuristic: mostly printable and has at least one digit
      return ratio > 0.9 && digits > 0;
    }

    void processAsciiChunk(List<int> data) {
      // Append bytes as ASCII
      asciiBuffer.write(String.fromCharCodes(data));
      final text = asciiBuffer.toString();
      // Find last newline to avoid cutting a number
      final lastNl = text.lastIndexOf('\n');
      final lastCr = text.lastIndexOf('\r');
      final cut = lastNl >= 0 || lastCr >= 0
          ? (lastNl > lastCr ? lastNl : lastCr)
          : -1;
      if (cut >= 0) {
        final complete = text.substring(0, cut + 1);
        final remain = text.substring(cut + 1);
        for (final line in complete.split(RegExp(r'[\r\n]+'))) {
          final trimmed = line.trim();
          if (trimmed.isEmpty) continue;
          final parts = trimmed.split(',');
          if (parts.isEmpty) continue;
          final biopotentialStr = parts[0].trim();
          final bpmStr = parts.length > 1 ? parts[1].trim() : null;
          final biopotential = double.tryParse(biopotentialStr);
          if (biopotential != null) {
            final bpm = bpmStr != null && bpmStr.isNotEmpty ? double.tryParse(bpmStr) : null;
            onSample(index++, biopotential, bpm);
          }
        }
        asciiBuffer
          ..clear()
          ..write(remain);
      }
    }

    void processBinaryChunk(List<int> data) {
      binaryBuffer.add(data);
      final bytes = binaryBuffer.toBytes();
      int offset = 0;
      while (offset + 3 < bytes.length) {
        // Value (int16 LE)
        final vLo = bytes[offset];
        final vHi = bytes[offset + 1];
        int vRaw = (vHi << 8) | vLo;
        if (vRaw & 0x8000 != 0) vRaw = vRaw - 0x10000;
        
        // BPM (int16 LE)
        final bLo = bytes[offset + 2];
        final bHi = bytes[offset + 3];
        int bRaw = (bHi << 8) | bLo;
        if (bRaw & 0x8000 != 0) bRaw = bRaw - 0x10000;

        onSample(index++, vRaw.toDouble(), bRaw.toDouble());
        offset += 4;
      }
      final rem = bytes.sublist(offset);
      binaryBuffer.clear();
      binaryBuffer.add(rem);
    }

    _notifySub = _ble.subscribeToCharacteristic(char).listen((data) {
      if (data.isEmpty) return;

      // DEBUG: Log raw data yang diterima
      print('📥 BLE RAW DATA: ${data.length} bytes');
      print('   Hex: ${data.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}');
      print('   ASCII: ${String.fromCharCodes(data.where((b) => b >= 32 && b <= 126))}');

      // Simple auto-detect for ASCII numeric vs binary
      packetCount++;
      if (asciiMode == null) {
        if (looksAsciiNumeric(data)) asciiLikePackets++;
        // Decide after a few packets or strong signal
        if (asciiLikePackets >= 2 || packetCount >= 3) {
          asciiMode = asciiLikePackets >= 2;
          debugPrint(
            'BLE parse mode decided: ${asciiMode == true ? 'ASCII numeric' : 'binary int16'}',
          );
        }
      }

      if (asciiMode == true) {
        processAsciiChunk(data);
      } else if (asciiMode == false) {
        processBinaryChunk(data);
      } else {
        // Unknown mode yet: try to process optimistically as ASCII if it looks like it,
        // otherwise buffer for binary to avoid data loss.
        if (looksAsciiNumeric(data)) {
          processAsciiChunk(data);
        } else {
          processBinaryChunk(data);
        }
      }
    });

    return () async {
      await _notifySub?.cancel();
      _notifySub = null;
    };
  }

  /// Discover services/characteristics and pick a suitable notifying characteristic.
  /// Preference order:
  /// 1) Nordic UART (service 6E400001..., notify char 6E400003...)
  /// 2) Heart Rate (service 0x180D, char 0x2A37)
  /// 3) First notifiable characteristic found
  Future<(Uuid service, Uuid characteristic)?>
  discoverPreferredNotifyCharacteristic(String deviceId) async {
    final nordicService = Uuid.parse('6E400001-B5A3-F393-E0A9-E50E24DCCA9E');
    final nordicNotify = Uuid.parse('6E400003-B5A3-F393-E0A9-E50E24DCCA9E');
    final hrService = Uuid.parse('0000180D-0000-1000-8000-00805F9B34FB');
    final hrChar = Uuid.parse('00002A37-0000-1000-8000-00805F9B34FB');

    await _ble.discoverAllServices(deviceId);
    final services = await _ble.getDiscoveredServices(deviceId);

    // Nordic UART
    for (final s in services) {
      if (s.id == nordicService) {
        for (final c in s.characteristics) {
          if (c.id == nordicNotify) {
            return (s.id, c.id);
          }
        }
      }
    }

    // Heart Rate Measurement
    for (final s in services) {
      if (s.id == hrService) {
        for (final c in s.characteristics) {
          if (c.id == hrChar) {
            return (s.id, c.id);
          }
        }
      }
    }

    // Any notifiable characteristic
    for (final s in services) {
      for (final c in s.characteristics) {
        final props = c.isNotifiable;
        if (props) {
          return (s.id, c.id);
        }
      }
    }

    return null;
  }
}
