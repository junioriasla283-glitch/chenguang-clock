import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/widgets/hud_density.dart';

void main() {
  group('resolveHudDensity', () {
    test('宽度充足时锁定与设置都显示', () {
      final d = resolveHudDensity(
        availableWidth: 900,
        scale: 1.0,
        weatherVisible: true,
        alertVisible: true,
      );
      expect(d, HudDensity.full);
      expect(d.showLock, isTrue);
    });

    test('空间紧张时退化为仅设置', () {
      // s=1 时底座约 337，再加锁定按钮约 373。
      final mid = resolveHudDensity(
        availableWidth: 300,
        scale: 1.0,
        weatherVisible: true,
        alertVisible: true,
      );
      expect(mid, HudDensity.settingsOnly);
      expect(mid.showLock, isFalse);
    });

    test('关闭快捷总开关时只保留设置', () {
      final d = resolveHudDensity(
        availableWidth: 2000,
        scale: 1.0,
        weatherVisible: true,
        alertVisible: false,
        extrasEnabled: false,
      );
      expect(d, HudDensity.settingsOnly);
    });

    test('缩放越大，需要的宽度越多，同宽下不会多出按钮', () {
      HudDensity at(double scale) => resolveHudDensity(
            availableWidth: 520,
            scale: scale,
            weatherVisible: true,
            alertVisible: true,
          );
      final small = at(0.8);
      final large = at(2.5);
      // 大缩放档位的宽松度严格不低于小缩放。
      expect(
        large.showLock ? 1 : 0,
        lessThanOrEqualTo(small.showLock ? 1 : 0),
      );
    });

    test('无天气无预警时底座只剩设置，较窄宽度也能保留锁定', () {
      final d = resolveHudDensity(
        availableWidth: 120,
        scale: 1.0,
        weatherVisible: false,
        alertVisible: false,
      );
      // gap 与天气/预警宽度均为 0，底座仅一个按钮（约 36），
      // 再加锁定按钮约 72；120 足够 full。
      expect(d, HudDensity.full);
    });
  });
}
