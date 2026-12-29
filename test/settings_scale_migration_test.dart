import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/services/settings_service.dart';

void main() {
  group('Weather HUD scale 180 default migration', () {
    test('全新安装默认缩放为 1.8（180%），不再被旧迁移写成 2.0', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final settings = await SettingsService().load();
      expect(settings.weatherFontScale, 1.8);
    });

    test('已持久化的旧档位 1.7（170%）升级后一次性对齐到 1.8', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'clock_weather_font_scale': 1.7,
      });
      final settings = await SettingsService().load();
      expect(settings.weatherFontScale, 1.8);
    });

    test('迁移完成后用户手动调整的值在后续启动中保留，不被再次覆盖', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final service = SettingsService();

      // 首次启动：执行一次性 180 迁移并写入迁移标记。
      final first = await service.load();
      expect(first.weatherFontScale, 1.8);

      // 用户手动拖到 1.3 并保存。
      await service.save(first.copyWith(weatherFontScale: 1.3));

      // 再次启动：迁移标记已存在，必须保留用户的 1.3。
      final reloaded = await service.load();
      expect(reloaded.weatherFontScale, 1.3);
    });
  });
}
