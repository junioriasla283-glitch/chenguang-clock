import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/voice_service.dart';

/// 在线语音双源（百度 → 有道）的纯逻辑测试：
/// 语言映射、短句门槛、缓存键分源——这三样错了会串音或白等。
void main() {
  group('百度语言映射', () {
    test('中文（简体/繁体）都走 zh', () {
      expect(VoiceService.baiduLang('zh'), 'zh');
      expect(VoiceService.baiduLang('zh_hant'), 'zh');
    });

    test('英/日/韩映射成百度自己的参数名', () {
      expect(VoiceService.baiduLang('en'), 'en');
      expect(VoiceService.baiduLang('ja'), 'jp');
      expect(VoiceService.baiduLang('ko'), 'kor');
    });

    test('百度不支持的语言返回 null（不去发无效请求）', () {
      for (final String code in <String>['es', 'fr', 'de']) {
        expect(VoiceService.baiduLang(code), isNull, reason: code);
      }
    });
  });

  group('有道语言映射', () {
    test('七种语言都能映射', () {
      expect(VoiceService.youdaoLang('zh'), 'zh');
      expect(VoiceService.youdaoLang('en'), 'en');
      expect(VoiceService.youdaoLang('ja'), 'ja');
      expect(VoiceService.youdaoLang('ko'), 'ko');
      expect(VoiceService.youdaoLang('es'), 'es');
      expect(VoiceService.youdaoLang('fr'), 'fr');
      expect(VoiceService.youdaoLang('de'), 'de');
    });

    test('完整语言标签也能映射（en-US / zh-TW / ja-JP）', () {
      expect(VoiceService.youdaoLang('en-US'), 'en');
      expect(VoiceService.youdaoLang('zh-TW'), 'zh');
      expect(VoiceService.youdaoLang('ja-JP'), 'ja');
      expect(VoiceService.baiduLang('en-US'), 'en');
      expect(VoiceService.baiduLang('ko-KR'), 'kor');
    });

    test('未知语言返回 null（不会误当成中文）', () {
      expect(VoiceService.youdaoLang('xx-YY'), isNull);
      expect(VoiceService.baiduLang('xx-YY'), isNull);
    });
  });

  group('有道只兜短句', () {
    test('一行短句会试有道', () {
      expect(VoiceService.shouldTryYoudao('Beijing'), isTrue);
      expect(VoiceService.shouldTryYoudao('现在八点半'), isTrue);
    });

    test('整句播报不去麻烦有道（它必失败，白等半秒）', () {
      expect(
        VoiceService.shouldTryYoudao(
          'Good morning. It is eight thirty, sunny in Shenzhen.',
        ),
        isFalse,
      );
    });

    test('24 字是门槛，25 字就不试', () {
      expect(VoiceService.shouldTryYoudao('一' * 24), isTrue);
      expect(VoiceService.shouldTryYoudao('一' * 25), isFalse);
    });

    test('首尾空格不影响判断', () {
      expect(VoiceService.shouldTryYoudao('   Beijing   '), isTrue);
    });
  });

  group('缓存键按源分开', () {
    test('同一句话在两家源下的键不同（不会拿百度的音频冒充有道）', () {
      final String a = VoiceService.remoteCacheKey('baidu', 'en-US', 'hi');
      final String b = VoiceService.remoteCacheKey('youdao', 'en-US', 'hi');
      expect(a, isNot(b));
    });

    test('同源同语言同文本的键稳定（重复播报能命中缓存）', () {
      final String a = VoiceService.remoteCacheKey('baidu', 'en-US', 'hi');
      final String b = VoiceService.remoteCacheKey('baidu', 'en-US', 'hi');
      expect(a, b);
    });

    test('语言不同键也不同（同一句话换语言不串）', () {
      expect(
        VoiceService.remoteCacheKey('baidu', 'en-US', 'hi'),
        isNot(VoiceService.remoteCacheKey('baidu', 'ja-JP', 'hi')),
      );
    });

    test('键是 64 位十六进制（sha256）', () {
      final String k = VoiceService.remoteCacheKey('youdao', 'fr-FR', 'bonjour');
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(k), isTrue);
    });
  });
}
