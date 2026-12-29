import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/weather_media_repository.dart';
import 'package:oled_landscape_clock/widgets/micro_weather_icon.dart';
import 'package:oled_landscape_clock/widgets/weather_video_pool.dart';

void main() {
  group('WeatherVideoPool 元数据', () {
    test('13 类天气每类 2–3 个片段 ID，且不重复', () {
      expect(WeatherVideoPool.pools.length, MicroWeatherKind.values.length);
      for (final MicroWeatherKind kind in MicroWeatherKind.values) {
        final List<String> ids = WeatherVideoPool.idsFor(kind);
        expect(ids.length, inInclusiveRange(2, 5), reason: '$kind');
        expect(ids.toSet().length, ids.length, reason: '$kind 重复 ID');
      }
      expect(WeatherVideoPool.totalClips, inInclusiveRange(26, 42));
    });

    test('枚举名正确转成 manifest 天气键（晴沿用 sun 前缀）', () {
      expect(WeatherVideoPool.weatherKey(MicroWeatherKind.sunny), 'sun');
      expect(
        WeatherVideoPool.weatherKey(MicroWeatherKind.partlyCloudyNight),
        'partly_cloudy_night',
      );
      expect(
        WeatherVideoPool.weatherKey(MicroWeatherKind.clearNight),
        'clear_night',
      );
    });
  });

  group('WeatherClipSequencer 播放顺序', () {
    test('一轮内每段都播到且不重复', () {
      final WeatherClipSequencer seq = WeatherClipSequencer(random: Random(7));
      const MicroWeatherKind kind = MicroWeatherKind.partlyCloudy;
      final List<String> pool = WeatherVideoPool.idsFor(kind);
      final List<String> played = <String>[seq.enter(kind)];
      for (int i = 1; i < pool.length; i++) {
        played.add(seq.advance(kind));
      }
      expect(played.toSet(), pool.toSet());
    });

    test('连续两次抽取不重复（含重排交界）', () {
      final WeatherClipSequencer seq = WeatherClipSequencer(random: Random(3));
      for (final MicroWeatherKind kind in MicroWeatherKind.values) {
        String prev = seq.enter(kind);
        for (int i = 0; i < 20; i++) {
          final String next = seq.advance(kind);
          expect(next, isNot(prev), reason: '$kind 连续重复');
          prev = next;
        }
      }
    });

    test('天气变化立即换池', () {
      final WeatherClipSequencer seq = WeatherClipSequencer(random: Random(11));
      seq.enter(MicroWeatherKind.sunny);
      final String switched = seq.enter(MicroWeatherKind.snow);
      expect(
          WeatherVideoPool.idsFor(MicroWeatherKind.snow), contains(switched));
    });

    test('只在“已下载可用”集合内抽取，集合为空时抛状态错误', () {
      final WeatherClipSequencer seq = WeatherClipSequencer(
        poolOf: (MicroWeatherKind k) => const <String>[],
      );
      expect(() => seq.enter(MicroWeatherKind.fog), throwsStateError);
    });

    test('下载中新片段加入后，下一轮可被取到', () {
      final List<String> ready = <String>['a'];
      final WeatherClipSequencer seq = WeatherClipSequencer(
        random: Random(1),
        poolOf: (_) => ready,
      );
      expect(seq.enter(MicroWeatherKind.fog), 'a');
      ready.addAll(<String>['b', 'c']);
      // 重新进入该天气，按新集合洗完一整轮，三段都应出现。
      final Set<String> seen = <String>{seq.enter(MicroWeatherKind.fog)};
      for (int i = 1; i < 3; i++) {
        seen.add(seq.advance(MicroWeatherKind.fog));
      }
      expect(seen, containsAll(<String>['a', 'b', 'c']));
    });
  });

  group('WeatherMediaRepository 下载缓存', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('weather_cache_test');
    });

    tearDown(() async {
      if (dir.existsSync()) await dir.delete(recursive: true);
    });

    WeatherMediaManifest buildManifest({String base = 'https://cdn.test/'}) {
      return WeatherMediaManifest.parse('''
{
  "manifestVersion": 1,
  "baseUrl": "$base",
  "clips": [
    {"id":"sun_1","weather":"sun","file":"pool/sun_1.mp4","size":1024,"sha256":"","duration":7.5},
    {"id":"sun_2","weather":"sun","file":"pool/sun_2.mp4","size":2048,"sha256":"","duration":7.5},
    {"id":"fog_1","weather":"fog","file":"pool/fog_1.mp4","size":512,"sha256":"","duration":7.5}
  ]
}
''');
    }

    Future<void> waitReady(WeatherMediaRepository repo, int count) async {
      for (int i = 0; i < 100; i++) {
        if (repo.readyIdsFor(MicroWeatherKind.sunny).length == count) return;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      fail('下载未在预期时间完成：${repo.readyIdsFor(MicroWeatherKind.sunny)}');
    }

    test('进入天气后下载该类全部片段并落盘，其他天气不下载', () async {
      final List<String> requested = <String>[];
      final WeatherMediaRepository repo = WeatherMediaRepository(
        cacheDir: dir,
        downloader: (String url, File target) async {
          requested.add(url);
          final int size = url.contains('sun_1') ? 1024 : 2048;
          await target.writeAsBytes(List<int>.filled(size, 7));
        },
      );
      await repo.initForTest(dir, buildManifest());
      expect(repo.readyIdsFor(MicroWeatherKind.sunny), isEmpty);

      await repo.ensureKind(MicroWeatherKind.sunny);
      await waitReady(repo, 2);

      final List<String> ids = repo.readyIdsFor(MicroWeatherKind.sunny);
      expect(ids, containsAll(<String>['sun_1', 'sun_2']));
      expect(File('${dir.path}/sun_1.mp4').existsSync(), isTrue);
      expect(requested.any((String u) => u.contains('fog_1')), isFalse);
    });

    test('文件大小与 manifest 不符时不视为就绪并清理临时文件', () async {
      final WeatherMediaRepository repo = WeatherMediaRepository(
        cacheDir: dir,
        downloader: (String url, File target) async {
          await target.writeAsBytes(List<int>.filled(10, 1));
        },
      );
      await repo.initForTest(dir, buildManifest());
      await repo.ensureKind(MicroWeatherKind.fog);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(repo.readyIdsFor(MicroWeatherKind.fog), isEmpty);
      expect(File('${dir.path}/fog_1.mp4').existsSync(), isFalse);
    });

    test('启动扫描时大小正确的旧缓存直接就绪，损坏缓存被删除', () async {
      await File('${dir.path}/sun_1.mp4')
          .writeAsBytes(List<int>.filled(1024, 1));
      await File('${dir.path}/sun_2.mp4')
          .writeAsBytes(List<int>.filled(999, 1));
      final WeatherMediaRepository repo = WeatherMediaRepository(
        cacheDir: dir,
        downloader: (_, __) async {},
      );
      await repo.initForTest(dir, buildManifest());
      expect(repo.readyIdsFor(MicroWeatherKind.sunny), ['sun_1']);
      expect(File('${dir.path}/sun_2.mp4').existsSync(), isFalse);
    });

    test('播放失败删除坏文件并重新入队下载', () async {
      int calls = 0;
      final WeatherMediaRepository repo = WeatherMediaRepository(
        cacheDir: dir,
        downloader: (String url, File target) async {
          calls++;
          final int size = url.contains('sun_1') ? 1024 : 2048;
          await target.writeAsBytes(List<int>.filled(size, 7));
        },
      );
      await repo.initForTest(dir, buildManifest());
      await repo.ensureKind(MicroWeatherKind.sunny);
      await waitReady(repo, 2);
      expect(calls, 2);

      await repo.reportPlaybackFailure('sun_1');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(calls, 3);
      expect(repo.readyIdsFor(MicroWeatherKind.sunny), contains('sun_1'));
    });

    test('未配置 baseUrl 时不发起下载，仅使用已有缓存', () async {
      await File('${dir.path}/fog_1.mp4')
          .writeAsBytes(List<int>.filled(512, 1));
      final WeatherMediaRepository repo = WeatherMediaRepository(
        cacheDir: dir,
        downloader: (_, __) async => fail('不应下载'),
      );
      await repo.initForTest(dir, buildManifest(base: ''));
      expect(repo.baseUrl, isNull);
      await repo.ensureKind(MicroWeatherKind.fog);
      expect(repo.readyIdsFor(MicroWeatherKind.fog), ['fog_1']);
    });

    test('baseUrl 为空但 file 是绝对 URL 时仍可直接下载', () async {
      final List<String> urls = <String>[];
      final WeatherMediaRepository repo = WeatherMediaRepository(
        cacheDir: dir,
        downloader: (String url, File target) async {
          urls.add(url);
          await target.writeAsBytes(List<int>.filled(512, 9));
        },
      );
      await repo.initForTest(
        dir,
        WeatherMediaManifest.parse('''
{
  "manifestVersion": 1,
  "baseUrl": "",
  "clips": [
    {"id":"fog_1","weather":"fog","file":"https://example.test/fog_1.mp4","size":512,"sha256":"","duration":7.5}
  ]
}
'''),
      );
      expect(repo.baseUrl, isNull);
      await repo.ensureKind(MicroWeatherKind.fog);
      for (int i = 0;
          i < 100 && repo.readyIdsFor(MicroWeatherKind.fog).isEmpty;
          i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(repo.readyIdsFor(MicroWeatherKind.fog), ['fog_1']);
      expect(urls.single, 'https://example.test/fog_1.mp4');
    });

    test('sha256 不匹配的文件会被丢弃，不会进入可播列表', () async {
      final WeatherMediaRepository repo = WeatherMediaRepository(
        cacheDir: dir,
        downloader: (String url, File target) async {
          await target.writeAsBytes(List<int>.filled(1024, 7));
        },
      );
      await repo.initForTest(
        dir,
        WeatherMediaManifest.parse('''
{
  "manifestVersion": 1,
  "baseUrl": "https://cdn.test/",
  "clips": [
    {"id":"sun_1","weather":"sun","file":"pool/sun_1.mp4","size":1024,"sha256":"deadbeef","duration":7.5}
  ]
}
'''),
      );
      await repo.ensureKind(MicroWeatherKind.sunny);
      for (int i = 0; i < 50; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(repo.readyIdsFor(MicroWeatherKind.sunny), isEmpty);
      expect(repo.lastError, isNotNull);
    });

  });
}
