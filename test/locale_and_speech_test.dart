import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/l10n/app_strings.dart';
import 'package:oled_landscape_clock/services/voice_service.dart';

void main() {
  group('播报文本清洗', () {
    test('键名里的下划线不会被念成「下划线」', () {
      final cleaned = VoiceService.sanitizeForSpeech('c_c_sunny');
      expect(cleaned.contains('_'), isFalse);
    });

    test('未替换的占位符整段丢弃，句首残留标点一并去掉', () {
      expect(VoiceService.sanitizeForSpeech('{city}，18度'), '18度');
    });

    test('星号、井号等符号一并清掉', () {
      expect(VoiceService.sanitizeForSpeech('**重要## 通知'), '重要 通知');
    });

    test('正常文案保持原样', () {
      expect(VoiceService.sanitizeForSpeech('现在10点05分。'), '现在10点05分。');
    });
  });

  group('天气状况文案', () {
    test('裸键与带前缀的键都能取到文案，不会回退成键名', () {
      final zh = AppStrings('zh');
      expect(zh.condition('sunny'), zh.condition('c_sunny'));
      expect(zh.condition('c_sunny'), isNot(contains('c_')));
      expect(zh.condition('c_partly'), isNot(contains('_')));
    });

    test('每种天气语义在全部语言下都有文案', () {
      const kinds = [
        'sunny',
        'clear_night',
        'partly',
        'partly_night',
        'overcast',
        'light_rain',
        'moderate_rain',
        'heavy_rain',
        'snow',
        'fog',
        'thunder',
      ];
      for (final code in AppStrings.supportedCodes) {
        final strings = AppStrings(code);
        for (final kind in kinds) {
          final text = strings.condition(kind);
          expect(text.contains('_'), isFalse,
              reason: '$code/$kind 未取到文案：$text');
        }
      }
    });

    test('VoiceService 兼容 UAPI 码与中文描述并随系统语言切换', () {
      final en = VoiceService.resolveLanguage(
        appLanguageCode: 'zh',
        followSystem: true,
        systemLocale: const ui.Locale('en', 'US'),
      );
      expect(en.textCode, 'en');
      expect(en.ttsTag, 'en-US');

      final ja = VoiceService.resolveLanguage(
        appLanguageCode: 'zh',
        followSystem: true,
        systemLocale: const ui.Locale('ja', 'JP'),
      );
      expect(ja.textCode, 'ja');
      expect(ja.ttsTag, 'ja-JP');

      final uapiRain = VoiceService.localizedWeatherCondition(
        305,
        'en',
        conditionText: '小雨',
      );
      expect(uapiRain, AppStrings('en').condition('light_rain'));

      final uapiOvercast = VoiceService.localizedWeatherCondition(
        104,
        'en',
        conditionText: '阴',
      );
      expect(uapiOvercast, AppStrings('en').condition('overcast'));
      expect(VoiceService.localizeCityForSpeech('深圳市', 'en'), 'Shenzhen');
      expect(VoiceService.localizeCityForSpeech('深圳市', 'zh'), '深圳市');
    });
  });

  group('女声选择与长句合成', () {
    test('优先选择目标语言的女声', () {
      final voice = VoiceService.chooseFemaleVoice(
        <Map<String, String>>[
          <String, String>{
            'name': 'Yunxi',
            'locale': 'zh-CN',
            'gender': 'male',
          },
          <String, String>{
            'name': 'Xiaoxiao',
            'locale': 'zh-CN',
            'gender': 'female',
          },
        ],
        'zh-CN',
      );

      expect(voice?['name'], 'Xiaoxiao');
    });

    test('只有男声时不强行标记为女声', () {
      final voice = VoiceService.chooseFemaleVoice(
        <Map<String, String>>[
          <String, String>{
            'name': 'Yunxi',
            'locale': 'zh-CN',
            'gender': 'male',
          },
        ],
        'zh-CN',
      );

      expect(voice, isNull);
    });

    test('长句按标点切分且不丢失内容', () {
      const text = '现在是北京时间上午十点整。今天天气晴朗，气温二十六度。';
      final chunks = VoiceService.splitSpeechChunks(text, maxRunes: 12);

      expect(chunks.length, greaterThan(1));
      expect(chunks.join(), text);
      expect(chunks.every((chunk) => chunk.runes.length <= 12), isTrue);
    });
  });
}
