import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/location_service.dart';

void main() {
  test('IP 断网回退缓存：7 天内可用，超期/无时间戳/未来时间不可用', () {
    final now = DateTime(2026, 12, 22, 12).millisecondsSinceEpoch;
    int msAgo(Duration d) => now - d.inMilliseconds;

    expect(
      LocationService.isStaleCacheUsable(msAgo(const Duration(hours: 7)),
          nowMs: now),
      isTrue,
      reason: '超过 6 小时 TTL 但在 7 天宽限内，断网仍可回退',
    );
    expect(
      LocationService.isStaleCacheUsable(msAgo(const Duration(days: 7)),
          nowMs: now),
      isTrue,
      reason: '恰好 7 天仍算可用边界',
    );
    expect(
      LocationService.isStaleCacheUsable(
          msAgo(const Duration(days: 7, seconds: 1)),
          nowMs: now),
      isFalse,
      reason: '超过 7 天不应再当当前位置',
    );
    expect(LocationService.isStaleCacheUsable(0, nowMs: now), isFalse);
    expect(
      LocationService.isStaleCacheUsable(now + 60000, nowMs: now),
      isFalse,
      reason: '时间戳在未来（改系统时间）也不能用',
    );
  });
}
