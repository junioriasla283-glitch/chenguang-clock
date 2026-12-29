import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/voice_service.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('voice_cache_test');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('超过 30 天的 mp3 被清，新文件和非 mp3 保留', () async {
    final now = DateTime(2026, 12, 22);
    final old = File('${dir.path}/old.mp3')
      ..writeAsBytesSync(<int>[1]);
    old.setLastModifiedSync(now.subtract(const Duration(days: 31)));

    final fresh = File('${dir.path}/fresh.mp3')
      ..writeAsBytesSync(<int>[2]);
    fresh.setLastModifiedSync(now.subtract(const Duration(days: 2)));

    final other = File('${dir.path}/notes.txt')
      ..writeAsBytesSync(<int>[3]);
    other.setLastModifiedSync(now.subtract(const Duration(days: 99)));

    final removed = await VoiceService.purgeExpiredCacheFiles(dir, now: now);

    expect(removed, 1);
    expect(old.existsSync(), isFalse);
    expect(fresh.existsSync(), isTrue);
    expect(other.existsSync(), isTrue, reason: '只清 mp3，不碰其他文件');
  });

  test('恰好 30 天的文件保留（cutoff 为临界之前才删）', () async {
    final now = DateTime(2026, 12, 22);
    final edge = File('${dir.path}/edge.mp3')..writeAsBytesSync(<int>[1]);
    edge.setLastModifiedSync(now.subtract(const Duration(days: 30)));

    final removed = await VoiceService.purgeExpiredCacheFiles(dir, now: now);
    expect(removed, 0);
    expect(edge.existsSync(), isTrue);
  });
}
