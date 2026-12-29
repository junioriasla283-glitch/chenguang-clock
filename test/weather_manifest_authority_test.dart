import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/weather_media_repository.dart';
import 'package:oled_landscape_clock/widgets/micro_weather_icon.dart';
import 'package:oled_landscape_clock/widgets/weather_video_pool.dart';

/// v2.8：天气视频以「云端清单为准」，内置硬编码池只作兜底。
/// 这里验证：清单里新增（甚至不在硬编码池里的）片段会被当成可播片段。
WeatherMediaManifest _manifest({
  required List<Map<String, dynamic>> clips,
  int version = 4,
}) {
  final String raw = jsonEncode(<String, dynamic>{
    'manifestVersion': version,
    'baseUrl': 'https://cdn.test/',
    'delivery': 'remote',
    'clips': clips,
  });
  return WeatherMediaManifest.parse(raw)..index();
}

Map<String, dynamic> _clip(
  String id,
  String weather, {
  int size = 1024 * 1024,
}) =>
    <String, dynamic>{
      'id': id,
      'weather': weather,
      'file': '$id.mp4',
      'size': size,
      'sha256': '',
      'duration': 7.5,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('weather_ids_test');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('云端新增片段（不在硬编码池里）也会被清单接受，下载后才可播', () async {
    final WeatherMediaManifest m = _manifest(
      clips: <Map<String, dynamic>>[
        _clip('sun_1', 'sun', size: 1024),
        _clip('sun_2', 'sun', size: 1024),
        _clip('sun_9', 'sun', size: 1024), // 云端新加的一段，硬编码池里也没有
      ],
      version: 4,
    );
    final WeatherMediaRepository repo = WeatherMediaRepository(cacheDir: dir);
    await repo.initForTest(dir, m);

    expect(repo.manifestVersion, 4);
    expect(WeatherVideoPool.allIds.contains('sun_9'), isFalse,
        reason: '前置条件：sun_9 属于云端新增，硬编码池里没有');
    expect(repo.idsFor(MicroWeatherKind.sunny), <String>[
      'sun_1',
      'sun_2',
      'sun_9',
    ]);
    // 全部云端化：还没下载时没有可播片段。
    expect(repo.readyIdsFor(MicroWeatherKind.sunny), isEmpty);

    // sun_9 下载完成（字节数与清单一致）后自动进入可播池。
    await File('${dir.path}/sun_9.mp4')
        .writeAsBytes(List<int>.filled(1024, 1));
    final WeatherMediaRepository repo2 = WeatherMediaRepository(cacheDir: dir);
    await repo2.initForTest(dir, m);
    expect(repo2.readyIdsFor(MicroWeatherKind.sunny), <String>['sun_9']);
  });

  test('下载就绪的片段按清单顺序进入轮换池，未下载的不进', () async {
    final WeatherMediaManifest m = _manifest(
      clips: <Map<String, dynamic>>[
        _clip('sun_1', 'sun', size: 1024),
        _clip('sun_9', 'sun', size: 1024),
      ],
      version: 4,
    );

    // 还没下载：没有可播片段。
    final WeatherMediaRepository repo0 = WeatherMediaRepository(cacheDir: dir);
    await repo0.initForTest(dir, m);
    expect(repo0.readyIdsFor(MicroWeatherKind.sunny), isEmpty);

    // 只有 sun_9 下载就绪：可播池里只有它。
    await File('${dir.path}/sun_9.mp4')
        .writeAsBytes(List<int>.filled(1024, 1));
    final WeatherMediaRepository repo1 = WeatherMediaRepository(cacheDir: dir);
    await repo1.initForTest(dir, m);
    expect(repo1.readyIdsFor(MicroWeatherKind.sunny), <String>['sun_9']);

    // sun_1 也就绪后，按清单顺序 sun_1 排在前面。
    await File('${dir.path}/sun_1.mp4')
        .writeAsBytes(List<int>.filled(1024, 1));
    final WeatherMediaRepository repo2 = WeatherMediaRepository(cacheDir: dir);
    await repo2.initForTest(dir, m);
    expect(repo2.readyIdsFor(MicroWeatherKind.sunny), <String>[
      'sun_1',
      'sun_9',
    ]);
  });

  test('清单里没有某类天气时，退回内置硬编码池', () async {
    final WeatherMediaManifest m = _manifest(
      clips: <Map<String, dynamic>>[
        _clip('sun_1', 'sun'),
      ],
    );
    final WeatherMediaRepository repo = WeatherMediaRepository(cacheDir: dir);
    await repo.initForTest(dir, m);

    expect(
      repo.idsFor(MicroWeatherKind.fog),
      WeatherVideoPool.idsFor(MicroWeatherKind.fog),
    );
  });

  test('清单顺序就是轮播顺序', () async {
    final WeatherMediaManifest m = _manifest(
      clips: <Map<String, dynamic>>[
        _clip('overcast_2', 'overcast'),
        _clip('overcast_1', 'overcast'),
      ],
    );
    final WeatherMediaRepository repo = WeatherMediaRepository(cacheDir: dir);
    await repo.initForTest(dir, m);

    expect(repo.idsFor(MicroWeatherKind.overcast), <String>[
      'overcast_2',
      'overcast_1',
    ]);
  });
}
