import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

class CsvWriter {
  late final File _file;
  IOSink? _sink;
  DateTime? _start;
  final String delimiter;
  final bool valueOnly;
  final int precision;

  CsvWriter({this.delimiter = ';', this.valueOnly = false, this.precision = 6});

  /// Creates a new CSV log file under app documents/logs and writes header.
  Future<File> startNewLog({String prefix = 'ecg'}) async {
    final docs = await getApplicationDocumentsDirectory();
    final logsDir = Directory('${docs.path}/logs');
    if (!await logsDir.exists()) {
      await logsDir.create(recursive: true);
    }
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final ts =
        '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}${two(now.second)}';
    _file = File('${logsDir.path}/${prefix}_$ts.csv');
    _sink = _file.openWrite(mode: FileMode.writeOnly);
    _start = DateTime.now();
    if (!valueOnly) {
      _sink!.writeln(
        ['timestamp_iso', 't_ms', 'sample_index', 'value', 'bpm'].join(delimiter),
      );
    } else {
      _sink!.writeln(['value', 'bpm'].join(delimiter));
    }
    return _file;
  }

  bool get isOpen => _sink != null;

  /// Append a sample row. t_ms is computed from start time if not provided.
  void writeSample({
    required int sampleIndex,
    required double value,
    double? bpm,
    DateTime? timestamp,
  }) {
    if (valueOnly) {
      _sink?.writeln('${value.toStringAsFixed(precision)}$delimiter${bpm?.toStringAsFixed(1) ?? ''}');
      return;
    }
    final ts = timestamp ?? DateTime.now();
    final start = _start ?? ts;
    final tMs = ts.difference(start).inMilliseconds;
    _sink?.writeln(
      [
        ts.toIso8601String(),
        tMs.toString(),
        sampleIndex.toString(),
        value.toStringAsFixed(precision),
        bpm?.toStringAsFixed(1) ?? '',
      ].join(delimiter),
    );
  }

  /// Flush and close the file. Returns the file path.
  Future<String> close() async {
    await _sink?.flush();
    await _sink?.close();
    _sink = null;
    return _file.path;
  }
}
