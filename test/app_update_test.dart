import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:oled_landscape_clock/services/app_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/services/app_update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('版本比较', () {
    test('只比“一致/不一致”，不按递增：清单有不同版本就提示更新', () {
      expect(AppUpdateService.needsUpdate(173, 172), isTrue);
      expect(AppUpdateService.needsUpdate(172, 172), isFalse);
      // 清单换成更稳的旧版时也要能提示（回退场景）。
      expect(AppUpdateService.needsUpdate(171, 172), isTrue);
      // 清单缺版本号时不折腾用户。
      expect(AppUpdateService.needsUpdate(0, 172), isFalse);
    });

    test('当前版本号跟编译期常量一致（不再写死具体数字）', () {
      final service = AppUpdateService.instance;
      // 具体数字由 app_version_sync_test 钉在 pubspec 上，
      // 这里只验证解析链路没断：版本名 + 构建号都取得到。
      expect(service.currentCode, greaterThan(0));
      expect(service.currentName, isNotEmpty);
      expect(
        AppLog.appVersion,
        startsWith(service.currentName),
      );
    });
  });

  group('UpdateInfo 解析', () {
    UpdateInfo parse(Map<String, dynamic> json) {
      return UpdateInfo.fromJson(
        json,
        baseUrl: 'https://example.com/chenguang-release/version.json',
      );
    }

    test('完整字段（下划线命名）正确解析，sha 转小写', () {
      final info = parse(<String, dynamic>{
        'version_code': 175,
        'version_name': '2.16.2',
        'apk_url': 'https://example.com/chenguang-release/a.apk',
        'file_size': 35495507,
        'sha256': 'ABCDEF',
        'published_at': '2026-12-27',
        'force_update': true,
        'release_notes': '修复问题',
      });
      expect(info.versionCode, 175);
      expect(info.versionName, '2.16.2');
      expect(info.fileSize, 35495507);
      expect(info.sha256, 'abcdef');
      expect(info.forceUpdate, isTrue);
      expect(info.notesFor('zh'), '修复问题');
    });

    test('相对 apk 地址按清单 URL 拼接', () {
      final info = parse(<String, dynamic>{
        'version_code': 175,
        'apk_url': 'chenguang-2.16.2.apk',
      });
      expect(
        info.apkUrl,
        'https://example.com/chenguang-release/chenguang-2.16.2.apk',
      );
    });

    test('重大版本标记 important 能识别，缺省为 false', () {
      final important = parse(<String, dynamic>{
        'version_code': 180,
        'important': true,
      });
      expect(important.important, isTrue);

      final normal = parse(<String, dynamic>{'version_code': 180});
      expect(normal.important, isFalse);
    });

    test('三个下载地址都解析进候选列表，去重且保序', () {
      final info = parse(<String, dynamic>{
        'version_code': 184,
        'apk_url': 'https://cos.example.com/a.apk.bin',
        'apk_url_backup': 'https://gitee.com/x/y/releases/download/v1/a.apk',
        'apk_url_backup2': 'https://github.com/x/y/releases/download/v1/a.apk',
        'apk_urls': <String>['https://cos.example.com/a.apk.bin'],
      });
      expect(info.apkUrls.length, 3);
      expect(info.apkUrls.first, 'https://cos.example.com/a.apk.bin');
      expect(info.apkUrls[1], contains('gitee.com'));
      expect(info.apkUrls[2], contains('github.com'));
    });

    test('只有主地址时候选列表就一条，不会造出空地址', () {
      final info = parse(<String, dynamic>{
        'version_code': 184,
        'apk_url': 'https://cos.example.com/a.apk.bin',
      });
      expect(info.apkUrls.length, 1);
    });

    test('缺字段给安全默认值，不抛异常', () {
      final info = parse(<String, dynamic>{});
      expect(info.versionCode, 0);
      expect(info.apkUrl, '');
      expect(info.fileSize, 0);
      expect(info.forceUpdate, isFalse);
      expect(info.notesFor('zh'), '');
    });

    test('更新说明支持字符串、数组和多语言 Map（含繁中回退）', () {
      final listInfo = parse(<String, dynamic>{
        'version_code': 1,
        'release_notes': <String>['第一条', '第二条'],
      });
      expect(listInfo.notesFor('zh'), '第一条\n第二条');

      final mapInfo = parse(<String, dynamic>{
        'version_code': 1,
        'release_notes': <String, dynamic>{
          'zh': '简体',
          'en': 'English',
        },
      });
      expect(mapInfo.notesFor('zh'), '简体');
      // 没有繁中文案时回退到简体，而不是返回 key 或空白。
      expect(mapInfo.notesFor('zh_hant'), '简体');
      expect(mapInfo.notesFor('ja'), '简体');
      expect(mapInfo.notesFor('en'), 'English');
    });
  });

  group('检测状态机', () {
    final service = AppUpdateService.instance;
    final current = service.currentCode;

    ManifestFetcher fetcher(int status, String body) {
      return (String url) async => ManifestResponse(status, body);
    }

    test('远端更高版本 → available 且带信息', () async {
      final result = await service.check(
        fetcher: fetcher(
          200,
          jsonEncode(<String, dynamic>{
            'version_code': current + 1,
            'version_name': '9.9.9',
            'apk_url': 'a.apk',
            'file_size': 100,
            'sha256': 'x',
          }),
        ),
      );
      expect(result.status, UpdateStatus.available);
      expect(result.info?.versionCode, current + 1);
    });

    test('版本一致 → upToDate；清单换成别的版本（含更旧的）→ 提示更新', () async {
      final same = await service.check(
        fetcher: fetcher(
          200,
          jsonEncode(<String, dynamic>{
            'version_code': current,
            'apk_url': 'a.apk',
          }),
        ),
      );
      expect(same.status, UpdateStatus.upToDate);

      final older = await service.check(
        fetcher: fetcher(
          200,
          jsonEncode(<String, dynamic>{
            'version_code': current - 1,
            'apk_url': 'a.apk',
          }),
        ),
      );
      // 新规则：清单就是当前发布版，点更新直接下这一版，不再看谁大谁小。
      expect(older.status, UpdateStatus.available);
    });

    test('404 → unavailable（尚未发布），不当作错误弹窗', () async {
      final result = await service.check(fetcher: fetcher(404, ''));
      expect(result.status, UpdateStatus.unavailable);
    });

    test('500 → failure', () async {
      final result = await service.check(fetcher: fetcher(500, 'err'));
      expect(result.status, UpdateStatus.failure);
    });

    test('清单缺有效版本 → unavailable', () async {
      final result = await service.check(
        fetcher: fetcher(
          200,
          jsonEncode(<String, dynamic>{'version_code': 0}),
        ),
      );
      expect(result.status, UpdateStatus.unavailable);
    });

    test('网络抛异常 → failure 且不向外抛', () async {
      final result = await service.check(
        fetcher: (String url) async => throw const SocketException('offline'),
      );
      expect(result.status, UpdateStatus.failure);
    });
  });

  group('更新偏好', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('自动检查默认开启，可关闭', () async {
      const prefs = UpdatePrefs();
      expect(await prefs.autoCheckEnabled(), isTrue);
      await prefs.setAutoCheck(false);
      expect(await prefs.autoCheckEnabled(), isFalse);
    });

    test('“以后再说”只压当天，换更高版本号立即重新提醒', () async {
      const prefs = UpdatePrefs();
      expect(await prefs.snoozedToday(178), isFalse);
      await prefs.snoozeToday(178);
      expect(await prefs.snoozedToday(178), isTrue);
      // 换到更高版本号：不算“今天已跳过”。
      expect(await prefs.snoozedToday(179), isFalse);
    });

    test('静默检查每天只认领一次', () async {
      const prefs = UpdatePrefs();
      expect(await prefs.claimSilentCheckToday(), isTrue);
      expect(await prefs.claimSilentCheckToday(), isFalse);
    });
  });
}
