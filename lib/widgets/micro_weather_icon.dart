import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import 'weather_motion.dart';

enum MicroWeatherKind {
  sunny,
  partlyCloudy,
  overcast,
  lightRain,
  moderateRain,
  heavyRain,
  thunderstorm,
  snow,
  fog,
  haze,
  wind,
  clearNight,
  partlyCloudyNight,
}

/// Resolves the 13 micro-outline weather icons accurately for BOTH:
/// - Chinese public API text / QWeather-style icon codes (e.g. UAPI: 100 = 晴,
///   101 = 多云, 104 = 阴, 302 = 雷阵雨, 305 = 小雨, 400 = 雪, 501 = 雾, 502 = 霾)
/// - Open-Meteo WMO codes (0..99: 0 = 晴, 1..2 = 多云, 3 = 阴, 95..99 = 雷雨)
///
/// Chinese condition text is matched FIRST so an API icon code >= 100 (like
/// UAPI's 100 for sunny) can never be misclassified as a WMO thunderstorm.
MicroWeatherKind resolveMicroWeatherKind({
  required String condition,
  required int weatherCode,
  DateTime? now,
}) {
  final text = condition.trim();
  final hour = (now ?? DateTime.now()).hour;
  final isNight = hour >= 19 || hour < 6;

  // 1. Authoritative Chinese condition text matching
  if (text.isNotEmpty) {
    if (text.contains('雷')) return MicroWeatherKind.thunderstorm;
    if (text.contains('雪') || text.contains('冰雹') || text.contains('霜')) {
      return MicroWeatherKind.snow;
    }
    if (text.contains('暴雨') ||
        text.contains('大雨') ||
        text.contains('大阵雨') ||
        text.contains('大冻雨') ||
        text.contains('特大')) {
      return MicroWeatherKind.heavyRain;
    }
    if (text.contains('中雨') || text.contains('中阵雨')) {
      return MicroWeatherKind.moderateRain;
    }
    if (text.contains('雨') || text.contains('阵雨') || text.contains('毛毛雨')) {
      return MicroWeatherKind.lightRain;
    }
    if (text.contains('霾') || text.contains('沙') || text.contains('尘')) {
      return MicroWeatherKind.haze;
    }
    if (text.contains('雾')) return MicroWeatherKind.fog;
    if (text.contains('风') || text.contains('台风') || text.contains('飓风')) {
      return MicroWeatherKind.wind;
    }
    if (text.contains('多云') || text.contains('少云') || text.contains('晴间多云')) {
      return isNight
          ? MicroWeatherKind.partlyCloudyNight
          : MicroWeatherKind.partlyCloudy;
    }
    if (text.contains('阴')) return MicroWeatherKind.overcast;
    if (text.contains('晴')) {
      return isNight ? MicroWeatherKind.clearNight : MicroWeatherKind.sunny;
    }
  }

  // 2. QWeather / UAPI numeric icon codes (100..999)
  if (weatherCode >= 100) {
    if (weatherCode == 100) {
      return isNight ? MicroWeatherKind.clearNight : MicroWeatherKind.sunny;
    }
    if (weatherCode == 150) return MicroWeatherKind.clearNight;
    if (weatherCode >= 101 && weatherCode <= 103) {
      return isNight
          ? MicroWeatherKind.partlyCloudyNight
          : MicroWeatherKind.partlyCloudy;
    }
    if (weatherCode >= 151 && weatherCode <= 153) {
      return MicroWeatherKind.partlyCloudyNight;
    }
    if (weatherCode == 104) return MicroWeatherKind.overcast;
    if (weatherCode >= 302 && weatherCode <= 304) {
      return MicroWeatherKind.thunderstorm;
    }
    if (weatherCode == 305 || weatherCode == 309 || weatherCode == 300 || weatherCode == 350) {
      return MicroWeatherKind.lightRain;
    }
    if (weatherCode == 306 ||
        weatherCode == 301 ||
        weatherCode == 313 ||
        weatherCode == 314 ||
        weatherCode == 351) {
      return MicroWeatherKind.moderateRain;
    }
    if (weatherCode >= 307 && weatherCode <= 318) {
      return MicroWeatherKind.heavyRain;
    }
    if (weatherCode >= 300 && weatherCode < 400) {
      return MicroWeatherKind.lightRain;
    }
    if (weatherCode >= 400 && weatherCode < 500) {
      return MicroWeatherKind.snow;
    }
    if (weatherCode == 500 || weatherCode == 501 || (weatherCode >= 509 && weatherCode <= 515)) {
      return MicroWeatherKind.fog;
    }
    if (weatherCode >= 502 && weatherCode <= 508) {
      return MicroWeatherKind.haze;
    }
    return isNight
        ? MicroWeatherKind.partlyCloudyNight
        : MicroWeatherKind.overcast;
  }

  // 3. Open-Meteo WMO codes (0..99)
  if (weatherCode == 0) {
    return isNight ? MicroWeatherKind.clearNight : MicroWeatherKind.sunny;
  }
  if (weatherCode == 1 || weatherCode == 2) {
    return isNight
        ? MicroWeatherKind.partlyCloudyNight
        : MicroWeatherKind.partlyCloudy;
  }
  if (weatherCode == 3) return MicroWeatherKind.overcast;
  if (weatherCode == 45 || weatherCode == 48) return MicroWeatherKind.fog;
  if ((weatherCode >= 51 && weatherCode <= 57) ||
      weatherCode == 61 ||
      weatherCode == 80) {
    return MicroWeatherKind.lightRain;
  }
  if (weatherCode == 63 || weatherCode == 81) {
    return MicroWeatherKind.moderateRain;
  }
  if (weatherCode == 65 || weatherCode == 67 || weatherCode == 82) {
    return MicroWeatherKind.heavyRain;
  }
  if ((weatherCode >= 71 && weatherCode <= 77) ||
      weatherCode == 85 ||
      weatherCode == 86) {
    return MicroWeatherKind.snow;
  }
  if (weatherCode >= 95 && weatherCode <= 99) {
    return MicroWeatherKind.thunderstorm;
  }
  return isNight
      ? MicroWeatherKind.partlyCloudyNight
      : MicroWeatherKind.overcast;
}

/// 不同天气的自然节奏倍率（基准为 1.0）：
/// 晴、夜、雾、阴等平稳天气更慢更柔；大雨、雷暴、大风更快更急。
/// 由图标根据自身 [MicroWeatherKind] 自动选择，无需用户手动调节。
double weatherMotionRate(MicroWeatherKind kind) {
  switch (kind) {
    case MicroWeatherKind.sunny:
    case MicroWeatherKind.clearNight:
      return 0.62;
    case MicroWeatherKind.partlyCloudy:
      return 0.88;
    case MicroWeatherKind.partlyCloudyNight:
    case MicroWeatherKind.overcast:
      return 0.8;
    case MicroWeatherKind.fog:
    case MicroWeatherKind.haze:
      return 0.76;
    case MicroWeatherKind.snow:
      return 0.92;
    case MicroWeatherKind.lightRain:
      return 1.05;
    case MicroWeatherKind.moderateRain:
      return 1.25;
    case MicroWeatherKind.heavyRain:
      return 1.45;
    case MicroWeatherKind.thunderstorm:
      return 1.6;
    case MicroWeatherKind.wind:
      return 1.45;
  }
}

/// 主页温度计图标颜色：随气温由严寒蓝、冷青、舒适橙、酷热红逐级变化；
/// 红夜护眼模式统一由红色体系接管。
Color resolveTemperatureIconColor(
  num? celsius, {
  required bool isDark,
  bool redNightVision = false,
}) {
  if (redNightVision) return const Color(0xFFD32F2F);
  final c = celsius ?? 20;
  if (c <= 0) {
    return isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
  }
  if (c < 10) {
    return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
  }
  if (c < 26) {
    return isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C);
  }
  if (c < 33) {
    return isDark ? const Color(0xFFF97316) : const Color(0xFFC2410C);
  }
  return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
}

/// 主页水滴图标颜色：干燥琥珀、舒适蓝、偏湿橙、高湿红（回南天 / 暴雨前）。
Color resolveHumidityIconColor(
  int? humidity, {
  required bool isDark,
  bool redNightVision = false,
}) {
  if (redNightVision) return const Color(0xFFD32F2F);
  final h = humidity ?? 50;
  if (h < 30) {
    return isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
  }
  if (h < 70) {
    return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
  }
  if (h < 85) {
    return isDark ? const Color(0xFFFB923C) : const Color(0xFFC2410C);
  }
  return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
}

/// Ultra-small minimalist outline weather icon (24x24 grid, 1.75px rounded
/// stroke, no fill, single dynamic color) designed to align inline with the
/// status bar battery icon and text at ~16px on pure OLED black.
class MicroWeatherIcon extends StatelessWidget {
  final MicroWeatherKind kind;
  final double size;
  final Color color;
  final double strokeWidth;

  const MicroWeatherIcon({
    super.key,
    required this.kind,
    this.size = 16.0,
    required this.color,
    this.strokeWidth = 1.75,
  });

  @override
  Widget build(BuildContext context) {
    final motion = WeatherMotion.instance;
    return AnimatedBuilder(
      animation: motion,
      builder: (context, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _MicroWeatherPainter(
              kind: kind,
              color: color,
              strokeWidth: strokeWidth,
              animated: motion.weatherActive,
              t: motion.weatherActive
                  ? (motion.weatherClock * weatherMotionRate(kind)) % 1.0
                  : 0,
            ),
          ),
        );
      },
    );
  }
}

class _MicroWeatherPainter extends CustomPainter {
  final MicroWeatherKind kind;
  final Color color;
  final double strokeWidth;

  /// 是否播放循环动画；关闭/省电/测试时为 false，[t] 固定为 0，
  /// 此时所有位移与透明度都必须回到与旧版一致的静态姿态。
  final bool animated;
  final double t;

  const _MicroWeatherPainter({
    required this.kind,
    required this.color,
    required this.strokeWidth,
    required this.animated,
    required this.t,
  });

  /// 循环进度：[speed] 为相对 4.2s 主周期的倍速，[phase] 为元素间相位差。
  double _loop(double speed, [double phase = 0]) =>
      (t * speed + phase) % 1.0;

  Paint _particlePaint(double alpha, {double? width}) => Paint()
    ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
    ..style = PaintingStyle.stroke
    ..strokeWidth = width ?? strokeWidth
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// 绕 [center] 做 [angle] 旋转。
  void _rotateAround(Canvas canvas, Offset center, double angle) {
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.translate(-center.dx, -center.dy);
  }

  void _drawCloud(Canvas canvas, Paint paint, {double dy = 0, bool small = false}) {
    if (small) {
      final path = Path()
        ..moveTo(6.2, 17.5 + dy)
        ..lineTo(15.8, 17.5 + dy)
        ..arcToPoint(
          Offset(16.2, 11.73 + dy),
          radius: const Radius.circular(2.9),
          clockwise: false,
        )
        ..arcToPoint(
          Offset(7.3, 10.33 + dy),
          radius: const Radius.circular(4.7),
          clockwise: false,
        )
        ..arcToPoint(
          Offset(6.2, 17.5 + dy),
          radius: const Radius.circular(3.15),
          clockwise: false,
        )
        ..close();
      canvas.drawPath(path, paint);
      return;
    }

    final path = Path()
      ..moveTo(6.5, 14.5 + dy)
      ..lineTo(17.25, 14.5 + dy)
      ..arcToPoint(
        Offset(17.7, 8.03 + dy),
        radius: const Radius.circular(3.25),
        clockwise: false,
      )
      ..arcToPoint(
        Offset(7.75, 6.45 + dy),
        radius: const Radius.circular(5.25),
        clockwise: false,
      )
      ..arcToPoint(
        Offset(6.5, 14.5 + dy),
        radius: const Radius.circular(3.5),
        clockwise: false,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawSunRays(
    Canvas canvas,
    Paint paint,
    Offset center,
    double innerR,
    double outerR,
    List<double> degrees,
  ) {
    for (final deg in degrees) {
      final rad = deg * math.pi / 180.0;
      canvas.drawLine(
        Offset(center.dx + innerR * math.cos(rad), center.dy + innerR * math.sin(rad)),
        Offset(center.dx + outerR * math.cos(rad), center.dy + outerR * math.sin(rad)),
        paint,
      );
    }
  }

  void _drawCrescent(Canvas canvas, Paint paint, Offset center, double outerR) {
    final path = Path()
      ..addArc(
        Rect.fromCircle(center: center, radius: outerR),
        22 * math.pi / 180.0,
        250 * math.pi / 180.0,
      );
    final innerCenter = Offset(center.dx + outerR * 0.42, center.dy - outerR * 0.40);
    final innerR = outerR * 0.80;
    final startAngle = math.atan2(
      center.dy + outerR * math.sin(272 * math.pi / 180.0) - innerCenter.dy,
      center.dx + outerR * math.cos(272 * math.pi / 180.0) - innerCenter.dx,
    );
    final endAngle = math.atan2(
      center.dy + outerR * math.sin(22 * math.pi / 180.0) - innerCenter.dy,
      center.dx + outerR * math.cos(22 * math.pi / 180.0) - innerCenter.dx,
    );
    double sweep = endAngle - startAngle;
    while (sweep > 0) {
      sweep -= 2 * math.pi;
    }
    path.arcTo(
      Rect.fromCircle(center: innerCenter, radius: innerR),
      startAngle,
      sweep,
      false,
    );
    path.close();
    canvas.drawPath(path, paint);
  }

  /// 云朵轻微起伏的纵向位移；关闭动画时为 0，与静态稿一致。
  double get _cloudBreath =>
      animated ? math.sin(2 * math.pi * t) * 0.4 : 0.0;

  /// 雨滴循环下落。[segments] 为原始斜线两端坐标；动画时整体下移并在
  /// 首尾淡入淡出，使循环跳变发生在不可见处。
  void _drawRainStreaks(
    Canvas canvas,
    List<List<double>> segments,
    double speed,
  ) {
    for (var i = 0; i < segments.length; i++) {
      final s = segments[i];
      final top = Offset(s[0], s[1]);
      final bottom = Offset(s[2], s[3]);
      if (!animated) {
        canvas.drawLine(top, bottom, _particlePaint(1));
        continue;
      }
      final p = _loop(speed, i / segments.length);
      final fall = p * 2.0;
      final alpha = math.sin(math.pi * p) * 0.95;
      canvas.drawLine(
        top.translate(0, fall),
        bottom.translate(0, fall),
        _particlePaint(alpha),
      );
    }
  }

  /// 雪 / 冰雹颗粒下落并左右轻摆。
  void _drawSnowDots(Canvas canvas, List<Offset> dots) {
    for (var i = 0; i < dots.length; i++) {
      final d = dots[i];
      if (!animated) {
        canvas.drawCircle(
          d,
          1.15,
          Paint()
            ..color = color
            ..style = PaintingStyle.fill,
        );
        continue;
      }
      final p = _loop(0.7, i * 0.5);
      final alpha = math.sin(math.pi * p);
      final center = Offset(
        d.dx + math.sin(2 * math.pi * p) * 0.7,
        d.dy + p * 2.3,
      );
      canvas.drawCircle(
        center,
        1.15,
        Paint()
          ..color = color.withValues(alpha: alpha)
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case MicroWeatherKind.sunny:
        canvas.save();
        if (animated) {
          _rotateAround(canvas, const Offset(12, 12), 2 * math.pi * t * 0.3);
        }
        canvas.drawCircle(const Offset(12, 12), 4.0, paint);
        _drawSunRays(
          canvas,
          paint,
          const Offset(12, 12),
          6.7,
          8.8,
          const [0, 45, 90, 135, 180, 225, 270, 315],
        );
        canvas.restore();
        break;

      case MicroWeatherKind.partlyCloudy:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(15.6, 9.0), radius: 3.1),
          -145 * math.pi / 180.0,
          167 * math.pi / 180.0,
          false,
          paint,
        );
        _drawSunRays(
          canvas,
          paint,
          const Offset(15.6, 9.0),
          4.9,
          6.2,
          const [-90, -45, 0],
        );
        _drawCloud(canvas, paint, small: true, dy: _cloudBreath);
        break;

      case MicroWeatherKind.overcast:
        _drawCloud(canvas, paint, dy: 2.0 + _cloudBreath);
        break;

      case MicroWeatherKind.lightRain:
        _drawCloud(canvas, paint, dy: _cloudBreath);
        _drawRainStreaks(canvas, const [
          [9.6, 17.5, 8.8, 19.6],
          [14.4, 17.5, 13.6, 19.6],
        ], 1.15);
        break;

      case MicroWeatherKind.moderateRain:
        _drawCloud(canvas, paint, dy: _cloudBreath);
        _drawRainStreaks(canvas, const [
          [8.5, 17.4, 7.6, 19.7],
          [12.2, 17.4, 11.3, 19.7],
          [15.9, 17.4, 15.0, 19.7],
        ], 1.5);
        break;

      case MicroWeatherKind.heavyRain:
        _drawCloud(canvas, paint, dy: _cloudBreath);
        _drawRainStreaks(canvas, const [
          [7.6, 17.1, 6.5, 20.0],
          [10.9, 17.1, 9.8, 20.0],
          [14.2, 17.1, 13.1, 20.0],
          [17.5, 17.1, 16.4, 20.0],
        ], 2.0);
        break;

      case MicroWeatherKind.thunderstorm:
        _drawCloud(canvas, paint, dy: _cloudBreath);
        final bolt = Path()
          ..moveTo(13.0, 14.5)
          ..lineTo(10.6, 17.6)
          ..lineTo(13.4, 17.6)
          ..lineTo(11.6, 20.7);
        if (!animated) {
          canvas.drawPath(bolt, paint);
        } else {
          // 每个主周期一次短促强闪，其余时间保持中等可见度。
          final flash = math
              .pow(
                math.max(0.0, math.sin(2 * math.pi * t + 0.35)),
                10,
              )
              .toDouble();
          final alpha = 0.55 + 0.45 * flash;
          final boltColor =
              Color.lerp(color, Colors.white, flash * 0.85) ?? color;
          canvas.drawPath(
            bolt,
            _particlePaint(alpha)..color = boltColor.withValues(alpha: alpha),
          );
        }
        break;

      case MicroWeatherKind.snow:
        _drawCloud(canvas, paint, dy: _cloudBreath);
        _drawSnowDots(canvas, const [
          Offset(9.4, 18.2),
          Offset(14.6, 19.0),
        ]);
        break;

      case MicroWeatherKind.fog:
        final fogShift = animated ? math.sin(2 * math.pi * t) * 1.1 : 0.0;
        canvas.drawLine(
          Offset(4.5 + fogShift, 9.0),
          Offset(19.5 + fogShift, 9.0),
          paint,
        );
        canvas.drawLine(
          Offset(6.5 - fogShift * 0.7, 12.8),
          Offset(18.5 - fogShift * 0.7, 12.8),
          paint,
        );
        canvas.drawLine(
          Offset(4.5 + fogShift * 0.5, 16.6),
          Offset(15.5 + fogShift * 0.5, 16.6),
          paint,
        );
        break;

      case MicroWeatherKind.haze:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 12.5), radius: 3.8),
          math.pi,
          math.pi,
          false,
          paint,
        );
        _drawSunRays(
          canvas,
          paint,
          const Offset(12, 12.5),
          5.7,
          7.1,
          const [-90, -135, -45],
        );
        final hazeShift =
            animated ? math.sin(2 * math.pi * t + 0.6) * 1.0 : 0.0;
        canvas.drawLine(
          Offset(4.5 + hazeShift, 15.2),
          Offset(19.5 + hazeShift, 15.2),
          paint,
        );
        canvas.drawLine(
          Offset(7.0 - hazeShift * 0.6, 18.2),
          Offset(17.0 - hazeShift * 0.6, 18.2),
          paint,
        );
        break;

      case MicroWeatherKind.wind:
        canvas.save();
        if (animated) {
          canvas.translate(math.sin(2 * math.pi * t) * 1.3, 0);
        }
        final top = Path()
          ..moveTo(4.5, 10.0)
          ..lineTo(14.0, 10.0)
          ..arcTo(
            Rect.fromCircle(center: const Offset(14.0, 8.0), radius: 2.0),
            math.pi / 2,
            -255 * math.pi / 180.0,
            false,
          );
        final mid = Path()
          ..moveTo(4.5, 13.8)
          ..lineTo(17.2, 13.8)
          ..arcTo(
            Rect.fromCircle(center: const Offset(17.2, 15.8), radius: 2.0),
            -math.pi / 2,
            255 * math.pi / 180.0,
            false,
          );
        canvas.drawPath(top, paint);
        canvas.drawPath(mid, paint);
        canvas.drawLine(const Offset(4.5, 17.5), const Offset(11.0, 17.5), paint);
        canvas.restore();
        break;

      case MicroWeatherKind.clearNight:
        final nightPulse =
            animated ? 0.5 + 0.5 * math.sin(2 * math.pi * t) : 1.0;
        canvas.save();
        canvas.translate(12.0, 12.2);
        canvas.scale(1.0 + 0.04 * nightPulse);
        canvas.translate(-12.0, -12.2);
        paint.color = color.withValues(
          alpha: animated ? 0.72 + 0.28 * nightPulse : 1.0,
        );
        _drawCrescent(canvas, paint, const Offset(12.0, 12.2), 6.7);
        canvas.restore();
        break;

      case MicroWeatherKind.partlyCloudyNight:
        final nightPulse =
            animated ? 0.5 + 0.5 * math.sin(2 * math.pi * t + 0.4) : 1.0;
        canvas.save();
        canvas.translate(16.2, 8.2);
        canvas.scale(1.0 + 0.05 * nightPulse);
        canvas.translate(-16.2, -8.2);
        paint.color = color.withValues(
          alpha: animated ? 0.75 + 0.25 * nightPulse : 1.0,
        );
        _drawCrescent(canvas, paint, const Offset(16.2, 8.2), 3.4);
        canvas.restore();
        _drawCloud(canvas, paint, small: true, dy: _cloudBreath);
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MicroWeatherPainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.animated != animated ||
        oldDelegate.t != t;
  }
}

/// 天气图标语义配色（主页徽章与详情弹窗共用）。
Color resolveWeatherKindColor(
  MicroWeatherKind kind, {
  required bool isDark,
  bool redNightVision = false,
}) {
  if (redNightVision) return const Color(0xFFD32F2F);
  switch (kind) {
    case MicroWeatherKind.sunny:
      return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    case MicroWeatherKind.partlyCloudy:
      return isDark ? const Color(0xFF93C5FD) : const Color(0xFF3B82F6);
    case MicroWeatherKind.overcast:
      return isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0F766E);
    case MicroWeatherKind.lightRain:
    case MicroWeatherKind.moderateRain:
    case MicroWeatherKind.heavyRain:
      return isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
    case MicroWeatherKind.thunderstorm:
      return isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED);
    case MicroWeatherKind.snow:
      return isDark ? const Color(0xFF67E8F9) : const Color(0xFF0891B2);
    case MicroWeatherKind.fog:
    case MicroWeatherKind.haze:
      return isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B);
    case MicroWeatherKind.wind:
      return isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0D9488);
    case MicroWeatherKind.clearNight:
    case MicroWeatherKind.partlyCloudyNight:
      return isDark ? const Color(0xFF93C5FD) : const Color(0xFF4F46E5);
  }
}

/// 天气对出行的影响程度，用于文字随严重程度变色。
enum WeatherSeverity { calm, mild, active, severe }

WeatherSeverity weatherSeverity(MicroWeatherKind kind) {
  switch (kind) {
    case MicroWeatherKind.heavyRain:
    case MicroWeatherKind.thunderstorm:
      return WeatherSeverity.severe;
    case MicroWeatherKind.moderateRain:
    case MicroWeatherKind.snow:
    case MicroWeatherKind.wind:
      return WeatherSeverity.active;
    case MicroWeatherKind.lightRain:
    case MicroWeatherKind.fog:
    case MicroWeatherKind.haze:
    case MicroWeatherKind.overcast:
      return WeatherSeverity.mild;
    case MicroWeatherKind.sunny:
    case MicroWeatherKind.partlyCloudy:
    case MicroWeatherKind.clearNight:
    case MicroWeatherKind.partlyCloudyNight:
      return WeatherSeverity.calm;
  }
}

/// 天气状况文字 / 温度的强调色。
///
/// 返回 null 表示平稳天气沿用常规正文色，避免大晴天也满屏彩色。
/// 红夜模式由调用方统一处理，不在此返回。
Color? resolveWeatherTextAccent(
  MicroWeatherKind kind, {
  required bool isDark,
}) {
  switch (weatherSeverity(kind)) {
    case WeatherSeverity.severe:
      // 雷暴偏红、强降雨偏橙，均为高警示暖色。
      if (kind == MicroWeatherKind.thunderstorm) {
        return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
      }
      return isDark ? const Color(0xFFFB923C) : const Color(0xFFC2410C);
    case WeatherSeverity.active:
      return isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
    case WeatherSeverity.mild:
      return isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1);
    case WeatherSeverity.calm:
      return null;
  }
}

/// 图标语义 → 本地化天气文案 key（对应 AppStrings 的 `c_*`）。
String weatherConditionKey(MicroWeatherKind kind) {
  switch (kind) {
    case MicroWeatherKind.sunny:
      return 'sunny';
    case MicroWeatherKind.clearNight:
      return 'clear_night';
    case MicroWeatherKind.partlyCloudy:
      return 'partly';
    case MicroWeatherKind.partlyCloudyNight:
      return 'partly_night';
    case MicroWeatherKind.overcast:
      return 'overcast';
    case MicroWeatherKind.lightRain:
      return 'light_rain';
    case MicroWeatherKind.moderateRain:
      return 'moderate_rain';
    case MicroWeatherKind.heavyRain:
      return 'heavy_rain';
    case MicroWeatherKind.snow:
      return 'snow';
    case MicroWeatherKind.fog:
      return 'fog';
    case MicroWeatherKind.haze:
      return 'haze';
    case MicroWeatherKind.thunderstorm:
      return 'thunder';
    case MicroWeatherKind.wind:
      return 'wind';
  }
}

/// 天气描述本地化：中文界面优先沿用接口原文（更精确，如“毛毛雨/浓雾”），
/// 其他语言按图标语义取内置文案，避免详情里出现未翻译的中文。
String localizedWeatherCondition(
  AppStrings strings, {
  required String raw,
  required int weatherCode,
  DateTime? now,
}) {
  final isChinese =
      strings.code == 'zh' || strings.code == 'zh_hant';
  final text = raw.trim();
  if (isChinese && text.isNotEmpty) return raw;
  final kind = resolveMicroWeatherKind(
    condition: raw,
    weatherCode: weatherCode,
    now: now,
  );
  return strings.condition(weatherConditionKey(kind));
}
