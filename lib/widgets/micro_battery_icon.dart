import 'package:flutter/material.dart';

/// Minimalist horizontal outline battery icon (24x24 grid, 1.75px rounded
/// stroke) crafted to match [MicroWeatherIcon] side-by-side on pure OLED black.
class MicroBatteryIcon extends StatelessWidget {
  final int level;
  final bool charging;
  final double size;
  final Color color;
  final double strokeWidth;

  const MicroBatteryIcon({
    super.key,
    required this.level,
    this.charging = false,
    this.size = 16.0,
    required this.color,
    this.strokeWidth = 1.75,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 1.18,
      height: size,
      child: CustomPaint(
        painter: _MicroBatteryPainter(
          level: level.clamp(0, 100),
          charging: charging,
          color: color,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _MicroBatteryPainter extends CustomPainter {
  final int level;
  final bool charging;
  final Color color;
  final double strokeWidth;

  const _MicroBatteryPainter({
    required this.level,
    required this.charging,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 28.0;
    final sy = size.height / 24.0;
    final scale = sx < sy ? sx : sy;

    canvas.save();
    final dx = (size.width - 28.0 * scale) / 2.0;
    final dy = (size.height - 24.0 * scale) / 2.0;
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);

    final outlinePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Horizontal battery body (rounded outline)
    final bodyRect = RRect.fromRectAndRadius(
      const Rect.fromLTRB(2.2, 6.2, 22.8, 17.8),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(bodyRect, outlinePaint);

    // Positive terminal cap on the right
    final capPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final capRect = RRect.fromRectAndRadius(
      const Rect.fromLTRB(24.6, 9.6, 26.6, 14.4),
      const Radius.circular(1.0),
    );
    canvas.drawRRect(capRect, capPaint);

    // Charge level bar (soft interior fill for lower OLED burn-in stress)
    final frac = (level / 100.0).clamp(0.0, 1.0);
    if (frac > 0.0) {
      const innerLeft = 5.0;
      const innerRight = 20.0;
      final fillWidth = (innerRight - innerLeft) * frac;
      final fillRect = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          innerLeft,
          9.0,
          innerLeft + (fillWidth < 2.2 ? 2.2 : fillWidth),
          15.0,
        ),
        const Radius.circular(1.3),
      );
      final fillPaint = Paint()
        ..color = color.withValues(alpha: charging ? 0.42 : 0.72)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(fillRect, fillPaint);
    }

    // Minimal lightning bolt when charging
    if (charging) {
      final bolt = Path()
        ..moveTo(13.4, 7.2)
        ..lineTo(10.2, 12.2)
        ..lineTo(13.0, 12.2)
        ..lineTo(11.6, 16.8)
        ..lineTo(15.2, 11.4)
        ..lineTo(12.4, 11.4)
        ..close();
      final boltPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawPath(bolt, boltPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MicroBatteryPainter oldDelegate) {
    return oldDelegate.level != level ||
        oldDelegate.charging != charging ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
