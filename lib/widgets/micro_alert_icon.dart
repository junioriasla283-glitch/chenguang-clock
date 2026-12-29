import 'dart:ui' show ImageFilter;
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/alert_service.dart';
import 'anchor_dialog_route.dart';
import 'weather_motion.dart';

/// 全品类自然灾害 / 气象预警图标枚举（覆盖常见及地方台发布的所有灾害类型）。
enum MicroAlertKind {
  superTyphoon, // 超强台风 / 强台风
  typhoon, // 台风 / 飓风 / 热带风暴 / 热带低压
  tornado, // 龙卷风 / 陆龙卷 / 水龙卷
  thunderstorm, // 雷暴 / 雷雨大风 / 强对流
  lightning, // 雷电
  heavyRain, // 暴雨 / 特大暴雨 / 强降雨
  flood, // 洪水 / 内涝 / 山洪 / 渍涝
  tsunami, // 海啸 / 风暴潮 / 海浪
  gale, // 大风 / 强风 / 阵风 / 狂风
  sandstorm, // 沙尘暴 / 强沙尘暴 / 扬沙 / 浮尘
  heatwave, // 高温 / 酷热
  cold, // 寒冷 / 寒潮 / 低温
  frost, // 霜冻
  hail, // 冰雹
  blizzard, // 暴雪 / 大雪 / 暴风雪 / 雪灾
  icing, // 道路结冰 / 冻雨
  avalanche, // 雪崩
  fog, // 大雾 / 浓雾 / 特强浓雾
  haze, // 霾 / 灰霾 / 空气重污染
  drought, // 干旱 / 气象干旱
  wildfire, // 森林火险 / 草原火险 / 山火
  geohazard, // 地质灾害 / 滑坡 / 泥石流 / 崩塌
  earthquake, // 地震 / 强震 / 余震
  generic, // 通用自然灾害警示兜底
}

/// 根据预警标题（优先）与正文精准识别自然灾害图标类型。
MicroAlertKind resolveMicroAlertKind(
  String headline, {
  String description = '',
}) {
  final primary = headline.trim();
  final combined = '$primary $description';

  MicroAlertKind? match(String text) {
    if (text.contains('超强台风') || text.contains('强台风')) {
      return MicroAlertKind.superTyphoon;
    }
    if (text.contains('台风') ||
        text.contains('飓风') ||
        text.contains('热带风暴') ||
        text.contains('热带低压')) {
      return MicroAlertKind.typhoon;
    }
    if (text.contains('龙卷风') || text.contains('龙卷')) {
      return MicroAlertKind.tornado;
    }
    if (text.contains('海啸') ||
        text.contains('风暴潮') ||
        text.contains('海浪') ||
        text.contains('赤潮')) {
      return MicroAlertKind.tsunami;
    }
    if (text.contains('地震') || text.contains('强震') || text.contains('余震')) {
      return MicroAlertKind.earthquake;
    }
    if (text.contains('雪崩')) return MicroAlertKind.avalanche;
    if (text.contains('冰雹')) return MicroAlertKind.hail;
    if (text.contains('雷雨大风') || text.contains('雷暴') || text.contains('强对流')) {
      return MicroAlertKind.thunderstorm;
    }
    if (text.contains('雷电')) return MicroAlertKind.lightning;
    if (text.contains('山洪') ||
        text.contains('洪水') ||
        text.contains('内涝') ||
        text.contains('渍涝') ||
        text.contains('洪涝')) {
      return MicroAlertKind.flood;
    }
    if (text.contains('暴雨') ||
        text.contains('强降雨') ||
        text.contains('强降水') ||
        text.contains('特大暴雨') ||
        text.contains('大雨')) {
      return MicroAlertKind.heavyRain;
    }
    if (text.contains('沙尘暴') ||
        text.contains('扬沙') ||
        text.contains('浮尘') ||
        text.contains('沙尘')) {
      return MicroAlertKind.sandstorm;
    }
    if (text.contains('大风') ||
        text.contains('阵风') ||
        text.contains('狂风') ||
        text.contains('海上大风') ||
        text.contains('强风')) {
      return MicroAlertKind.gale;
    }
    if (text.contains('道路结冰') || text.contains('结冰') || text.contains('冻雨')) {
      return MicroAlertKind.icing;
    }
    if (text.contains('暴雪') ||
        text.contains('暴风雪') ||
        text.contains('大雪') ||
        text.contains('降雪') ||
        text.contains('雪灾')) {
      return MicroAlertKind.blizzard;
    }
    if (text.contains('霜冻') || text.contains('霜')) {
      return MicroAlertKind.frost;
    }
    if (text.contains('寒冷') ||
        text.contains('寒潮') ||
        text.contains('低温') ||
        text.contains('降温')) {
      return MicroAlertKind.cold;
    }
    if (text.contains('高温') || text.contains('酷热')) {
      return MicroAlertKind.heatwave;
    }
    if (text.contains('森林火险') ||
        text.contains('草原火险') ||
        text.contains('山火') ||
        text.contains('火险')) {
      return MicroAlertKind.wildfire;
    }
    if (text.contains('泥石流') ||
        text.contains('滑坡') ||
        text.contains('崩塌') ||
        text.contains('地质灾害')) {
      return MicroAlertKind.geohazard;
    }
    if (text.contains('干旱') || text.contains('气象干旱')) {
      return MicroAlertKind.drought;
    }
    if (text.contains('霾') ||
        text.contains('灰霾') ||
        text.contains('重污染') ||
        text.contains('空气污染')) {
      return MicroAlertKind.haze;
    }
    if (text.contains('大雾') ||
        text.contains('浓雾') ||
        text.contains('特强浓雾') ||
        text.contains('雾')) {
      return MicroAlertKind.fog;
    }
    return null;
  }

  return match(primary) ?? match(combined) ?? MicroAlertKind.generic;
}

/// 5 级预警强调色（红 / 橙 / 黄 / 蓝 / 白），适配深浅主题与夜视纯红。
Color alertLevelAccent(
  AlertLevel level, {
  required bool isDark,
  bool redNightVision = false,
}) {
  if (redNightVision) return const Color(0xFFD32F2F);
  switch (level) {
    case AlertLevel.red:
      return isDark ? const Color(0xFFEF5350) : const Color(0xFFD32F2F);
    case AlertLevel.orange:
      return isDark ? const Color(0xFFFFA726) : const Color(0xFFE65100);
    case AlertLevel.yellow:
      return isDark ? const Color(0xFFFFD54F) : const Color(0xFFB78A00);
    case AlertLevel.blue:
      return isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
    case AlertLevel.white:
      return isDark ? const Color(0xFFF1F5F9) : const Color(0xFF475569);
  }
}

/// 预警级别对应本地化文案 key。
String alertLevelKey(AlertLevel level) {
  switch (level) {
    case AlertLevel.red:
      return 'red';
    case AlertLevel.orange:
      return 'orange';
    case AlertLevel.yellow:
      return 'yellow';
    case AlertLevel.blue:
      return 'blue';
    case AlertLevel.white:
      return 'white';
  }
}

/// 预警等级越高，整体动作节奏越快（白 / 蓝偏缓，橙 / 红急促）。
/// v1.32.8：整体较上一版提速约 1.25 倍，闪烁更醒目。
double alertLevelRate(AlertLevel? level) {
  switch (level) {
    case AlertLevel.red:
      return 2.25;
    case AlertLevel.orange:
      return 1.9;
    case AlertLevel.yellow:
      return 1.55;
    case AlertLevel.blue:
      return 1.3;
    case AlertLevel.white:
      return 1.05;
    case null:
      return 1.3;
  }
}

/// 预警等级越高，摆动 / 起伏 / 脉冲幅度越大。
double alertLevelIntensity(AlertLevel? level) {
  switch (level) {
    case AlertLevel.red:
      return 1.3;
    case AlertLevel.orange:
      return 1.18;
    case AlertLevel.yellow:
      return 1.05;
    case AlertLevel.blue:
      return 0.92;
    case AlertLevel.white:
      return 0.78;
    case null:
      return 1.0;
  }
}

/// 单圈扩散涟漪在某一帧的参数。
class AlertRipple {
  /// 圆环直径相对图标边长的倍数。
  final double diameterFactor;

  /// 透明度包络（0..约 0.45），出生与消散时为 0。
  final double envelope;

  const AlertRipple({
    required this.diameterFactor,
    required this.envelope,
  });
}

/// E 方案（轻辉光 + 双涟漪）某一帧的全部派生量。
///
/// - [bodyOpacity]：图标本体不透明度，始终在较高区间轻微起伏，不会暗到消失；
/// - [glowAlpha] / [glowSigmaFactor]：同色模糊辉光层的不透明度与模糊半径系数
///   （sigma = 图标边长 × [glowSigmaFactor]）；
/// - [ripples]：两圈错峰扩散的涟漪。
class AlertComboMotion {
  final double bodyOpacity;
  final double glowAlpha;
  final double glowSigmaFactor;
  final List<AlertRipple> ripples;

  const AlertComboMotion({
    required this.bodyOpacity,
    required this.glowAlpha,
    required this.glowSigmaFactor,
    required this.ripples,
  });
}

double _alertSeverity(AlertLevel? level) {
  if (level == null) return 0.5;
  return (level.index / AlertLevel.red.index).clamp(0.0, 1.0);
}

/// 辉光呼吸周期（秒）：白色 / 蓝色舒缓，橙色 / 红色急促。
double alertBreathPeriodSec(AlertLevel? level) {
  final severity = _alertSeverity(level);
  return 3.4 - 1.7 * severity; // 白 3.4s → 红 1.7s
}

/// 外圈涟漪周期（秒），略慢于呼吸，形成不机械重合的复合节奏。
double alertRipplePeriodSec(AlertLevel? level) {
  final severity = _alertSeverity(level);
  return 4.0 - 1.9 * severity; // 白 4.0s → 红 2.1s
}

/// 把 [WeatherMotion.alertClock]（基准 1.0 = 4.2s）换算成指定秒周期的 0..1 相位。
double alertLoopPhase(double alertClock, double periodSec) {
  final seconds = alertClock * WeatherMotion.basePeriodMs / 1000.0;
  return (seconds / periodSec) % 1.0;
}

/// 计算单圈涟漪在给定相位（0..1）的扩散与透明度。
AlertRipple _alertRippleAt(double phase) {
  // easeOut 扩散，透明度用半波正弦在出生与消散处都为 0。
  final eased = 1 - (1 - phase) * (1 - phase);
  return AlertRipple(
    diameterFactor: 0.34 + 0.92 * eased, // 0.34 → 1.26 倍边长
    envelope: 0.45 * math.sin(math.pi * phase),
  );
}

/// 计算 E 方案在给定时钟下的一帧动效参数。
AlertComboMotion alertComboMotion({
  required AlertLevel? level,
  required double clock,
}) {
  final breathPhase = alertLoopPhase(clock, alertBreathPeriodSec(level));
  final ripplePhase = alertLoopPhase(clock, alertRipplePeriodSec(level));

  // 正弦呼吸波 0..1：相位 0 / 1 为谷，0.25 为峰。
  final wave = 0.5 + 0.5 * math.sin(2 * math.pi * breathPhase);

  // 本体只在 0.84~1.0 间轻微起伏，保证灾害轮廓连续可读。
  final bodyOpacity = 0.84 + 0.16 * wave;
  // v1.32.10：辉光明显加强（更亮、扩散更大）。
  final glowAlpha = 0.34 + 0.40 * wave;
  final glowSigmaFactor = 0.07 + 0.14 * wave;

  // 两圈涟漪错开半个周期，持续有警示波但不重叠刺眼。
  final ripples = <AlertRipple>[
    _alertRippleAt(ripplePhase),
    _alertRippleAt((ripplePhase + 0.5) % 1.0),
  ];

  return AlertComboMotion(
    bodyOpacity: bodyOpacity,
    glowAlpha: glowAlpha,
    glowSigmaFactor: glowSigmaFactor,
    ripples: ripples,
  );
}

/// 高辨识度 24×24 圆角线性灾害预警图标（形似且与 [MicroWeatherIcon] 视觉统一）。
class MicroAlertIcon extends StatelessWidget {
  final MicroAlertKind kind;
  final double size;
  final Color color;

  /// 预警等级：决定动作快慢与幅度；为空时按普通节奏。
  final AlertLevel? level;

  const MicroAlertIcon({
    super.key,
    required this.kind,
    required this.size,
    required this.color,
    this.level,
  });

  @override
  Widget build(BuildContext context) {
    // 按需求取消图标本体的旋转 / 摆动 / 位移 / 缩放动效；
    // 警示的动态提示仅保留外层 _AlertGlyphBadge 的透明度闪烁（呼吸）。
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MicroAlertIconPainter(kind: kind, color: color),
      ),
    );
  }
}

/// 预警类型枚举 → 多语言 key（`ak_*`）。
String alertKindNameKey(MicroAlertKind kind) {
  final snake = kind.name.replaceAllMapped(
    RegExp('[A-Z]'),
    (m) => '_${m.group(0)!.toLowerCase()}',
  );
  return 'ak_$snake';
}

class _MicroAlertIconPainter extends CustomPainter {
  final MicroAlertKind kind;
  final Color color;

  const _MicroAlertIconPainter({required this.kind, required this.color});

  Paint _stroke(double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _fill() => Paint()
    ..color = color
    ..style = PaintingStyle.fill;

  void _drawCloud(Canvas canvas, double w, {double dy = 0}) {
    final p = Path()
      ..moveTo(6.3, 13.8 + dy)
      ..cubicTo(3.9, 13.8 + dy, 2.7, 12.2 + dy, 2.7, 10.6 + dy)
      ..cubicTo(2.7, 8.9 + dy, 4.0, 7.6 + dy, 5.7, 7.6 + dy)
      ..cubicTo(6.4, 4.9 + dy, 8.8, 3.4 + dy, 11.7, 3.4 + dy)
      ..cubicTo(14.9, 3.4 + dy, 17.3, 5.7 + dy, 17.6, 8.5 + dy)
      ..cubicTo(19.7, 8.7 + dy, 21.3, 10.2 + dy, 21.3, 11.9 + dy)
      ..cubicTo(21.3, 13.1 + dy, 20.0, 13.8 + dy, 18.4, 13.8 + dy)
      ..close();
    canvas.drawPath(p, _stroke(w));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final stroke = _stroke(1.75);
    final bold = _stroke(2.05);
    final thin = _stroke(1.45);
    final fill = _fill();

    switch (kind) {
      case MicroAlertKind.superTyphoon:
        // 三旋臂锋利强气旋 + 实心风眼
        canvas.drawCircle(const Offset(12, 12), 4.1, bold);
        canvas.drawCircle(const Offset(12, 12), 1.5, fill);
        for (var i = 0; i < 3; i++) {
          canvas.save();
          canvas.translate(12, 12);
          canvas.rotate(i * (2 * math.pi / 3));
          final arm = Path()
            ..moveTo(-1.0, -4.0)
            ..cubicTo(0.8, -8.8, 5.4, -9.8, 8.8, -7.2);
          canvas.drawPath(arm, bold);
          canvas.restore();
        }
        break;

      case MicroAlertKind.typhoon:
        // 经典双旋臂气象台风符号 + 清晰风眼
        canvas.drawCircle(const Offset(12, 12), 4.2, stroke);
        canvas.drawCircle(const Offset(12, 12), 1.35, fill);
        final topArm = Path()
          ..moveTo(9.4, 8.5)
          ..cubicTo(10.6, 3.8, 14.5, 2.7, 18.4, 3.6);
        final bottomArm = Path()
          ..moveTo(14.6, 15.5)
          ..cubicTo(13.4, 20.2, 9.5, 21.3, 5.6, 20.4);
        canvas.drawPath(topArm, stroke);
        canvas.drawPath(bottomArm, stroke);
        break;

      case MicroAlertKind.tornado:
        // 经典漏斗状旋转龙卷风
        canvas.drawLine(const Offset(3.5, 5.0), const Offset(20.5, 5.0), bold);
        canvas.drawLine(
            const Offset(5.2, 8.6), const Offset(18.8, 8.6), stroke);
        canvas.drawLine(
            const Offset(7.2, 12.2), const Offset(16.0, 12.2), stroke);
        canvas.drawLine(
            const Offset(9.0, 15.8), const Offset(14.0, 15.8), stroke);
        final tail = Path()
          ..moveTo(10.4, 19.0)
          ..quadraticBezierTo(12.2, 20.2, 10.6, 21.4);
        canvas.drawPath(tail, stroke);
        break;

      case MicroAlertKind.thunderstorm:
        // 乌云 + 闪电 + 斜雨
        _drawCloud(canvas, 1.7, dy: -0.9);
        final bolt = Path()
          ..moveTo(12.6, 13.8)
          ..lineTo(9.5, 17.4)
          ..lineTo(11.9, 17.4)
          ..lineTo(10.5, 21.2)
          ..lineTo(14.9, 16.2)
          ..lineTo(12.2, 16.2)
          ..close();
        canvas.drawPath(bolt, fill);
        canvas.drawLine(const Offset(6.8, 15.6), const Offset(5.4, 19.2), thin);
        canvas.drawLine(
            const Offset(18.0, 15.6), const Offset(16.6, 19.2), thin);
        break;

      case MicroAlertKind.lightning:
        // 醒目锐利闪电符号
        final bolt = Path()
          ..moveTo(13.8, 2.8)
          ..lineTo(5.8, 13.2)
          ..lineTo(11.6, 13.2)
          ..lineTo(9.8, 21.4)
          ..lineTo(18.4, 10.6)
          ..lineTo(12.4, 10.6)
          ..close();
        canvas.drawPath(bolt, fill);
        break;

      case MicroAlertKind.heavyRain:
        // 厚云 + 密集倾盆暴雨线
        _drawCloud(canvas, 1.7, dy: -0.7);
        for (final x in [6.3, 9.6, 12.9, 16.2, 19.1]) {
          canvas.drawLine(Offset(x, 15.8), Offset(x - 1.9, 20.6), thin);
        }
        break;

      case MicroAlertKind.flood:
        // 双层汹涌洪水波浪 + 上升警戒水滴
        final w1 = Path()
          ..moveTo(2.8, 14.0)
          ..quadraticBezierTo(5.5, 11.2, 8.2, 14.0)
          ..quadraticBezierTo(11.0, 16.8, 13.8, 14.0)
          ..quadraticBezierTo(16.6, 11.2, 19.4, 14.0)
          ..lineTo(21.2, 14.8);
        final w2 = Path()
          ..moveTo(2.8, 18.4)
          ..quadraticBezierTo(5.5, 15.6, 8.2, 18.4)
          ..quadraticBezierTo(11.0, 21.2, 13.8, 18.4)
          ..quadraticBezierTo(16.6, 15.6, 19.4, 18.4)
          ..lineTo(21.2, 19.2);
        canvas.drawPath(w1, stroke);
        canvas.drawPath(w2, stroke);
        final drop = Path()
          ..moveTo(12.0, 3.2)
          ..cubicTo(14.8, 6.8, 15.2, 9.4, 12.0, 9.8)
          ..cubicTo(8.8, 9.4, 9.2, 6.8, 12.0, 3.2)
          ..close();
        canvas.drawPath(drop, stroke);
        break;

      case MicroAlertKind.tsunami:
        // 经典卷曲巨型海啸浪头
        final wave = Path()
          ..moveTo(2.8, 18.2)
          ..cubicTo(6.5, 17.8, 9.2, 14.8, 9.5, 10.2)
          ..cubicTo(9.8, 5.2, 15.2, 3.6, 18.4, 6.4)
          ..cubicTo(15.2, 6.8, 13.8, 9.4, 15.2, 11.8)
          ..cubicTo(16.8, 14.2, 19.4, 14.0, 21.2, 14.2);
        canvas.drawPath(wave, bold);
        canvas.drawLine(
            const Offset(2.8, 20.6), const Offset(21.2, 20.6), thin);
        break;

      case MicroAlertKind.gale:
        // 强风卷尾气流线
        final p1 = Path()
          ..moveTo(2.8, 8.2)
          ..lineTo(15.2, 8.2)
          ..cubicTo(18.0, 8.2, 19.2, 6.4, 18.2, 4.7)
          ..cubicTo(17.4, 3.5, 15.5, 3.7, 14.9, 5.0);
        final p2 = Path()
          ..moveTo(2.5, 12.6)
          ..lineTo(18.8, 12.6)
          ..cubicTo(21.1, 12.6, 21.8, 14.8, 20.4, 16.1)
          ..cubicTo(19.4, 17.0, 17.6, 16.6, 17.2, 15.4);
        final p3 = Path()
          ..moveTo(4.8, 17.0)
          ..lineTo(13.2, 17.0)
          ..cubicTo(14.8, 17.0, 15.5, 18.6, 14.4, 19.8);
        canvas.drawPath(p1, stroke);
        canvas.drawPath(p2, stroke);
        canvas.drawPath(p3, thin);
        break;

      case MicroAlertKind.sandstorm:
        // 狂风波带 + 飞扬沙尘颗粒
        final w1 = Path()
          ..moveTo(2.8, 8.0)
          ..quadraticBezierTo(9.0, 6.2, 15.6, 8.0)
          ..quadraticBezierTo(18.8, 8.8, 18.2, 5.4);
        final w2 = Path()
          ..moveTo(2.8, 12.8)
          ..quadraticBezierTo(10.0, 11.2, 18.6, 12.8)
          ..quadraticBezierTo(21.2, 13.4, 20.5, 15.6);
        canvas.drawPath(w1, thin);
        canvas.drawPath(w2, thin);
        for (final pt in const [
          Offset(5.2, 17.6),
          Offset(9.4, 19.4),
          Offset(13.2, 17.2),
          Offset(16.6, 19.6),
          Offset(20.2, 8.6),
          Offset(7.2, 4.6),
        ]) {
          canvas.drawCircle(pt, 1.15, fill);
        }
        break;

      case MicroAlertKind.heatwave:
        // 高温温度计 + 热浪刻度
        final therm = Path()
          ..moveTo(9.2, 13.8)
          ..lineTo(9.2, 5.4)
          ..arcToPoint(
            const Offset(13.2, 5.4),
            radius: const Radius.circular(2.0),
          )
          ..lineTo(13.2, 13.8)
          ..arcToPoint(
            const Offset(9.2, 13.8),
            radius: const Radius.circular(4.0),
            largeArc: true,
          )
          ..close();
        canvas.drawPath(therm, stroke);
        canvas.drawCircle(const Offset(11.2, 17.2), 1.85, fill);
        canvas.drawLine(
            const Offset(11.2, 7.6), const Offset(11.2, 16.0), stroke);
        canvas.drawLine(const Offset(16.4, 6.2), const Offset(19.0, 6.2), thin);
        canvas.drawLine(const Offset(16.4, 9.6), const Offset(19.8, 9.6), thin);
        canvas.drawLine(
            const Offset(16.4, 13.0), const Offset(18.6, 13.0), thin);
        break;

      case MicroAlertKind.cold:
        // 对称六角晶莹雪花（寒潮/寒冷）
        const c = Offset(12, 12);
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          final tip =
              Offset(c.dx + math.cos(a) * 8.4, c.dy + math.sin(a) * 8.4);
          canvas.drawLine(c, tip, stroke);
          final b = Offset(c.dx + math.cos(a) * 5.2, c.dy + math.sin(a) * 5.2);
          canvas.drawLine(
            b,
            Offset(b.dx + math.cos(a + 0.72) * 2.2,
                b.dy + math.sin(a + 0.72) * 2.2),
            thin,
          );
          canvas.drawLine(
            b,
            Offset(b.dx + math.cos(a - 0.72) * 2.2,
                b.dy + math.sin(a - 0.72) * 2.2),
            thin,
          );
        }
        break;

      case MicroAlertKind.frost:
        // 地表霜晶芒刺
        canvas.drawLine(
            const Offset(3.0, 18.4), const Offset(21.0, 18.4), stroke);
        for (final x in [7.0, 12.0, 17.0]) {
          final topY = x == 12.0 ? 5.2 : 8.6;
          canvas.drawLine(Offset(x, 18.0), Offset(x, topY), thin);
          canvas.drawLine(
              Offset(x - 2.0, topY + 2.6), Offset(x, topY + 4.4), thin);
          canvas.drawLine(
              Offset(x + 2.0, topY + 2.6), Offset(x, topY + 4.4), thin);
        }
        break;

      case MicroAlertKind.hail:
        // 乌云 + 硬朗多边形冰雹粒
        _drawCloud(canvas, 1.7, dy: -0.9);
        for (final pt in const [
          Offset(7.8, 17.6),
          Offset(12.2, 19.6),
          Offset(16.4, 17.4),
        ]) {
          final diamond = Path()
            ..moveTo(pt.dx, pt.dy - 1.9)
            ..lineTo(pt.dx + 1.8, pt.dy)
            ..lineTo(pt.dx, pt.dy + 1.9)
            ..lineTo(pt.dx - 1.8, pt.dy)
            ..close();
          canvas.drawPath(diamond, fill);
        }
        break;

      case MicroAlertKind.blizzard:
        // 厚云 + 暴风雪粒
        _drawCloud(canvas, 1.7, dy: -0.9);
        for (final pt in const [
          Offset(6.8, 17.2),
          Offset(11.4, 16.8),
          Offset(16.0, 17.2),
          Offset(8.8, 20.4),
          Offset(13.8, 20.4),
          Offset(18.0, 19.8),
        ]) {
          canvas.drawCircle(pt, 1.3, fill);
        }
        break;

      case MicroAlertKind.icing:
        // 道路透视线 + 结冰棱晶
        canvas.drawLine(
            const Offset(3.4, 19.8), const Offset(8.6, 5.2), stroke);
        canvas.drawLine(
            const Offset(20.6, 19.8), const Offset(15.4, 5.2), stroke);
        final crystal = Path()
          ..moveTo(12.0, 8.6)
          ..lineTo(15.4, 13.0)
          ..lineTo(12.0, 17.4)
          ..lineTo(8.6, 13.0)
          ..close();
        canvas.drawPath(crystal, stroke);
        canvas.drawLine(
            const Offset(12.0, 8.6), const Offset(12.0, 17.4), thin);
        break;

      case MicroAlertKind.avalanche:
        // 陡峭雪坡 + 滚落雪块
        final slope = Path()
          ..moveTo(3.0, 6.0)
          ..lineTo(20.8, 20.2)
          ..lineTo(3.0, 20.2)
          ..close();
        canvas.drawPath(slope, stroke);
        canvas.drawCircle(const Offset(11.6, 6.2), 1.9, fill);
        canvas.drawCircle(const Offset(16.4, 9.8), 2.3, fill);
        canvas.drawCircle(const Offset(19.6, 14.0), 1.6, fill);
        break;

      case MicroAlertKind.fog:
        // 三层起伏大雾带
        final f1 = Path()
          ..moveTo(3.2, 7.6)
          ..quadraticBezierTo(7.6, 6.0, 12.0, 7.6)
          ..quadraticBezierTo(16.4, 9.2, 20.8, 7.6);
        final f2 = Path()
          ..moveTo(4.2, 12.2)
          ..quadraticBezierTo(8.4, 10.6, 12.6, 12.2)
          ..quadraticBezierTo(16.8, 13.8, 20.0, 12.2);
        final f3 = Path()
          ..moveTo(3.2, 16.8)
          ..quadraticBezierTo(7.6, 15.2, 12.0, 16.8)
          ..quadraticBezierTo(16.4, 18.4, 20.8, 16.8);
        canvas.drawPath(f1, stroke);
        canvas.drawPath(f2, stroke);
        canvas.drawPath(f3, stroke);
        break;

      case MicroAlertKind.haze:
        // 雾霾颗粒层
        canvas.drawLine(const Offset(3.5, 7.6), const Offset(15.5, 7.6), thin);
        canvas.drawLine(
            const Offset(8.5, 12.0), const Offset(20.5, 12.0), thin);
        canvas.drawLine(
            const Offset(3.5, 16.4), const Offset(15.5, 16.4), thin);
        canvas.drawCircle(const Offset(19.2, 7.6), 1.25, fill);
        canvas.drawCircle(const Offset(4.8, 12.0), 1.25, fill);
        canvas.drawCircle(const Offset(19.2, 16.4), 1.25, fill);
        break;

      case MicroAlertKind.drought:
        // 烈日半轮 + 龟裂干土
        canvas.drawCircle(const Offset(12, 9.4), 3.4, stroke);
        for (var i = 0; i < 6; i++) {
          final a = -math.pi + i * (math.pi / 5);
          canvas.drawLine(
            Offset(12 + math.cos(a) * 5.4, 9.4 + math.sin(a) * 5.4),
            Offset(12 + math.cos(a) * 7.2, 9.4 + math.sin(a) * 7.2),
            thin,
          );
        }
        final crack = Path()
          ..moveTo(3.2, 17.6)
          ..lineTo(8.8, 17.6)
          ..lineTo(10.8, 20.8)
          ..lineTo(13.4, 17.6)
          ..lineTo(20.8, 17.6);
        canvas.drawPath(crack, stroke);
        break;

      case MicroAlertKind.wildfire:
        // 跃动双层森林火苗
        final outer = Path()
          ..moveTo(12.2, 3.0)
          ..cubicTo(16.0, 7.2, 19.2, 10.6, 19.0, 14.8)
          ..cubicTo(18.8, 18.6, 15.8, 21.0, 12.0, 21.0)
          ..cubicTo(8.2, 21.0, 5.2, 18.4, 5.2, 14.6)
          ..cubicTo(5.2, 11.2, 7.8, 9.0, 9.2, 7.4)
          ..cubicTo(9.2, 9.4, 10.2, 10.6, 11.2, 10.6)
          ..cubicTo(11.2, 8.0, 11.6, 5.5, 12.2, 3.0)
          ..close();
        canvas.drawPath(outer, stroke);
        final inner = Path()
          ..moveTo(12.0, 13.0)
          ..cubicTo(13.8, 14.8, 14.4, 17.6, 12.0, 18.6)
          ..cubicTo(9.6, 17.6, 10.2, 14.8, 12.0, 13.0)
          ..close();
        canvas.drawPath(inner, fill);
        break;

      case MicroAlertKind.geohazard:
        // 滑坡山体 + 坠落石块
        final mtn = Path()
          ..moveTo(2.8, 19.6)
          ..lineTo(9.2, 6.0)
          ..lineTo(13.6, 14.2)
          ..lineTo(21.2, 19.6)
          ..close();
        canvas.drawPath(mtn, stroke);
        canvas.drawCircle(const Offset(16.8, 7.2), 1.7, fill);
        canvas.drawCircle(const Offset(19.8, 11.2), 1.4, fill);
        canvas.drawCircle(const Offset(15.2, 11.4), 1.1, fill);
        break;

      case MicroAlertKind.earthquake:
        // 尖锐地震波折线
        final eq = Path()
          ..moveTo(2.4, 12.6)
          ..lineTo(6.2, 12.6)
          ..lineTo(8.4, 6.2)
          ..lineTo(11.2, 19.2)
          ..lineTo(14.2, 3.8)
          ..lineTo(16.8, 15.6)
          ..lineTo(18.6, 12.6)
          ..lineTo(21.6, 12.6);
        canvas.drawPath(eq, bold);
        break;

      case MicroAlertKind.generic:
        final tri = Path()
          ..moveTo(12.0, 3.6)
          ..lineTo(20.8, 19.6)
          ..lineTo(3.2, 19.6)
          ..close();
        canvas.drawPath(tri, stroke);
        canvas.drawLine(
            const Offset(12.0, 9.0), const Offset(12.0, 13.8), bold);
        canvas.drawCircle(const Offset(12.0, 16.8), 1.15, fill);
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MicroAlertIconPainter oldDelegate) {
    return oldDelegate.kind != kind || oldDelegate.color != color;
  }
}

/// 方案 A 标签字号（基准 scale = 1）：灾害名称比图标略小一档，
/// 便于在顶部单行内并排展示，八国语言长词由外层等比缩小兜底。
double alertLabelFontSize(double scale) => 10.0 * scale.clamp(0.8, 2.5);

/// 方案 A 标签与图标之间的间距（基准 scale = 1）。
double alertLabelGap(double scale) => 3.2 * scale.clamp(0.8, 2.5);

/// 粗略估算一行预警条在方案 A 下需要的横向空间，供顶部密度计算使用。
/// 八国语言中最长的灾害名按保守字符宽度估算，实际由 FittedBox 兜底。
double alertLabelReserveWidth(Iterable<WeatherAlert> alerts, double scale) {
  final s = scale.clamp(0.8, 2.5);
  final kinds = alerts
      .map((a) => resolveMicroAlertKind(a.headline, description: a.description))
      .toSet();
  if (kinds.isEmpty) return 0;

  double estimateChars(MicroAlertKind kind) {
    final snake = kind.name.replaceAllMapped(
      RegExp('[A-Z]'),
      (m) => '_${m.group(0)!.toLowerCase()}',
    );
    const map = <String, double>{
      'super_typhoon': 11.0,
      'thunderstorm': 12.0,
      'heavy_rain': 10.0,
      'geohazard': 10.0,
      'earthquake': 10.0,
      'typhoon': 7.5,
      'lightning': 9.0,
      'tsunami': 7.0,
      'tornado': 7.0,
      'blizzard': 8.0,
      'sandstorm': 9.0,
      'wildfire': 8.0,
      'heatwave': 8.0,
      'avalanche': 9.0,
      'icing': 10.0,
      'drought': 7.0,
    };
    return map[snake] ?? 6.0;
  }

  // 全部灾害类型都参与宽度估算（已不再折叠为“+N”）。
  final visible = kinds.toList(growable: false);
  var width = 0.0;
  for (var i = 0; i < visible.length; i++) {
    if (i > 0) width += 11 * s;
    width += 16 * s + alertLabelGap(s) + estimateChars(visible[i]) * 5.2 * s;
  }
  return width;
}

/// 与当前天气保持同一水平中线对齐的多预警图标行。
class WeatherAlertIconStrip extends StatelessWidget {
  final List<WeatherAlert> alerts;
  final double scale;
  final bool isDark;
  final bool redNightVision;
  final bool powerSavingMode;
  final VoidCallback? onTap;

  /// 是否在灾害图标旁显示名称。小屏手机横屏且整行确实排满时可关闭，
  /// 仅保留图标与数量角标；宽屏 / 竖屏默认始终显示名称。
  final bool showLabels;

  const WeatherAlertIconStrip({
    super.key,
    required this.alerts,
    required this.scale,
    required this.isDark,
    required this.redNightVision,
    required this.powerSavingMode,
    this.onTap,
    this.showLabels = true,
  });

  /// 同一行铺满全部灾害类型：同类聚合为一个图标 + 数量角标，不再折叠为“+N”。
  @override
  Widget build(BuildContext context) {
    final s = scale.clamp(0.8, 2.5);
    final hasAlerts = alerts.isNotEmpty;
    final dimFactor = powerSavingMode ? 0.72 : 1.0;
    final iconSize = 16.0 * s;
    Offset? tapCenter;
    final animDuration =
        powerSavingMode ? Duration.zero : const Duration(milliseconds: 420);

    // 按灾害类型聚合：多区县 / 同类型多条只显示一个图标，取最高等级配色，
    // 角标标注条数；避免一次预警在顶部铺出一长排重复图标。
    final groups = _groupAlerts(alerts);

    return AnimatedSize(
      duration: animDuration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.centerLeft,
      child: AnimatedOpacity(
        opacity: hasAlerts ? 1.0 : 0.0,
        duration: animDuration,
        curve: Curves.easeOutCubic,
        child: !hasAlerts
            ? const SizedBox.shrink()
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) => tapCenter = details.globalPosition,
                onTap: onTap ??
                    () => showWeatherAlertsDialog(
                          context,
                          alerts: alerts,
                          isDark: isDark,
                          redNightVision: redNightVision,
                          anchorCenter: tapCenter,
                        ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    for (var i = 0; i < groups.length; i++) ...[
                      if (i > 0) SizedBox(width: 11 * s),
                      _CountedAlertBadge(
                        group: groups[i],
                        size: iconSize,
                        scale: s,
                        isDark: isDark,
                        redNightVision: redNightVision,
                        dimFactor: dimFactor,
                        powerSavingMode: powerSavingMode,
                        showLabel: showLabels,
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  /// 按灾害类型分组，组内取最高等级作为代表（颜色 / 动效 / 图标）。
  static List<_AlertGroup> _groupAlerts(List<WeatherAlert> alerts) {
    final byKind = <MicroAlertKind, List<WeatherAlert>>{};
    for (final alert in alerts) {
      final kind = resolveMicroAlertKind(
        alert.headline,
        description: alert.description,
      );
      (byKind[kind] ??= <WeatherAlert>[]).add(alert);
    }
    final groups = byKind.entries.map((entry) {
      WeatherAlert top = entry.value.first;
      for (final alert in entry.value.skip(1)) {
        if (alert.level.index > top.level.index) top = alert;
      }
      return _AlertGroup(top: top, count: entry.value.length);
    }).toList();
    groups.sort(
      (a, b) => b.top.level.index.compareTo(a.top.level.index),
    );
    return groups;
  }
}

class _AlertGroup {
  final WeatherAlert top;
  final int count;

  const _AlertGroup({required this.top, required this.count});
}

/// 聚合后的预警：动效图标 + 灾害名称（方案 A），单条无角标，多条在图标右上角显示条数。
class _CountedAlertBadge extends StatelessWidget {
  final _AlertGroup group;
  final double size;

  /// 顶部天气统一缩放档位（图标大小 = 16 × scale）。
  final double scale;
  final bool isDark;
  final bool redNightVision;
  final double dimFactor;
  final bool powerSavingMode;

  /// 空间不足时隐藏灾害名称，仅保留图标与数量角标。
  final bool showLabel;

  const _CountedAlertBadge({
    required this.group,
    required this.size,
    required this.scale,
    required this.isDark,
    required this.redNightVision,
    required this.dimFactor,
    required this.powerSavingMode,
    this.showLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    final unit = size / 16.0;
    final accent = alertLevelAccent(
      group.top.level,
      isDark: isDark,
      redNightVision: redNightVision,
    ).withValues(alpha: dimFactor);
    final kind = resolveMicroAlertKind(
      group.top.headline,
      description: group.top.description,
    );
    final strings = AppStrings.of(context);
    // 名称跟随预警等级配色；八国语言短名，长标题仍可通过点击查看详情。
    final label = strings.t(alertKindNameKey(kind));

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            _AlertGlyphBadge(
              alert: group.top,
              size: size,
              isDark: isDark,
              redNightVision: redNightVision,
              dimFactor: dimFactor,
              powerSavingMode: powerSavingMode,
            ),
            if (group.count > 1)
              Positioned(
                right: -5.5 * unit,
                top: -4.5 * unit,
                child: Container(
                  constraints: BoxConstraints(
                    minWidth: 10.2 * unit,
                    minHeight: 10.2 * unit,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: 2.6 * unit,
                    vertical: 0.9 * unit,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xE60B0E14)
                          : Colors.white,
                      width: 1.05 * unit,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: accent.withValues(alpha: isDark ? 0.50 : 0.35),
                        blurRadius: 4.5 * unit,
                        offset: Offset(0, 1.0 * unit),
                      ),
                    ],
                  ),
                  child: Text(
                    '${group.count}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 6.8 * unit,
                      height: 1.0,
                      fontWeight: FontWeight.w900,
                      color: accent.computeLuminance() > 0.45
                          ? const Color(0xFF111827)
                          : Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
        // 文字保持稳定不闪烁；图标本身的辉光 / 双涟漪动效不受影响。
        if (showLabel) ...[
          SizedBox(width: alertLabelGap(scale)),
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontSize: alertLabelFontSize(scale),
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: accent,
              shadows: isDark
                  ? const <Shadow>[
                      Shadow(
                        color: Color(0x99000000),
                        blurRadius: 2.4,
                        offset: Offset(0, 0.8),
                      ),
                    ]
                  : null,
            ),
          ),
        ],
      ],
    );
  }
}

class _AlertGlyphBadge extends StatelessWidget {
  final WeatherAlert alert;
  final double size;
  final bool isDark;
  final bool redNightVision;
  final double dimFactor;
  final bool powerSavingMode;

  const _AlertGlyphBadge({
    required this.alert,
    required this.size,
    required this.isDark,
    required this.redNightVision,
    required this.dimFactor,
    required this.powerSavingMode,
  });

  @override
  Widget build(BuildContext context) {
    final kind = resolveMicroAlertKind(
      alert.headline,
      description: alert.description,
    );
    final accent = alertLevelAccent(
      alert.level,
      isDark: isDark,
      redNightVision: redNightVision,
    ).withValues(alpha: dimFactor);

    return Tooltip(
      message: alert.headline,
      child: AnimatedBuilder(
        animation: WeatherMotion.instance,
        builder: (context, _) {
          final motion = WeatherMotion.instance;
          // 共享总线已汇总动效开关 / 省电 / 前后台；这里再对省电做一次兜底。
          // 停用时图标完全常亮静止，不保留辉光与涟漪。
          if (!motion.alertActive || powerSavingMode) {
            return MicroAlertIcon(
              kind: kind,
              size: size,
              color: accent,
              level: alert.level,
            );
          }
          final fx = alertComboMotion(
            level: alert.level,
            clock: motion.alertClock,
          );
          return _ComboAlertLayers(
            kind: kind,
            size: size,
            color: accent,
            level: alert.level,
            fx: fx,
          );
        },
      ),
    );
  }
}

/// E 方案的视觉层：底部扩散涟漪 + 同色辉光副本 + 清晰图标本体。
/// 所有层都不做旋转 / 位移 / 缩放，仅改变透明度、模糊与圆环半径。
class _ComboAlertLayers extends StatelessWidget {
  final MicroAlertKind kind;
  final double size;
  final Color color;
  final AlertLevel? level;
  final AlertComboMotion fx;

  const _ComboAlertLayers({
    required this.kind,
    required this.size,
    required this.color,
    required this.level,
    required this.fx,
  });

  @override
  Widget build(BuildContext context) {
    final icon = MicroAlertIcon(
      kind: kind,
      size: size,
      color: color,
      level: level,
    );

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // 两圈错峰扩散涟漪（允许略微超出图标盒，外层角标 Stack 不裁剪）。
          for (final ripple in fx.ripples)
            if (ripple.envelope > 0.001)
              CustomPaint(
                size: Size(size, size),
                painter: _AlertRipplePainter(
                  color: color,
                  diameterFactor: ripple.diameterFactor,
                  envelope: ripple.envelope,
                  strokeWidth: size * 0.05,
                ),
              ),
          // 辉光：同色模糊副本，强度随呼吸变化。
          Opacity(
            opacity: fx.glowAlpha.clamp(0.0, 1.0),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: size * fx.glowSigmaFactor,
                sigmaY: size * fx.glowSigmaFactor,
              ),
              child: icon,
            ),
          ),
          // 清晰本体。
          Opacity(
            opacity: fx.bodyOpacity.clamp(0.0, 1.0),
            child: MicroAlertIcon(
              kind: kind,
              size: size,
              color: color,
              level: level,
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertRipplePainter extends CustomPainter {
  final Color color;

  /// 圆环直径相对绘制边长的倍数。
  final double diameterFactor;

  /// 0..约 0.5 的透明度包络（已含峰值系数，未乘颜色自身 alpha）。
  final double envelope;
  final double strokeWidth;

  const _AlertRipplePainter({
    required this.color,
    required this.diameterFactor,
    required this.envelope,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (envelope <= 0.001) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * diameterFactor / 2;
    final alpha = (color.a * envelope).clamp(0.0, 1.0);
    if (alpha <= 0.001 || radius <= 0) return;

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: alpha);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _AlertRipplePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.diameterFactor != diameterFactor ||
        oldDelegate.envelope != envelope ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// 点击预警图标后展示的简洁详情弹窗。
Future<void> showWeatherAlertsDialog(
  BuildContext context, {
  required List<WeatherAlert> alerts,
  required bool isDark,
  required bool redNightVision,
  Offset? anchorCenter,
}) {
  final strings = AppStrings.of(context);
  final bg = isDark
      ? const Color(0xFF141821).withValues(alpha: 0.66)
      : const Color(0xFFF8FAFC).withValues(alpha: 0.74);
  final borderCol = isDark
      ? Colors.white.withValues(alpha: 0.18)
      : Colors.black.withValues(alpha: 0.10);
  final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
  final subFg = fg.withValues(alpha: 0.74);

  return showAnchorDialog<void>(
    context: context,
    anchorCenter: anchorCenter,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 420),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: borderCol, width: 1.0),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.t('al_detail_title'),
                  style: TextStyle(
                    color: fg,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < alerts.length; i++) ...[
                          if (i > 0) const SizedBox(height: 12),
                          Builder(
                            builder: (_) {
                              final a = alerts[i];
                              final kind = resolveMicroAlertKind(
                                a.headline,
                                description: a.description,
                              );
                              final accent = alertLevelAccent(
                                a.level,
                                isDark: isDark,
                                redNightVision: redNightVision,
                              );
                              final levelText = strings
                                  .t('al_level_${alertLevelKey(a.level)}');
                              final isZh = strings.code == 'zh' ||
                                  strings.code == 'zh_hant';
                              final localizedKind =
                                  strings.t(alertKindNameKey(kind));
                              final titleText =
                                  isZh ? a.headline : localizedKind;
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: MicroAlertIcon(
                                      kind: kind,
                                      size: 30,
                                      color: accent,
                                      level: a.level,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: accent.withValues(
                                                    alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                                border: Border.all(
                                                  color: accent.withValues(
                                                      alpha: 0.45),
                                                  width: 0.7,
                                                ),
                                              ),
                                              child: Text(
                                                levelText,
                                                style: TextStyle(
                                                  color: accent,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (a.effectiveText.isNotEmpty) ...[
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  a.effectiveText,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: subFg,
                                                    fontSize: 10.5,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          titleText,
                                          style: TextStyle(
                                            color: fg,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            height: 1.3,
                                          ),
                                        ),
                                        // 外文界面下官方标题含发布单位 / 区域等中文细节，
                                        // 以小字保留原文，避免丢失来源信息。
                                        if (!isZh &&
                                            a.headline.trim().isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            a.headline,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: subFg,
                                              fontSize: 10.5,
                                              height: 1.3,
                                            ),
                                          ),
                                        ],
                                        if (a.description.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            a.description,
                                            style: TextStyle(
                                              color: subFg,
                                              fontSize: 12,
                                              height: 1.35,
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 8),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              Icons.verified_outlined,
                                              size: 12,
                                              color: subFg.withValues(
                                                alpha: 0.8,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                strings.t(
                                                  's_about_disclaimer',
                                                ),
                                                style: TextStyle(
                                                  color: subFg.withValues(
                                                    alpha: 0.85,
                                                  ),
                                                  fontSize: 10.5,
                                                  height: 1.35,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(strings.t('pk_close')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
