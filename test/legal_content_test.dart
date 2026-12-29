import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 法律文案完整性守卫：三份文档 × 三种语言都要有标题、导语和条款，
/// 并确保免责声明里保留了“非官方”“不用于专业计时”这类关键表述，
/// 避免以后改文案时被顺手删掉。
void main() {
  final Map<String, dynamic> doc =
      jsonDecode(File('assets/legal/legal_content.json').readAsStringSync())
          as Map<String, dynamic>;

  final Map<String, dynamic> docs = doc['docs'] as Map<String, dynamic>;

  test('三份法律文档齐全：隐私政策 / 用户协议 / 免责声明', () {
    expect(docs.keys.toSet(), <String>{'privacy', 'terms', 'disclaimer'});
  });

  for (final String kind in <String>['privacy', 'terms', 'disclaimer']) {
    for (final String lang in <String>['zh', 'zh_hant', 'en']) {
      test('$kind/$lang 有标题、导语和至少 5 条小节', () {
        final Map<String, dynamic> d =
            (docs[kind] as Map<String, dynamic>)[lang]
                as Map<String, dynamic>;
        expect((d['title'] as String).trim(), isNotEmpty);
        expect((d['intro'] as String).trim(), isNotEmpty);
        final List<dynamic> sections = d['sections'] as List<dynamic>;
        expect(sections.length, greaterThanOrEqualTo(5));
        for (final dynamic s in sections) {
          final Map<String, dynamic> sec = s as Map<String, dynamic>;
          expect((sec['h'] as String).trim(), isNotEmpty);
          final List<dynamic> p = sec['p'] as List<dynamic>? ?? const [];
          expect(p, isNotEmpty);
        }
      });
    }
  }

  test('免责声明保留了关键边界：非官方、时间精度、安装来源', () {
    final String zh = jsonEncode((docs['disclaimer'] as Map<String, dynamic>)['zh']);
    expect(zh.contains('不存在隶属'), isTrue);
    expect(zh.contains('航空、航海'), isTrue);
    expect(zh.contains('官方渠道'), isTrue);
  });

  test('用户协议覆盖未成年人、开源许可与禁止违法使用', () {
    final String zh = jsonEncode((docs['terms'] as Map<String, dynamic>)['zh']);
    expect(zh.contains('未成年人'), isTrue);
    expect(zh.contains('MIT'), isTrue);
    expect(zh.contains('危害国家安全'), isTrue);
  });
}
