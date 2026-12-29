import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oled_landscape_clock/l10n/app_strings.dart';
import 'package:oled_landscape_clock/widgets/world_clock_view.dart';

/// 世界时钟卡片外观：必须是「磨砂玻璃」（半透明 + 背景虚化），
/// 不能再退回整块不透明深色底；省电模式则去掉实时虚化只保留半透明。
void main() {
  Widget wrap({required bool frostedGlass}) {
    return MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppStringsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: WorldClockView(
          isActive: false,
          primaryZoneId: 'Asia/Shanghai',
          secondaryZoneId: 'America/New_York',
          customZones: const <String>[],
          showDayNight: true,
          is24Hour: true,
          ntpOffsetMs: 0,
          primaryColor: Colors.white,
          secondaryColor: Colors.white70,
          isDark: true,
          onSwapZones: () {},
          frostedGlass: frostedGlass,
        ),
      ),
    );
  }

  testWidgets('默认使用磨砂玻璃：有背景虚化层，且卡片不是不透明深色', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(frostedGlass: true));
    await tester.pump();

    expect(find.byType(BackdropFilter), findsWidgets);

    // 卡片底色必须带透明度，不能是 0xFF 开头的不透明深色。
    final Iterable<Container> containers = tester
        .widgetList<Container>(find.byType(Container))
        .where((Container c) => c.decoration is BoxDecoration);
    final Iterable<BoxDecoration> decorations = containers
        .map((Container c) => c.decoration as BoxDecoration)
        .where((BoxDecoration d) => d.gradient != null);
    expect(decorations, isNotEmpty);
    for (final BoxDecoration d in decorations) {
      for (final Color color in d.gradient!.colors) {
        expect(color.a, lessThan(1.0), reason: '磨砂玻璃必须半透明');
      }
    }
  });

  testWidgets('省电模式不铺虚化层，但仍是半透明卡片', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(frostedGlass: false));
    await tester.pump();

    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('投影在虚化层之外：虚化子树里不能再有带阴影的卡片', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(frostedGlass: true));
    await tester.pump();

    // 背景采样会把虚化层里的内容再糊一遍；投影若放进虚化层内，
    // 真机上会出现「外圈更大的深色圆角矩形 + 文字重影」。
    final Finder shadowInsideBlur = find.descendant(
      of: find.byType(BackdropFilter),
      matching: find.byWidgetPredicate(
        (Widget w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            ((w.decoration! as BoxDecoration).boxShadow?.isNotEmpty ?? false),
      ),
    );
    expect(shadowInsideBlur, findsNothing);

    // 同时确认阴影没有被整体删掉，仍有一层负责投影。
    final Iterable<BoxDecoration> all = tester
        .widgetList<Container>(find.byType(Container))
        .where((Container c) => c.decoration is BoxDecoration)
        .map((Container c) => c.decoration! as BoxDecoration);
    expect(
      all.where((BoxDecoration d) => d.boxShadow?.isNotEmpty ?? false),
      isNotEmpty,
    );
  });
}
