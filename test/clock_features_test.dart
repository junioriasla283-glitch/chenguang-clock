import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:oled_landscape_clock/l10n/app_strings.dart';
import 'package:oled_landscape_clock/models/clock_settings.dart';
import 'package:oled_landscape_clock/services/weather_service.dart';
import 'package:oled_landscape_clock/services/settings_service.dart';
import 'package:oled_landscape_clock/services/voice_service.dart';
import 'package:oled_landscape_clock/utils/date_formatter.dart';
import 'package:oled_landscape_clock/widgets/micro_weather_icon.dart';
import 'package:oled_landscape_clock/widgets/world_clock_view.dart';

class _FakeWeatherProvider implements WeatherProvider {
  int callCount = 0;
  @override
  bool get autoLocateFellBack => false;
  @override
  String get displayName => 'Fake';
  @override
  String get unavailableReason => 'Fake unavailable';
  @override
  bool get isAvailable => true;
  final WeatherData? response;

  _FakeWeatherProvider({this.response});

  @override
  Future<WeatherData?> fetchCurrent({
    required String city,
    required double lat,
    required double lon,
    bool autoLocate = false,
  }) async {
    callCount++;
    return response;
  }
}

WeatherData _sample({
  String city = '深圳',
  double temp = 18.0,
  int humidity = 81,
  int code = 51,
  String condition = '小雨',
  DateTime? at,
}) {
  return WeatherData(
    city: city,
    temperatureC: temp,
    humidity: humidity,
    weatherCode: code,
    condition: condition,
    updatedAt: at ?? DateTime(2026, 12, 18, 9, 0),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ClockSettings defaults', () {
    test('keeps safe backward-compatible defaults', () {
      const s = ClockSettings();
      expect(s.allowAutoRotate, isFalse);
      expect(s.weatherEnabled, isTrue);
      expect(s.showYearProgress, isFalse);
      expect(s.weatherProvider, 'uapi');
      expect(s.weatherAutoLocate, isTrue);
      expect(s.weatherFontScale, 1.8);
      // 新增：自动刷新间隔默认 4 小时，语言默认简体中文。
      expect(s.weatherRefreshHours, 3);
      expect(s.languageCode, 'zh');
      expect(s.toolAccentColorValue, 0xFFFFFFFF);
      expect(s.rainbowSpeed, 0);
      expect(s.tickSoundEnabled, isFalse);
      // 本轮起网络自动对时默认开启，自定义日期时间默认关闭。
      expect(s.ntpAutoSync, isTrue);
      expect(s.ntpOffsetMs, 0);
      expect(s.customTimeEnabled, isFalse);
      expect(s.customTimeOffsetMs, 0);
      // 本轮默认：电池显示关闭；竖屏分层秒数开启；
      // 自动定时播报关闭但附带天气默认开启；音色默认机械；无定时播报点。
      expect(s.showBattery, isFalse);
      expect(s.portraitSplitSeconds, isTrue);
      expect(s.announceEnabled, isFalse);
      expect(s.announceWeather, isFalse);
      expect(s.announceDate, isFalse);
      expect(s.voiceFollowSystem, isTrue);
      expect(s.voiceOnlineFallback, isTrue);
      expect(s.tickSoundStyle, 0);
      expect(s.announceTimes, isEmpty);
    });

    test('copyWith keeps new fields when not overridden', () {
      const base = ClockSettings();
      final next = base.copyWith(showSeconds: false);
      expect(next.weatherRefreshHours, 3);
      expect(next.languageCode, 'zh');
      final changed = base.copyWith(
        weatherRefreshHours: 12,
        languageCode: 'en',
      );
      expect(changed.weatherRefreshHours, 12);
      expect(changed.languageCode, 'en');
    });
  });

  group('Rainbow display mode preference', () {
    test(
      'persists the smoke-flow mode without clamping it to old modes',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final service = SettingsService();
        final loaded = await service.load();
        await service.save(loaded.copyWith(rainbowSpeed: 2));
        final reloaded = await service.load();
        expect(reloaded.rainbowSpeed, 2);
      },
    );
  });

  group('Smoke-flow localization', () {
    test(
      'has a readable title and description in every supported language',
      () {
        for (final code in AppStrings.supportedCodes) {
          final strings = AppStrings(code);
          final title = strings.t('s_rainbow_smoke');
          final description = strings.t('s_rainbow_smoke_sub');
          expect(title, isNot('s_rainbow_smoke'), reason: code);
          expect(description, isNot('s_rainbow_smoke_sub'), reason: code);
          expect(title.trim(), isNotEmpty, reason: code);
          expect(description.trim(), isNotEmpty, reason: code);
          expect(
            title,
            isNot(contains(String.fromCharCode(0xFFFD))),
            reason: code,
          );
          expect(
            description,
            isNot(contains(String.fromCharCode(0xFFFD))),
            reason: code,
          );
        }
      },
    );
  });

  group('WeatherService refresh policy', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('makes zero requests when weatherEnabled is false', () async {
      final fake = _FakeWeatherProvider();
      final service = WeatherService(provider: fake);
      final res = await service.refresh(
        enabled: false,
        city: '北京',
        lat: 39.9,
        lon: 116.4,
      );
      expect(fake.callCount, 0);
      expect(res.data, isNull);
      expect(res.status, WeatherStatus.disabled);
    });

    test('walks the whole fallback chain until one provider answers', () async {
      final first = _FakeWeatherProvider();
      final second = _FakeWeatherProvider();
      final third = _FakeWeatherProvider(response: _sample());
      final service = WeatherService(
        provider: first,
        fallbacks: [second, third],
      );
      final res = await service.refresh(
        enabled: true,
        city: '深圳',
        lat: 22.5,
        lon: 114.1,
      );
      expect(first.callCount, 1);
      expect(second.callCount, 1);
      expect(third.callCount, 1);
      expect(res.status, WeatherStatus.updated);
      expect(res.data?.city, '深圳');
    });

    test('auto refresh honours the configured interval', () async {
      final fake = _FakeWeatherProvider(response: _sample(city: '北京'));
      final service = WeatherService(provider: fake);

      // 第一次自动刷新（间隔内无历史记录）→ 请求
      final first = await service.refresh(
        enabled: true,
        city: '北京',
        lat: 39.9,
        lon: 116.4,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 8, 0),
      );
      expect(fake.callCount, 1);
      expect(first.status, WeatherStatus.updated);

      // 2 小时后再次触发 → 未到间隔，不发请求
      final second = await service.refresh(
        enabled: true,
        city: '北京',
        lat: 39.9,
        lon: 116.4,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 10, 0),
      );
      expect(fake.callCount, 1);
      expect(second.status, WeatherStatus.intervalSkipped);
      expect(second.data?.city, '北京', reason: '应回落缓存');

      // 超过 4 小时后 → 允许再次请求
      final third = await service.refresh(
        enabled: true,
        city: '北京',
        lat: 39.9,
        lon: 116.4,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 12, 30),
      );
      expect(fake.callCount, 2);
      expect(third.status, WeatherStatus.updated);
    });

    test('cold start force bypasses the interval gate', () async {
      final fake = _FakeWeatherProvider(response: _sample());
      final service = WeatherService(provider: fake);
      await service.refresh(
        enabled: true,
        city: '深圳',
        lat: 22.5,
        lon: 114.1,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 9, 0),
      );
      expect(fake.callCount, 1);
      // 立刻再启动（force）→ 仍然请求，保证每次打开软件都有新数据
      await service.refresh(
        enabled: true,
        city: '深圳',
        lat: 22.5,
        lon: 114.1,
        force: true,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 9, 1),
      );
      expect(fake.callCount, 2);
    });

    test('manual refresh bypasses the interval and resets the timer', () async {
      final fake = _FakeWeatherProvider(response: _sample());
      final service = WeatherService(provider: fake);
      await service.refresh(
        enabled: true,
        city: '深圳',
        lat: 22.5,
        lon: 114.1,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 9, 0),
      );
      expect(fake.callCount, 1);
      await service.refresh(
        enabled: true,
        city: '深圳',
        lat: 22.5,
        lon: 114.1,
        manual: true,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 9, 30),
      );
      expect(fake.callCount, 2);
      // 手动刷新会重置计时：11:00 时距手动刷新不足 4 小时，不再请求
      final after = await service.refresh(
        enabled: true,
        city: '深圳',
        lat: 22.5,
        lon: 114.1,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 11, 0),
      );
      expect(fake.callCount, 2);
      expect(after.status, WeatherStatus.intervalSkipped);
    });

    test('failed refresh keeps cache and reports network fallback', () async {
      final ok = _FakeWeatherProvider(response: _sample(temp: 22.5));
      final okService = WeatherService(provider: ok);
      await okService.refresh(
        enabled: true,
        city: '北京',
        lat: 39.9,
        lon: 116.4,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 8, 0),
      );

      final failing = _FakeWeatherProvider();
      final failService = WeatherService(provider: failing);
      final res = await failService.refresh(
        enabled: true,
        city: '北京',
        lat: 39.9,
        lon: 116.4,
        manual: true,
        refreshHours: 4,
        nowOverride: DateTime(2026, 12, 18, 9, 0),
      );
      expect(failing.callCount, 1);
      expect(res.status, WeatherStatus.networkFailedWithCache);
      expect(res.data?.temperatureC, 22.5);
      expect(res.cacheTimeLabel, isNotNull);
    });

    test('does not reuse another city cache after switching city', () async {
      final beijing = _FakeWeatherProvider(response: _sample(city: '北京'));
      final beijingService = WeatherService(provider: beijing);
      await beijingService.refresh(
        enabled: true,
        city: '北京',
        lat: 39.9,
        lon: 116.4,
        autoLocate: false,
        manual: true,
        nowOverride: DateTime(2026, 12, 18, 8, 0),
      );

      final shanghaiFailing = _FakeWeatherProvider();
      final shanghaiService = WeatherService(provider: shanghaiFailing);
      final res = await shanghaiService.refresh(
        enabled: true,
        city: '上海',
        lat: 31.23,
        lon: 121.47,
        autoLocate: false,
        manual: true,
        nowOverride: DateTime(2026, 12, 18, 8, 30),
      );

      expect(shanghaiFailing.callCount, 1);
      expect(res.status, WeatherStatus.failed);
      expect(res.data, isNull, reason: '不能把北京缓存当作上海天气展示');
    });

    test('weather cache signature separates city and locate mode', () {
      final beijing = WeatherService.querySignature(
        providerId: 'uapi',
        city: '北京',
        lat: 39.9042,
        lon: 116.4074,
        autoLocate: false,
      );
      final shanghai = WeatherService.querySignature(
        providerId: 'uapi',
        city: '上海',
        lat: 31.2304,
        lon: 121.4737,
        autoLocate: false,
      );
      final auto = WeatherService.querySignature(
        providerId: 'uapi',
        city: '北京',
        lat: 39.9042,
        lon: 116.4074,
        autoLocate: true,
      );
      final metNo = WeatherService.querySignature(
        providerId: 'met_no',
        city: '北京',
        lat: 39.9042,
        lon: 116.4074,
        autoLocate: false,
      );

      expect(beijing, isNot(shanghai));
      expect(beijing, isNot(auto));
      expect(beijing, isNot(metNo));
    });

    test('failed refresh without cache reports failure', () async {
      final failing = _FakeWeatherProvider();
      final service = WeatherService(provider: failing);
      final res = await service.refresh(
        enabled: true,
        city: '上海',
        lat: 31.23,
        lon: 121.47,
        manual: true,
      );
      expect(res.status, WeatherStatus.failed);
      expect(res.data, isNull);
    });
  });

  group('MET Norway provider', () {
    test('maps symbol codes to WMO codes used by icons', () {
      expect(MetNoWeatherProvider.wmoFromSymbol('clearsky_day'), 0);
      expect(MetNoWeatherProvider.wmoFromSymbol('fair_night'), 1);
      expect(MetNoWeatherProvider.wmoFromSymbol('partlycloudy_day'), 2);
      expect(MetNoWeatherProvider.wmoFromSymbol('cloudy'), 3);
      expect(MetNoWeatherProvider.wmoFromSymbol('fog'), 45);
      expect(MetNoWeatherProvider.wmoFromSymbol('lightrain'), 61);
      expect(MetNoWeatherProvider.wmoFromSymbol('heavyrain'), 65);
      expect(MetNoWeatherProvider.wmoFromSymbol('lightsnow'), 71);
      expect(MetNoWeatherProvider.wmoFromSymbol('rainandthunder'), 95);
      expect(MetNoWeatherProvider.wmoFromSymbol('unknown_symbol'), 2);
    });

    test('builds a three-source chain with the selected source first', () {
      final service = createWeatherService(providerId: 'met_no');
      final chain = service.chain;
      expect(chain.length, 3);
      expect(chain.first, isA<MetNoWeatherProvider>());
      expect(chain.whereType<UapiWeatherProvider>().length, 1);
      expect(chain.whereType<OpenMeteoWeatherProvider>().length, 1);
    });
  });

  group('AppStrings', () {
    test('resolves every supported language without empty rows', () {
      const keys = ['settings_title', 'w_master', 'w_interval', 'ws_failed'];
      for (final code in AppStrings.supportedCodes) {
        final s = AppStrings(code);
        for (final key in keys) {
          expect(
            s.t(key).trim().isNotEmpty,
            isTrue,
            reason: 'missing $key for $code',
          );
        }
      }
    });

    test('replaces placeholders and falls back to the key when unknown', () {
      final s = AppStrings('en');
      expect(s.toastBright(65), contains('65'));
      expect(s.t('no_such_key'), 'no_such_key');
      expect(s.weatherIntervalCached(4, '12-18 09:00'), contains('4'));
      expect(s.condition('sunny'), 'Clear');
    });

    test('normalizes unknown or traditional locales', () {
      expect(AppStrings.normalize('xx'), 'zh');
      expect(
        AppStrings.fromLocale(
          const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        ),
        'zh_hant',
      );
      expect(AppStrings.fromLocale(const Locale('de')), 'de');
      expect(AppStrings.toLocale('zh_hant').scriptCode, 'Hant');
    });
  });

  group('DateFormatter localization', () {
    setUpAll(() async {
      await initializeDateFormatting();
    });

    test('every language renders weekday and date, lunar only in Chinese', () {
      final date = DateTime(2026, 12, 18);
      for (final code in AppStrings.supportedCodes) {
        final info = DateFormatter.buildDateInfo(date, languageCode: code);
        expect(info.weekday.trim().isNotEmpty, isTrue, reason: code);
        expect(info.gregorianDate.trim().isNotEmpty, isTrue, reason: code);
        if (code == 'zh' || code == 'zh_hant') {
          expect(info.lunarDate, contains('农历'), reason: code);
        } else {
          expect(info.lunarDate, isEmpty, reason: code);
          // 拉丁语系界面不应出现中文字符（日/韩本身使用汉字/谚文，单独放行）。
          if (code == 'en' || code == 'es' || code == 'fr' || code == 'de') {
            expect(
              RegExp(r'[\u4e00-\u9fa5]').hasMatch(info.weekday),
              isFalse,
              reason: '$code weekday should not contain Chinese: '
                  '${info.weekday}',
            );
            expect(
              RegExp(r'[\u4e00-\u9fa5]').hasMatch(info.gregorianDate),
              isFalse,
              reason: '$code date should not contain Chinese: '
                  '${info.gregorianDate}',
            );
          }
        }
      }
    });
  });

  group('resolveMicroWeatherKind', () {
    final dayTime = DateTime(2026, 12, 17, 14, 0);
    final nightTime = DateTime(2026, 12, 17, 22, 0);

    test(
      'maps UAPI codes (>=100) accurately without thunderstorm misclass',
      () {
        expect(
          resolveMicroWeatherKind(
            condition: '晴',
            weatherCode: 100,
            now: dayTime,
          ),
          MicroWeatherKind.sunny,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 100,
            now: dayTime,
          ),
          MicroWeatherKind.sunny,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 100,
            now: nightTime,
          ),
          MicroWeatherKind.clearNight,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 101,
            now: dayTime,
          ),
          MicroWeatherKind.partlyCloudy,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 104,
            now: dayTime,
          ),
          MicroWeatherKind.overcast,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 302,
            now: dayTime,
          ),
          MicroWeatherKind.thunderstorm,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 305,
            now: dayTime,
          ),
          MicroWeatherKind.lightRain,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 400,
            now: dayTime,
          ),
          MicroWeatherKind.snow,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 501,
            now: dayTime,
          ),
          MicroWeatherKind.fog,
        );
        expect(
          resolveMicroWeatherKind(
            condition: '',
            weatherCode: 502,
            now: dayTime,
          ),
          MicroWeatherKind.haze,
        );
      },
    );

    test('maps Open-Meteo WMO codes (0..99) accurately', () {
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 0, now: dayTime),
        MicroWeatherKind.sunny,
      );
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 2, now: nightTime),
        MicroWeatherKind.partlyCloudyNight,
      );
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 3, now: dayTime),
        MicroWeatherKind.overcast,
      );
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 45, now: dayTime),
        MicroWeatherKind.fog,
      );
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 61, now: dayTime),
        MicroWeatherKind.lightRain,
      );
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 63, now: dayTime),
        MicroWeatherKind.moderateRain,
      );
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 65, now: dayTime),
        MicroWeatherKind.heavyRain,
      );
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 71, now: dayTime),
        MicroWeatherKind.snow,
      );
      expect(
        resolveMicroWeatherKind(condition: '', weatherCode: 95, now: dayTime),
        MicroWeatherKind.thunderstorm,
      );
    });

    test('maps Open-Meteo describeWeatherCode output 1-to-1 to icons', () {
      final cases = <int, (String, MicroWeatherKind, DateTime)>{
        0: ('晴', MicroWeatherKind.sunny, dayTime),
        1: ('少云', MicroWeatherKind.partlyCloudy, dayTime),
        2: ('多云', MicroWeatherKind.partlyCloudyNight, nightTime),
        3: ('阴', MicroWeatherKind.overcast, dayTime),
        45: ('雾', MicroWeatherKind.fog, dayTime),
        48: ('浓雾', MicroWeatherKind.fog, dayTime),
        51: ('毛毛雨', MicroWeatherKind.lightRain, dayTime),
        56: ('冻毛毛雨', MicroWeatherKind.lightRain, dayTime),
        61: ('小雨', MicroWeatherKind.lightRain, dayTime),
        63: ('中雨', MicroWeatherKind.moderateRain, dayTime),
        65: ('大雨', MicroWeatherKind.heavyRain, dayTime),
        66: ('小冻雨', MicroWeatherKind.lightRain, dayTime),
        67: ('大冻雨', MicroWeatherKind.heavyRain, dayTime),
        71: ('小雪', MicroWeatherKind.snow, dayTime),
        73: ('中雪', MicroWeatherKind.snow, dayTime),
        75: ('大雪', MicroWeatherKind.snow, dayTime),
        77: ('雪粒', MicroWeatherKind.snow, dayTime),
        80: ('小阵雨', MicroWeatherKind.lightRain, dayTime),
        81: ('中阵雨', MicroWeatherKind.moderateRain, dayTime),
        82: ('大阵雨', MicroWeatherKind.heavyRain, dayTime),
        85: ('小阵雪', MicroWeatherKind.snow, dayTime),
        86: ('大阵雪', MicroWeatherKind.snow, dayTime),
        95: ('雷阵雨', MicroWeatherKind.thunderstorm, dayTime),
        96: ('雷雨伴冰雹', MicroWeatherKind.thunderstorm, dayTime),
        99: ('强雷雨', MicroWeatherKind.thunderstorm, dayTime),
      };
      cases.forEach((code, expected) {
        final label = WeatherData.describeWeatherCode(code);
        expect(label, expected.$1, reason: 'label mismatch for WMO $code');
        expect(
          resolveMicroWeatherKind(
            condition: label,
            weatherCode: code,
            now: expected.$3,
          ),
          expected.$2,
          reason: 'icon mismatch for WMO $code ($label)',
        );
      });
    });
  });

  group('WorldZoneOption', () {
    test('encodes, decodes, and formats UTC offsets cleanly', () {
      const zone = WorldZoneOption(
        id: 'custom:首尔:540',
        city: '首尔',
        offsetMinutes: 540,
      );
      expect(zone.offsetLabel, 'UTC+9');
      final decoded = WorldZoneOption.decode(zone.encode());
      expect(decoded?.city, '首尔');
      expect(decoded?.offsetMinutes, 540);
    });
  });
  test('system voice and date announcement settings persist', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final service = SettingsService();
    final initial = await service.load();
    final updated = initial.copyWith(
      announceDate: false,
      voiceFollowSystem: false,
      voiceOnlineFallback: false,
      weatherProvider: 'met_no',
    );
    await service.save(updated);
    final loaded = await service.load();
    expect(loaded.announceDate, isFalse);
    expect(loaded.voiceFollowSystem, isFalse);
    expect(loaded.voiceOnlineFallback, isFalse);
    expect(loaded.weatherProvider, 'met_no');
  });

  test(
    'voice locale follows app language when system following is disabled',
    () {
      final resolved = VoiceService.resolveLanguage(
        appLanguageCode: 'de',
        followSystem: false,
      );
      expect(resolved.textCode, 'de');
      expect(resolved.ttsTag, 'de-DE');
    },
  );

  test('online voice fallback respects user setting', () {
    expect(
      VoiceService.shouldUseRemoteFallback(
        languageMissing: true,
        userEnabled: true,
      ),
      isTrue,
    );
    expect(
      VoiceService.shouldUseRemoteFallback(
        languageMissing: true,
        userEnabled: false,
      ),
      isFalse,
    );
    expect(
      VoiceService.shouldUseRemoteFallback(
        languageMissing: false,
        userEnabled: true,
      ),
      isFalse,
    );
  });

  test('alert defaults are enabled with a 20-minute poll interval', () {
    const defaults = ClockSettings();
    expect(defaults.alertEnabled, isTrue);
    expect(defaults.alertPollMinutes, 20);
  });

  test(
    'legacy disabled alert is force-enabled once and later choice persists',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'clock_alert_enabled': false,
      });
      final service = SettingsService();

      final migrated = await service.load();
      expect(migrated.alertEnabled, isTrue);
      expect(migrated.alertPollMinutes, 20);

      await service.save(migrated.copyWith(alertEnabled: false));
      final afterUserDisable = await SettingsService().load();
      expect(afterUserDisable.alertEnabled, isFalse);
    },
  );
}
