import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class BondedDevice {
  final String id; // Android MAC address
  final String name;
  final int type; // 1=CLASSIC, 2=LE, 3=DUAL, 0=UNKNOWN
  final int bondState; // 10=NONE, 11=BONDING, 12=BONDED

  const BondedDevice({
    required this.id,
    required this.name,
    required this.type,
    required this.bondState,
  });

  bool get isBleCapable => type == 2 || type == 3; // LE or DUAL

  factory BondedDevice.fromMap(Map<dynamic, dynamic> map) {
    return BondedDevice(
      id: map['id'] as String,
      name: (map['name'] as String?)?.trim().isNotEmpty == true
          ? map['name'] as String
          : map['id'] as String,
      type: (map['type'] as int?) ?? 0,
      bondState: (map['bondState'] as int?) ?? 0,
    );
  }
}

class BondedDevicesService {
  static const MethodChannel _ch = MethodChannel(
    'com.example.cardioguardian/bonded_devices',
  );

  /// Returns bonded devices from Android. On other platforms returns empty list.
  static Future<List<BondedDevice>> getBondedDevices() async {
    if (!Platform.isAndroid) return const <BondedDevice>[];
    try {
      final res = await _ch.invokeMethod<List<dynamic>>('getBondedDevices');
      final list = (res ?? const <dynamic>[])
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => BondedDevice.fromMap(m))
          .toList(growable: false);
      return list;
    } on PlatformException catch (e) {
      debugPrint('getBondedDevices error: ${e.code} ${e.message}');
      return const <BondedDevice>[];
    }
  }
}
