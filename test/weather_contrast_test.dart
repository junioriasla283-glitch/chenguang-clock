import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/weather_contrast.dart';
import 'package:oled_landscape_clock/widgets/weather_video_pool.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WeatherContrast 亮度判定', () {
    test('高于阈值视为亮背景（用深色字），低于阈值视为暗背景', () {
      final WeatherContrast c = WeatherContrast.forLuma(
        <String, double>{'bright': 0.72, 'dim': 0.20, 'edge': 0.50},
      );
      expect(c.isLightLuma(0.72), isTrue);
      expect(c.isLightLuma(0.20), isFalse);
      expect(c.isLightLuma(0.50), isTrue, reason: '恰好等于阈值算亮背景');
      expect(c.isLightClip('bright'), isTrue);
      expect(c.isLightClip('dim'), isFalse);
    });

    test('未知片段按暗背景处理（白字 + 深投影，最保守）', () {
      final WeatherContrast c = WeatherContrast.forLuma(<String, double>{});
      expect(c.isLightClip(null), isFalse);
      expect(c.isLightClip('not_in_table'), isFalse);
      expect(c.lumaFor('not_in_table'), isNull);
    });

    test('setClip 只在明暗模式翻转时通知监听者', () {
      final WeatherContrast c = WeatherContrast.forLuma(<String, double>{
        'bright': 0.80,
        'dim_1': 0.10,
        'dim_2': 0.12,
      });
      int notifications = 0;
      c.addListener(() => notifications++);

      c.setClip('dim_1');
      expect(notifications, 0, reason: '默认就是暗背景，无需通知');
      expect(c.clipId, 'dim_1');

      c.setClip('dim_2');
      expect(notifications, 0, reason: '同为暗背景，不应重建界面');

      c.setClip('bright');
      expect(notifications, 1, reason: '切到亮背景应通知一次');
      expect(c.lightBackground, isTrue);

      c.setClip('bright');
      expect(notifications, 1, reason: '同一片段重复设置不重复通知');

      c.setClip('dim_1');
      expect(notifications, 2, reason: '切回暗背景应通知一次');
      expect(c.lightBackground, isFalse);
    });

    test('JSON 解析：读取 clips/center 与自定义阈值', () {
      final WeatherContrast c = WeatherContrast.forLuma(<String, double>{});
      c.loadFromJsonString('''
{
  "version": 1,
  "lightThreshold": 0.6,
  "clips": {
    "a": {"center": 0.70, "top": 0.8, "bottom": 0.6, "all": 0.7},
    "b": {"center": 0.40}
  }
}
''');
      expect(c.lumaFor('a'), 0.70);
      expect(c.lumaFor('b'), 0.40);
      // 阈值被清单覆盖为 0.6，因此 0.40 不算亮背景、0.70 算。
      expect(c.isLightLuma(0.70), isTrue);
      expect(c.isLightLuma(0.40), isFalse);
      expect(c.isLightLuma(0.55), isFalse, reason: '自定义阈值 0.6 下 0.55 仍属暗背景');
    });

    test('非法 JSON 不抛异常，退回暗背景', () {
      final WeatherContrast c = WeatherContrast.forLuma(<String, double>{});
      expect(() => c.loadFromJsonString('not-json'), returnsNormally);
      expect(c.isLightClip('a'), isFalse);
    });
  });

  group('内置亮度表覆盖素材池', () {
    test('contrast.json 覆盖素材池全部片段，且每类至少 1 段', () async {
      final String raw =
          await rootBundle.loadString('assets/weather/contrast.json');
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      final Map<String, dynamic> clips =
          json['clips'] as Map<String, dynamic>;

      expect(WeatherVideoPool.allIds.difference(clips.keys.toSet()), isEmpty,
          reason: '素材池中有片段缺少亮度数据');
      for (final dynamic v in clips.values) {
        final double c =
            (((v as Map<String, dynamic>)['center']) as num).toDouble();
        expect(c, inInclusiveRange(0.0, 1.0));
      }

      // 每类天气都应至少有一段可播（亮度表与素材池一一对应）。
      for (final dynamic kind in WeatherVideoPool.pools.keys) {
        final List<String> ids = WeatherVideoPool.idsFor(kind as dynamic);
        expect(
          ids.where(clips.containsKey).length,
          greaterThanOrEqualTo(1),
          reason: '$kind 缺少亮度数据',
        );
      }
    });

    test('真实亮度表里亮/暗两类片段都存在，说明自适应确实会切换', () async {
      final String raw =
          await rootBundle.loadString('assets/weather/contrast.json');
      final WeatherContrast c = WeatherContrast.forLuma(<String, double>{});
      c.loadFromJsonString(raw);
      final Map<String, dynamic> clips =
          (jsonDecode(raw) as Map<String, dynamic>)['clips']
              as Map<String, dynamic>;
      final List<bool> modes = <bool>[
        for (final String id in clips.keys) c.isLightClip(id),
      ];
      expect(modes.contains(true), isTrue, reason: '是否存在亮背景片段');
      expect(modes.contains(false), isTrue, reason: '是否存在暗背景片段');
    });
  });
}
