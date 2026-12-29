import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/models/clock_settings.dart';
import 'package:oled_landscape_clock/services/settings_service.dart';

void main() {
  group('时钟主体字号默认最大 130%', () {
    test('模型默认值与“恢复默认设置”使用的 ClockSettings() 均为 1.3', () {
      expect(const ClockSettings().fontScale, 1.3);
    });

    test('全新安装读取为 1.3', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final s = await SettingsService().load();
      expect(s.fontScale, 1.3);
    });

    test('老设备持久化的旧档位 1.0 升级后一次性对齐到 1.3', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'clock_font_scale': 1.0,
      });
      final s = await SettingsService().load();
      expect(s.fontScale, 1.3);
    });

    test('迁移完成后用户手动调小的字号在后续启动中保留', () async {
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
