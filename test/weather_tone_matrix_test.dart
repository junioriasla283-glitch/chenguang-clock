import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/widgets/weather_video_background.dart';

void main() {
  group('WeatherVideoBackground.saturationMatrix', () {
    test('饱和度为 1（彩色）时必须是单位矩阵', () {
      final m = WeatherVideoBackground.saturationMatrix(1.0);

      expect(m[0], closeTo(1.0, 1e-9));
      expect(m[1], closeTo(0.0, 1e-9));
      expect(m[2], closeTo(0.0, 1e-9));
      expect(m[5], closeTo(0.0, 1e-9));
      expect(m[6], closeTo(1.0, 1e-9));
      expect(m[7], closeTo(0.0, 1e-9));
      expect(m[10], closeTo(0.0, 1e-9));
      expect(m[11], closeTo(0.0, 1e-9));
      expect(m[12], closeTo(1.0, 1e-9));
      // alpha 行保持不变。
      expect(m[15], 0.0);
      expect(m[16], 0.0);
      expect(m[17], 0.0);
      expect(m[18], 1.0);
      expect(m[19], 0.0);
    });

    test('饱和度为 0（灰色）时三行均为 Rec.709 亮度系数', () {
      final m = WeatherVideoBackground.saturationMatrix(0.0);
      const lr = 0.2126;
      const lg = 0.7152;
      const lb = 0.0722;

      for (var row = 0; row < 3; row++) {
        final base = row * 5;
        expect(m[base], closeTo(lr, 1e-9));
        expect(m[base + 1], closeTo(lg, 1e-9));
        expect(m[base + 2], closeTo(lb, 1e-9));
        expect(m[base + 3], 0.0);
        expect(m[base + 4], 0.0);
      }
    });
  });
}
