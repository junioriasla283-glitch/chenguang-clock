import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/l10n/app_strings.dart';
import 'package:oled_landscape_clock/services/app_update_service.dart';
import 'package:oled_landscape_clock/widgets/app_update_widgets.dart';

/// 更新弹窗布局守卫：更新说明写长以后，按钮不允许被顶出屏幕。
/// 之前的 bug：说明一长，弹窗整列超过屏幕高度，"立即下载"被挤到屏幕外，
/// 点它没有任何反应（已经画到卡片外面，点不到）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const UpdateInfo info = UpdateInfo(
    versionCode: 187,
    versionName: '2.16.14',
    apkUrl: 'https://example.com/a.apk',
    fileSize: 23212599,
    sha256: 'abc',
    publishedAt: '2026-12-29',
    forceUpdate: false,
    minSupportedCode: 0,
    releaseNotes: <String, String>{
      'zh': '本次更新：\n'
          '• 第一条测试说明，写得比较长，用来把弹窗撑高一些\n'
          '• 第二条测试说明\n'
          '• 第三条测试说明\n'
          '• 第四条测试说明\n'
          '• 第五条测试说明\n'
          '• 第六条测试说明\n'
          '• 第七条测试说明\n'
          '• 第八条测试说明\n'
          '• 第九条测试说明\n'
          '• 第十条测试说明',
    },
  );

  Widget wrap(Size size) {
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        locale: AppStrings.toLocale('zh'),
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
        home: const Scaffold(body: SizedBox.expand()),
      ),
    );
  }

  Future<void> setSize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('说明很长时，下载按钮仍在屏幕内且可点', (tester) async {
    // 真实翻车场景是手机横屏当桌面钟：屏幕高度只有 300 多 dp。
    await setSize(tester, const Size(800, 360));
    await tester.pumpWidget(wrap(const Size(800, 360)));
    await tester.pumpAndSettle();

    showUpdateDialog(tester.element(find.byType(Scaffold)), info: info);
    await tester.pumpAndSettle();

    // 没有溢出报错
    expect(tester.takeException(), isNull);

    final String download = const AppStrings('zh').t('upd_download');
    final Finder button = find.text(download);
    expect(button, findsOneWidget);

    final Rect rect = tester.getRect(button);
    expect(rect.bottom, lessThanOrEqualTo(360), reason: '按钮被顶出屏幕底部了');
    expect(rect.top, greaterThanOrEqualTo(0));

    // 按钮中心点必须能被命中（之前是画到卡片外，点不着）
    final Offset center = tester.getCenter(button);
    expect(tester.hitTestOnBinding(center).path.isNotEmpty, isTrue);
  });

  testWidgets('说明超长时，中间区域滚动而按钮固定可见', (tester) async {
    await setSize(tester, const Size(760, 330));
    await tester.pumpWidget(wrap(const Size(760, 330)));
    await tester.pumpAndSettle();

    final UpdateInfo longInfo = UpdateInfo(
      versionCode: info.versionCode,
      versionName: info.versionName,
      apkUrl: info.apkUrl,
      fileSize: info.fileSize,
      sha256: info.sha256,
      publishedAt: info.publishedAt,
      forceUpdate: false,
      minSupportedCode: 0,
      releaseNotes: <String, String>{
        'zh': List<String>.generate(
          30,
          (int i) => '• 第 ${i + 1} 条很长的更新说明，用来模拟极端情况',
        ).join('\n'),
      },
    );

    showUpdateDialog(tester.element(find.byType(Scaffold)), info: longInfo);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final Rect rect =
        tester.getRect(find.text(const AppStrings('zh').t('upd_download')));
    expect(rect.bottom, lessThanOrEqualTo(330));
    expect(
        tester
            .getCenter(find.text(const AppStrings('zh').t('upd_download')))
            .dy,
        lessThan(330));
  });

  testWidgets('完整说明优先：短摘要与长说明同时给，弹窗显示长的', (tester) async {
    await setSize(tester, const Size(800, 360));
    await tester.pumpWidget(wrap(const Size(800, 360)));
    await tester.pumpAndSettle();

    const UpdateInfo both = UpdateInfo(
      versionCode: 188,
      versionName: '2.16.15',
      apkUrl: 'https://example.com/a.apk',
      fileSize: 23212683,
      sha256: 'abc',
      publishedAt: '2026-12-29',
      forceUpdate: false,
      minSupportedCode: 0,
      releaseNotes: <String, String>{'zh': '短摘要一行'},
      releaseNotesFull: <String, String>{
        'zh': '• 第一条完整说明\n• 第二条完整说明\n• 第三条完整说明\n• 第四条完整说明',
      },
    );

    showUpdateDialog(tester.element(find.byType(Scaffold)), info: both);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('第四条完整说明', findRichText: true), findsOneWidget);
    expect(find.textContaining('短摘要一行', findRichText: true), findsNothing);
    // 完整说明给了，就不该再引导跳网页
    expect(find.text(const AppStrings('zh').t('upd_notes_full')), findsNothing);
    // 长说明下按钮依然在屏幕里
    final Rect rect =
        tester.getRect(find.text(const AppStrings('zh').t('upd_download')));
    expect(rect.bottom, lessThanOrEqualTo(360));
  });
}
