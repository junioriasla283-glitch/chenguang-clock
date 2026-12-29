import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oled_landscape_clock/screens/clock_screen.dart';

/// 主页顶部天气块：竖屏预警在天气正下方，横屏同一行。
void main() {
  group('homeWeatherStacksAlertsBelow', () {
    test('竖屏返回 true（预警排在天气下方）', () {
      expect(homeWeatherStacksAlertsBelow(const Size(1264, 2780)), isTrue);
      expect(homeWeatherStacksAlertsBelow(const Size(390, 844)), isTrue);
    });

    test('横屏返回 false（预警与天气同一行）', () {
      expect(homeWeatherStacksAlertsBelow(const Size(2780, 1264)), isFalse);
      expect(homeWeatherStacksAlertsBelow(const Size(844, 390)), isFalse);
    });
  });
}
