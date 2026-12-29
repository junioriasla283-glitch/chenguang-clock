import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/services/settings_service.dart';

void main() {
  group('天气动态壁纸默认开启迁移', () {
    test('全新安装默认开启', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final settings = await SettingsService().load();
      expect(settings.weatherWallpaperEnabled, isTrue);
    });

    test('老设备持久化的关闭态 false 升级后一次性同步为开启', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'clock_weather_wallpaper_enabled': false,
      });
      final settings = await SettingsService().load();
      expect(settings.weatherWallpaperEnabled, isTrue);
    });

    test('同步完成后用户手动关闭在后续启动中保留', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final service = SettingsService();

      final first = await service.load();
      expect(first.weatherWallpaperEnabled, isTrue);

      await service.save(first.copyWith(weatherWallpaperEnabled: false));

      final reloaded = await service.load();
      expect(reloaded.weatherWallpaperEnabled, isFalse);
    });
  });
}
