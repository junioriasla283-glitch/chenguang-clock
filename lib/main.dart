import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'l10n/app_strings.dart';
import 'models/clock_settings.dart';
import 'screens/clock_screen.dart';
import 'screens/privacy_consent_page.dart';
import 'services/app_log.dart';
import 'services/privacy_consent_service.dart';
import 'services/settings_service.dart';
import 'services/wallpaper_storage_service.dart';
import 'services/weather_media_repository.dart';
import 'widgets/app_update_widgets.dart';

Future<void> applyOrientation(bool allowAutoRotate) async {
  if (allowAutoRotate) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
    ]);
  } else {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }
}

/// 全局错误兜底：框架异常与"发出去没人管"的异步异常，一律写进本地日志。
///
/// 只记录到本地文件，不做后台自动上报（上传仅在你点“一键上传日志”时发生）。
/// 没有它，正式版里出错等于没发生，用户只会说
/// "某个功能突然不好使了"，这边一点线索都拿不到。
void _installErrorGuards() {
  final AppLog log = AppLog.instance;
  final void Function(FlutterErrorDetails)? previous = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    previous?.call(details);
    log.errorWithStack(
      'flutter',
      details.exceptionAsString(),
      details.exception,
      details.stack,
    );
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    log.errorWithStack('async', '$error', error, stack);
    return true; // 已记录，视为处理过，别让进程直接挂掉。
  };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 先让日志可用、装上全局兜底，之后任何环节出错都能在本机留下线索。
  await AppLog.instance.init();
  // 版本号以系统里真实安装的为准，避免“装完还提示有新版本”的死循环。
  await AppLog.syncRuntimeVersion();
  _installErrorGuards();

  // 本地化日期数据（星期/月份）一次性载入，避免运行时按需初始化造成卡顿。
  await initializeDateFormatting();

  final settingsService = SettingsService();
  final initialSettings = await settingsService.load();

  // 清掉上几版可能留下的孤儿壁纸（裁剪后没存进设置、删设置项时文件删除失败）。
  // 纯本地文件操作、不联网，不影响首屏；失败也只记日志。
  unawaited(
    WallpaperStorageService.pruneOrphanFiles(
      referencedLandscape: initialSettings.wallpaperLandscapePaths.toSet(),
      referencedPortrait: initialSettings.wallpaperPortraitPaths.toSet(),
    ),
  );

  // 隐私同意状态必须在任何天气/定位/素材网络请求前就绪。
  await PrivacyConsentService.instance.init();

  await applyOrientation(initialSettings.allowAutoRotate);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(
    OledClockApp(
      initialSettings: initialSettings,
      settingsService: settingsService,
    ),
  );

  // 首次启动时这一句跑在隐私门还没被点「同意」之前，会直接返回；
  // 所以必须再挂一个监听：用户一点同意就立刻补一次素材同步。
  PrivacyConsentService.instance.addListener(_onConsentChangedForMedia);
  unawaited(_syncWeatherVideosOnLaunch());
  // 桌面时钟经常一挂好几天，光靠启动那次不够：每小时轻点一下，
  // 真正的联网核对仍按自然日只做一次，没到点直接返回、不耗流量。
  Timer.periodic(const Duration(hours: 1), (_) {
    unawaited(_syncWeatherVideosOnLaunch(delayed: false));
  });
}

/// 同意状态变化时补触发素材同步。
///
/// 不加速这段，首装用户点完「同意并继续」后要等整点巡检才会下载天气视频，
/// 表现就是「首次启动没有动态天气背景」。
void _onConsentChangedForMedia() {
  if (!PrivacyConsentService.instance.accepted) return;
  AppLog.instance.info('media', '隐私同意后立即补同步素材');
  unawaited(_syncWeatherVideosOnLaunch(delayed: false));
}

/// 同步天气素材：拉云端清单 → 以云端为准清理 → 只补本地缺的片段。
///
/// - [delayed] 为 true 时先等 5 秒，避免和首屏渲染抢资源；
/// - 核对按自然日节流：当天已经核对成功过，这里会立刻返回、不发请求；
/// - 已在本地缓存（大小校验通过）的片段跳过，不重复耗流量；
/// - 离线或拉取失败时静默跳过，不打扰使用。
Future<void> _syncWeatherVideosOnLaunch({bool delayed = true}) async {
  if (_mediaSyncing) return; // 启动、同意回调、整点巡检可能同时触发
  _mediaSyncing = true;
  try {
    if (!PrivacyConsentService.instance.accepted) return;
    if (delayed) await Future<void>.delayed(const Duration(seconds: 5));
    // 等待期间用户可能在隐私门选择了基础模式。
    if (!PrivacyConsentService.instance.accepted) return;
    final WeatherMediaRepository repo = WeatherMediaRepository.instance;
    await repo.start(); // 载入本地清单 + 扫描本地缓存
    // 等最新云端清单（启动时发起的那次会复用）；未到新的一天则直接跳过。
    await repo.refreshRemoteManifest();
    await repo.pruneToManifest(); // 云端已删除的片段，本地真删
    await repo.prefetchAll(); // 只排队下载缺失片段
    AppLog.instance.info(
      'media',
      '素材核对完成 v${repo.manifestVersion} 已下载 ${repo.readyClipCount}/${repo.totalClipCount}',
    );
  } catch (e) {
    // 同步失败不影响启动，下次启动、整点巡检或「素材自检」会继续补齐。
    AppLog.instance.error('media', '启动同步素材失败', e);
  } finally {
    _mediaSyncing = false;
  }
}

bool _mediaSyncing = false;

class OledClockApp extends StatefulWidget {
  final ClockSettings initialSettings;
  final SettingsService settingsService;

  const OledClockApp({
    super.key,
    required this.initialSettings,
    required this.settingsService,
  });

  @override
  State<OledClockApp> createState() => _OledClockAppState();
}

class _OledClockAppState extends State<OledClockApp> {
  late int _themeModeIndex;
  late String _languageCode;

  /// 撤回同意后重新同意时，从磁盘重新读取设置，而不是沿用启动时的旧快照；
  /// [_clockGeneration] 作为 Key 强制重建时钟页，保证旧 State 不残留。
  ClockSettings? _reloadedSettings;
  int _clockGeneration = 0;
  bool _reloadingSettings = false;

  /// 上一次同意状态是否停留在“隐私门未知态”。只在 未知→已同意 时重载，
  /// 避免应用内从“仅基础模式”转为同意时无谓重建时钟页。
  bool _wasUnknown = true;

  @override
  void initState() {
    super.initState();
    _themeModeIndex = widget.initialSettings.themeMode;
    _languageCode = AppStrings.normalize(widget.initialSettings.languageCode);
    final consent = PrivacyConsentService.instance;
    _wasUnknown = consent.unknown;
    consent.addListener(_onConsentForSettingsReload);
  }

  @override
  void dispose() {
    PrivacyConsentService.instance.removeListener(
      _onConsentForSettingsReload,
    );
    super.dispose();
  }

  void _onConsentForSettingsReload() {
    final consent = PrivacyConsentService.instance;
    if (consent.unknown) {
      _wasUnknown = true;
      return;
    }
    if (consent.accepted && _wasUnknown) {
      _wasUnknown = false;
      unawaited(_reloadSettingsAfterReconsent());
    } else {
      _wasUnknown = false;
    }
  }

  Future<void> _reloadSettingsAfterReconsent() async {
    if (!mounted) return;
    setState(() => _reloadingSettings = true);
    try {
      final fresh = await widget.settingsService.load();
      if (!mounted) return;
      setState(() {
        _reloadedSettings = fresh;
        _themeModeIndex = fresh.themeMode;
        _languageCode = AppStrings.normalize(fresh.languageCode);
        _clockGeneration++;
        _reloadingSettings = false;
      });
    } catch (e) {
      AppLog.instance.warn('settings', '重新同意后重载设置失败', e);
      if (!mounted) return;
      // 读盘失败时退回启动快照，不让用户卡在加载页。
      setState(() {
        _reloadedSettings = widget.initialSettings;
        _clockGeneration++;
        _reloadingSettings = false;
      });
    }
  }

  ThemeMode get _themeMode {
    switch (_themeModeIndex) {
      case 1:
        return ThemeMode.dark;
      case 2:
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (ctx) => AppStrings.of(ctx).t('app_name'),
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      locale: AppStrings.toLocale(_languageCode),
      supportedLocales:
          AppStrings.supportedCodes.map(AppStrings.toLocale).toList(),
      localizationsDelegates: const [
        AppStringsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFFFFFFF),
        colorScheme: const ColorScheme.light(
          surface: Color(0xFFF7F7F7),
          primary: Color(0xFF111111),
        ),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF000000),
        colorScheme: const ColorScheme.dark(
          surface: Color(0xFF000000),
          primary: Colors.white,
        ),
      ),
      home: AnimatedBuilder(
        animation: PrivacyConsentService.instance,
        builder: (context, _) {
          final consent = PrivacyConsentService.instance;
          if (consent.unknown) {
            return const PrivacyConsentPage();
          }
          // 撤回后重新同意的读盘窗口：用与时钟主页一致的深色底，避免白屏闪烁。
          if (_reloadingSettings) {
            return const Scaffold(
              backgroundColor: Color(0xFF000000),
              body: Center(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white70,
                  ),
                ),
              ),
            );
          }
          return UpdateGate(
            child: ClockScreen(
              key: ValueKey<String>('clock-gen-$_clockGeneration'),
              initialSettings: _reloadedSettings ?? widget.initialSettings,
              settingsService: widget.settingsService,
              onThemeModeChanged: (mode) {
                if (_themeModeIndex != mode) {
                  setState(() {
                    _themeModeIndex = mode;
                  });
                }
              },
              onLanguageChanged: (code) {
                final next = AppStrings.normalize(code);
                if (_languageCode != next) {
                  setState(() {
                    _languageCode = next;
                  });
                }
              },
            ),
          );
        },
      ),
    );
  }
}
