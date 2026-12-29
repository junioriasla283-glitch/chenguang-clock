import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/voice_service.dart';

/// 境外判定与谷歌取源的纯逻辑测试。
///
/// 这几条规则错了会出两类问题：把国内用户误判成境外（白等探测），
/// 或把境外用户误判成境内（用不上谷歌）。
void main() {
  group('中国大区矩形', () {
    test('国内城市都在矩形内', () {
      expect(VoiceService.isInChinaBox(39.90, 116.41), isTrue); // 北京
      expect(VoiceService.isInChinaBox(22.54, 114.06), isTrue); // 深圳
      expect(VoiceService.isInChinaBox(31.23, 121.47), isTrue); // 上海
      expect(VoiceService.isInChinaBox(18.25, 109.51), isTrue); // 三亚（最南）
      expect(VoiceService.isInChinaBox(43.82, 87.62), isTrue); // 乌鲁木齐（最西）
    });

    test('明显在境外的坐标靠坐标就能判出来', () {
      expect(VoiceService.isInChinaBox(35.68, 139.69), isFalse); // 东京，经度超界
      expect(VoiceService.isInChinaBox(1.35, 103.82), isFalse); // 新加坡，纬度不够
      expect(VoiceService.isInChinaBox(51.51, -0.13), isFalse); // 伦敦
      expect(VoiceService.isInChinaBox(40.71, -74.01), isFalse); // 纽约
      expect(VoiceService.isInChinaBox(-33.87, 151.21), isFalse); // 悉尼
    });

    test('首尔坐标恰好在矩形内，这种情况要交给时区那条依据', () {
      expect(VoiceService.isInChinaBox(37.57, 126.98), isTrue);
    });
  });

  group('时区判定', () {
    test('东八区本身不算境外证据', () {
      expect(VoiceService.timezoneLooksOverseas(const Duration(hours: 8)), isFalse);
    });

    test('东九区、零时区、西半球都算境外证据', () {
      expect(VoiceService.timezoneLooksOverseas(const Duration(hours: 9)), isTrue);
      expect(VoiceService.timezoneLooksOverseas(Duration.zero), isTrue);
      expect(VoiceService.timezoneLooksOverseas(const Duration(hours: -5)), isTrue);
    });

    test('半小时时区也能判出来', () {
      expect(
        VoiceService.timezoneLooksOverseas(const Duration(minutes: 330)),
        isTrue,
      );
    });
  });

  group('谷歌语言参数', () {
    test('中文按简繁分成两个标签', () {
      expect(VoiceService.googleLang('zh'), 'zh-CN');
      expect(VoiceService.googleLang('zh-CN'), 'zh-CN');
      expect(VoiceService.googleLang('zh_hant'), 'zh-TW');
      expect(VoiceService.googleLang('zh-TW'), 'zh-TW');
    });

    test('八种语言里的六种都能映射', () {
      expect(VoiceService.googleLang('en-US'), 'en');
      expect(VoiceService.googleLang('ja-JP'), 'ja');
      expect(VoiceService.googleLang('ko-KR'), 'ko');
      expect(VoiceService.googleLang('es-ES'), 'es');
      expect(VoiceService.googleLang('fr-FR'), 'fr');
      expect(VoiceService.googleLang('de-DE'), 'de');
    });

    test('不认识的语言返回 null，不去发无效请求', () {
      expect(VoiceService.googleLang('xx-YY'), isNull);
    });
  });

  group('缓存键分源后仍然隔离', () {
    test('谷歌与百度同句不同键', () {
      expect(
        VoiceService.remoteCacheKey('google', 'en-US', 'hi'),
        isNot(VoiceService.remoteCacheKey('baidu', 'en-US', 'hi')),
      );
    });
  });
}
