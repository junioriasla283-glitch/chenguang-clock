import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/services/settings_service.dart';

void main() {
  group('时钟主体字号默认 130% 迁移', () {
    test('全新安装默认 130%', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final settings = await SettingsService().load();
      expect(settings.fontScale, 1.3);
    });

    test('老设备持久化的 100% 升级后一次性对齐到 130%', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'clock_font_scale': 1.0,
        // 历史标记已写入，说明 v1.32.12 那次迁移早已跑过，旧值才会留在 1.0。
        'clock_font_max_default_v122': true,
      });
      final settings = await SettingsService().load();
      expect(settings.fontScale, 1.3);
    });

    test('对齐完成后用户手动调小在后续启动中保留', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final service = SettingsService();

      final first = await service.load();
      expect(first.fontScale, 1.3);

      await service.save(first.copyWith(fontScale: 0.9));

      final reloaded = await service.load();
      expect(reloaded.fontScale, 0.9);
    });
  });
}
