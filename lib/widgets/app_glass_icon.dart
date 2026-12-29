import 'dart:math' as math;
import 'package:flutter/material.dart';

/// 全局统一 V2-A「活力高饱和纯色实心矢量」图标语义枚举。
///
/// 覆盖时钟快捷栏与设置页全部核心功能，严格保证图标与功能一一对应。
enum AppGlassIconKind {
  lockClosed,
  lockOpen,
  wallpaper,
  voiceAnnounce,
  settings,
  ntpSync,
  customTime,
  display,
  fontStyle,
  brightness,
  rainbow,
  nightMode,
  redNightVision,
  starfield,
  chime,
  tickSound,
  alarm,
  weather,
  weatherAlert,
  location,
  powerSaving,
  burnIn,
  rotate,
  gesture,
  language,
  info,
  reset,
  countdown,
  yearProgress,
  battery,
  clockFormat,
  quickBar,
  calendarDate,
}

/// V2-A「活力高饱和纯色实心矢量」统一图标组件。
///
/// 特点：粗圆润几何剪影 + 负空间镂空 + 纯扁平鲜明主题色（零发光、零渐变、零阴影），
/// 在 OLED 纯黑屏和远距离床头场景下辨识度极高。
class AppGlassIcon extends StatelessWidget {
  final AppGlassIconKind kind;
  final double size;
  final Color? accentColor;
  final bool isDark;
  final bool redNightVision;
  final bool withBadge;

  const AppGlassIcon({
    super.key,
    required this.kind,
    this.size = 24,
    this.accentColor,
    this.isDark = true,
    this.redNightVision = false,
    this.withBadge = false,
  });

  /// V2-A 每个功能严格对应的活力高饱和纯色表。
  static Color defaultAccent(AppGlassIconKind kind) {
    switch (kind) {
      case AppGlassIconKind.lockClosed:
      case AppGlassIconKind.lockOpen:
        return const Color(0xFF38BDF8); // 天蓝锁屏
      case AppGlassIconKind.wallpaper:
        return const Color(0xFFFBBF24); // 琥珀金壁纸
      case AppGlassIconKind.voiceAnnounce:
      case AppGlassIconKind.calendarDate:
        return const Color(0xFFA78BFA); // 紫罗兰播报/日期
      case AppGlassIconKind.settings:
        return const Color(0xFF2DD4BF); // 薄荷青设置
      case AppGlassIconKind.ntpSync:
        return const Color(0xFF22D3EE); // 青蓝对时
      case AppGlassIconKind.customTime:
      case AppGlassIconKind.clockFormat:
        return const Color(0xFF60A5FA); // 晴空蓝时间
      case AppGlassIconKind.display:
      case AppGlassIconKind.brightness:
      case AppGlassIconKind.fontStyle:
        return const Color(0xFFF59E0B); // 暖琥珀显示
      case AppGlassIconKind.rainbow:
        return const Color(0xFFF472B6); // 亮粉流光
      case AppGlassIconKind.nightMode:
      case AppGlassIconKind.starfield:
        return const Color(0xFF818CF8); // 靛蓝星空夜览
      case AppGlassIconKind.redNightVision:
        return const Color(0xFFEF4444); // 护眼红光
      case AppGlassIconKind.chime:
      case AppGlassIconKind.alarm:
        return const Color(0xFFFB923C); // 橙色报时/闹钟
      case AppGlassIconKind.tickSound:
        return const Color(0xFFC084FC); // 亮紫音效
      case AppGlassIconKind.weather:
        return const Color(0xFF38BDF8); // 天蓝天气
      case AppGlassIconKind.weatherAlert:
        return const Color(0xFFF97316); // 珊瑚橙红预警
      case AppGlassIconKind.location:
        return const Color(0xFF34D399); // 翠绿定位
      case AppGlassIconKind.powerSaving:
      case AppGlassIconKind.battery:
        return const Color(0xFF4ADE80); // 薄荷绿省电/电池
      case AppGlassIconKind.burnIn:
      case AppGlassIconKind.rotate:
      case AppGlassIconKind.quickBar:
        return const Color(0xFF14B8A6); // 青绿防烧屏/旋转
      case AppGlassIconKind.gesture:
        return const Color(0xFF3B82F6); // 亮蓝手势
      case AppGlassIconKind.language:
        return const Color(0xFF60A5FA); // 钢蓝语言
      case AppGlassIconKind.info:
        return const Color(0xFF38BDF8); // 蔚蓝关于
      case AppGlassIconKind.reset:
        return const Color(0xFFFB7185); // 玫红重置
      case AppGlassIconKind.countdown:
      case AppGlassIconKind.yearProgress:
        return const Color(0xFFA855F7); // 紫色倒计时/进度
    }
  }

  @override
  Widget build(BuildContext context) {
    final solidColor = redNightVision
        ? const Color(0xFFD32F2F)
        : (accentColor ?? defaultAccent(kind));
    // 镂空负空间颜色：在徽章上与徽章背景协调，在纯图标上为 OLED 黑/白反色。
    final cutoutColor = withBadge
        ? (isDark ? const Color(0xFF14161C) : Colors.white)
        : (isDark ? Colors.black : Colors.white);

    final painter = CustomPaint(
      size: Size.square(withBadge ? size * 0.60 : size),
      painter: _SolidVectorIconPainter(
        kind: kind,
        solidColor: solidColor,
        cutoutColor: cutoutColor,
      ),
    );

    if (!withBadge) {
      return SizedBox.square(
        dimension: size,
        child: Center(child: painter),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: solidColor.withValues(alpha: isDark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Center(child: painter),
    );
  }
}

class _SolidVectorIconPainter extends CustomPainter {
  final AppGlassIconKind kind;
  final Color solidColor;
  final Color cutoutColor;

  const _SolidVectorIconPainter({
    required this.kind,
    required this.solidColor,
    required this.cutoutColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    final solid = Paint()
      ..color = solidColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final solidStroke = Paint()
      ..color = solidColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, w * 0.11)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final cut = Paint()
      ..color = cutoutColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final cutStroke = Paint()
      ..color = cutoutColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.3, w * 0.085)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    switch (kind) {
      case AppGlassIconKind.lockClosed:
      case AppGlassIconKind.lockOpen:
        final shackle = Path();
        if (kind == AppGlassIconKind.lockClosed) {
          shackle.moveTo(w * 0.30, h * 0.45);
          shackle.lineTo(w * 0.30, h * 0.29);
          shackle.arcToPoint(
            Offset(w * 0.70, h * 0.29),
            radius: Radius.circular(w * 0.20),
          );
          shackle.lineTo(w * 0.70, h * 0.45);
        } else {
          shackle.moveTo(w * 0.30, h * 0.45);
          shackle.lineTo(w * 0.30, h * 0.27);
          shackle.arcToPoint(
            Offset(w * 0.70, h * 0.27),
            radius: Radius.circular(w * 0.20),
          );
          shackle.lineTo(w * 0.70, h * 0.35);
        }
        canvas.drawPath(shackle, solidStroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.14, h * 0.42, w * 0.72, h * 0.48),
            Radius.circular(w * 0.14),
          ),
          solid,
        );
        // 负空间钥匙孔
        canvas.drawCircle(Offset(cx, h * 0.62), w * 0.075, cut);
        canvas.drawLine(Offset(cx, h * 0.65), Offset(cx, h * 0.78), cutStroke);
        break;

      case AppGlassIconKind.wallpaper:
        final frame = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.08, h * 0.16, w * 0.84, h * 0.68),
          Radius.circular(w * 0.14),
        );
        canvas.drawRRect(frame, solid);
        // 负空间画框内部
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.18, h * 0.26, w * 0.64, h * 0.48),
            Radius.circular(w * 0.06),
          ),
          cut,
        );
        // 实心山峰与太阳
        canvas.drawCircle(Offset(w * 0.34, h * 0.40), w * 0.075, solid);
        final peak = Path()
          ..moveTo(w * 0.18, h * 0.74)
          ..lineTo(w * 0.42, h * 0.48)
          ..lineTo(w * 0.56, h * 0.62)
          ..lineTo(w * 0.68, h * 0.50)
          ..lineTo(w * 0.82, h * 0.74)
          ..close();
        canvas.drawPath(peak, solid);
        break;

      case AppGlassIconKind.voiceAnnounce:
        final speaker = Path()
          ..moveTo(w * 0.10, h * 0.36)
          ..lineTo(w * 0.29, h * 0.36)
          ..lineTo(w * 0.54, h * 0.17)
          ..lineTo(w * 0.54, h * 0.83)
          ..lineTo(w * 0.29, h * 0.64)
          ..lineTo(w * 0.10, h * 0.64)
          ..close();
        canvas.drawPath(speaker, solid);
        final wavePaint = Paint()
          ..color = solidColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.7, w * 0.095)
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true;
        canvas.drawArc(
          Rect.fromCenter(center: Offset(w * 0.52, cy), width: w * 0.30, height: h * 0.36),
          -0.85,
          1.7,
          false,
          wavePaint,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(w * 0.52, cy), width: w * 0.56, height: h * 0.66),
          -0.85,
          1.7,
          false,
          wavePaint,
        );
        break;

      case AppGlassIconKind.settings:
        final outerR = w * 0.45;
        final innerR = w * 0.32;
        final gear = Path();
        const teeth = 8;
        for (int i = 0; i < teeth * 2; i++) {
          final r = i.isEven ? outerR : innerR;
          final a = (i * math.pi / teeth) - math.pi / 2;
          final p = Offset(cx + r * math.cos(a), cy + r * math.sin(a));
          if (i == 0) {
            gear.moveTo(p.dx, p.dy);
          } else {
            gear.lineTo(p.dx, p.dy);
          }
        }
        gear.close();
        canvas.drawPath(gear, solid);
        canvas.drawCircle(Offset(cx, cy), w * 0.16, cut);
        break;

      case AppGlassIconKind.ntpSync:
        canvas.drawCircle(Offset(cx, cy), w * 0.40, solid);
        canvas.drawCircle(Offset(cx, cy), w * 0.28, cut);
        // 经纬网与指针
        final thin = Paint()
          ..color = solidColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, w * 0.065)
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy), width: w * 0.30, height: h * 0.58),
          thin,
        );
        canvas.drawLine(Offset(w * 0.22, cy), Offset(w * 0.78, cy), thin);
        canvas.drawLine(Offset(cx, h * 0.32), Offset(cx, cy), thin);
        canvas.drawLine(Offset(cx, cy), Offset(w * 0.64, h * 0.58), thin);
        break;

      case AppGlassIconKind.customTime:
      case AppGlassIconKind.clockFormat:
        canvas.drawCircle(Offset(cx, cy), w * 0.41, solid);
        canvas.drawLine(Offset(cx, h * 0.25), Offset(cx, cy), cutStroke);
        canvas.drawLine(Offset(cx, cy), Offset(w * 0.68, h * 0.60), cutStroke);
        break;

      case AppGlassIconKind.display:
      case AppGlassIconKind.brightness:
        canvas.drawCircle(Offset(cx, cy), w * 0.22, solid);
        final rayPaint = Paint()
          ..color = solidColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.6, w * 0.095)
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true;
        for (int i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(
            Offset(cx + w * 0.32 * math.cos(a), cy + h * 0.32 * math.sin(a)),
            Offset(cx + w * 0.44 * math.cos(a), cy + h * 0.44 * math.sin(a)),
            rayPaint,
          );
        }
        break;

      case AppGlassIconKind.fontStyle:
        final p = Path()
          ..moveTo(w * 0.20, h * 0.82)
          ..lineTo(cx, h * 0.16)
          ..lineTo(w * 0.80, h * 0.82);
        canvas.drawPath(p, solidStroke);
        canvas.drawLine(Offset(w * 0.32, h * 0.58), Offset(w * 0.68, h * 0.58), solidStroke);
        break;

      case AppGlassIconKind.rainbow:
        final arcP = Paint()
          ..color = solidColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.7, w * 0.095)
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true;
        for (int i = 0; i < 3; i++) {
          final inset = w * (0.10 + i * 0.14);
          canvas.drawArc(
            Rect.fromLTRB(inset, h * 0.20 + i * h * 0.14, w - inset, h * 1.10),
            math.pi,
            math.pi,
            false,
            arcP,
          );
        }
        break;

      case AppGlassIconKind.nightMode:
      case AppGlassIconKind.starfield:
        final moon = Path()
          ..moveTo(w * 0.56, h * 0.14)
          ..arcToPoint(
            Offset(w * 0.80, h * 0.66),
            radius: Radius.circular(w * 0.34),
            clockwise: false,
          )
          ..arcToPoint(
            Offset(w * 0.56, h * 0.14),
            radius: Radius.circular(w * 0.40),
            clockwise: true,
          )
          ..close();
        canvas.drawPath(moon, solid);
        canvas.drawCircle(Offset(w * 0.72, h * 0.24), w * 0.065, solid);
        canvas.drawCircle(Offset(w * 0.83, h * 0.40), w * 0.045, solid);
        break;

      case AppGlassIconKind.redNightVision:
        final eye = Path()
          ..moveTo(w * 0.08, cy)
          ..quadraticBezierTo(cx, h * 0.12, w * 0.92, cy)
          ..quadraticBezierTo(cx, h * 0.88, w * 0.08, cy)
          ..close();
        canvas.drawPath(eye, solid);
        canvas.drawCircle(Offset(cx, cy), w * 0.17, cut);
        canvas.drawCircle(Offset(cx, cy), w * 0.085, solid);
        break;

      case AppGlassIconKind.chime:
      case AppGlassIconKind.alarm:
        final bell = Path()
          ..moveTo(w * 0.20, h * 0.68)
          ..quadraticBezierTo(w * 0.22, h * 0.22, cx, h * 0.18)
          ..quadraticBezierTo(w * 0.78, h * 0.22, w * 0.80, h * 0.68)
          ..lineTo(w * 0.88, h * 0.75)
          ..lineTo(w * 0.12, h * 0.75)
          ..close();
        canvas.drawPath(bell, solid);
        canvas.drawCircle(Offset(cx, h * 0.84), w * 0.09, solid);
        break;

      case AppGlassIconKind.tickSound:
        for (int i = 0; i < 4; i++) {
          final x = w * (0.18 + i * 0.21);
          final len = [0.28, 0.64, 0.44, 0.74][i];
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(x, cy), width: w * 0.12, height: h * len),
              Radius.circular(w * 0.06),
            ),
            solid,
          );
        }
        break;

      case AppGlassIconKind.weather:
        final cloud = Path()
          ..moveTo(w * 0.26, h * 0.74)
          ..lineTo(w * 0.76, h * 0.74)
          ..arcToPoint(
            Offset(w * 0.72, h * 0.40),
            radius: Radius.circular(w * 0.17),
            clockwise: false,
          )
          ..arcToPoint(
            Offset(w * 0.32, h * 0.36),
            radius: Radius.circular(w * 0.23),
            clockwise: false,
          )
          ..arcToPoint(
            Offset(w * 0.26, h * 0.74),
            radius: Radius.circular(w * 0.19),
            clockwise: false,
          )
          ..close();
        canvas.drawPath(cloud, solid);
        break;

      case AppGlassIconKind.weatherAlert:
        // 云朵 + 负空间感叹号三角
        final cloud = Path()
          ..moveTo(w * 0.22, h * 0.76)
          ..lineTo(w * 0.78, h * 0.76)
          ..arcToPoint(
            Offset(w * 0.74, h * 0.40),
            radius: Radius.circular(w * 0.18),
            clockwise: false,
          )
          ..arcToPoint(
            Offset(w * 0.30, h * 0.36),
            radius: Radius.circular(w * 0.24),
            clockwise: false,
          )
          ..arcToPoint(
            Offset(w * 0.22, h * 0.76),
            radius: Radius.circular(w * 0.20),
            clockwise: false,
          )
          ..close();
        canvas.drawPath(cloud, solid);
        canvas.drawLine(Offset(cx, h * 0.40), Offset(cx, h * 0.56), cutStroke);
        canvas.drawCircle(Offset(cx, h * 0.67), w * 0.048, cut);
        break;

      case AppGlassIconKind.location:
        final pin = Path()
          ..moveTo(cx, h * 0.90)
          ..quadraticBezierTo(w * 0.16, h * 0.56, w * 0.16, h * 0.36)
          ..arcToPoint(
            Offset(w * 0.84, h * 0.36),
            radius: Radius.circular(w * 0.34),
          )
          ..quadraticBezierTo(w * 0.84, h * 0.56, cx, h * 0.90)
          ..close();
        canvas.drawPath(pin, solid);
        canvas.drawCircle(Offset(cx, h * 0.36), w * 0.14, cut);
        break;

      case AppGlassIconKind.powerSaving:
      case AppGlassIconKind.battery:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.08, h * 0.25, w * 0.72, h * 0.50),
            Radius.circular(w * 0.11),
          ),
          solid,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.17, h * 0.34, w * 0.54, h * 0.32),
            Radius.circular(w * 0.06),
          ),
          cut,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.83, h * 0.40, w * 0.09, h * 0.20),
            Radius.circular(w * 0.04),
          ),
          solid,
        );
        if (kind == AppGlassIconKind.powerSaving) {
          final leaf = Path()
            ..moveTo(w * 0.30, h * 0.58)
            ..quadraticBezierTo(w * 0.34, h * 0.36, w * 0.60, h * 0.40)
            ..quadraticBezierTo(w * 0.54, h * 0.62, w * 0.30, h * 0.58)
            ..close();
          canvas.drawPath(leaf, solid);
        } else {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.23, h * 0.40, w * 0.34, h * 0.20),
              Radius.circular(w * 0.04),
            ),
            solid,
          );
        }
        break;

      case AppGlassIconKind.burnIn:
        final shield = Path()
          ..moveTo(cx, h * 0.12)
          ..lineTo(w * 0.84, h * 0.26)
          ..quadraticBezierTo(w * 0.82, h * 0.68, cx, h * 0.90)
          ..quadraticBezierTo(w * 0.18, h * 0.68, w * 0.16, h * 0.26)
          ..close();
        canvas.drawPath(shield, solid);
        final check = Path()
          ..moveTo(w * 0.34, h * 0.50)
          ..lineTo(w * 0.45, h * 0.61)
          ..lineTo(w * 0.67, h * 0.38);
        canvas.drawPath(check, cutStroke);
        break;

      case AppGlassIconKind.rotate:
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx, cy), width: w * 0.66, height: h * 0.66),
          -2.4,
          4.8,
          false,
          solidStroke,
        );
        final arrow = Path()
          ..moveTo(w * 0.68, h * 0.16)
          ..lineTo(w * 0.84, h * 0.30)
          ..lineTo(w * 0.64, h * 0.34)
          ..close();
        canvas.drawPath(arrow, solid);
        break;

      case AppGlassIconKind.gesture:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.28, h * 0.34, w * 0.44, h * 0.50),
            Radius.circular(w * 0.18),
          ),
          solid,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx, h * 0.32), width: w * 0.54, height: h * 0.32),
          math.pi * 1.12,
          math.pi * 0.76,
          false,
          solidStroke,
        );
        break;

      case AppGlassIconKind.language:
        canvas.drawCircle(Offset(cx, cy), w * 0.40, solid);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, cy), width: w * 0.34, height: h * 0.74),
          cutStroke,
        );
        canvas.drawLine(Offset(w * 0.14, cy), Offset(w * 0.86, cy), cutStroke);
        break;

      case AppGlassIconKind.info:
        canvas.drawCircle(Offset(cx, cy), w * 0.42, solid);
        canvas.drawCircle(Offset(cx, h * 0.30), w * 0.065, cut);
        canvas.drawLine(Offset(cx, h * 0.45), Offset(cx, h * 0.72), cutStroke);
        break;

      case AppGlassIconKind.reset:
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx, cy), width: w * 0.64, height: h * 0.64),
          0.6,
          5.0,
          false,
          solidStroke,
        );
        final a2 = Path()
          ..moveTo(w * 0.22, h * 0.18)
          ..lineTo(w * 0.16, h * 0.42)
          ..lineTo(w * 0.40, h * 0.38)
          ..close();
        canvas.drawPath(a2, solid);
        break;

      case AppGlassIconKind.countdown:
      case AppGlassIconKind.calendarDate:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.14, h * 0.22, w * 0.72, h * 0.64),
            Radius.circular(w * 0.12),
          ),
          solid,
        );
        canvas.drawLine(Offset(w * 0.18, h * 0.42), Offset(w * 0.82, h * 0.42), cutStroke);
        canvas.drawLine(Offset(w * 0.32, h * 0.13), Offset(w * 0.32, h * 0.28), solidStroke);
        canvas.drawLine(Offset(w * 0.68, h * 0.13), Offset(w * 0.68, h * 0.28), solidStroke);
        break;

      case AppGlassIconKind.yearProgress:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.10, h * 0.36, w * 0.80, h * 0.28),
            Radius.circular(w * 0.14),
          ),
          solid,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.48, h * 0.42, w * 0.34, h * 0.16),
            Radius.circular(w * 0.08),
          ),
          cut,
        );
        break;

      case AppGlassIconKind.quickBar:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.08, h * 0.32, w * 0.84, h * 0.36),
            Radius.circular(w * 0.18),
          ),
          solid,
        );
        canvas.drawCircle(Offset(w * 0.30, cy), w * 0.075, cut);
        canvas.drawCircle(Offset(cx, cy), w * 0.075, cut);
        canvas.drawCircle(Offset(w * 0.70, cy), w * 0.075, cut);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _SolidVectorIconPainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.solidColor != solidColor ||
        oldDelegate.cutoutColor != cutoutColor;
  }
}
