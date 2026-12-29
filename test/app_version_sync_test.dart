import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:oled_landscape_clock/services/app_log.dart';

/// “装完还提示有新版本”的死循环，根子是代码里写死的版本常量跟 pubspec 走散：
/// App 上报自己永远是老版本，检查更新就永远说“有新版本”。
/// 这里把两边钉在一起，谁改漏了测试直接红。
void main() {
  test('AppLog.buildVersion 与 pubspec.yaml 的 version 完全一致', () {
    final List<String> lines = File('pubspec.yaml').readAsLinesSync();
    final String pubspecVersion = lines
        .firstWhere((String ln) => ln.startsWith('version:'))
        .replaceFirst('version:', '')
        .trim();
    expect(AppLog.buildVersion, pubspecVersion);
  });

  test('构建号可从 buildVersion 正常解析出来', () {
    final int plus = AppLog.buildVersion.indexOf('+');
    expect(plus, greaterThan(0));
    final int code = int.parse(AppLog.buildVersion.substring(plus + 1));
    expect(code, greaterThan(0));
  });
}
