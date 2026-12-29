import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/alert_service.dart';
import 'package:oled_landscape_clock/widgets/micro_alert_icon.dart';
import 'package:oled_landscape_clock/widgets/weather_motion.dart';

void main() {
  // alertClock 以 4.2s 为一个基准周期；把“秒相位”换算回 clock。
  double clockAt(double phase, double periodSec) =>
      phase * periodSec * 1000 / WeatherMotion.basePeriodMs;

  group('E 方案：轻辉光 + 双涟漪', () {
    test('等级越高，呼吸与涟漪周期越短（红色最快、白色最缓）', () {
      final whiteB = alertBreathPeriodSec(AlertLevel.white);
      final redB = alertBreathPeriodSec(AlertLevel.red);
      final whiteR = alertRipplePeriodSec(AlertLevel.white);
      final redR = alertRipplePeriodSec(AlertLevel.red);

      expect(redB < whiteB, isTrue);
      expect(redR < whiteR, isTrue);
      expect(redB, closeTo(1.7, 1e-9));
      expect(whiteB, closeTo(3.4, 1e-9));
      expect(redR, closeTo(2.1, 1e-9));
      expect(whiteR, closeTo(4.0, 1e-9));
      expect(whiteR > whiteB, isTrue);
      expect(redR > redB, isTrue);
    });

    test('本体轻微呼吸，辉光加强，且始终存在两圈涟漪', () {
      for (final level in AlertLevel.values) {
        final period = alertBreathPeriodSec(level);
        var minBody = 1.0;
        var maxBody = 0.0;
        for (var i = 0; i <= 100; i++) {
          final fx = alertComboMotion(
            level: level,
            clock: clockAt(i / 100, period),
          );
          minBody = math.min(minBody, fx.bodyOpacity);
          maxBody = math.max(maxBody, fx.bodyOpacity);

          expect(fx.bodyOpacity, inInclusiveRange(0.84 - 1e-9, 1.0 + 1e-9));
          // v120 加强后的辉光区间。
          expect(fx.glowAlpha, inInclusiveRange(0.34 - 1e-9, 0.74 + 1e-9));
          expect(
              fx.glowSigmaFactor, inInclusiveRange(0.07 - 1e-9, 0.21 + 1e-9));

          expect(fx.ripples.length, 2);
          for (final r in fx.ripples) {
            expect(r.envelope, inInclusiveRange(0.0, 0.45 + 1e-9));
            expect(
                r.diameterFactor, inInclusiveRange(0.34 - 1e-9, 1.26 + 1e-9));
          }
        }
        expect(minBody, closeTo(0.84, 0.01));
        expect(maxBody, closeTo(1.0, 0.01));
      }
    });

    test('呼吸峰值与谷值出现在正弦对应相位', () {
      final period = alertBreathPeriodSec(AlertLevel.red);

      final peak = alertComboMotion(
        level: AlertLevel.red,
        clock: clockAt(0.25, period),
      );
      expect(peak.bodyOpacity, closeTo(1.0, 1e-9));
      expect(peak.glowAlpha, closeTo(0.74, 1e-9));

      final valley = alertComboMotion(
        level: AlertLevel.red,
        clock: clockAt(0.75, period),
      );
      expect(valley.bodyOpacity, closeTo(0.84, 1e-9));
      expect(valley.glowAlpha, closeTo(0.34, 1e-9));
    });

    test('每圈涟漪首尾透明、中点最强；两圈错开半个周期', () {
      final period = alertRipplePeriodSec(AlertLevel.orange);

      final atStart = alertComboMotion(
        level: AlertLevel.orange,
        clock: clockAt(0.0, period),
      );
      final atMid = alertComboMotion(
        level: AlertLevel.orange,
        clock: clockAt(0.5, period),
      );

      // 第一圈：起点透明、中点最强。
      expect(atStart.ripples[0].envelope, closeTo(0.0, 1e-9));
      expect(atMid.ripples[0].envelope, closeTo(0.45, 1e-9));
      expect(atMid.ripples[0].diameterFactor, closeTo(1.03, 1e-9));

      // 第二圈相对第一圈偏移 0.5：第一圈最强时它恰好在起点（透明），
      // 第一圈在起点时它在中点（最强）。
      expect(atMid.ripples[1].envelope, closeTo(0.0, 1e-9));
      expect(atStart.ripples[1].envelope, closeTo(0.45, 1e-9));

      // 临近回绕仍透明，循环无跳变。
      final atEnd = alertComboMotion(
        level: AlertLevel.orange,
        clock: clockAt(0.999, period),
      );
      expect(atEnd.ripples[0].envelope, closeTo(0.0, 0.02));
    });

    test('同一时刻高等级相位推进更快', () {
      const clock = 0.3; // 0.3 个基准周期 ≈ 1.26s
      final redPhase =
          alertLoopPhase(clock, alertRipplePeriodSec(AlertLevel.red));
      final whitePhase =
          alertLoopPhase(clock, alertRipplePeriodSec(AlertLevel.white));
      expect(redPhase > whitePhase, isTrue);

      final red = alertComboMotion(level: AlertLevel.red, clock: clock);
      final white = alertComboMotion(level: AlertLevel.white, clock: clock);
      expect(red.ripples[0].diameterFactor > 0, isTrue);
      expect(white.ripples[0].diameterFactor > 0, isTrue);
    });
  });
}
