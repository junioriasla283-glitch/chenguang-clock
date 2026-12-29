import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/china_city_codes.dart';

void main() {
  group('ChinaCityResolver', () {
    test('按城市名（带不带“市”）解析到深圳 adcode', () {
      expect(ChinaCityResolver.byName('深圳')?.adcode, '440300');
      expect(ChinaCityResolver.byName('深圳市')?.adcode, '440300');
    });

    test('按坐标就近解析到深圳，而不是广州或外地市', () {
      final c = ChinaCityResolver.nearest(22.5431, 114.0579);
      expect(c?.adcode, '440300');
      expect(c?.shortName, '深圳');
    });

    test('名称优先于坐标；名称未命中时再就近', () {
      final byName = ChinaCityResolver.resolve(
        city: '揭阳市',
        lat: 22.54,
        lon: 114.06,
      );
      expect(byName?.adcode, '445200');

      final byCoord = ChinaCityResolver.resolve(lat: 22.54, lon: 114.06);
      expect(byCoord?.adcode, '440300');
    });

    test('无效坐标与境外坐标不会强行匹配', () {
      expect(ChinaCityResolver.resolve(lat: 0, lon: 0), isNull);
      expect(ChinaCityResolver.resolve(lat: 51.5, lon: -0.12), isNull);
    });

    test('直辖市使用省级 adcode', () {
      expect(ChinaCityResolver.byName('北京')?.adcode, '110000');
      expect(ChinaCityResolver.nearest(39.90, 116.40)?.adcode, '110000');
    });
  });
}
