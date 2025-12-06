import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class KnownDevice {
  final String id;
  final String name;
  final DateTime lastSeen;

  KnownDevice({required this.id, required this.name, required this.lastSeen});

  KnownDevice copyWith({String? id, String? name, DateTime? lastSeen}) =>
      KnownDevice(
        id: id ?? this.id,
        name: name ?? this.name,
        lastSeen: lastSeen ?? this.lastSeen,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lastSeen': lastSeen.toIso8601String(),
  };

  static KnownDevice fromJson(Map<String, dynamic> json) => KnownDevice(
    id: json['id'] as String,
    name: (json['name'] as String?)?.trim().isNotEmpty == true
        ? json['name'] as String
        : json['id'] as String,
    lastSeen:
        DateTime.tryParse(json['lastSeen'] as String? ?? '') ?? DateTime.now(),
  );
}

class DeviceHistory {
  static const _prefsKey = 'known_devices_v1';
  static const _maxEntries = 20;

  Future<List<KnownDevice>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_prefsKey) ?? const <String>[];
    final devices = <KnownDevice>[];
    for (final s in list) {
      try {
        final map = jsonDecode(s) as Map<String, dynamic>;
        devices.add(KnownDevice.fromJson(map));
      } catch (_) {
        // ignore bad entry
      }
    }
    // Sort most recent first
    devices.sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
    return devices;
  }

  Future<void> _save(List<KnownDevice> devices) async {
    final prefs = await SharedPreferences.getInstance();
    final list = devices
        .take(_maxEntries)
        .map((d) => jsonEncode(d.toJson()))
        .toList(growable: false);
    await prefs.setStringList(_prefsKey, list);
  }

  Future<void> addOrUpdate({required String id, required String name}) async {
    final now = DateTime.now();
    final devices = await load();
    final idx = devices.indexWhere((d) => d.id == id);
    if (idx >= 0) {
      devices[idx] = devices[idx].copyWith(name: name, lastSeen: now);
    } else {
      devices.insert(0, KnownDevice(id: id, name: name, lastSeen: now));
    }
    await _save(devices);
  }

  Future<void> remove(String id) async {
    final devices = await load();
    devices.removeWhere((d) => d.id == id);
    await _save(devices);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }
}
