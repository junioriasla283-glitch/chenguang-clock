import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/widgets/micro_weather_icon.dart';
import 'package:oled_landscape_clock/widgets/weather_video_background.dart';
import 'package:oled_landscape_clock/widgets/weather_video_pool.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('内置天气清单 manifest.json', () {
    test('片段 ID 均属于素材池，且文件字段合法', () async {
      final String raw =
          await rootBundle.loadString('assets/weather/manifest.json');
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      final List<dynamic> clips = json['clips'] as List<dynamic>;
      final Set<String> manifestIds = <String>{
        for (final dynamic c in clips)
          (c as Map<String, dynamic>)['id'] as String,
      };
      // 清单 ID 必须能在本地素材池目录中找到对应定义（云端可按需扩充）。
      expect(WeatherVideoPool.allIds.containsAll(manifestIds), isTrue,
          reason: 'manifest 中存在素材池未定义的 ID：$manifestIds');
      for (final dynamic c in clips) {
        final Map<String, dynamic> m = c as Map<String, dynamic>;
        final String file = m['file'] as String;
        final bool poolPath = file.startsWith('pool/');
        final bool flatKey = !file.contains('/') && file.endsWith('.mp4');
        final bool absoluteUrl =
            file.startsWith('http://') || file.startsWith('https://');
        expect(poolPath || flatKey || absoluteUrl, isTrue,
            reason: 'file 应为 pool/ 路径、根目录 mp4 键或 http(s) 绝对地址：$file');
        expect((m['size'] as num?)?.toInt() ?? 0, greaterThan(64 * 1024));
      }
    });

    test('清单不再声明随包内置视频（全部走云端下载）', () async {
      final String raw =
          await rootBundle.loadString('assets/weather/manifest.json');
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      expect(json['delivery'], isNot('bundled'));
      final List<dynamic> clips = json['clips'] as List<dynamic>;
      for (final dynamic c in clips) {
        final Map<String, dynamic> m = c as Map<String, dynamic>;
        expect(m.containsKey('asset'), isFalse,
            reason: '云端化后清单不应再带 asset 内置字段：${m['id']}');
      }
    });

    test('manifest 天气分组覆盖 13 类枚举的 snake_case 键', () async {
      final String raw =
          await rootBundle.loadString('assets/weather/manifest.json');
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      final Set<String> weatherKeys = <String>{
        for (final dynamic c in json['clips'] as List<dynamic>)
          (c as Map<String, dynamic>)['weather'] as String,
      };
      for (final MicroWeatherKind k in MicroWeatherKind.values) {
        expect(weatherKeys, contains(WeatherVideoPool.weatherKey(k)),
            reason: '$k 在 manifest 中没有对应分组');
      }
    });
  });

  group('weatherVideoShouldPlay', () {
    test('只有在前台且未开启省电动效开关时才允许播放', () {
      expect(
        weatherVideoShouldPlay(animated: true, appForeground: true),
        isTrue,
      );
      expect(
        weatherVideoShouldPlay(animated: false, appForeground: true),
        isFalse,
      );
      expect(
        weatherVideoShouldPlay(animated: true, appForeground: false),
        isFalse,
      );
      expect(
        weatherVideoShouldPlay(animated: false, appForeground: false),
        isFalse,
      );
    });
  });
}
