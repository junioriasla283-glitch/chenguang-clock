import 'dart:math' as math;
import 'package:flutter/material.dart';

/// 模拟指针表盘（fontStyle == 4）。
///
/// 外观：盘面压暗约 30% 的“暗玻璃”底（壁纸仍透得出来）+ 1–12 常规字重数字 +
/// 完整一圈 60 格刻度，主题色时针/分针，主题强调色秒针带短尾与淡辉光。
///
/// 颜色与流光同步：
/// - 数字、刻度、时针/分针、中心外圈跟随 [primaryColor]；
/// - 开启流光时 [activeShaderBuilder] 返回的渐变 shader 套到上述元素上，
///   与数字时钟的流光表现一致；
/// - 秒针固定走 [secondHandColor]（工具强调色解析结果）。
///
/// 可读性：所有元素都带一层很淡的暗描边/投影，亮白云朵掠过时也不会糊掉。
class AnalogClockDisplay extends StatelessWidget {
  final DateTime now;
  final Color primaryColor;
  final Color secondHandColor;
  final bool showSeconds;
  final double size;

  /// 盘面暗玻璃底的压暗强度：0 表示完全透明，0.3 为默认（方案 B）。
  final double dialScrimAlpha;

  /// 流光着色回调：返回 null 表示关闭流光，元素使用 [primaryColor] 实色。
  final Shader? Function(Rect bounds)? activeShaderBuilder;

  const AnalogClockDisplay({
    super.key,
    required this.now,
    required this.primaryColor,
    required this.secondHandColor,
    required this.showSeconds,
    required this.size,
    this.dialScrimAlpha = 0.30,
    this.activeShaderBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _AnalogDialPainter(
            now: now,
            primaryColor: primaryColor,
            secondHandColor: secondHandColor,
            showSeconds: showSeconds,
            dialScrimAlpha: dialScrimAlpha,
            activeShaderBuilder: activeShaderBuilder,
          ),
        ),
      ),
    );
  }
}

class _AnalogDialPainter extends CustomPainter {
  final DateTime now;
  final Color primaryColor;
  final Color secondHandColor;
  final bool showSeconds;
  final double dialScrimAlpha;
  final Shader? Function(Rect bounds)? activeShaderBuilder;

  /// 元素暗描边色（黑 55%），用来在亮背景上兜住对比度。
  static const Color _haloColor = Color(0x8C000000);
  static const Color _haloStrong = Color(0xB3000000);

  /// 分钟小刻度固定色（不跟主题/流光，避免 60 格一起变色过花）。
  static const Color _minuteTickColor = Color(0xB5C7C8CC);

  const _AnalogDialPainter({
    required this.now,
    required this.primaryColor,
    required this.secondHandColor,
    required this.showSeconds,
    required this.dialScrimAlpha,
    required this.activeShaderBuilder,
  });

  Offset _point(Offset center, double radius, double angle) => Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    final dialRect = Offset.zero & size;
    final Shader? shader = activeShaderBuilder?.call(dialRect);

    // —— 盘面暗玻璃底：只压暗三成，壁纸/云还在动，但元素有了托底 ——
    if (dialScrimAlpha > 0) {
      canvas.drawCircle(
        center,
        r,
        Paint()..color = Colors.black.withValues(alpha: dialScrimAlpha),
      );
      // 极细内圈，把盘面边界收住（白 20%）
      canvas.drawCircle(
        center,
        r - r * 0.004,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.006
          ..color = Colors.white.withValues(alpha: 0.20),
      );
    }

    // —— 刻度：完整 60 格（1 分 1 格），每 5 格加粗，3/6/9/12 最长 ——
    // 线宽都带 dp 下限：表盘在手机上只有 100dp 出头，纯按比例算会细到看不见。
    final double minuteW = math.max(0.75, r * 0.010);
    final double fiveW = math.max(1.5, r * 0.014);
    final double quarterW = math.max(2.1, r * 0.020);

    final minuteHalo = Paint()
      ..color = _haloColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = minuteW + math.max(0.75, r * 0.008)
      ..strokeCap = StrokeCap.round;
    final minuteTick = Paint()
      ..color = _minuteTickColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = minuteW
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 60; i++) {
      final double a = (i * 6 - 90) * math.pi / 180;
      final bool isFiveMinute = i % 5 == 0;
      if (!isFiveMinute) {
        final inner = _point(center, r * 0.935, a);
        final outer = _point(center, r * 0.966, a);
        canvas.drawLine(inner, outer, minuteHalo);
        canvas.drawLine(inner, outer, minuteTick);
      }
    }

    final fiveMinTick = Paint()
      ..color = primaryColor
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = fiveW
      ..strokeCap = StrokeCap.round;
    final quarterTick = Paint()
      ..color = primaryColor
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = quarterW
      ..strokeCap = StrokeCap.round;
    final fiveMinHalo = Paint()
      ..color = _haloColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = fiveW + math.max(1.0, r * 0.010)
      ..strokeCap = StrokeCap.round;
    final quarterHalo = Paint()
      ..color = _haloColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = quarterW + math.max(1.2, r * 0.012)
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 12; i++) {
      final double a = (i * 30 - 90) * math.pi / 180;
      final bool isQuarter = i % 3 == 0;
      final inner = _point(center, isQuarter ? r * 0.86 : r * 0.895, a);
      final outer = _point(center, r * 0.97, a);
      canvas.drawLine(inner, outer, isQuarter ? quarterHalo : fiveMinHalo);
      canvas.drawLine(inner, outer, isQuarter ? quarterTick : fiveMinTick);
    }

    // —— 数字 1–12 ——
    final numeralRadius = r * 0.75;
    final numeralSize = r * 0.185;
    for (int i = 1; i <= 12; i++) {
      final double a = (i * 30 - 90) * math.pi / 180;
      final Offset pos = _point(center, numeralRadius, a);
      _drawNumeral(canvas, '$i', pos, numeralSize, r, primaryColor, shader);
    }

    final hourAngle =
        ((now.hour % 12 + now.minute / 60.0) * 30 - 90) * math.pi / 180;
    final minuteAngle =
        ((now.minute + now.second / 60.0) * 6 - 90) * math.pi / 180;
    final secondAngle = (now.second * 6 - 90) * math.pi / 180;

    // —— 时针 / 分针：靠近中心一段细脖子，关节处补圆消台阶 ——
    _drawHand(
      canvas,
      center,
      r,
      hourAngle,
      r * 0.50,
      r * 0.052,
      primaryColor,
      shader,
    );
    _drawHand(
      canvas,
      center,
      r,
      minuteAngle,
      r * 0.70,
      r * 0.036,
      primaryColor,
      shader,
    );

    // —— 秒针：短尾 + 淡辉光（外面再罩一圈暗描边）——
    if (showSeconds) {
      final dir = Offset(math.cos(secondAngle), math.sin(secondAngle));
      final tail = center - dir * r * 0.16;
      final tip = center + dir * r * 0.80;
      // 线宽带 dp 下限，小表盘上也不会细成一根头发丝。
      final double secCoreW = math.max(1.2, r * 0.014);
      canvas.drawLine(
        tail,
        tip,
        Paint()
          ..color = _haloStrong
          ..strokeWidth = secCoreW + math.max(1.2, r * 0.012)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        tail,
        tip,
        Paint()
          ..color = secondHandColor.withValues(alpha: 0.22)
          ..strokeWidth = secCoreW + math.max(2.0, r * 0.016)
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        tail,
        tip,
        Paint()
          ..color = secondHandColor
          ..strokeWidth = secCoreW
          ..strokeCap = StrokeCap.round,
      );
    }

    // —— 中心轴：外圈跟随主题色，内点为秒针色 ——
    canvas.drawCircle(center, r * 0.052, Paint()..color = _haloColor);
    canvas.drawCircle(
      center,
      r * 0.042,
      Paint()
        ..color = primaryColor
        ..shader = shader,
    );
    canvas.drawCircle(center, r * 0.027, Paint()..color = secondHandColor);
  }

  /// 数字：先画一层带模糊的暗影（充当描边），再画本体（实色或流光）。
  void _drawNumeral(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize,
    double r,
    Color color,
    Shader? shader,
  ) {
    TextPainter layout(TextStyle style) => TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
        )..layout();

    final TextPainter outline = layout(
      TextStyle(
        color: _haloStrong,
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        shadows: <Shadow>[
          Shadow(color: const Color(0x99000000), blurRadius: r * 0.045),
        ],
      ),
    );
    outline.paint(canvas, center - Offset(outline.width / 2, outline.height / 2));

    final TextStyle bodyStyle = shader != null
        ? TextStyle(
            foreground: Paint()..shader = shader,
            fontSize: fontSize,
            fontWeight: FontWeight.w400,
          )
        : TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: FontWeight.w400,
          );
    final TextPainter body = layout(bodyStyle);
    body.paint(canvas, center - Offset(body.width / 2, body.height / 2));
  }

  void _drawHand(
    Canvas canvas,
    Offset center,
    double r,
    double angle,
    double length,
    double bladeWidth,
    Color color,
    Shader? shader,
  ) {
    final dir = Offset(math.cos(angle), math.sin(angle));
    final neckStart = center + dir * r * 0.10;
    final tip = center + dir * length;

    final haloPaint = Paint()
      ..color = _haloColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = bladeWidth + r * 0.016
      ..strokeCap = StrokeCap.round;
    final neckPaint = Paint()
      ..color = color
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = bladeWidth * 0.45
      ..strokeCap = StrokeCap.round;
    final bladePaint = Paint()
      ..color = color
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = bladeWidth
      ..strokeCap = StrokeCap.round;

    // 暗描边整根先铺一遍，再画本体
    canvas.drawLine(center, tip, haloPaint);
    canvas.drawCircle(neckStart, bladeWidth / 2 + r * 0.008, Paint()..color = _haloColor);

    canvas.drawLine(center, neckStart, neckPaint);
    canvas.drawLine(neckStart - dir * bladeWidth * 0.2, tip, bladePaint);
    // 关节处补圆，盖住细脖子到宽叶片的台阶。
    canvas.drawCircle(neckStart, bladeWidth / 2, bladePaint);
  }

  @override
  bool shouldRepaint(covariant _AnalogDialPainter old) {
    return old.now != now ||
        old.primaryColor != primaryColor ||
        old.secondHandColor != secondHandColor ||
        old.showSeconds != showSeconds ||
        old.dialScrimAlpha != dialScrimAlpha ||
        (old.activeShaderBuilder != null) != (activeShaderBuilder != null);
  }
}
