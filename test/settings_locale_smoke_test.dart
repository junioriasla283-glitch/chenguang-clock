import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/l10n/app_strings.dart';
import 'package:oled_landscape_clock/models/clock_settings.dart';
import 'package:oled_landscape_clock/screens/settings_screen.dart';
import 'package:oled_landscape_clock/services/audio_service.dart';
import 'package:oled_landscape_clock/services/voice_service.dart';

/// 逐语言、逐尺寸打开全部设置分类，捕获长文案（德语/西语/法语）
/// 在窄屏二级页与平板主从布局上的布局溢出。
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  // v105：导航收敛为 8 大系列；“显示”合并了亮度字号（scale），
  // “时间与报时”合并了闹钟语音（alarm），进入系列后连续展示。
  const ids = <String>[
    'appearance',
    'face',
    'color',
    'wallpaper',
    'weather',
    'time',
    'quick',
    'general',
  ];

  Widget wrap(String code, Size size, {ClockSettings? settings}) {
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        locale: AppStrings.toLocale(code),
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
        home: SettingsScreen(
          settings: settings ??
              const ClockSettings(
                announceEnabled: true,
                hourlyVoice: true,
              ),
          voiceService: VoiceService(),
          audioService: AudioService(),
          onLiveChanged: (_) {},
        ),
      ),
    );
  }

  for (final code in AppStrings.supportedCodes) {
    for (final size in const <Size>[
      Size(390, 844),
      Size(820, 1180),
      Size(1280, 800),
    ]) {
      testWidgets(
        'settings $code ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          final strings = AppStrings(code);
          final isWide = size.width >= 800 && size.shortestSide >= 600;

          await tester.pumpWidget(wrap(code, size));
          await tester.pumpAndSettle();

          for (final id in ids) {
            final label = strings.sectionShort(id);
            final category = find.text(label);
            expect(
              category,
              findsWidgets,
              reason: 'category $id should be visible in $code',
            );

            await tester.ensureVisible(category.first);
            await tester.pumpAndSettle();
            await tester.tap(category.first, warnIfMissed: false);
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'section $id overflowed in $code',
            );

            if (!isWide) {
              await tester.tap(find.byIcon(Icons.arrow_back_rounded));
              await tester.pumpAndSettle();
              expect(
                find.text(label),
                findsWidgets,
                reason: 'should return to category home after $id',
              );
            }
          }
        },
      );
    }
  }

  testWidgets('portrait seconds setting belongs to time display category', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const strings = AppStrings('zh');

    await tester.pumpWidget(wrap('zh', const Size(390, 844)));
    await tester.pumpAndSettle();

    await tester.tap(find.text(strings.sectionShort('quick')));
    await tester.pumpAndSettle();
    // 在真正的设置行 ListTile 内断言标题，避免匹配到图标/说明等其他节点。
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text(strings.t('s_portrait_split_title')),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    // “时间与报时”系列同时包含时区校准与闹钟语音，但不含竖屏分屏设置。
    await tester.tap(find.text(strings.sectionShort('time')));
    await tester.pumpAndSettle();
    expect(find.text(strings.t('s_portrait_split_title')), findsNothing);
  });

  testWidgets('landscape phone uses left rail master-detail', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(927, 421);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const strings = AppStrings('zh');

    await tester.pumpWidget(wrap('zh', const Size(927, 421)));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('settings-rail')),
      findsOneWidget,
      reason: '横屏宽手机应使用左侧导航主从布局',
    );

    for (final id in ids) {
      final label = strings.sectionShort(id);
      final item = find.text(label).last;
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'rail $id overflowed');
    }
  });

  testWidgets('portrait phone keeps category home without rail', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap('zh', const Size(390, 844)));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('settings-rail')),
      findsNothing,
      reason: '竖屏窄手机仍使用分类首页，不显示常驻左导航',
    );
  });

  testWidgets('系列短名改为「显示与快捷」「天气预警」，旧名不再出现', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap('zh', const Size(390, 844)));
    await tester.pumpAndSettle();

    expect(find.text('显示与快捷'), findsWidgets);
    expect(find.text('天气预警'), findsWidgets);
    expect(find.text('时间快捷栏'), findsNothing);
    expect(find.text('天气时区'), findsNothing);
  });

  testWidgets('表盘卡片摘要显示钟面样式；24小时/秒摘要归显示与快捷', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const strings = AppStrings('zh');

    await tester.pumpWidget(
      wrap(
        'zh',
        const Size(390, 844),
        settings: const ClockSettings(
          fontStyle: 0,
          is24Hour: true,
          showSeconds: true,
          announceEnabled: true,
          hourlyVoice: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    Finder cardOf(String id) {
      final title = find.text(strings.sectionShort(id)).first;
      return find.ancestor(of: title, matching: find.byType(InkWell)).first;
    }

    final faceTitle = find.text(strings.sectionShort('face')).first;
    await tester.ensureVisible(faceTitle);
    await tester.pumpAndSettle();

    final faceCard = cardOf('face');
    expect(
      find.descendant(
        of: faceCard,
        matching: find.text(strings.t('s_face_modern_mono')),
      ),
      findsOneWidget,
      reason: '表盘摘要应显示当前钟面样式名',
    );
    expect(
      find.descendant(
        of: faceCard,
        matching: find.textContaining(strings.t('sum_24h')),
      ),
      findsNothing,
      reason: '24小时制不属于表盘系列，不应出现在表盘摘要',
    );

    final quickCard = cardOf('quick');
    expect(
      find.descendant(
        of: quickCard,
        matching: find.textContaining(strings.t('sum_24h')),
      ),
      findsOneWidget,
      reason: '24小时制/秒仍由「显示与快捷」系列管理并在其摘要体现',
    );
  });
}
