import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oled_landscape_clock/l10n/app_strings.dart';
import 'package:oled_landscape_clock/services/alert_service.dart';
import 'package:oled_landscape_clock/widgets/hud_density.dart';
import 'package:oled_landscape_clock/widgets/micro_alert_icon.dart';

Widget _host(Widget child, {String locale = 'zh', bool dark = true}) {
  return MaterialApp(
    locale: AppStrings.toLocale(locale),
    supportedLocales: const <Locale>[
      Locale('zh'),
      Locale('zh', 'TW'),
      Locale('en'),
      Locale('ja'),
      Locale('ko'),
      Locale('es'),
      Locale('fr'),
      Locale('de'),
    ],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      AppStringsDelegate(),
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: dark ? ThemeData.dark() : ThemeData.light(),
    home: Scaffold(
      backgroundColor: dark ? Colors.black : Colors.white,
      body: Center(child: child),
    ),
  );
}

WeatherAlert _alert(String headline, AlertLevel level, {String id = 'a'}) {
  return WeatherAlert(
    id: id,
    headline: headline,
    description: '',
    level: level,
    distanceKm: 10,
  );
}

void main() {
  group('预警标签尺寸与预算', () {
    test('字号 / 间距随缩放档位变化并 clamp', () {
      expect(alertLabelFontSize(1.0), 10.0);
      expect(alertLabelFontSize(1.8), closeTo(18.0, 1e-9));
      expect(alertLabelFontSize(0.1), 8.0); // 下限 0.8
      expect(alertLabelFontSize(9.0), 25.0); // 上限 2.5
      expect(alertLabelGap(1.8), closeTo(5.76, 1e-9));
    });

    test('名称宽度预算计入顶部密度，同等空间会更快隐藏锁定按钮', () {
      const wide = 520.0;
      final iconsOnly = resolveHudDensity(
        availableWidth: wide,
        scale: 1.4,
        weatherVisible: true,
        alertVisible: true,
      );
      final withLabels = resolveHudDensity(
        availableWidth: wide,
        scale: 1.4,
        weatherVisible: true,
        alertVisible: true,
        alertExtraWidth: 140,
      );
      // 加标签后占用的空间不能更少；在窄窗口下应更早让位。
      expect(withLabels.showLock, isFalse);
      expect(iconsOnly.showLock, isTrue);

      final w = alertLabelReserveWidth(
        <WeatherAlert>[
          _alert('台风红色预警', AlertLevel.red),
          _alert('暴雨橙色预警', AlertLevel.orange, id: 'b'),
        ],
        1.8,
      );
      expect(w, greaterThan(0));
      expect(alertLabelReserveWidth(const <WeatherAlert>[], 1.8), 0);
    });
  });

  group('预警图标 + 灾害名称（方案 A）', () {
    testWidgets('显示台风名称与右上角数量角标，颜色跟随红色预警', (tester) async {
      await tester.pumpWidget(_host(
        WeatherAlertIconStrip(
          alerts: <WeatherAlert>[
            _alert('某市气象台发布台风红色预警', AlertLevel.red),
            _alert('某区气象台发布台风红色预警', AlertLevel.red, id: 'b'),
          ],
          scale: 1.0,
          isDark: true,
          redNightVision: false,
          powerSavingMode: false,
        ),
      ));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('台风'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);

      final label = tester.widget<Text>(find.text('台风'));
      expect(
          label.style?.color, alertLevelAccent(AlertLevel.red, isDark: true));
      expect(label.style?.fontSize, 10.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('多类型一行全显：各自名称与等级色，不再折叠 +N', (tester) async {
      await tester.pumpWidget(_host(
        WeatherAlertIconStrip(
          alerts: <WeatherAlert>[
            _alert('台风红色预警', AlertLevel.red),
            _alert('暴雨橙色预警', AlertLevel.orange, id: 'b'),
            _alert('大风黄色预警', AlertLevel.yellow, id: 'c'),
          ],
          scale: 1.8,
          isDark: true,
          redNightVision: false,
          powerSavingMode: false,
        ),
      ));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('台风'), findsOneWidget);
      expect(find.text('暴雨'), findsOneWidget);
      expect(find.text('大风'), findsOneWidget); // 全部类型都显示
      expect(find.text('+1'), findsNothing); // 不再折叠

      final rain = tester.widget<Text>(find.text('暴雨'));
      expect(
        rain.style?.color,
        alertLevelAccent(AlertLevel.orange, isDark: true),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('长词地质灾害在八国语言下不溢出，纯图标动效仍挂载', (tester) async {
      await tester.pumpWidget(_host(
        WeatherAlertIconStrip(
          alerts: <WeatherAlert>[
            _alert('地质灾害红色预警', AlertLevel.red),
          ],
          scale: 2.5,
          isDark: true,
          redNightVision: false,
          powerSavingMode: false,
        ),
        locale: 'en',
      ));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Geohazard'), findsOneWidget);
      // 单条无数量角标，但动效图层（双圈 CustomPaint + 辉光）仍在树中。
      expect(find.byType(MicroAlertIcon), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('浅色主题白色预警使用深灰可读色', (tester) async {
      await tester.pumpWidget(_host(
        WeatherAlertIconStrip(
          alerts: <WeatherAlert>[
            _alert('大雾白色预警', AlertLevel.white),
          ],
          scale: 1.0,
          isDark: false,
          redNightVision: false,
          powerSavingMode: false,
        ),
        dark: false,
      ));
      await tester.pump(const Duration(milliseconds: 600));

      final label = tester.widget<Text>(find.text('大雾'));
      expect(
        label.style?.color,
        alertLevelAccent(AlertLevel.white, isDark: false),
      );
      expect(label.style?.color, const Color(0xFF475569));
    });

    testWidgets('关闭名称时仅显示图标：名称隐藏、数量角标保留', (tester) async {
      await tester.pumpWidget(_host(
        WeatherAlertIconStrip(
          showLabels: false,
          alerts: <WeatherAlert>[
            _alert('台风红色预警', AlertLevel.red),
            _alert('某区台风红色预警', AlertLevel.red, id: 'b'),
            _alert('暴雨橙色预警', AlertLevel.orange, id: 'c'),
            _alert('大风黄色预警', AlertLevel.yellow, id: 'd'),
            _alert('大雾白色预警', AlertLevel.white, id: 'e'),
          ],
          scale: 1.0,
          isDark: true,
          redNightVision: false,
          powerSavingMode: false,
        ),
      ));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('台风'), findsNothing); // 外部判定拥挤，关闭名称
      expect(find.text('2'), findsOneWidget); // 同类聚合角标仍在
      expect(find.byType(MicroAlertIcon), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
