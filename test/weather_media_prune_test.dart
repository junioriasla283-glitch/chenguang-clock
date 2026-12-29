import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/weather_media_repository.dart';

/// v2.8.3：以云端清单为准的本地清理。
/// 规则：清单里有的保留，云端已删除的真删，残留的 .part 也不留。
WeatherMediaManifest _manifest(List<Map<String, dynamic>> clips) {
  final String raw = jsonEncode(<String, dynamic>{
    'manifestVersion': 5,
    'baseUrl': 'https://cdn.test/',
    'delivery': 'remote',
    'clips': clips,
  });
  return WeatherMediaManifest.parse(raw)..index();
}

Map<String, dynamic> _clip(String id, {int size = 100}) => <String, dynamic>{
      'id': id,
      'weather': 'sun',
      'file': '$id.mp4',
      'size': size,
      'sha256': '',
      'duration': 7.5,
    };

File _write(Directory dir, String name, int bytes) {
  final File f = File('${dir.path}/$name');
  f.writeAsBytesSync(List<int>.filled(bytes, 0));
  return f;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('weather_prune_test');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('清单里仍存在的片段保留，云端已删除的片段被真删', () async {
    _write(dir, 'sun_1.mp4', 100);
    final WeatherMediaRepository repo = WeatherMediaRepository(cacheDir: dir);
    await repo.initForTest(dir, _manifest(<Map<String, dynamic>>[
      _clip('sun_1'),
      _clip('sun_2'),
    ]));
    expect(repo.fileFor('sun_1'), isNotNull);

    // 模拟云端把 sun_1 删了、又留了一段过期缓存和半个下载文件。
    _write(dir, 'sun_9.mp4', 120);
    _write(dir, 'sun_8.part', 40);

    await repo.pruneToManifest();

    expect(File('${dir.path}/sun_1.mp4').existsSync(), isTrue,
        reason: '清单里还有的片段不能删');
    expect(File('${dir.path}/sun_9.mp4').existsSync(), isFalse,
        reason: '云端已删除的片段，本地要真删');
    expect(File('${dir.path}/sun_8.part').existsSync(), isFalse,
        reason: '残留的临时文件也要清掉');
    expect(repo.fileFor('sun_1'), isNotNull);
  });

  test('清理不会动缓存目录以外的文件', () async {
    final File outside = File('${dir.parent.path}/keep_me_${dir.path.hashCode}.mp4');
    outside.writeAsBytesSync(List<int>.filled(10, 0));
    addTearDown(() {
      if (outside.existsSync()) outside.deleteSync();
    });

    final WeatherMediaRepository repo = WeatherMediaRepository(cacheDir: dir);
    await repo.initForTest(dir, _manifest(<Map<String, dynamic>>[_clip('sun_1')]));
    await repo.pruneToManifest();

    expect(outside.existsSync(), isTrue);
  });
}
