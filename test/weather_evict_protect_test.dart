import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/weather_media_repository.dart';

/// v2.15.1：交叉淡入期间新旧两段都要受 LRU 保护。
///
/// 背景：换片是 520ms 的交叉淡入，旧片段的播放器在过渡结束前仍在读文件。
/// 早期只保护“当前这一段”，素材下载完成触发的淘汰可能把正在淡出的旧文件
/// 删掉，表现就是切片那一瞬间黑闪。这里锁住“集合式保护”的行为。
WeatherMediaManifest _manifest(List<String> ids) {
  final String raw = jsonEncode(<String, dynamic>{
    'manifestVersion': 7,
    'baseUrl': 'https://cdn.test/',
    'delivery': 'online',
    'clips': <Map<String, dynamic>>[
      for (final String id in ids)
        <String, dynamic>{
          'id': id,
          'weather': 'sun',
          'file': '$id.mp4',
          'size': 100,
          'sha256': '',
          'duration': 7.5,
        },
    ],
  });
  return WeatherMediaManifest.parse(raw)..index();
}

File _write(Directory dir, String name, DateTime mtime) {
  final File f = File('${dir.path}/$name');
  f.writeAsBytesSync(List<int>.filled(100, 0));
  f.setLastModifiedSync(mtime);
  return f;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('weather_evict_test');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('交叉淡入的新旧两段都不会被淘汰，最旧的无主片段先删', () async {
    final DateTime base = DateTime(2026, 12, 22, 10);
    _write(dir, 'sun_old1.mp4', base);
    _write(dir, 'sun_old2.mp4', base.add(const Duration(minutes: 1)));
    _write(dir, 'sun_new.mp4', base.add(const Duration(minutes: 2)));
    _write(dir, 'sun_prev.mp4', base.add(const Duration(minutes: 3)));

    // 上限 300 字节、共 400 字节，必然触发淘汰。
    final WeatherMediaRepository repo = WeatherMediaRepository(
      cacheDir: dir,
      maxCacheBytes: 300,
    );
    await repo.initForTest(
      dir,
      _manifest(<String>['sun_old1', 'sun_old2', 'sun_new', 'sun_prev']),
    );

    repo.markPlayingAll(<String?>['sun_new', 'sun_prev']);
    expect(repo.protectedPlayIds, <String>{'sun_new', 'sun_prev'});

    await repo.debugEvictNow();

    expect(File('${dir.path}/sun_new.mp4').existsSync(), isTrue,
        reason: '当前播放片段不能被删');
    expect(File('${dir.path}/sun_prev.mp4').existsSync(), isTrue,
        reason: '交叉淡入中的旧片段同样不能删');
    expect(File('${dir.path}/sun_old1.mp4').existsSync(), isFalse,
        reason: '最旧且没人播的片段应该先淘汰');
    // 淘汰到上限 80%（240 字节）就停：删两段旧的剩下 200 字节，没有继续清空。
    expect(File('${dir.path}/sun_old1.mp4').existsSync(), isFalse,
        reason: '最旧的无人播放片段先淘汰');
    expect(File('${dir.path}/sun_old2.mp4').existsSync(), isFalse,
        reason: '删一段仍高于目标水位，继续删第二段');
    expect(
      File('${dir.path}/sun_new.mp4').lengthSync() +
          File('${dir.path}/sun_prev.mp4').lengthSync(),
      200,
      reason: '被保护的两段原样保留',
    );
  });

  test('markPlaying(null) 清空保护集合，下一次淘汰不受影响', () async {
    final DateTime base = DateTime(2026, 12, 22, 11);
    _write(dir, 'sun_a.mp4', base);
    _write(dir, 'sun_b.mp4', base.add(const Duration(minutes: 1)));

    final WeatherMediaRepository repo = WeatherMediaRepository(
      cacheDir: dir,
      maxCacheBytes: 150,
    );
    await repo.initForTest(dir, _manifest(<String>['sun_a', 'sun_b']));

    repo.markPlaying('sun_a');
    expect(repo.protectedPlayIds, <String>{'sun_a'});
    repo.markPlaying(null);
    expect(repo.protectedPlayIds, isEmpty);
  });
}
