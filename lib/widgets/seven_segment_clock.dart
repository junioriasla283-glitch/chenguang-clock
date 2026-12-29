import 'package:flutter/material.dart';

class SevenSegmentClock extends StatelessWidget {
  final String timeText;
  final Color activeColor;
  final Color inactiveColor;
  final Shader Function(Rect bounds)? activeShaderBuilder;
  final double height;

  const SevenSegmentClock({
    super.key,
    required this.timeText,
    required this.activeColor,
    this.inactiveColor = Colors.transparent,
    required this.height,
    this.activeShaderBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final digitWidth = height * 0.54;
    final colonWidth = height * 0.22;
    final spacing = height * 0.08;

    double totalWidth = 0;
    for (int i = 0; i < timeText.length; i++) {
      totalWidth += timeText[i] == ':' ? colonWidth : digitWidth;
      if (i < timeText.length - 1) totalWidth += spacing;
    }

    return RepaintBoundary(
      child: SizedBox(
        width: totalWidth,
        height: height,
        child: CustomPaint(
        painter: _SevenSegmentPainter(
          text: timeText,
          activeColor: activeColor,
          activeShaderBuilder: activeShaderBuilder,
          inactiveColor: inactiveColor,
          digitWidth: digitWidth,
          colonWidth: colonWidth,
          spacing: spacing,
        ),
      ),
      ),
    );
  }
}

class _SevenSegmentPainter extends CustomPainter {
  final String text;
  final Color activeColor;
  final Shader Function(Rect bounds)? activeShaderBuilder;
  final Color inactiveColor;
  final double digitWidth;
  final double colonWidth;
  final double spacing;

  const _SevenSegmentPainter({
    required this.text,
    required this.activeColor,
    required this.activeShaderBuilder,
    required this.inactiveColor,
    required this.digitWidth,
    required this.colonWidth,
    required this.spacing,
  });

  static const _digitSegments = <String, List<bool>>{
    '0': [true, true, true, true, true, true, false],
    '1': [false, true, true, false, false, false, false],
    '2': [true, true, false, true, true, false, true],
    '3': [true, true, true, true, false, false, true],
    '4': [false, true, true, false, false, true, true],
    '5': [true, false, true, true, false, true, true],
    '6': [true, false, true, true, true, true, true],
    '7': [true, true, true, false, false, false, false],
    '8': [true, true, true, true, true, true, true],
    '9': [true, true, true, true, false, true, true],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final activePaint = Paint()..style = PaintingStyle.fill;
    if (activeShaderBuilder != null) {
      activePaint.shader = activeShaderBuilder!(Offset.zero & size);
    } else {
      activePaint.color = activeColor;
    }

    final inactivePaint = Paint()
      ..color = inactiveColor
      ..style = PaintingStyle.fill;

    double x = 0;
    final h = size.height;
    final t = h * 0.11;
    final gap = t * 0.22;

    for (int i = 0; i < text.length; i++) {
      final ch = text[i];
      if (ch == ':') {
        final cx = x + colonWidth / 2;
        final r = t * 0.55;
        canvas.drawCircle(Offset(cx, h * 0.34), r, activePaint);
        canvas.drawCircle(Offset(cx, h * 0.66), r, activePaint);
        x += colonWidth + spacing;
      } else {
        final segs = _digitSegments[ch] ?? _digitSegments['0']!;
        _drawDigit(canvas, x, digitWidth, h, t, gap, segs, activePaint, inactivePaint);
        x += digitWidth + spacing;
      }
    }
  }

  void _drawHSegment(
    Canvas canvas,
    double x1,
    double x2,
    double cy,
    double t,
    Paint paint,
  ) {
    final half = t / 2;
    final path = Path()
      ..moveTo(x1, cy)
      ..lineTo(x1 + half, cy - half)
      ..lineTo(x2 - half, cy - half)
      ..lineTo(x2, cy)
      ..lineTo(x2 - half, cy + half)
      ..lineTo(x1 + half, cy + half)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawVSegment(
    Canvas canvas,
    double cx,
    double y1,
    double y2,
    double t,
    Paint paint,
  ) {
    final half = t / 2;
    final path = Path()
      ..moveTo(cx, y1)
      ..lineTo(cx + half, y1 + half)
      ..lineTo(cx + half, y2 - half)
      ..lineTo(cx, y2)
      ..lineTo(cx - half, y2 - half)
      ..lineTo(cx - half, y1 + half)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawDigit(
    Canvas canvas,
    double x,
    double w,
    double h,
    double t,
    double gap,
    List<bool> segs,
    Paint activePaint,
    Paint inactivePaint,
  ) {
    final half = t / 2;
    final left = x + half;
    final right = x + w - half;
    final top = half;
    final mid = h / 2;
    final bot = h - half;

    final drawInactive = inactiveColor.a > 0;
    if (segs[0] || drawInactive) {
      _drawHSegment(canvas, left + gap, right - gap, top, t, segs[0] ? activePaint : inactivePaint);
    }
    if (segs[1] || drawInactive) {
      _drawVSegment(canvas, right, top + gap, mid - gap, t, segs[1] ? activePaint : inactivePaint);
    }
    if (segs[2] || drawInactive) {
      _drawVSegment(canvas, right, mid + gap, bot - gap, t, segs[2] ? activePaint : inactivePaint);
    }
    if (segs[3] || drawInactive) {
      _drawHSegment(canvas, left + gap, right - gap, bot, t, segs[3] ? activePaint : inactivePaint);
    }
    if (segs[4] || drawInactive) {
      _drawVSegment(canvas, left, mid + gap, bot - gap, t, segs[4] ? activePaint : inactivePaint);
    }
    if (segs[5] || drawInactive) {
      _drawVSegment(canvas, left, top + gap, mid - gap, t, segs[5] ? activePaint : inactivePaint);
    }
    if (segs[6] || drawInactive) {
      _drawHSegment(canvas, left + gap, right - gap, mid, t, segs[6] ? activePaint : inactivePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SevenSegmentPainter old) {
    return old.text != text ||
        old.activeColor != activeColor ||
        old.inactiveColor != inactiveColor ||
        old.activeShaderBuilder != activeShaderBuilder ||
        old.digitWidth != digitWidth;
  }
}
