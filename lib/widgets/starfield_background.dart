import 'dart:math';
import 'package:flutter/material.dart';

/// 低功耗极简星空漂浮背景（3 款风格）。
///
/// - 0: 经典微星（温和闪烁漂移，55 颗微星）
/// - 1: 银河星尘（斜向稀疏星带，分层视差漂移）
/// - 2: 极光流星（静谧深空微星 + 低频淡入淡出流星划痕）
class StarfieldBackground extends StatefulWidget {
  final bool isDark;
  final bool enabled;
  final int style;

  const StarfieldBackground({
    super.key,
    required this.isDark,
    required this.enabled,
    this.style = 0,
  });

  @override
  State<StarfieldBackground> createState() => _StarfieldBackgroundState();
}

class _StarfieldBackgroundState extends State<StarfieldBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Star> _stars;
  late final List<_Star> _bandStars;

  @override
  void initState() {
    super.initState();
    final rng = Random(2026);
    _stars = List.generate(55, (_) {
      return _Star(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        radius: 0.7 + rng.nextDouble() * 1.6,
        speed: 0.008 + rng.nextDouble() * 0.020,
        phase: rng.nextDouble() * 2 * pi,
        tint: rng.nextDouble(),
      );
    });
    final bandRng = Random(2027);
    _bandStars = List.generate(42, (_) {
      // 沿对角线轻微聚拢，形成极简银河星尘带。
      final t = bandRng.nextDouble();
      final spread = (bandRng.nextDouble() - 0.5) * 0.28;
      return _Star(
        x: t,
        y: (0.18 + t * 0.64 + spread).clamp(0.0, 1.0),
        radius: 0.55 + bandRng.nextDouble() * 1.25,
        speed: 0.004 + bandRng.nextDouble() * 0.010,
        phase: bandRng.nextDouble() * 2 * pi,
        tint: bandRng.nextDouble(),
      );
    });
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 36),
    );
    if (widget.enabled) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant StarfieldBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.enabled && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _StarfieldPainter(
                stars: _stars,
                bandStars: _bandStars,
                progress: _controller.value,
                isDark: widget.isDark,
                style: widget.style.clamp(0, 2),
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _Star {
  final double x;
  final double y;
  final double radius;
  final double speed;
  final double phase;
  final double tint;

  const _Star({
    required this.x,
    required this.y,
    required this.radius,
    required this.speed,
    required this.phase,
    required this.tint,
  });
}

class _StarfieldPainter extends CustomPainter {
  final List<_Star> stars;
  final List<_Star> bandStars;
  final double progress;
  final bool isDark;
  final int style;

  const _StarfieldPainter({
    required this.stars,
    required this.bandStars,
    required this.progress,
    required this.isDark,
    required this.style,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final baseColor = isDark ? Colors.white : const Color(0xFF334155);
    final paint = Paint()..isAntiAlias = false;

    if (style == 1) {
      // 风格 1：银河星尘（低功耗分层斜带）
      for (final s in bandStars) {
        final dx = ((s.x + progress * s.speed * 3.0) % 1.0) * size.width;
        final dy = ((s.y + progress * s.speed * 1.1) % 1.0) * size.height;
        final twinkle =
            0.18 + 0.48 * (0.5 + 0.5 * sin(progress * 2 * pi * 2 + s.phase));
        final c = isDark
            ? (s.tint > 0.65
                ? const Color(0xFFBAE6FD)
                : (s.tint < 0.25 ? const Color(0xFFE0E7FF) : Colors.white))
            : const Color(0xFF334155);
        paint.color = c.withValues(alpha: isDark ? twinkle : twinkle * 0.42);
        canvas.drawCircle(Offset(dx, dy), s.radius, paint);
      }
      // 少量背景远星
      for (int i = 0; i < stars.length; i += 3) {
        final s = stars[i];
        final dx = ((s.x + progress * s.speed * 1.6) % 1.0) * size.width;
        final dy = ((s.y + progress * s.speed * 0.8) % 1.0) * size.height;
        final twinkle =
            0.15 + 0.30 * (0.5 + 0.5 * sin(progress * 2 * pi * 2 + s.phase));
        paint.color =
            baseColor.withValues(alpha: isDark ? twinkle : twinkle * 0.35);
        canvas.drawCircle(Offset(dx, dy), s.radius * 0.85, paint);
      }
      return;
    }

    // 风格 0 & 2 基础星空
    for (final s in stars) {
      final dx = ((s.x + progress * s.speed * 4) % 1.0) * size.width;
      final dy = ((s.y + progress * s.speed * 1.5) % 1.0) * size.height;
      final twinkle =
          0.22 + 0.52 * (0.5 + 0.5 * sin(progress * 2 * pi * 3 + s.phase));
      final color = (style == 2 && isDark && s.tint > 0.72)
          ? const Color(0xFF99F6E4)
          : baseColor;
      paint.color = color.withValues(alpha: isDark ? twinkle : twinkle * 0.42);
      canvas.drawCircle(Offset(dx, dy), s.radius, paint);
    }

    // 风格 2：极光流星（每周期仅出现 2 次极淡短流星，极低开销）
    if (style == 2) {
      _drawMeteor(
        canvas,
        size,
        windowStart: 0.14,
        windowLen: 0.08,
        startX: 0.78,
        startY: 0.12,
        dx: -0.26,
        dy: 0.16,
      );
      _drawMeteor(
        canvas,
        size,
        windowStart: 0.62,
        windowLen: 0.08,
        startX: 0.64,
        startY: 0.08,
        dx: -0.22,
        dy: 0.19,
      );
    }
  }

  void _drawMeteor(
    Canvas canvas,
    Size size, {
    required double windowStart,
    required double windowLen,
    required double startX,
    required double startY,
    required double dx,
    required double dy,
  }) {
    if (progress < windowStart || progress > windowStart + windowLen) return;
    final t = (progress - windowStart) / windowLen;
    final fade = sin(t * pi);
    final head = Offset(
      (startX + dx * t) * size.width,
      (startY + dy * t) * size.height,
    );
    final tail = Offset(
      (startX + dx * (t - 0.22).clamp(0.0, 1.0)) * size.width,
      (startY + dy * (t - 0.22).clamp(0.0, 1.0)) * size.height,
    );
    final color = isDark ? const Color(0xFFCCFBF1) : const Color(0xFF0F766E);
    final linePaint = Paint()
      ..isAntiAlias = true
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: fade * (isDark ? 0.55 : 0.30)),
        ],
      ).createShader(Rect.fromPoints(tail, head));
    canvas.drawLine(tail, head, linePaint);
  }

  @override
  bool shouldRepaint(covariant _StarfieldPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isDark != isDark ||
        oldDelegate.style != style;
  }
}
