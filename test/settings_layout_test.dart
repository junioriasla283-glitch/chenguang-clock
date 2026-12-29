import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/l10n/app_strings.dart';
import 'package:oled_landscape_clock/models/clock_settings.dart';
import 'package:oled_landscape_clock/screens/settings_screen.dart';
import 'package:oled_landscape_clock/services/audio_service.dart';
import 'package:oled_landscape_clock/services/voice_service.dart';
import 'package:oled_landscape_clock/widgets/gesture_ticker.dart';

/// 设置菜单分类与导航外观：分类归属、摘要正确性、左导航圆角、
/// 竖屏顶部筛选切换不产生上下回弹。
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget wrap(Size size, {String code = 'zh'}) {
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
          settings: const ClockSettings(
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

  Future<void> setSize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('分类命名对应真实内容：天气不再叫“时区”，快捷栏含显示元素', (
    tester,
  ) async {
    await setSize(tester, const Size(390, 844));
    const strings = AppStrings('zh');
    await tester.pumpWidget(wrap(const Size(390, 844)));
    await tester.pumpAndSettle();

    expect(strings.sectionShort('weather'), '天气预警');
    expect(strings.sectionShort('quick'), '显示与快捷');
    expect(strings.sectionShort('time'), '时间对时');
    expect(strings.sectionShort('face'), '表盘');
  });

  testWidgets('表盘摘要显示钟面样式，不再误用 24 小时制/显示秒', (tester) async {
    await setSize(tester, const Size(390, 844));
    const strings = AppStrings('zh');
    await tester.pumpWidget(wrap(const Size(390, 844)));
    await tester.pumpAndSettle();

    // 首页“表盘”卡片摘要应为当前钟面样式名。
    final faceCard = find.ancestor(
      of: find.text(strings.sectionShort('face')),
      matching: find.byType(InkWell),
    );
    expect(faceCard, findsWidgets);
    expect(
      find.descendant(
        of: faceCard.first,
        matching: find.text(strings.t('s_face_modern_mono')),
      ),
      findsOneWidget,
    );

    // “显示与快捷”摘要才承载 24 小时制与秒。
    final quickCard = find.ancestor(
      of: find.text(strings.sectionShort('quick')),
      matching: find.byType(InkWell),
    );
    final quickTexts = tester
        .widgetList<Text>(
          find.descendant(of: quickCard.first, matching: find.byType(Text)),
        )
        .map((t) => t.data ?? '')
        .join(' | ');
    expect(quickTexts.contains(strings.t('sum_24h')), isTrue);
  });

  testWidgets('横屏左导航有圆角，与右侧功能区外观统一', (tester) async {
    await setSize(tester, const Size(927, 421));
    await tester.pumpWidget(wrap(const Size(927, 421)));
    await tester.pumpAndSettle();

    final rail = find.byKey(const ValueKey<String>('settings-rail'));
    expect(rail, findsOneWidget);

    final container = tester.widget<Container>(rail);
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.borderRadius, isNotNull);
    expect(
      (decoration.borderRadius! as BorderRadius).topLeft.x,
      greaterThan(0),
    );
    expect(container.clipBehavior, isNot(Clip.none));
  });

  testWidgets('竖屏切换顶部筛选时卡片顶边不下移回弹', (tester) async {
    await setSize(tester, const Size(390, 844));
    const strings = AppStrings('zh');
    await tester.pumpWidget(wrap(const Size(390, 844)));
    await tester.pumpAndSettle();

    const target = 'appearance';
    final firstCard = find.ancestor(
      of: find.text(strings.sectionShort(target)).first,
      matching: find.byType(InkWell),
    );
    final beforeY = tester.getTopLeft(firstCard.first).dy;

    await tester.tap(find.text(strings.t('tab_appearance')));
    // 只要一帧就应到位，不经历 220ms 的收缩动画。
    await tester.pump();

    final afterY = tester.getTopLeft(firstCard.first).dy;
    expect((afterY - beforeY).abs() <= 1.0, isTrue,
        reason: '切换“外观”后首张卡片顶边应保持不动，实际 $beforeY → $afterY');

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 切到条目最少的“系统”（外观 2 项 → 系统 2 项，高度骤减），
    // 首张卡片仍须停在网格首格，不能先下移再上弹。
    await tester.tap(find.text(strings.t('tab_system')));
    await tester.pump();

    final systemFirst = find.ancestor(
      of: find.text(strings.sectionShort('quick')).first,
      matching: find.byType(InkWell),
    );
    final systemY = tester.getTopLeft(systemFirst.first).dy;
    expect((systemY - beforeY).abs() <= 1.0, isTrue,
        reason: '切到“系统”后首卡顶边应保持网格首格位置，实际 $beforeY → $systemY');

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  // —— 宽屏顶部快捷手势条 ——
  // 这三个用例锁住三件事：1）条子左右边缘必须和右栏内容列完全一致；
  // 2）滚动区必须顶到页面最上沿（不能被固定顶栏压出一段空带）；
  // 3）上滑时条子整条滚出视野，回顶再出现。

  testWidgets('宽屏顶部手势条与右栏内容左右边缘严格对齐', (tester) async {
    // 1200×800：平板判定成立，hPad = 32。
    await setSize(tester, const Size(1200, 800));
    await tester.pumpWidget(wrap(const Size(1200, 800)));
    await tester.pumpAndSettle();

    final ticker = find.byType(GestureTicker);
    expect(ticker, findsOneWidget, reason: '宽屏应显示顶部手势条');

    final content = find.byType(SingleChildScrollView).first;
    const hPad = 32.0;
    final tickerRect = tester.getRect(ticker);
    final contentRect = tester.getRect(content);

    expect(
      (tickerRect.left - (contentRect.left + hPad)).abs() < 0.5,
      isTrue,
      reason:
          '手势条左边应等于内容列左边 + $hPad，实际条 ${tickerRect.left} / 内容 ${contentRect.left}',
    );
    expect(
      (tickerRect.right - (contentRect.right - hPad)).abs() < 0.5,
      isTrue,
      reason:
          '手势条右边应等于内容列右边 - $hPad，实际条 ${tickerRect.right} / 内容 ${contentRect.right}',
    );

    // 与「时钟设置」标题同一水平中线（条内上下留白与标题行略有差异，放宽到 4px）。
    final titleRect = tester.getRect(find.text(const AppStrings('zh').settingsTitle));
    expect(
      (tickerRect.center.dy - titleRect.center.dy).abs() < 4.0,
      isTrue,
      reason: '手势条应与标题同一水平线，实际 ${tickerRect.center.dy} vs ${titleRect.center.dy}',
    );
  });

  testWidgets('滚动区顶到页面最上沿，不再被固定顶栏留出空带', (tester) async {
    await setSize(tester, const Size(1200, 800));
    await tester.pumpWidget(wrap(const Size(1200, 800)));
    await tester.pumpAndSettle();

    final contentRect = tester.getRect(find.byType(SingleChildScrollView).first);
    expect(
      contentRect.top.abs() < 0.5,
      isTrue,
      reason: '滚动区应从页面最上沿开始，实际 top=${contentRect.top}',
    );
  });

  testWidgets('上滑后手势条整条滚出视野，回顶再出现', (tester) async {
    await setSize(tester, const Size(1200, 800));
    await tester.pumpWidget(wrap(const Size(1200, 800)));
    await tester.pumpAndSettle();

    // 用分步移动模拟真实手指：一次性瞬移会让弹性和惯性算出异常速度。
    Future<void> fingerDrag(double dy) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(SingleChildScrollView).first),
      );
      const steps = 20;
      for (var i = 0; i < steps; i++) {
        await gesture.moveBy(Offset(0, dy / steps));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    final contentRect = tester.getRect(find.byType(SingleChildScrollView).first);
    expect(
      tester.getRect(find.byType(GestureTicker)).bottom,
      greaterThan(contentRect.top),
      reason: '刚进设置时手势条应可见',
    );

    await fingerDrag(-300);
    expect(
      tester.getRect(find.byType(GestureTicker)).bottom <= contentRect.top + 0.5,
      isTrue,
      reason: '上滑后手势条应整条滚出视野，把顶部让给菜单',
    );

    await fingerDrag(600);
    expect(
      tester.getRect(find.byType(GestureTicker)).bottom,
      greaterThan(contentRect.top),
      reason: '滑回顶部后手势条应重新出现',
    );

    expect(tester.takeException(), isNull);
  });
}
