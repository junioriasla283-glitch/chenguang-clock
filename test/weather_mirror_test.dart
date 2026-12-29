import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/weather_media_repository.dart';

/// v2.9.15：素材增加海外镜像，端上按线路测速选最快的一条。
/// 这里只验证「清单解析 + 候选线路拼装」这层纯逻辑；
/// 真实测速要联网，不放进单元测试。
const String _cos = 'https://cos.test';
const String _jsd = 'https://cdn.jsdelivr.net/gh/u/r@media-v8';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('weather_mirror_test');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  WeatherMediaManifest parse({
    String baseUrl = '$_cos/',
    List<String> mirrors = const <String>[],
  }) {
    final String raw = jsonEncode(<String, dynamic>{
      'manifestVersion': 8,
      'baseUrl': baseUrl,
      'mirrors': mirrors,
      'delivery': 'remote',
      'clips': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'sun_1',
          'weather': 'sun',
          'file': 'sun_1.mp4',
          'size': 800000,
          'sha256': '',
          'duration': 8.0,
        },
      ],
    });
    return WeatherMediaManifest.parse(raw)..index();
  }

  test('清单能解析出 mirrors，空白项会被丢掉', () {
    final WeatherMediaManifest m = parse(
      mirrors: <String>[_jsd, '   '],
    );
    expect(m.mirrors, <String>[_jsd]);
  });

  test('没有 mirrors 的旧清单照常可用（默认空列表）', () {
    final WeatherMediaManifest m = parse();
    expect(m.mirrors, isEmpty);
    expect(m.clips.length, 1);
  });

  test('候选线路 = 主源 + 镜像，去重保序', () async {
    final WeatherMediaRepository repo = WeatherMediaRepository(cacheDir: dir);
    await repo.initForTest(
      dir,
      parse(
        baseUrl: _cos,
        mirrors: <String>['$_jsd/', _cos],
      ),
    );
    expect(repo.candidateBases, <String>[_cos, _jsd]);
  });

  test('同一片段按不同线路拼地址；绝对地址原样返回', () async {
    final WeatherMediaRepository repo = WeatherMediaRepository(cacheDir: dir);
    await repo.initForTest(dir, parse());
    final WeatherClipMeta clip = repo.manifest!.clips.first;
    expect(repo.urlForBase(clip, '$_jsd/'), '$_jsd/sun_1.mp4');
    expect(repo.urlForBase(clip, _cos), '$_cos/sun_1.mp4');

    const WeatherClipMeta absolute = WeatherClipMeta(
      id: 'x',
      weather: 'sun',
      file: 'https://other.test/x.mp4',
      size: 1,
      sha256: '',
      duration: 1,
    );
    expect(
      repo.urlForBase(absolute, _cos),
      'https://other.test/x.mp4',
    );
  });
}
