import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';

class RadarScan extends StatefulWidget {
  final List<DiscoveredDevice> devices;
  final bool scanning;
  final ValueChanged<DiscoveredDevice> onTapDevice;

  const RadarScan({
    super.key,
    required this.devices,
    required this.scanning,
    required this.onTapDevice,
  });

  @override
  State<RadarScan> createState() => _RadarScanState();
}

class _RadarScanState extends State<RadarScan>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant RadarScan oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scanning) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      if (_ctrl.isAnimating) _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, constraints.maxHeight);
        final center = Offset(
          constraints.maxWidth / 2,
          constraints.maxHeight / 2,
        );
        final radius = size / 2 * 0.9; // padding
        final positions = _computePositions(widget.devices, center, radius);

        return AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            return Stack(
              children: [
                // Radar background + sweep
                CustomPaint(
                  size: Size(constraints.maxWidth, constraints.maxHeight),
                  painter: _RadarPainter(
                    sweepAngle: (_ctrl.value * 2 * math.pi),
                    center: center,
                    radius: radius,
                  ),
                ),
                // Device dots
                ...positions.map((p) {
                  final d = p.device;
                  return Positioned(
                    left: p.offset.dx - 12,
                    top: p.offset.dy - 12,
                    child: GestureDetector(
                      onTap: () => widget.onTapDevice(d),
                      child: Tooltip(
                        message:
                            '${d.name.isNotEmpty ? d.name : '(Unnamed)'}\n${d.id}\nRSSI ${d.rssi}',
                        child: _DeviceDot(rssi: d.rssi, selected: false),
                      ),
                    ),
                  );
                }),
                // Center marker
                Positioned(
                  left: center.dx - 4,
                  top: center.dy - 4,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.white70,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<_Pos> _computePositions(
    List<DiscoveredDevice> devices,
    Offset center,
    double radius,
  ) {
    return devices
        .map((d) {
          final theta = _angleFromId(d.id);
          final rFrac = _radiusFromRssi(d.rssi);
          final r = rFrac * radius;
          final dx = center.dx + r * math.cos(theta);
          final dy = center.dy + r * math.sin(theta);
          return _Pos(device: d, offset: Offset(dx, dy));
        })
        .toList(growable: false);
  }

  double _angleFromId(String id) {
    int h = id.hashCode;
    // Distribute more evenly
    h ^= (h << 13);
    h ^= (h >> 17);
    h ^= (h << 5);
    final angle = (h & 0xFFFF) / 0xFFFF * 2 * math.pi;
    return angle;
  }

  double _radiusFromRssi(int? rssi) {
    // Typical BLE RSSI range: -100 (far) .. -30 (near)
    final v = (rssi ?? -80).toDouble();
    const min = -100.0;
    const max = -30.0;
    final t = ((v - min) / (max - min)).clamp(0.0, 1.0); // 0=far 1=near
    // Map: near -> inner (0.25), far -> outer (1.0)
    final frac = 1.0 - 0.75 * t; // t=1 => 0.25, t=0 => 1.0
    return frac.clamp(0.25, 1.0);
  }
}

class _Pos {
  final DiscoveredDevice device;
  final Offset offset;
  _Pos({required this.device, required this.offset});
}

class _RadarPainter extends CustomPainter {
  final double sweepAngle; // radians
  final Offset center;
  final double radius;

  _RadarPainter({
    required this.sweepAngle,
    required this.center,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()
      ..color = const Color(0xFF0B2A2A)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Offset.zero & size, bg);

    final gridPaint = Paint()
      ..color = const Color(0xFF1E6F6F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Concentric circles
    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(center, radius * (i / 4), gridPaint);
    }
    // Cross lines
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      gridPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      gridPaint,
    );

    // Sweep sector
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: sweepAngle - 0.2,
        endAngle: sweepAngle,
        colors: [
          const Color(0xFF00FFB3).withValues(alpha: 0.35),
          const Color(0xFF00FFB3).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        sweepAngle - 0.2,
        0.2,
        false,
      )
      ..close();
    canvas.drawPath(path, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) {
    return oldDelegate.sweepAngle != sweepAngle ||
        oldDelegate.center != center ||
        oldDelegate.radius != radius;
  }
}

class _DeviceDot extends StatelessWidget {
  final int? rssi;
  final bool selected;
  const _DeviceDot({required this.rssi, required this.selected});

  @override
  Widget build(BuildContext context) {
    final strength = ((rssi ?? -80) + 100) / 70; // approx 0..1
    final color = Color.lerp(
      const Color(0xFF33FFC2),
      const Color(0xFF007A6E),
      strength.clamp(0.0, 1.0),
    );
    return AnimatedScale(
      duration: const Duration(milliseconds: 200),
      scale: selected ? 1.3 : 1.0,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: color?.withValues(alpha: 0.9),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: (color ?? Colors.teal).withValues(alpha: 0.5),
              blurRadius: 8,
              spreadRadius: 1,
            ),
          ],
          border: Border.all(color: Colors.white24, width: 1),
        ),
        child: const Icon(Icons.bluetooth, size: 14, color: Colors.black87),
      ),
    );
  }
}
