import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show FontFeature, ImageFilter;

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../main.dart' show applyOrientation;
import '../models/clock_settings.dart';
import '../services/audio_service.dart';
import '../services/alert_service.dart';
import '../services/app_log.dart';
import '../services/china_city_codes.dart';
import '../services/weather_contrast.dart';
import '../services/location_service.dart';
import '../services/ntp_service.dart';
import '../services/privacy_consent_service.dart';
import '../services/weather_service.dart';
import '../services/settings_service.dart';
import '../services/voice_service.dart';
import '../l10n/app_strings.dart';
import '../utils/date_formatter.dart';
import '../utils/minute_trigger_gate.dart';
import '../widgets/analog_clock_display.dart';
import '../widgets/flip_clock_display.dart';
import '../widgets/pomodoro_view.dart';
import '../widgets/seven_segment_clock.dart';
import '../services/wallpaper_storage_service.dart';
import '../widgets/app_glass_icon.dart';
import '../widgets/starfield_background.dart';
import '../widgets/weather_video_background.dart';
import '../widgets/stopwatch_view.dart';
import '../widgets/anchor_dialog_route.dart';
import '../widgets/micro_alert_icon.dart';
import '../widgets/hud_density.dart';
import '../widgets/micro_battery_icon.dart';
import '../widgets/micro_weather_icon.dart';
import '../widgets/weather_badge.dart';
import '../widgets/weather_motion.dart';
import '../widgets/world_clock_view.dart';
import 'privacy_consent_page.dart';
import 'settings_screen.dart';

part 'clock_screen_layers.dart';
part 'clock_screen_status.dart';
part 'clock_screen_widgets.dart';

/// 主页顶部天气块的方向判定：竖屏时自然灾害预警图标改到天气下方，
/// 与天气左边缘同一竖线；横屏保持天气、分隔线、预警同一行。
/// 抽成纯函数便于单测，避免再次出现“竖屏仍横排”的回归。
bool homeWeatherStacksAlertsBelow(Size size) => size.height > size.width;


class ClockScreen extends StatefulWidget {
  final ClockSettings initialSettings;
  final SettingsService settingsService;
  final ValueChanged<int> onThemeModeChanged;
  final ValueChanged<String>? onLanguageChanged;

  const ClockScreen({
    super.key,
    required this.initialSettings,
    required this.settingsService,
    required this.onThemeModeChanged,
    this.onLanguageChanged,
  });

  @override
  State<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends State<ClockScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late ClockSettings _settings;

  late final ValueNotifier<DateTime> _timeNotifier;
  late final ValueNotifier<DateInfo> _dateNotifier;
  late final ValueNotifier<Offset> _burnInOffsetNotifier;
  late final ValueNotifier<Offset> _statusBurnInOffsetNotifier;
  late final ValueNotifier<bool> _showControlsNotifier;
  late final ValueNotifier<bool> _isLockedNotifier;
  late final ValueNotifier<({int level, BatteryState state})?> _batteryNotifier;
  late final ValueNotifier<String?> _toastNotifier;
  String _lastToastMessage = '';
  late final ValueNotifier<String?> _activeAlarmNotifier;
  late final AnimationController _rainbowController;

  final _battery = Battery();
  final _voiceService = VoiceService();
  final _audioService = AudioService();

  /// 主源取自设置，其余两个免密钥源自动作为备用。
  WeatherService _buildWeatherService() =>
      createWeatherService(providerId: _settings.weatherProvider);
  final _ntpService = NtpService();
  /// 上次因「自动定位没取到位置、沿用旧城市」而提示用户的时间，
  /// 用于节流：自动刷新每小时一次，断网时不该每次都弹。
  DateTime? _locFallbackToastAt;
  static const Duration _locFallbackToastGap = Duration(minutes: 30);
  WeatherData? _weatherData;
  bool _weatherLoading = false;
  Completer<void>? _weatherRefreshCompleter;
  String? _inFlightWeatherSignature;
  int _weatherRequestToken = 0;
  bool _weatherFailed = false;
  bool _announcementInProgress = false;
  bool _isAppForeground = true;
  final _pageController = PageController();

  StreamSubscription<BatteryState>? _batterySub;
  Timer? _clockTimer;
  Timer? _burnInTimer;
  Timer? _hideControlsTimer;
  Timer? _tapDebounceTimer;
  int _tapCount = 0;
  Timer? _batteryTimer;
  Timer? _toastTimer;
  Timer? _alarmRingTimer;
  Timer? _wallpaperTimer;

  /// 天气预警：拉取定时器 + 单次状态机定时器（无待处理事件时完全停摆，省电）。
  final AlertService _alertService = const AlertService();
  final AlertPresenter _alertPresenter = AlertPresenter();
  final LocationService _locationService = LocationService.instance;
  Timer? _alertFetchTimer;
  Timer? _alertTickTimer;
  bool _alertFetching = false;
  DateTime? _lastAlertFetchAt;

  /// 亮屏常亮时的天气自动刷新定时器。仅在前台、天气开关开启时运行，
  /// 进入后台/关闭天气即取消；到点静默强制刷新一次，弥补长亮不回前台
  /// 就一直沿用旧数据的问题。
  Timer? _weatherAutoTimer;
  static const Duration _weatherForegroundInterval = Duration(hours: 1);

  /// 最近一次用户操作屏幕的时刻，用来判断「屏幕前有没有人」。
  DateTime _lastUserActiveAt = DateTime.now();

  DateTime _lastDate = DateTime.now();
  int _lastHour = DateTime.now().hour;
  int _wallpaperIndex = 0;
  int _currentPage = 0;
  // 设置等子页面打开期间，暂停时钟页的高频走时/流光/走秒声，
  // 避免被不透明路由盖住后仍在后台重建与唤醒，返回时立即对齐恢复。
  bool _subPageOpen = false;
  final MinuteTriggerGate _alarmMinuteGate = MinuteTriggerGate();
  bool _alarmVoiceBusy = false;
  double _gestureStartBrightness = 0.85;
  int _lastBrightnessPercent = -1;
  /// 拖动调亮度时只记一次失败，避免每帧写一行日志。
  bool _brightnessDragErrorLogged = false;
  final _random = Random();
  Offset _lastMainBurnInOffset = Offset.zero;
  Offset _lastStatusBurnInOffset = Offset.zero;

  bool get _effectiveShowSeconds =>
      _settings.showSeconds && !_settings.powerSavingMode;

  /// 平板使用更充足的时钟字号，但限制最大倍率，避免超大平板上内容挤出安全区。
  double get _tabletDisplayScale {
    final size = MediaQuery.maybeOf(context)?.size;
    if (size == null || size.shortestSide < 600) return 1.0;
    return (size.shortestSide / 700.0).clamp(1.0, 1.32).toDouble();
  }

  /// 竖屏分层布局：竖屏手机 + 开启分层 + 显示秒时，
  /// 上半屏大号 HH:MM，下半屏单独显示整数秒。
  bool get _usePortraitSplit {
    final mq = MediaQuery.maybeOf(context);
    if (mq == null) return false;
    final size = mq.size;
    return _settings.portraitSplitSeconds &&
        _effectiveShowSeconds &&
        size.height > size.width &&
        size.shortestSide < 600;
  }

  bool get _effectiveRainbow =>
      _settings.rainbowMode &&
      !_settings.powerSavingMode &&
      !_settings.redNightVision;

  bool get _effectiveToolRainbow =>
      _settings.toolRainbowMode &&
      !_settings.powerSavingMode &&
      !_settings.redNightVision;

  /// 流光采样相位。控制器仍正向循环，这里取反使色带/烟雾统一从右向左扫；
  /// 色相按 360°、烟雾按整周期插值，0↔1 接缝处连续，不会跳色。
  double get _flowPhase => 1.0 - _rainbowController.value;

  /// 时钟主页固定「深色底 + 浅色字」。
  ///
  /// 主题（深色 / 浅色 / 跟随系统）只在设置菜单页生效，时钟主页不再跟随，
  /// 因此这里恒为 true；[context] 与 [_settings.themeMode] 保留供设置页使用。
  bool _isDarkEffective(BuildContext context) {
    return true;
  }

  /// 最近一次 build 时天气动态视频背景是否实际可见。
  /// 供没有 BuildContext 的 getter（如文字阴影）读取。
  bool _weatherVideoVisibleCache = false;

  void _onWeatherContrastChanged() {
    // 仅在天气视频可见时因明暗模式翻转而重建；通知本身已做去重。
    if (mounted && _weatherVideoVisibleCache) setState(() {});
  }

  /// 与 `_buildBackgroundLayers` 中 `showWeatherScene` 一致的可见条件：
  /// 开启天气壁纸、有天气数据、未设置自定义照片壁纸、非红色夜视。
  bool _isWeatherVideoVisible(BuildContext context) {
    if (_settings.redNightVision) return false;
    if (!_settings.weatherWallpaperEnabled || _weatherData == null) {
      return false;
    }
    final List<String> playlist = _settings.wallpaperEnabled
        ? _activeWallpaperPlaylist(context)
        : const <String>[];
    return playlist.isEmpty;
  }

  /// 动态天气壁纸上的主页前景“暗色模式”：
  /// 背景偏暗时为 true（浅色字），背景高亮时为 false（深色字）；
  /// 非天气视频场景沿用系统/主题的 [isDark]。
  bool _homeForegroundDark(bool isDark) {
    // 时钟主页永远浅色字：即便天气片段本身很亮，也不反转成深色字。
    return isDark;
  }

  /// 纯色文字（天气行、温度、湿度、日期等）的前景明暗。
  ///
  /// 与 [_homeForegroundDark] 的区别：即使开启了流光渐变（数字继续用渐变），
  /// 这些纯色文字仍然按天气视频的背景亮度取色——暗片段用浅色字，
  /// 亮片段用深色字，保证任何视频上都看得清。
  bool _plainForegroundDark(bool isDark) {
    // 同上：纯色文字（天气行、温度、湿度）也恒为浅色字。
    return isDark;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WeatherContrast.instance.addListener(_onWeatherContrastChanged);
    PrivacyConsentService.instance.addListener(_onPrivacyConsentChanged);
    _settings = widget.initialSettings;
    final maxWpLen = max(
      _settings.wallpaperLandscapePaths.length,
      max(
        _settings.wallpaperPortraitPaths.length,
        _settings.wallpaperPaths.length,
      ),
    );
    _wallpaperIndex =
        maxWpLen == 0 ? 0 : _settings.wallpaperIndex.clamp(0, maxWpLen - 1);

    final now = DateTime.now();
    _lastDate = now;
    _lastHour = now.hour;
    _timeNotifier = ValueNotifier<DateTime>(now);
    _dateNotifier = ValueNotifier<DateInfo>(
      DateFormatter.buildDateInfo(now, languageCode: _settings.languageCode),
    );
    _burnInOffsetNotifier = ValueNotifier<Offset>(Offset.zero);
    _statusBurnInOffsetNotifier = ValueNotifier<Offset>(Offset.zero);
    _showControlsNotifier = ValueNotifier<bool>(false);
    _isLockedNotifier = ValueNotifier<bool>(false);
    _batteryNotifier = ValueNotifier(null);
    _toastNotifier = ValueNotifier<String?>(null);
    _activeAlarmNotifier = ValueNotifier<String?>(null);

    _rainbowController = AnimationController(
      vsync: this,
      // 早期版本参数：流畅幻彩 4s，烟雾流彩 18s，慢速呼吸 10s。
      duration: Duration(
        seconds: _settings.rainbowSpeed == 1
            ? 4
            : (_settings.rainbowSpeed == 2 ? 18 : 10),
      ),
    );
    _configureRainbow();
    _configureWallpaperTimer();

    _enableKeepScreenOn();
    _applyBrightness();
    _scheduleNextTick();
    _configureBurnInTimer();
    _initBatteryMonitor();
    // 每次打开软件都先取一次天气（不受间隔限制）。
    _configureWeather(forceRefresh: true);
    _configureAlerts();
    _syncIconMotion();
    _syncTickPlayback();
    _autoNtpSync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 竖屏分层秒数直接复用整秒时钟通知器，不再启动 100ms 高频刷新。
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    super.didChangeLocales(locales);
    _voiceService.resetLanguageCache();
  }

  /// 用户在设置或联网功能引导中改变隐私选择后，立即恢复/停止联网任务。
  void _onPrivacyConsentChanged() {
    if (!mounted) return;
    if (PrivacyConsentService.instance.accepted) {
      _configureWeather(forceRefresh: true);
      _configureAlerts();
      _autoNtpSync(force: true);
    } else {
      _weatherAutoTimer?.cancel();
      _weatherAutoTimer = null;
      _alertFetchTimer?.cancel();
      _alertFetchTimer = null;
      _alertTickTimer?.cancel();
      _alertTickTimer = null;
      _alertPresenter.reset();
      // 撤回同意后根页面会切回隐私门，本页面将被销毁；设置页“返回才统一
      // 落盘”的 live 改动可能丢失。先把当前内存设置（含未点返回的改动）
      // 强制保存，避免重新同意后被启动旧快照回滚/覆盖。
      unawaited(_persistSettings());
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_isAppForeground) {
        setState(() {
          _isAppForeground = true;
        });
      }
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      _enableKeepScreenOn();
      _applyBrightness();
      _syncNow();
      _scheduleNextTick();
      _configureBurnInTimer();
      _configureWallpaperTimer();
      _startBatteryTimer();
      _refreshBattery();
      _refreshWeatherAuto();
      _lastUserActiveAt = DateTime.now();
      _configureAlerts();
      _configureRainbow();
      _syncIconMotion();
      _syncTickPlayback();
      _autoNtpSync();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      if (_isAppForeground) {
        setState(() {
          _isAppForeground = false;
        });
      }
      _clockTimer?.cancel();
      _burnInTimer?.cancel();
      _batteryTimer?.cancel();
      _wallpaperTimer?.cancel();
      _alertFetchTimer?.cancel();
      _alertTickTimer?.cancel();
      _weatherAutoTimer?.cancel();
      _weatherAutoTimer = null;
      _rainbowController.stop();
      WeatherMotion.instance.setActive(false);
      _audioService.stopTickSound();
    }
  }

  /// 当前显示的「墙上时间」。
  ///
  /// 自定义日期时间的偏移优先：它是一个完整的目标时刻偏移，
  /// 开启后不再叠加 NTP 偏移，避免两个校正互相打架。
  DateTime _currentTime() {
    final offsetMs = _settings.customTimeEnabled
        ? _settings.customTimeOffsetMs
        : _settings.ntpOffsetMs;
    return DateTime.now().add(Duration(milliseconds: offsetMs));
  }

  bool _ntpFailedThisSession = false;
  bool _ntpInFlight = false;

  /// 应用内自动 NTP 对时（绝不修改系统时间）。
  ///
  /// - 首次打开请求 1 次，之后每 3 天自动同步 1 次；
  /// - 请求失败后本轮会话不再重复请求，直接沿用系统内置时钟；
  /// - 自定义日期时间开启时不介入，避免两个校正互相覆盖。
  void _autoNtpSync({bool force = false}) {
    if (!PrivacyConsentService.instance.networkAllowed) return;
    if (!_settings.ntpAutoSync || _settings.customTimeEnabled) return;
    if (_ntpInFlight) return;
    if (!force && _ntpFailedThisSession) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastMs = _settings.ntpLastSyncMs;
    const threeDaysMs = 3 * 24 * 60 * 60 * 1000;
    if (!force && lastMs > 0 && (nowMs - lastMs) < threeDaysMs) {
      return;
    }
    _ntpInFlight = true;
    _ntpService
        .sync(
      regionCity: _weatherData?.city ?? _settings.weatherCity,
      lat: _settings.weatherLat,
      lon: _settings.weatherLon,
    )
        .then((res) {
      _ntpInFlight = false;
      if (!mounted) return;
      if (!res.success) {
        _ntpFailedThisSession = true;
        return;
      }
      _ntpFailedThisSession = false;
      final syncTs = DateTime.now().millisecondsSinceEpoch;
      final nextOffset = (res.offsetMs - _settings.ntpOffsetMs).abs() < 100
          ? _settings.ntpOffsetMs
          : res.offsetMs;
      _updateSettings(
        _settings.copyWith(ntpOffsetMs: nextOffset, ntpLastSyncMs: syncTs),
        persist: true,
      );
    }).catchError((_) {
      _ntpInFlight = false;
      _ntpFailedThisSession = true;
    });
  }

  void _syncTickPlayback() {
    final shouldPlay = _settings.tickSoundEnabled &&
        _isAppForeground &&
        !_subPageOpen &&
        !_isLockedNotifier.value &&
        _currentPage == 0;
    _audioService.syncTickSound(
      shouldPlay: shouldPlay,
      volume: _settings.tickSoundVolume,
      style: _settings.tickSoundStyle,
    );
  }

  /// 一键播报：日期 + 时间 +（可选）天气。由主页播报按钮或定时触发调用。
  Future<void> _announceNow() async {
    if (_announcementInProgress) return;
    _announcementInProgress = true;
    try {
      if (_settings.announceWeather &&
          _settings.weatherEnabled &&
          _weatherData == null) {
        // 首次启动天气仍在加载时等待同一请求；否则主动获取一次，避免播报缺项。
        try {
          if (_weatherRefreshCompleter != null) {
            await _weatherRefreshCompleter!.future;
          } else {
            await _refreshWeather(manual: false, force: true);
          }
        } catch (e) {
          // 天气请求失败不应阻断日期、农历和时间的完整播报，但留痕便于排查。
          AppLog.instance.warn('announce', '播报前取天气失败', e);
        }
      }
      if (!mounted) return;
      final now = _currentTime();
      final includeWeather =
          _settings.announceWeather && _settings.weatherEnabled;
      final locales = WidgetsBinding.instance.platformDispatcher.locales;
      final freshSystemLocale = locales.isNotEmpty
          ? locales.first
          : WidgetsBinding.instance.platformDispatcher.locale;
      final spoken = await _voiceService.announceNow(
        now: now,
        languageCode: _settings.languageCode,
        is24Hour: _settings.is24Hour,
        weather: includeWeather ? _weatherData : null,
        withWeather: includeWeather,
        withDate: _settings.announceDate,
        followSystemLanguage: _settings.voiceFollowSystem,
        allowOnlineFallback: _settings.voiceOnlineFallback,
        systemLocale: freshSystemLocale,
      );
      if (!spoken && mounted) {
        _showToast(AppStrings.of(context).t('voice_unavailable'));
      }
    } finally {
      _announcementInProgress = false;
    }
  }

  /// 定时播报：在 _syncNow 每秒节拍里匹配自定义 HH:MM，到点播报一次。
  /// 仅前台生效（本应用无后台服务），同一分钟内只触发一次。
  String _lastAnnounceMinuteKey = '';
  void _checkScheduledAnnounce(DateTime now) {
    if (!_settings.announceEnabled) return;
    if (!_isAppForeground || _subPageOpen || _currentPage != 0) return;
    final minuteKey =
        '${now.year}-${now.month}-${now.day}-${now.hour}-${now.minute}';
    if (minuteKey == _lastAnnounceMinuteKey) return;
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    final target = '$hh:$mm';

    // 1) 自定义固定时刻列表
    if (_settings.announceTimes.contains(target)) {
      _lastAnnounceMinuteKey = minuteKey;
      _announceNow();
      return;
    }

    // 2) 自定义播报时段 + 间隔（时段与间隔合法才触发）
    if (_settings.isAnnounceIntervalValid &&
        _isInHourWindow(
          now.hour,
          _settings.announceStartHour,
          _settings.announceEndHour,
        )) {
      final elapsedHours = (now.hour - _settings.announceStartHour + 24) % 24;
      final elapsedMin = elapsedHours * 60 + now.minute;
      if (elapsedMin >= 0 &&
          elapsedMin < _settings.announceWindowMinutes &&
          elapsedMin % _settings.announceIntervalMinutes == 0) {
        _lastAnnounceMinuteKey = minuteKey;
        _announceNow();
      }
    }
  }

  /// 配置天气：关闭时清空展示；开启时按需刷新。
  /// [forceRefresh] 用于冷启动、刚开启开关、切换数据源等必须取新数据的场景。
  void _configureWeather({bool forceRefresh = false}) {
    if (!PrivacyConsentService.instance.networkAllowed) {
      _weatherAutoTimer?.cancel();
      _weatherAutoTimer = null;
      return;
    }
    if (!_settings.weatherEnabled) {
      _weatherAutoTimer?.cancel();
      _weatherAutoTimer = null;
      if (_weatherData != null && mounted) {
        setState(() {
          _weatherData = null;
        });
      }
      return;
    }
    _ensureWeatherAutoTimer();
    _refreshWeather(manual: false, force: forceRefresh);
  }

  /// 启动/重建亮屏期间的天气周期刷新；后台或关闭天气时彻底停掉。
  void _ensureWeatherAutoTimer() {
    if (!_settings.weatherEnabled || !_isAppForeground) {
      _weatherAutoTimer?.cancel();
      _weatherAutoTimer = null;
      return;
    }
    if (_weatherAutoTimer != null && _weatherAutoTimer!.isActive) return;
    _weatherAutoTimer?.cancel();
    _weatherAutoTimer = Timer.periodic(_weatherForegroundInterval, (_) {
      if (!_isAppForeground || !_settings.weatherEnabled) return;
      // 长亮定时刷新按固定 1 小时执行，绕过实况默认的 3 小时回前台节流；
      // 非手动调用不会弹 loading/toast，已有请求时由 Completer 自动合并。
      _refreshWeather(manual: false, force: true);
    });
  }

  /// 回到前台：由 [WeatherService] 按设定间隔判断是否需要联网，
  /// 间隔内直接复用缓存，不产生任何网络请求；同时恢复亮屏周期定时器。
  void _refreshWeatherAuto() {
    if (!PrivacyConsentService.instance.networkAllowed) return;
    if (!_settings.weatherEnabled) return;
    _ensureWeatherAutoTimer();
    _refreshWeather(manual: false);
  }

  /// 汇总天气 / 预警图标动效是否应播放：
  /// 各自开关 + 非省电 + 前台 + 未进入设置等子页面 + 对应功能已开启。
  void _syncIconMotion() {
    final foreground =
        !_settings.powerSavingMode && _isAppForeground && !_subPageOpen;
    WeatherMotion.instance.setWeatherActive(
      foreground && _settings.weatherMotionEnabled && _settings.weatherEnabled,
    );
    WeatherMotion.instance.setAlertActive(
      foreground && _settings.alertMotionEnabled && _settings.alertEnabled,
    );
  }

  // —— 天气预警 ——

  AlertDisplayConfig get _alertConfig =>
      AlertDisplayConfig(enabled: _settings.alertEnabled);

  /// 「屏幕前有没有人」：亮屏（前台）+ 3 分钟内有触摸即视为有人在看。
  /// 只用触摸和生命周期信号，不开摄像头、不上传感器，零额外耗电。
  bool get _userPresent {
    if (!_isAppForeground) return false;
    return DateTime.now().difference(_lastUserActiveAt) <
        const Duration(minutes: 3);
  }

  /// 配置预警：关闭时彻底停掉定时器与网络请求。
  void _configureAlerts() {
    _alertFetchTimer?.cancel();
    _alertFetchTimer = null;
    if (!PrivacyConsentService.instance.networkAllowed) {
      _alertPresenter.reset();
      _alertTickTimer?.cancel();
      _alertTickTimer = null;
      return;
    }
    _alertPresenter.updateConfig(
      _alertConfig,
      DateTime.now(),
      present: _userPresent,
    );

    if (!_settings.alertEnabled) {
      _alertPresenter.reset();
      _alertTickTimer?.cancel();
      _alertTickTimer = null;
      if (mounted) setState(() {});
      return;
    }

    _refreshAlerts();
    // 前台按用户设置轮询（默认 20 分钟），遵照当前自动定位或手动所选城市。
    _alertFetchTimer = Timer.periodic(
      Duration(minutes: _settings.alertPollMinutes),
      (_) => _refreshAlerts(),
    );
    _scheduleAlertTimer();
  }

  /// 预警使用的坐标。
  ///
  /// - 手动选过城市：直接用设置里的坐标，尊重用户选择；
  /// - 自动定位：系统定位（GPS / Wi-Fi / 基站）优先，拿不到再回退 IP 定位；
  ///   两者都失败且设置里仍是出厂默认坐标（北京）时返回 null ——
  ///   宁可不出预警，也不推错地方的预警。
  ///
  /// 系统定位给的是设备真实坐标、没有城市名，此时 [GeoFix.city] 为空；
  /// 调用方会用城市码表按坐标就近解析地级市 adcode，再走市级预警接口，
  /// 解析不到时才由 [AlertService] 退回按省拉取 + 距离筛选。
  Future<GeoFix?> _alertLocation() async {
    if (!_settings.weatherAutoLocate) {
      return (
        lat: _settings.weatherLat,
        lon: _settings.weatherLon,
        city: _settings.weatherCity,
      );
    }
    final fix = await _locationService.best();
    if (fix != null) return fix;
    const defaultLat = 39.9042;
    const defaultLon = 116.4074;
    final stillDefault = (_settings.weatherLat - defaultLat).abs() < 0.5 &&
        (_settings.weatherLon - defaultLon).abs() < 0.5;
    if (stillDefault) return null;
    return (
      lat: _settings.weatherLat,
      lon: _settings.weatherLon,
      city: _settings.weatherCity,
    );
  }

  Future<void> _refreshAlerts({bool force = false}) async {
    if (!PrivacyConsentService.instance.networkAllowed) return;
    if (!_settings.alertEnabled || !_isAppForeground) return;
    if (_alertFetching) return;
    final lastAt = _lastAlertFetchAt;
    if (!force &&
        lastAt != null &&
        DateTime.now().difference(lastAt) < const Duration(seconds: 30)) {
      return;
    }
    _alertFetching = true;
    try {
      final fix = await _alertLocation();
      if (!mounted) return;
      if (fix == null) {
        // 拿不到用户真实位置时宁可不报，也不要把默认坐标的预警推给用户。
        _alertPresenter.applyAlerts(
          const <WeatherAlert>[],
          DateTime.now(),
          present: _userPresent,
        );
        _applyAlertState();
        return;
      }
      // 把城市名/坐标解析成地级市 adcode：优先走市级预警接口，服务端只返回
      // 本城市（含下辖区县）的预警；解析不到时 AlertService 再退回按省+距离。
      final rawCity = fix.city.trim();
      final resolved = ChinaCityResolver.resolve(
        city: rawCity.isEmpty ? null : rawCity,
        lat: fix.lat,
        lon: fix.lon,
      );
      final res = await _alertService.fetch(
        lat: fix.lat,
        lon: fix.lon,
        city: resolved?.name ?? rawCity,
        adcode: resolved?.adcode,
      );
      if (!mounted) return;
      _alertPresenter.applyAlerts(
        res.alerts,
        DateTime.now(),
        present: _userPresent,
      );
      _applyAlertState();
    } finally {
      _alertFetching = false;
      _lastAlertFetchAt = DateTime.now();
    }
  }

  /// 点击左侧天气图标：刷新并打开当前天气与 7 日预报详情。
  void _onWeatherDetailTap(Offset anchorCenter) {
    if (_isLockedNotifier.value) return;
    unawaited(_refreshAlerts(force: true));
    unawaited(
      _showWeatherDetailDialog(
        _refreshWeather(manual: true).then((_) {
          return _enrichDailyForecastForDetail();
        }),
        anchorCenter: anchorCenter,
      ),
    );
  }

  /// 点击天气信息区域：只做手动刷新，不弹出天气详情。
  void _onWeatherInfoTap() {
    if (_isLockedNotifier.value) return;
    unawaited(_refreshWeather(manual: true));
  }

  /// UAPI/MET Norway 等源只提供实况；打开详情时按坐标补一次 7 日预报。
  /// 仅在用户主动查看详情时请求，避免后台自动刷新增加耗电。
  Future<void> _enrichDailyForecastForDetail() async {
    if (!mounted) return;
    final current = _weatherData;
    if (current == null) return;
    // 主备实况源（如 met.no / Open-Meteo）可能只聚合出今天 1~2 天。
    // 只有已经拿到完整 7 日时才跳过，否则继续向 CMA 请求并在更完整时覆盖。
    if (current.dailyForecast.length >= 7) return;

    var city = current.city.trim();

    // 首选中国气象局：国内可达、中文原文、按城市名换站点，不依赖坐标。
    var daily = await const CmaDailyForecastProvider().fetchDaily(city);

    // 兜底 Open-Meteo（境外城市 / CMA 未命中时）。坐标取不到时把城市名
    // 交给它按名称解析（lat/lon 传 0）。
    if (daily.length < 7) {
      final location = await _alertLocation();
      final lat = location?.lat ?? 0.0;
      final lon = location?.lon ?? 0.0;
      if (city.isEmpty) city = location?.city.trim() ?? '';
      if (mounted && (city.isNotEmpty || (lat != 0 && lon != 0))) {
        try {
          final forecast = await OpenMeteoWeatherProvider(
            timeout: Duration(seconds: 10),
          ).fetchCurrent(city: city, lat: lat, lon: lon);
          final fallback = forecast?.dailyForecast ?? const <DailyForecast>[];
          // CMA 结果更完整时保留 CMA，否则用 Open-Meteo 兜底。
          if (fallback.length > daily.length) daily = fallback;
        } catch (e) {
          // 兜底失败保留已有结果，由弹窗显示重试提示。
          AppLog.instance.warn('weather', '7 日预报兜底源失败', e);
        }
      }
    }
    if (!mounted || daily.isEmpty) return;

    final latest = _weatherData;
    if (latest == null) return;
    // 不允许更短的结果覆盖已有的完整预报。
    if (daily.length < latest.dailyForecast.length) return;
    setState(() {
      _weatherData = WeatherData(
        city: latest.city,
        temperatureC: latest.temperatureC,
        humidity: latest.humidity,
        weatherCode: latest.weatherCode,
        condition: latest.condition,
        updatedAt: latest.updatedAt,
        isFromCache: latest.isFromCache,
        dailyForecast: daily,
      );
    });
  }

  Future<void> _showWeatherDetailDialog(
    Future<void> refreshFuture, {
    Offset? anchorCenter,
  }) async {
    if (!mounted) return;
    final isDark = _isDarkEffective(context);
    final s = AppStrings.of(context);
    final bgColor = isDark ? const Color(0xCC111827) : const Color(0xD9FFFFFF);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.18)
        : Colors.black.withValues(alpha: 0.10);
    final fg = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final subFg = fg.withValues(alpha: 0.72);
    final accent = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
    final isRed = _settings.redNightVision;
    final displayFg = isRed ? const Color(0xFFFF6B6B) : fg;
    final displaySubFg = isRed ? const Color(0xB3FF6B6B) : subFg;

    var refreshing = true;
    final notifier = ValueNotifier<int>(0);
    final scrollController = ScrollController();
    final scrollHint = ValueNotifier<bool>(false);
    void updateScrollHint() {
      if (!scrollController.hasClients) return;
      final pos = scrollController.position;
      // 距底部还有一段内容时才提示“可下滑”，到底后自动隐藏。
      final canScrollMore = pos.maxScrollExtent - pos.pixels > 24;
      if (scrollHint.value != canScrollMore) {
        scrollHint.value = canScrollMore;
      }
    }

    scrollController.addListener(updateScrollHint);
    refreshFuture.whenComplete(() {
      refreshing = false;
      notifier.value++;
      WidgetsBinding.instance.addPostFrameCallback((_) => updateScrollHint());
    });

    try {
      await showAnchorDialog<void>(
        context: context,
        anchorCenter: anchorCenter,
        barrierColor: Colors.black.withValues(alpha: 0.42),
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 12,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: 460,
                  maxHeight: (MediaQuery.sizeOf(context).height * 0.92).clamp(
                    320.0,
                    680.0,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: borderColor, width: 1.0),
                ),
                child: ValueListenableBuilder<int>(
                  valueListenable: notifier,
                  builder: (_, __, ___) {
                    final data = _weatherData;
                    final detailKind = data == null
                        ? null
                        : resolveMicroWeatherKind(
                            condition: data.condition,
                            weatherCode: data.weatherCode,
                            now: _currentTime(),
                          );
                    final detailIconColor = isRed
                        ? const Color(0xFFFF6B6B)
                        : (detailKind == null
                            ? accent
                            : resolveWeatherKindColor(
                                detailKind,
                                isDark: isDark,
                              ));
                    final detailSevere = detailKind != null &&
                        weatherSeverity(detailKind) == WeatherSeverity.severe;
                    final detailAccentText = (isRed || detailKind == null)
                        ? null
                        : resolveWeatherTextAccent(detailKind, isDark: isDark);
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => updateScrollHint(),
                    );
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (data != null && detailKind != null)
                              MicroWeatherIcon(
                                kind: detailKind,
                                size: 34,
                                color: detailIconColor,
                              )
                            else
                              Icon(
                                Icons.cloud_sync_rounded,
                                size: 32,
                                color: isRed ? const Color(0xFFFF6B6B) : accent,
                              ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    data?.city.isNotEmpty == true
                                        ? data!.city
                                        : s.t('wd_title'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: displayFg,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    refreshing
                                        ? s.t('wd_refreshing')
                                        : (data != null
                                            ? '${s.t('wd_title')} · ${s.t(data.isFromCache ? 'wd_source_cache' : 'wd_source_live')}'
                                            : s.t('wd_title')),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: displaySubFg,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (refreshing)
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color:
                                      isRed ? const Color(0xFFFF6B6B) : accent,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Expanded(
                          child: Stack(
                            children: [
                              SingleChildScrollView(
                                controller: scrollController,
                                padding: const EdgeInsets.only(bottom: 26),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (data == null)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                        child: Text(
                                          s.t('wd_empty'),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: displaySubFg,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      )
                                    else ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.06,
                                                )
                                              : Colors.black.withValues(
                                                  alpha: 0.04,
                                                ),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: borderColor,
                                            width: 0.7,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        s.t('wd_temp'),
                                                        style: TextStyle(
                                                          color: displaySubFg,
                                                          fontSize: 11.5,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${data.temperatureC.round()}°C',
                                                        style: TextStyle(
                                                          color: (detailSevere &&
                                                                  detailAccentText !=
                                                                      null)
                                                              ? detailAccentText
                                                              : displayFg,
                                                          fontSize: 28,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        s.t('wd_humidity'),
                                                        style: TextStyle(
                                                          color: displaySubFg,
                                                          fontSize: 11.5,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${data.humidity}%',
                                                        style: TextStyle(
                                                          color: displayFg,
                                                          fontSize: 22,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            Divider(
                                              height: 1,
                                              color: borderColor,
                                            ),
                                            const SizedBox(height: 10),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  s.t('wd_condition'),
                                                  style: TextStyle(
                                                    color: displaySubFg,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                                Flexible(
                                                  child: Text(
                                                    localizedWeatherCondition(
                                                      s,
                                                      raw: data.condition,
                                                      weatherCode:
                                                          data.weatherCode,
                                                      now: _currentTime(),
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: isRed
                                                          ? displayFg
                                                          : (detailAccentText ??
                                                              displayFg),
                                                      fontSize: 13,
                                                      fontWeight: detailSevere
                                                          ? FontWeight.w800
                                                          : FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            if (data.todayMaxC != null &&
                                                data.todayMinC != null) ...[
                                              const SizedBox(height: 6),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    s.t('wd_high_low'),
                                                    style: TextStyle(
                                                      color: displaySubFg,
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                                  Text(
                                                    '↑ ${data.todayMaxC!.round()}°  /  ↓ ${data.todayMinC!.round()}°',
                                                    style: TextStyle(
                                                      color: displayFg,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                            const SizedBox(height: 6),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  s.t('wd_updated'),
                                                  style: TextStyle(
                                                    color: displaySubFg,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                                Text(
                                                  data.formattedUpdateTime,
                                                  style: TextStyle(
                                                    color: displayFg,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (data.dailyForecast.isNotEmpty) ...[
                                        const SizedBox(height: 12),
                                        Text(
                                          s.t('wd_7day'),
                                          style: TextStyle(
                                            color: displaySubFg,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isDark
                                                ? Colors.white.withValues(
                                                    alpha: 0.05,
                                                  )
                                                : Colors.black.withValues(
                                                    alpha: 0.03,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: borderColor,
                                              width: 0.7,
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              for (var i = 0;
                                                  i < data.dailyForecast.length;
                                                  i++) ...[
                                                if (i > 0)
                                                  Divider(
                                                    height: 10,
                                                    color: borderColor
                                                        .withValues(alpha: 0.5),
                                                  ),
                                                Builder(
                                                  builder: (_) {
                                                    final day =
                                                        data.dailyForecast[i];
                                                    final label = i == 0
                                                        ? s.t('wd_today')
                                                        : '${day.date.month.toString().padLeft(2, '0')}-${day.date.day.toString().padLeft(2, '0')}';
                                                    final dayDate = DateTime(
                                                      day.date.year,
                                                      day.date.month,
                                                      day.date.day,
                                                      12,
                                                    );
                                                    final dayRaw = (day.text !=
                                                                null &&
                                                            day.text!
                                                                .isNotEmpty)
                                                        ? day.text!
                                                        : WeatherData
                                                            .describeWeatherCode(
                                                            day.weatherCode,
                                                          );
                                                    final dayKind =
                                                        resolveMicroWeatherKind(
                                                      condition: dayRaw,
                                                      weatherCode:
                                                          day.weatherCode,
                                                      now: dayDate,
                                                    );
                                                    final desc =
                                                        localizedWeatherCondition(
                                                      s,
                                                      raw: dayRaw,
                                                      weatherCode:
                                                          day.weatherCode,
                                                      now: dayDate,
                                                    );
                                                    final dayAccent = isRed
                                                        ? null
                                                        : resolveWeatherTextAccent(
                                                            dayKind,
                                                            isDark: isDark,
                                                          );
                                                    return Row(
                                                      children: [
                                                        SizedBox(
                                                          width: 52,
                                                          child: Text(
                                                            label,
                                                            style: TextStyle(
                                                              color: displayFg,
                                                              fontSize: 12.5,
                                                              fontWeight: i == 0
                                                                  ? FontWeight
                                                                      .w700
                                                                  : FontWeight
                                                                      .w500,
                                                            ),
                                                          ),
                                                        ),
                                                        MicroWeatherIcon(
                                                          kind: dayKind,
                                                          size: 18,
                                                          color: isRed
                                                              ? const Color(
                                                                  0xFFFF6B6B,
                                                                )
                                                              : resolveWeatherKindColor(
                                                                  dayKind,
                                                                  isDark:
                                                                      isDark,
                                                                ),
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            desc,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              color: dayAccent ??
                                                                  displaySubFg,
                                                              fontSize: 12,
                                                              fontWeight:
                                                                  dayAccent !=
                                                                          null
                                                                      ? FontWeight
                                                                          .w600
                                                                      : FontWeight
                                                                          .w400,
                                                            ),
                                                          ),
                                                        ),
                                                        if (day.humidity !=
                                                            null) ...[
                                                          Icon(
                                                            Icons
                                                                .water_drop_rounded,
                                                            size: 11,
                                                            color: displaySubFg,
                                                          ),
                                                          const SizedBox(
                                                            width: 2,
                                                          ),
                                                          Text(
                                                            '${day.humidity}%',
                                                            style: TextStyle(
                                                              color:
                                                                  displaySubFg,
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                        ],
                                                        Text(
                                                          '${day.minTempC.round()}° / ${day.maxTempC.round()}°',
                                                          style: TextStyle(
                                                            color: displayFg,
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ],
                                                    );
                                                  },
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                    if (data != null &&
                                        data.dailyForecast.isEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(
                                        s.t('wd_7day'),
                                        style: TextStyle(
                                          color: displaySubFg,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 16,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white.withValues(
                                                  alpha: 0.05,
                                                )
                                              : Colors.black.withValues(
                                                  alpha: 0.03,
                                                ),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: borderColor,
                                            width: 0.7,
                                          ),
                                        ),
                                        child: refreshing
                                            ? Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  SizedBox(
                                                    width: 15,
                                                    height: 15,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: isRed
                                                          ? const Color(
                                                              0xFFFF6B6B,
                                                            )
                                                          : accent,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    s.t('wd_forecast_loading'),
                                                    style: TextStyle(
                                                      color: displaySubFg,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ],
                                              )
                                            : Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    s.t('wd_forecast_empty'),
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      color: displaySubFg,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  TextButton.icon(
                                                    onPressed: () async {
                                                      if (refreshing) return;
                                                      refreshing = true;
                                                      notifier.value++;
                                                      try {
                                                        await _enrichDailyForecastForDetail();
                                                      } finally {
                                                        refreshing = false;
                                                        if (mounted)
                                                          notifier.value++;
                                                      }
                                                    },
                                                    icon: Icon(
                                                      Icons.refresh_rounded,
                                                      size: 15,
                                                      color: isRed
                                                          ? const Color(
                                                              0xFFFF6B6B,
                                                            )
                                                          : accent,
                                                    ),
                                                    label: Text(
                                                      s.t('wb_retry'),
                                                      style: TextStyle(
                                                        color: isRed
                                                            ? const Color(
                                                                0xFFFF6B6B,
                                                              )
                                                            : accent,
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: IgnorePointer(
                                  child: ValueListenableBuilder<bool>(
                                    valueListenable: scrollHint,
                                    builder: (context, show, _) {
                                      return AnimatedOpacity(
                                        opacity: show ? 1.0 : 0.0,
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        child: show
                                            ? _ScrollMoreHint(
                                                label: s.t('wd_scroll_more'),
                                                color: displaySubFg,
                                                gradientColor: isDark
                                                    ? const Color(0xF2111827)
                                                    : const Color(0xF2FFFFFF),
                                                accent: isRed
                                                    ? const Color(0xFFFF6B6B)
                                                    : accent,
                                              )
                                            : const SizedBox.shrink(),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: Text(
                              s.t('wd_close'),
                              style: TextStyle(
                                color: isRed ? const Color(0xFFFF6B6B) : accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    } finally {
      scrollController.dispose();
      scrollHint.dispose();
      notifier.dispose();
    }
  }

  /// 状态机有变化后刷新界面并重排下一次唤醒时刻。
  void _applyAlertState() {
    if (!mounted) return;
    setState(() {});
    _scheduleAlertTimer();
  }

  void _scheduleAlertTimer() {
    _alertTickTimer?.cancel();
    _alertTickTimer = null;
    final at = _alertPresenter.nextEventAt;
    if (at == null) return;
    var delay = at.difference(DateTime.now());
    if (delay.isNegative) delay = const Duration(milliseconds: 200);
    if (delay > const Duration(minutes: 40)) {
      delay = const Duration(minutes: 40);
    }
    _alertTickTimer = Timer(delay + const Duration(milliseconds: 120), () {
      _alertPresenter.onTimer(DateTime.now(), present: _userPresent);
      _applyAlertState();
    });
  }

  /// 记录一次用户操作。用于「人在不在」判定，并让被压住的普通预警补弹。
  void _noteUserActive() {
    _lastUserActiveAt = DateTime.now();
    if (!_settings.alertEnabled) return;
    _alertPresenter.onUserActive(DateTime.now(), present: true);
    _applyAlertState();
  }

  Future<void> _refreshWeather({
    required bool manual,
    bool force = false,
  }) async {
    if (!PrivacyConsentService.instance.networkAllowed) {
      if (manual && mounted) {
        await showPrivacyRequiredDialog(context);
      }
      return;
    }
    if (!_settings.weatherEnabled) return;

    // 与 WeatherService 缓存/节流一致的查询签名：城市、坐标、定位方式、数据源。
    final signature = WeatherService.querySignature(
      providerId: _settings.weatherProvider,
      city: _settings.weatherCity,
      lat: _settings.weatherLat,
      lon: _settings.weatherLon,
      autoLocate: _settings.weatherAutoLocate,
    );

    // 仅合并“同一查询”的并发请求（如定时刷新与手动刷新撞车）。
    // 若在飞请求属于旧城市/旧坐标/旧数据源，则不等待它，立即按新条件发起请求；
    // 旧响应会因 token 过期被丢弃，避免天气与动态视频停留在上一个城市。
    final activeRequest = _weatherRefreshCompleter;
    if (activeRequest != null && _inFlightWeatherSignature == signature) {
      await activeRequest.future;
      return;
    }

    final requestCompleter = Completer<void>();
    _weatherRefreshCompleter = requestCompleter;
    _inFlightWeatherSignature = signature;
    final token = ++_weatherRequestToken;

    if (mounted && (manual || _weatherData == null)) {
      setState(() {
        _weatherLoading = true;
      });
    }
    try {
      final WeatherService service = _buildWeatherService();
      final res = await service.refresh(
        enabled: _settings.weatherEnabled,
        city: _settings.weatherCity,
        lat: _settings.weatherLat,
        lon: _settings.weatherLon,
        autoLocate: _settings.weatherAutoLocate,
        manual: manual,
        force: force,
        refreshHours: _settings.weatherRefreshHours,
      );
      AppLog.instance.info(
        'weather',
        '刷新结果 ${res.status.name} 城市=${res.data?.city ?? '-'}',
      );
      // 期间已有更新的查询发起（如快速切换城市），本次旧结果不得覆盖界面，
      // 从而保证天气数据与动态视频始终对应最新一次选择。
      if (!mounted || token != _weatherRequestToken) return;
      // 开了自动定位但没取到位置时，界面必须说明白：这是上一次的城市，
      // 不是你现在所在的位置。30 分钟内只提示一次，避免自动刷新反复打扰。
      if (service.lastRefreshAutoLocateFellBack) {
        _notifyLocateFallback(res.data?.city ?? _settings.weatherCity);
      }
      setState(() {
        _weatherLoading = false;
        if (res.data != null) {
          _weatherData = res.data;
          _weatherFailed = false;
        } else {
          _weatherFailed = true;
        }
      });
      if (manual) _showToast(_localizedWeatherStatus(res));
    } finally {
      if (token == _weatherRequestToken) {
        _weatherLoading = false;
        if (!requestCompleter.isCompleted) requestCompleter.complete();
        if (identical(_weatherRefreshCompleter, requestCompleter)) {
          _weatherRefreshCompleter = null;
          _inFlightWeatherSignature = null;
        }
      } else if (!requestCompleter.isCompleted) {
        // 被更新请求取代的旧调用只结束自身，不能清空共享的在飞句柄。
        requestCompleter.complete();
      }
    }
  }

  /// 「没定位到，沿用上次城市」的轻提示（有节流）。
  void _notifyLocateFallback(String city) {
    final DateTime now = DateTime.now();
    final DateTime? last = _locFallbackToastAt;
    if (last != null && now.difference(last) < _locFallbackToastGap) return;
    _locFallbackToastAt = now;
    AppLog.instance.info('weather', '自动定位回退：沿用城市 $city（已提示用户）');
    _showToast(
      AppStrings.of(context).weatherLocateFallback(city.isEmpty ? '—' : city),
    );
  }

  /// 把服务层的状态枚举转成当前语言的可读提示。
  String _localizedWeatherStatus(WeatherResult res) {
    final s = AppStrings.of(context);
    final time = res.cacheTimeLabel ?? '';
    switch (res.status) {
      case WeatherStatus.updated:
        return s.weatherUpdated(res.data?.city ?? '', time);
      case WeatherStatus.intervalSkipped:
        return res.cacheTimeLabel != null
            ? s.weatherIntervalCached(res.refreshHours, time)
            : s.weatherIntervalNoCache(res.refreshHours);
      case WeatherStatus.networkFailedWithCache:
        return s.weatherNetworkCached(time);
      case WeatherStatus.disabled:
        return s.t('ws_disabled');
      case WeatherStatus.unavailable:
        return s.t('ws_unavailable');
      case WeatherStatus.failed:
        return s.t('ws_failed');
    }
  }

  void _configureWallpaperTimer() {
    _wallpaperTimer?.cancel();
    final maxPool = _settings.wallpaperLandscapePaths.length +
        _settings.wallpaperPortraitPaths.length +
        _settings.wallpaperPaths.length;
    if (_settings.wallpaperEnabled &&
        !_settings.powerSavingMode &&
        maxPool > 1 &&
        _settings.wallpaperRotateMinutes > 0) {
      _wallpaperTimer = Timer.periodic(
        Duration(minutes: _settings.wallpaperRotateMinutes),
        (_) {
          if (!mounted) return;
          final list = _activeWallpaperPlaylist(context);
          if (list.length <= 1) return;
          final nextIndex = (_wallpaperIndex + 1) % list.length;
          setState(() {
            _wallpaperIndex = nextIndex;
            _settings = _settings.copyWith(wallpaperIndex: nextIndex);
          });
          unawaited(_persistSettings());
        },
      );
    }
  }

  void _configureRainbow() {
    if (_subPageOpen) {
      _rainbowController.stop();
      return;
    }
    final targetDuration = Duration(
      seconds: _settings.rainbowSpeed == 1
          ? 4
          : (_settings.rainbowSpeed == 2 ? 18 : 10),
    );
    if (_rainbowController.duration != targetDuration) {
      _rainbowController.duration = targetDuration;
    }
    final needsRainbow = (_currentPage == 0 &&
            (_effectiveRainbow ||
                (_settings.fontStyle == 4 &&
                    !_settings.powerSavingMode &&
                    _effectiveToolRainbow))) ||
        (_currentPage >= 1 && _currentPage <= 3 && _effectiveToolRainbow);
    if (needsRainbow) {
      if (!_rainbowController.isAnimating) {
        _rainbowController.repeat();
      }
    } else {
      _rainbowController.stop();
    }
  }

  Shader _buildRainbowShader(
    Rect bounds,
    bool isDark, {
    bool smokeMode = true,
  }) {
    final safeBounds =
        (bounds.isEmpty || bounds.width <= 0 || bounds.height <= 0)
            ? const Rect.fromLTWH(0, 0, 1, 1)
            : bounds;
    final phase = _flowPhase;

    // 烟雾流彩：宽半径柔焦径向烟雾色场（clamp 无重复平铺，无硬焦点），
    // 随时间在字形内缓缓漂移、晕染和融合。
    if (smokeMode && _settings.rainbowSpeed == 2) {
      final t = phase * pi * 2;
      final palette = isDark
          ? const [
              Color(0xFF38BDF8),
              Color(0xFFA855F7),
              Color(0xFFFB7185),
              Color(0xFFFBBF24),
              Color(0xFF34D399),
            ]
          : const [
              Color(0xFF0284C7),
              Color(0xFF7C3AED),
              Color(0xFFE11D48),
              Color(0xFFD97706),
              Color(0xFF059669),
            ];
      Color sampleSmoke(int i, double wobble) {
        final pos = (phase * palette.length + i + wobble) % palette.length;
        final i0 = pos.floor() % palette.length;
        final i1 = (i0 + 1) % palette.length;
        final f = pos - pos.floor();
        final smooth = f * f * (3.0 - 2.0 * f);
        return Color.lerp(palette[i0], palette[i1], smooth)!;
      }

      return RadialGradient(
        center: Alignment(sin(t * 0.67) * 0.48, cos(t * 0.43) * 0.36),
        radius: 1.55 + sin(t * 0.5) * 0.22,
        tileMode: TileMode.clamp,
        stops: const [0.0, 0.28, 0.56, 0.80, 1.0],
        colors: [
          sampleSmoke(0, 0.0),
          sampleSmoke(1, sin(t * 0.7) * 0.3),
          sampleSmoke(2, cos(t * 0.5) * 0.35),
          sampleSmoke(3, sin(t * 0.8) * 0.25),
          sampleSmoke(4, cos(t * 0.6) * 0.3),
        ],
      ).createShader(safeBounds);
    }

    // 慢速呼吸 / 流畅幻彩：按相位连续采样 HSV 色环（220° 宽色域覆盖整串数字），
    // 使用 TileMode.clamp 彻底避免 repeated 平铺造成的密集斜/竖条纹与发黑闪烁。
    final saturation = isDark ? 0.88 : 0.82;
    final value = isDark ? 1.0 : 0.74;
    const stops = [0.0, 0.16, 0.33, 0.50, 0.67, 0.84, 1.0];
    final colors = [
      for (final s in stops)
        HSVColor.fromAHSV(
          1.0,
          (phase * 360.0 + s * 220.0) % 360.0,
          saturation,
          value,
        ).toColor(),
    ];

    return LinearGradient(
      colors: colors,
      stops: stops,
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      tileMode: TileMode.clamp,
    ).createShader(safeBounds);
  }

  Color _resolvePrimaryColor(bool isDark) {
    if (_settings.redNightVision) {
      return const Color(0xFFD32F2F);
    }

    if (_effectiveRainbow) {
      final hue = _rainbowController.value * 360.0;
      final base = HSVColor.fromAHSV(
        1.0,
        hue,
        0.85,
        isDark ? 1.0 : 0.72,
      ).toColor();
      return _settings.powerSavingMode ? base.withValues(alpha: 0.65) : base;
    }

    Color base = Color(_settings.textColorValue);
    if (!isDark && base.computeLuminance() > 0.65) {
      base = const Color(0xFF141414);
    } else if (isDark && base.computeLuminance() < 0.08) {
      base = const Color(0xFFFFFFFF);
    }

    return _settings.powerSavingMode ? base.withValues(alpha: 0.65) : base;
  }

  Color _resolveToolColor(bool isDark) {
    if (_settings.redNightVision) {
      return const Color(0xFFD32F2F);
    }

    if (_effectiveToolRainbow) {
      final hue = _rainbowController.value * 360.0;
      final base = HSVColor.fromAHSV(
        1.0,
        hue,
        0.85,
        isDark ? 1.0 : 0.72,
      ).toColor();
      return _settings.powerSavingMode ? base.withValues(alpha: 0.65) : base;
    }

    Color base = Color(_settings.toolAccentColorValue);
    if (!isDark && base.computeLuminance() > 0.65) {
      base = const Color(0xFF141414);
    } else if (isDark && base.computeLuminance() < 0.08) {
      base = const Color(0xFFFFFFFF);
    }

    return _settings.powerSavingMode ? base.withValues(alpha: 0.65) : base;
  }

  void _startBatteryTimer() {
    _batteryTimer?.cancel();
    if (!_settings.showBattery) return;
    final intervalMinutes = _settings.powerSavingMode ? 6 : 3;
    _batteryTimer = Timer.periodic(Duration(minutes: intervalMinutes), (_) {
      if (!mounted || !_isAppForeground || !_settings.showBattery) return;
      _refreshBattery();
    });
  }

  Future<void> _initBatteryMonitor() async {
    await _refreshBattery();
    _batterySub = _battery.onBatteryStateChanged.listen((_) {
      _refreshBattery();
    });
    _startBatteryTimer();
  }

  Future<void> _refreshBattery() async {
    if (!_settings.showBattery) return;
    try {
      final level = await _battery.batteryLevel;
      final state = await _battery.batteryState;
      if (mounted) {
        _batteryNotifier.value = (level: level, state: state);
      }
    } catch (e) {
      AppLog.instance.warn('battery', '电量读取失败', e);
    }
  }

  Future<void> _enableKeepScreenOn() async {
    try {
      await WakelockPlus.enable();
    } catch (e) {
      // 常亮没开成功不会崩，但屏幕会自己灭，值得记一笔。
      AppLog.instance.warn('screen', '屏幕常亮设置失败', e);
    }
  }

  bool _isInHourWindow(int hour, int start, int end) {
    if (start == end) return true;
    if (start < end) {
      return hour >= start && hour <= end;
    }
    return hour >= start || hour <= end;
  }

  bool _isInNightWindow(DateTime now) {
    if (!_settings.nightModeEnabled && !_settings.nightPureBlackWallpaper) {
      return false;
    }
    final start = _settings.nightStartHour;
    final end = _settings.nightEndHour;
    final h = now.hour;
    if (start == end) return false;
    if (start < end) {
      return h >= start && h < end;
    }
    return h >= start || h < end;
  }

  bool get _hasActiveWallpaper {
    if (_settings.redNightVision) return false;
    if (!_settings.wallpaperEnabled ||
        _activeWallpaperPlaylist(context).isEmpty) return false;
    if (_settings.nightPureBlackWallpaper && _isInNightWindow(DateTime.now())) {
      return false;
    }
    return true;
  }

  Future<void> _applyBrightness() async {
    try {
      final now = DateTime.now();
      if (_settings.nightModeEnabled && _isInNightWindow(now)) {
        await ScreenBrightness.instance.setApplicationScreenBrightness(
          _settings.nightBrightness,
        );
      } else if (_settings.useCustomBrightness) {
        await ScreenBrightness.instance.setApplicationScreenBrightness(
          _settings.brightness,
        );
      } else if (_settings.powerSavingMode || _settings.redNightVision) {
        await ScreenBrightness.instance.setApplicationScreenBrightness(0.30);
      } else {
        await ScreenBrightness.instance.resetApplicationScreenBrightness();
      }
    } catch (e) {
      AppLog.instance.warn('screen', '应用亮度设置失败', e);
    }
  }

  void _showToast(String message) {
    _lastToastMessage = message;
    _toastNotifier.value = message;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) _toastNotifier.value = null;
    });
  }

  Future<void> _speakAlarmLabel(String label) async {
    if (_alarmVoiceBusy || !mounted) return;
    _alarmVoiceBusy = true;
    try {
      await _voiceService.speakText(
        AppStrings.of(context).t('t_alarm_fired', <String, String>{'t': label}),
        languageCode: _settings.languageCode,
        allowOnlineFallback: _settings.voiceOnlineFallback,
      );
    } catch (e) {
      // 语音失败不应影响震动闹钟和关闭操作，但留痕便于排查。
      AppLog.instance.warn('voice', '闹钟名称播报失败', e);
    } finally {
      _alarmVoiceBusy = false;
    }
  }

  void _triggerAlarm(String label) {
    _activeAlarmNotifier.value = label;
    _alarmRingTimer?.cancel();
    int ticks = 0;
    HapticFeedback.heavyImpact();
    unawaited(_speakAlarmLabel(label));

    _alarmRingTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      ticks++;
      if (!mounted || _activeAlarmNotifier.value == null || ticks >= 30) {
        timer.cancel();
        if (mounted && ticks >= 30) _activeAlarmNotifier.value = null;
        return;
      }
      HapticFeedback.heavyImpact();
      if (ticks % 3 == 0) {
        unawaited(_speakAlarmLabel(label));
      }
    });
  }

  void _dismissAlarm() {
    _alarmRingTimer?.cancel();
    _activeAlarmNotifier.value = null;
  }

  void _syncNow() {
    final now = _currentTime();
    _timeNotifier.value = now;

    // 每秒触发一次走秒短音（机械款由音频服务按秒奇偶滴/答交替）。
    if (_settings.tickSoundEnabled &&
        _isAppForeground &&
        !_subPageOpen &&
        !_isLockedNotifier.value &&
        _currentPage == 0) {
      _audioService.tickOnce(now.second);
    }
    _checkScheduledAnnounce(now);

    if (now.year != _lastDate.year ||
        now.month != _lastDate.month ||
        now.day != _lastDate.day) {
      _lastDate = now;
      _dateNotifier.value = DateFormatter.buildDateInfo(
        now,
        languageCode: _settings.languageCode,
      );
    }

    // 每个分钟只评估一次，但不再限制必须在前 2 秒命中；
    // 冷启动或主线程卡顿后，只要仍处于目标分钟内就可以触发。
    if (_alarmMinuteGate.shouldTrigger(now)) {
      final match1 = _settings.alarm1Enabled &&
          now.hour == _settings.alarm1Hour &&
          now.minute == _settings.alarm1Minute;
      final match2 = _settings.alarm2Enabled &&
          now.hour == _settings.alarm2Hour &&
          now.minute == _settings.alarm2Minute;
      if (match1 || match2) {
        final label =
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        _triggerAlarm(label);
      }
    }

    if (now.hour != _lastHour) {
      _lastHour = now.hour;
      final onTheHour = now.minute == 0 && now.second <= 2;
      if (onTheHour) {
        if (_settings.hourlyVibrate) {
          HapticFeedback.heavyImpact();
        }
        final inWindow = _isInHourWindow(
          now.hour,
          _settings.voiceStartHour,
          _settings.voiceEndHour,
        );
        if (inWindow) {
          if (_settings.hourlyChime) {
            _audioService.playPendulumChime();
          }
          if (_settings.hourlyVoice) {
            void runHourlyVoice() {
              if (!mounted || !_isAppForeground) return;
              if (!_settings.announceWeather && !_settings.announceDate) {
                unawaited(
                  _voiceService.speakTime(
                    _currentTime(),
                    languageCode: _settings.languageCode,
                    is24Hour: _settings.is24Hour,
                    followSystemLanguage: _settings.voiceFollowSystem,
                    allowOnlineFallback: _settings.voiceOnlineFallback,
                  ),
                );
              } else {
                _announceNow();
              }
            }

            if (_settings.hourlyChime) {
              Timer(const Duration(milliseconds: 3600), runHourlyVoice);
            } else {
              runHourlyVoice();
            }
          }
        }
      }
      if (_settings.nightModeEnabled) {
        _applyBrightness();
      }
    }
  }

  void _scheduleNextTick() {
    _clockTimer?.cancel();
    final now = _currentTime();
    final int delayMs;
    // 双击仅显示时分且非省电模式时，保持每秒刷新以驱动冒号每秒闪烁。
    if (_effectiveShowSeconds || !_settings.powerSavingMode) {
      delayMs = (1000 - now.millisecond).clamp(50, 1000);
    } else {
      final remainingSec = 60 - now.second;
      delayMs = (remainingSec * 1000 - now.millisecond).clamp(200, 60000);
    }
    _clockTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      _syncNow();
      _scheduleNextTick();
    });
  }

  /// 生成防烧屏偏移：双向随机、保证最小位移幅度，且避开上一次位置，
  /// 避免内容长期停留在同一组像素上造成残影。
  Offset _nextBurnInOffset(double xMax, double yMax, Offset? previous) {
    final minMag = min(xMax, yMax) * 0.45;
    for (var attempt = 0; attempt < 10; attempt++) {
      final dx = (_random.nextDouble() * 2 - 1) * xMax;
      final dy = (_random.nextDouble() * 2 - 1) * yMax;
      final mag = sqrt(dx * dx + dy * dy);
      if (mag < minMag) continue;
      if (previous != null && (previous - Offset(dx, dy)).distance < minMag) {
        continue;
      }
      return Offset(dx, dy);
    }
    // 兜底：取四角之一，确保与中心有足够距离。
    return Offset(xMax, yMax);
  }

  void _configureBurnInTimer() {
    _burnInTimer?.cancel();
    if (!_settings.burnInProtection) {
      _burnInOffsetNotifier.value = Offset.zero;
      _statusBurnInOffsetNotifier.value = Offset.zero;
      _lastMainBurnInOffset = Offset.zero;
      _lastStatusBurnInOffset = Offset.zero;
      return;
    }
    final minutes = _settings.powerSavingMode
        ? (_settings.burnInIntervalMinutes < 3
            ? 5
            : _settings.burnInIntervalMinutes)
        : _settings.burnInIntervalMinutes.clamp(2, 5);
    final maxShift = _settings.burnInShiftPixels.clamp(2.0, 12.0);
    final statusMaxX = (maxShift * 1.4).clamp(4.0, 16.0);
    final statusMaxY = (maxShift * 0.85).clamp(2.0, 10.0);
    _burnInTimer = Timer.periodic(Duration(minutes: minutes), (_) {
      if (!mounted || !_settings.burnInProtection) return;
      // 主内容：双向漂移，避开上一次落点并保证最小幅度。
      _lastMainBurnInOffset = _nextBurnInOffset(
        maxShift,
        maxShift,
        _lastMainBurnInOffset,
      );
      _burnInOffsetNotifier.value = _lastMainBurnInOffset;
      // 贴边状态栏（闹钟/天气/电量）：同样双向独立漂移，
      // 避免左上角与底部边缘的固定像素长期点亮。
      _lastStatusBurnInOffset = _nextBurnInOffset(
        statusMaxX,
        statusMaxY,
        _lastStatusBurnInOffset,
      );
      _statusBurnInOffsetNotifier.value = _lastStatusBurnInOffset;
    });
  }

  void _resetHideControlsTimer() {
    _tapDebounceTimer?.cancel();
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) _showControlsNotifier.value = false;
    });
  }

  void _onScreenTap() {
    _noteUserActive();
    if (_activeAlarmNotifier.value != null) {
      _tapDebounceTimer?.cancel();
      _tapCount = 0;
      _dismissAlarm();
      return;
    }
    if (_isLockedNotifier.value) {
      _tapDebounceTimer?.cancel();
      _tapCount = 0;
      _showToast(AppStrings.of(context).t('t_locked'));
      return;
    }
    // 仅在主时钟页启用单/双/三击短窗口判定，避免三击切表盘时前两下误切秒数。
    if (_currentPage != 0) {
      _tapDebounceTimer?.cancel();
      _tapCount = 0;
      final next = !_showControlsNotifier.value;
      _showControlsNotifier.value = next;
      _hideControlsTimer?.cancel();
      if (next) {
        _resetHideControlsTimer();
      }
      return;
    }
    _tapCount += 1;
    _tapDebounceTimer?.cancel();
    if (_tapCount >= 3) {
      _tapCount = 0;
      unawaited(_cycleClockStyle());
      return;
    }
    _tapDebounceTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final count = _tapCount;
      _tapCount = 0;
      if (count == 2) {
        unawaited(_onDoubleTap());
      } else if (count == 1) {
        final next = !_showControlsNotifier.value;
        _showControlsNotifier.value = next;
        _hideControlsTimer?.cancel();
        if (next) {
          _resetHideControlsTimer();
        }
      }
    });
  }

  Future<void> _onDoubleTap() async {
    _noteUserActive();
    if (_isLockedNotifier.value) return;
    if (_currentPage != 0) return;
    if (_settings.powerSavingMode) {
      _showToast(AppStrings.of(context).t('t_ps_hide_seconds'));
      return;
    }
    final next = _settings.copyWith(showSeconds: !_settings.showSeconds);
    await _updateSettings(next, persist: true);
    // 存盘是个 await，期间页面可能已经被销毁（切后台/被系统回收），
    // 这时再取 context 会报错，所以先确认还在树上。
    if (!mounted) return;
    final s = AppStrings.of(context);
    _showToast(s.t(next.showSeconds ? 't_seconds_on' : 't_seconds_off'));
  }

  void _toggleScreenLock() {
    final next = !_isLockedNotifier.value;
    _isLockedNotifier.value = next;
    _hideControlsTimer?.cancel();
    _showControlsNotifier.value = false;
    HapticFeedback.mediumImpact();
    _syncTickPlayback();
    final s = AppStrings.of(context);
    _showToast(s.t(next ? 't_lock_on' : 't_lock_off'));
  }

  // 桌面表盘快捷按钮已按需求移除；保留切换逻辑，供设置或后续入口复用。
  Future<void> _cycleClockStyle() async {
    _resetHideControlsTimer();
    final nextStyle = (_settings.fontStyle + 1) % 5;
    final next = _settings.copyWith(fontStyle: nextStyle);
    await _updateSettings(next, persist: true);
    // 同上：await 之后先确认页面还在，再取文案。
    if (!mounted) return;
    final s = AppStrings.of(context);
    _showToast(s.toastFace(s.t('face_$nextStyle')));
  }

  void _onLongPress() {
    _noteUserActive();
    if (_isLockedNotifier.value) {
      _isLockedNotifier.value = false;
      HapticFeedback.mediumImpact();
      _syncTickPlayback();
      _showToast(AppStrings.of(context).t('t_lock_off'));
    }
  }

  Future<void> _onBrightnessDragStart(DragStartDetails details) async {
    _noteUserActive();
    if (_isLockedNotifier.value) return;
    try {
      _gestureStartBrightness = _settings.useCustomBrightness
          ? _settings.brightness
          : await ScreenBrightness.instance.application;
    } catch (_) {
      AppLog.instance.warn('screen', '读取当前亮度失败，按设置值继续');
      _gestureStartBrightness = _settings.brightness;
    }
  }

  Future<void> _onBrightnessDragUpdate(DragUpdateDetails details) async {
    if (_isLockedNotifier.value) return;
    final screenHeight = MediaQuery.of(context).size.height;
    final delta = -details.delta.dy / (screenHeight * 0.75);
    final nextBrightness = (_gestureStartBrightness + delta).clamp(0.05, 1.0);
    _gestureStartBrightness = nextBrightness;
    final pct = (nextBrightness * 100).round();
    if (pct == _lastBrightnessPercent) return;
    _lastBrightnessPercent = pct;

    _settings = _settings.copyWith(
      useCustomBrightness: true,
      brightness: nextBrightness,
    );
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(
        nextBrightness,
      );
    } catch (e) {
      // 拖动中每帧都会设置，失败只影响当前观感：只在首次失败记一行，避免刷屏。
      if (!_brightnessDragErrorLogged) {
        _brightnessDragErrorLogged = true;
        AppLog.instance.warn('screen', '拖动调亮度失败', e);
      }
    }
    // 调系统亮度也是 await，回来时页面可能已关闭。
    if (!mounted) return;
    _showToast(AppStrings.of(context).toastBright(pct));
  }

  Future<void> _onBrightnessDragEnd(DragEndDetails details) async {
    if (_isLockedNotifier.value) return;
    await _persistSettings();
  }

  /// 统一的设置保存入口：失败时留日志，并给用户一次轻提示。
  /// 各界面仍照旧调用（签名不变），只是把"存不上"变成看得见的事。
  Future<void> _persistSettings([ClockSettings? settings]) async {
    await widget.settingsService.save(settings ?? _settings);
    if (!mounted) return;
    if (widget.settingsService.consumeSaveFailure()) {
      _showToast(AppStrings.of(context).toastSaveFailed());
    }
  }

  Future<void> _openSettings() async {
    _hideControlsTimer?.cancel();
    _showControlsNotifier.value = false;

    // 进入设置时暂停纯视觉的流光动画与走秒声（时钟调度保留，避免漏掉闹钟/整点报时）。
    _subPageOpen = true;
    _rainbowController.stop();
    WeatherMotion.instance.setActive(false);
    _audioService.stopTickSound();

    final updated = await Navigator.of(context).push<ClockSettings>(
      PageRouteBuilder<ClockSettings>(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, __, ___) => SettingsScreen(
          settings: _settings,
          voiceService: _voiceService,
          audioService: _audioService,
          onLiveChanged: (newSettings) {
            _updateSettings(newSettings, persist: false);
          },
        ),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );

    _subPageOpen = false;
    if (updated != null) {
      await _updateSettings(updated, persist: true);
    }
    // 无论设置是否有变更，都重新对齐时间并恢复走时/流光/走秒声。
    _syncNow();
    _scheduleNextTick();
    _configureRainbow();
    _syncIconMotion();
    _syncTickPlayback();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  Future<void> _updateSettings(
    ClockSettings newSettings, {
    required bool persist,
  }) async {
    final wasShowingSeconds = _effectiveShowSeconds;
    final themeChanged = newSettings.themeMode != _settings.themeMode;
    final languageChanged = newSettings.languageCode != _settings.languageCode;
    final orientationChanged =
        newSettings.allowAutoRotate != _settings.allowAutoRotate;
    final brightnessChanged =
        newSettings.useCustomBrightness != _settings.useCustomBrightness ||
            newSettings.brightness != _settings.brightness ||
            newSettings.powerSavingMode != _settings.powerSavingMode ||
            newSettings.redNightVision != _settings.redNightVision ||
            newSettings.nightModeEnabled != _settings.nightModeEnabled ||
            newSettings.nightStartHour != _settings.nightStartHour ||
            newSettings.nightEndHour != _settings.nightEndHour ||
            newSettings.nightBrightness != _settings.nightBrightness;
    final burnInChanged = newSettings.burnInProtection !=
            _settings.burnInProtection ||
        newSettings.powerSavingMode != _settings.powerSavingMode ||
        newSettings.burnInIntervalMinutes != _settings.burnInIntervalMinutes ||
        newSettings.burnInShiftPixels != _settings.burnInShiftPixels;
    final weatherJustEnabled =
        newSettings.weatherEnabled && !_settings.weatherEnabled;
    final weatherSourceChanged =
        newSettings.weatherProvider != _settings.weatherProvider ||
            newSettings.weatherAutoLocate != _settings.weatherAutoLocate ||
            newSettings.weatherCity != _settings.weatherCity;
    final weatherCoordinatesChanged =
        newSettings.weatherLat != _settings.weatherLat ||
            newSettings.weatherLon != _settings.weatherLon;
    final weatherChanged =
        newSettings.weatherEnabled != _settings.weatherEnabled ||
            weatherCoordinatesChanged ||
            weatherSourceChanged;
    final tickChanged =
        newSettings.tickSoundEnabled != _settings.tickSoundEnabled ||
            newSettings.tickSoundVolume != _settings.tickSoundVolume ||
            newSettings.tickSoundStyle != _settings.tickSoundStyle;
    final alertChanged = newSettings.alertEnabled != _settings.alertEnabled ||
        newSettings.alertPollMinutes != _settings.alertPollMinutes;
    // 手动选城 / 坐标修正 / 定位方式切换后，预警必须按新位置立即重拉，
    // 不能只等预警轮询或 30 秒节流。
    final alertLocationChanged =
        newSettings.weatherCity != _settings.weatherCity ||
            newSettings.weatherLat != _settings.weatherLat ||
            newSettings.weatherLon != _settings.weatherLon ||
            newSettings.weatherAutoLocate != _settings.weatherAutoLocate;
    final ntpChanged = newSettings.ntpOffsetMs != _settings.ntpOffsetMs ||
        newSettings.customTimeEnabled != _settings.customTimeEnabled ||
        newSettings.customTimeOffsetMs != _settings.customTimeOffsetMs;
    final batteryChanged = newSettings.showBattery != _settings.showBattery;
    final wallpaperTimerChanged = newSettings.wallpaperEnabled !=
            _settings.wallpaperEnabled ||
        newSettings.wallpaperLandscapePaths.length !=
            _settings.wallpaperLandscapePaths.length ||
        newSettings.wallpaperPortraitPaths.length !=
            _settings.wallpaperPortraitPaths.length ||
        newSettings.wallpaperPaths.length != _settings.wallpaperPaths.length ||
        newSettings.wallpaperRotateMinutes !=
            _settings.wallpaperRotateMinutes ||
        newSettings.wallpaperTransition != _settings.wallpaperTransition ||
        newSettings.wallpaperIndex != _settings.wallpaperIndex ||
        newSettings.powerSavingMode != _settings.powerSavingMode;
    final powerSavingChanged =
        newSettings.powerSavingMode != _settings.powerSavingMode;

    setState(() {
      _settings = newSettings;
      final isLandscape =
          MediaQuery.sizeOf(context).width >= MediaQuery.sizeOf(context).height;
      final activePool = WallpaperStorageService.resolvePlaylist(
        isLandscape: isLandscape,
        landscapeCustom: _settings.wallpaperLandscapePaths,
        portraitCustom: _settings.wallpaperPortraitPaths,
        legacyPaths: _settings.wallpaperPaths,
      );
      if (activePool.isEmpty) {
        _wallpaperIndex = 0;
      } else {
        _wallpaperIndex = _settings.wallpaperIndex.clamp(
          0,
          activePool.length - 1,
        );
      }
    });

    if (themeChanged) {
      widget.onThemeModeChanged(newSettings.themeMode);
    }
    if (languageChanged) {
      widget.onLanguageChanged?.call(newSettings.languageCode);
      _dateNotifier.value = DateFormatter.buildDateInfo(
        _lastDate,
        languageCode: newSettings.languageCode,
      );
    }

    _configureRainbow();
    _syncIconMotion();
    if (wallpaperTimerChanged) {
      _configureWallpaperTimer();
    }

    if (orientationChanged) {
      await applyOrientation(newSettings.allowAutoRotate);
    }
    if (_effectiveShowSeconds != wasShowingSeconds || powerSavingChanged) {
      _syncNow();
      _scheduleNextTick();
      _startBatteryTimer();
    }
    if (brightnessChanged) {
      await _applyBrightness();
    }
    if (burnInChanged) {
      _configureBurnInTimer();
    }
    if (weatherChanged) {
      // 切城市/换数据源/刚开启，或自动定位拿到新坐标时都强制刷新，
      // 不被刷新间隔节流，保证实况与动态视频立即对应最新位置。
      _configureWeather(
        forceRefresh: weatherSourceChanged ||
            weatherJustEnabled ||
            weatherCoordinatesChanged,
      );
    }
    if (alertChanged) {
      _configureAlerts();
    }
    final autoLocateJustEnabled =
        newSettings.weatherAutoLocate && !_settings.weatherAutoLocate;
    if (autoLocateJustEnabled && newSettings.weatherEnabled) {
      unawaited(_refreshWeather(manual: false, force: true));
    }
    if ((alertLocationChanged || autoLocateJustEnabled) &&
        newSettings.alertEnabled) {
      unawaited(_refreshAlerts(force: true));
    }
    if (tickChanged) {
      _syncTickPlayback();
    }
    if (ntpChanged) {
      _syncNow();
    }
    if (batteryChanged && newSettings.showBattery) {
      await _refreshBattery();
    }
    if (persist) {
      await _persistSettings(newSettings);
    }
  }

  String? _buildCountdownText(DateTime now) {
    if (!_settings.showCountdown) return null;
    final parsed = DateTime.tryParse(_settings.countdownDateIso);
    if (parsed == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(parsed.year, parsed.month, parsed.day);
    final diff = target.difference(today).inDays;
    final strings = AppStrings.of(context);
    final title = _settings.countdownTitle.trim().isEmpty
        ? strings.t('cd_default_title')
        : _settings.countdownTitle.trim();
    final args = <String, String>{'t': title, 'd': '${diff.abs()}'};
    if (diff > 0) return strings.t('cd_until', args);
    if (diff == 0) return strings.t('cd_today', args);
    return strings.t('cd_since', args);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WeatherContrast.instance.removeListener(_onWeatherContrastChanged);
    PrivacyConsentService.instance.removeListener(_onPrivacyConsentChanged);
    _batterySub?.cancel();
    _clockTimer?.cancel();
    _burnInTimer?.cancel();
    _hideControlsTimer?.cancel();
    _batteryTimer?.cancel();
    _toastTimer?.cancel();
    _alarmRingTimer?.cancel();
    _wallpaperTimer?.cancel();
    _alertFetchTimer?.cancel();
    _alertTickTimer?.cancel();
    _weatherAutoTimer?.cancel();
    _timeNotifier.dispose();
    _dateNotifier.dispose();
    _burnInOffsetNotifier.dispose();
    _statusBurnInOffsetNotifier.dispose();
    _showControlsNotifier.dispose();
    _isLockedNotifier.dispose();
    _batteryNotifier.dispose();
    _toastNotifier.dispose();
    _activeAlarmNotifier.dispose();
    _rainbowController.dispose();
    WeatherMotion.instance.detach();
    _pageController.dispose();
    _voiceService.dispose();
    _audioService.dispose();
    WakelockPlus.disable();
    super.dispose();
  }


  List<Shadow>? get _textShadows {
    if (_hasActiveWallpaper && _settings.wallpaperCardStyle == 1) {
      return const [
        Shadow(color: Color(0x73000000), blurRadius: 10, offset: Offset(0, 2)),
      ];
    }
    // 天气动态视频：按壁纸亮度给文字配反向柔光，保证任何片段上都有对比。
    // 亮背景用深色字 → 加浅色外发光；暗背景用浅色字 → 加深色投影。
    if (_weatherVideoVisibleCache) {
      // 浅色字恒配深色投影，不随片段亮度变化。
      return const [
        Shadow(color: Color(0xCC000000), blurRadius: 18, offset: Offset(0, 2)),
        Shadow(color: Color(0x88000000), blurRadius: 4, offset: Offset(0, 0)),
      ];
    }
    return null;
  }

  List<Shadow> get _rainbowOuterShadows {
    final base = _textShadows;
    if (base != null && base.isNotEmpty) return base;
    return const [
      Shadow(color: Color(0x99000000), blurRadius: 10, offset: Offset(0, 2)),
    ];
  }


  Widget _buildTimeDisplay(
    DateTime now,
    Color primaryColor,
    Color secondaryColor,
    bool isDark, {
    bool forceHideSeconds = false,
  }) {
    final showSec = _effectiveShowSeconds && !forceHideSeconds;
    final timeText = DateFormatter.formatTime(
      now,
      is24Hour: _settings.is24Hour,
      showSeconds: showSec,
    );
    final baseSize = showSec ? 132.0 : 168.0;
    final fontSize =
        (baseSize * _settings.fontScale * _tabletDisplayScale).toDouble();

    if (_settings.fontStyle == 4) {
      return AnalogClockDisplay(
        now: now,
        primaryColor: primaryColor,
        secondHandColor: _resolveToolColor(isDark),
        // 指针表盘常显秒针：双击切“仅时分”对指针表没意义，缺了秒针整块表
        // 看着像停摆。只在省电模式（此时走针也降到每分钟一次）才收起来。
        showSeconds: !_settings.powerSavingMode,
        activeShaderBuilder: _effectiveRainbow
            ? (bounds) => _buildRainbowShader(bounds, isDark)
            : null,
        size: (168.0 * _settings.fontScale * _tabletDisplayScale).toDouble(),
      );
    }

    if (_settings.fontStyle == 3) {
      return FlipClockDisplay(
        timeText: timeText,
        periodText: _settings.is24Hour ? null : DateFormatter.formatPeriod(now),
        primaryColor: primaryColor,
        secondaryColor: secondaryColor,
        isDark: isDark,
        height: fontSize * 0.92,
        activeShaderBuilder: _effectiveRainbow
            ? (bounds) => _buildRainbowShader(bounds, isDark)
            : null,
      );
    }

    if (_settings.fontStyle == 2) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!_settings.is24Hour)
            Padding(
              padding: const EdgeInsets.only(right: 14, bottom: 6),
              child: _wrapRainbowWithShadow(
                child: Text(
                  DateFormatter.formatPeriod(now),
                  style: TextStyle(
                    color: _effectiveRainbow ? Colors.white : secondaryColor,
                    fontSize: fontSize * 0.22,
                    fontWeight: isDark ? FontWeight.w500 : FontWeight.w600,
                    letterSpacing: 2,
                    shadows: _effectiveRainbow ? null : _textShadows,
                  ),
                ),
                shadowChild: _effectiveRainbow && _settings.rainbowShadow
                    ? Text(
                        DateFormatter.formatPeriod(now),
                        style: TextStyle(
                          color: Colors.transparent,
                          fontSize: fontSize * 0.22,
                          fontWeight: isDark ? FontWeight.w500 : FontWeight.w600,
                          letterSpacing: 2,
                          shadows: _rainbowOuterShadows,
                        ),
                      )
                    : null,
                isDark: isDark,
              ),
            ),
          SevenSegmentClock(
            timeText: timeText,
            activeColor: primaryColor,
            inactiveColor: Colors.transparent,
            activeShaderBuilder: _effectiveRainbow
                ? (bounds) => _buildRainbowShader(bounds, isDark)
                : null,
            height: fontSize * 0.88,
          ),
        ],
      );
    }

    final isThin = _settings.fontStyle == 1;
    final FontWeight weight;
    if (isThin) {
      weight = isDark ? FontWeight.w200 : FontWeight.w300;
    } else {
      weight = isDark ? FontWeight.w600 : FontWeight.w700;
    }

    Widget buildClockRow({required bool isShadowLayer}) {
      final periodStyle = TextStyle(
        color: isShadowLayer
            ? Colors.transparent
            : (_effectiveRainbow ? Colors.white : secondaryColor),
        fontSize: fontSize * 0.24,
        fontWeight: isThin ? FontWeight.w300 : FontWeight.w600,
        letterSpacing: 2,
        shadows: isShadowLayer
            ? _rainbowOuterShadows
            : (_effectiveRainbow ? null : _textShadows),
      );
      final textStyle = TextStyle(
        color: isShadowLayer
            ? Colors.transparent
            : (_effectiveRainbow ? Colors.white : primaryColor),
        fontSize: fontSize,
        fontWeight: weight,
        height: 1.05,
        letterSpacing: isThin ? 4 : 2,
        fontFamily: isThin ? 'sans-serif-thin' : 'monospace',
        fontFeatures: const [FontFeature.tabularFigures()],
        shadows: isShadowLayer
            ? _rainbowOuterShadows
            : (_effectiveRainbow ? null : _textShadows),
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          if (!_settings.is24Hour)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Text(
                DateFormatter.formatPeriod(now),
                style: periodStyle,
              ),
            ),
          Builder(
            builder: (_) {
              if (showSec || !timeText.contains(':')) {
                return Text(
                  timeText,
                  maxLines: 1,
                  softWrap: false,
                  style: textStyle,
                );
              }
              final parts = timeText.split(':');
              final colonOpacity = _settings.powerSavingMode
                  ? 1.0
                  : (now.second.isEven ? 1.0 : 0.16);
              return Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    parts[0],
                    maxLines: 1,
                    softWrap: false,
                    style: textStyle,
                  ),
                  AnimatedOpacity(
                    opacity: colonOpacity,
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      ':',
                      maxLines: 1,
                      softWrap: false,
                      style: textStyle,
                    ),
                  ),
                  Text(
                    parts[1],
                    maxLines: 1,
                    softWrap: false,
                    style: textStyle,
                  ),
                ],
              );
            },
          ),
        ],
      );
    }

    return _wrapRainbowWithShadow(
      child: buildClockRow(isShadowLayer: false),
      shadowChild: _effectiveRainbow && _settings.rainbowShadow
          ? buildClockRow(isShadowLayer: true)
          : null,
      isDark: isDark,
    );
  }

  Widget _buildClockPage(
    Color primaryColor,
    Color secondaryColor,
    bool isDark,
  ) {
    final clockSize = MediaQuery.sizeOf(context);
    // 手机竖屏：压缩间距与日期字号，并为顶部天气/快捷栏、底部电池预留安全高度，
    // 避免大时钟与贴边状态信息在垂直方向挤在一起。
    final isPortraitCompact =
        clockSize.height > clockSize.width && clockSize.shortestSide < 600;

    final split = _usePortraitSplit;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          flex: split ? 5 : 3,
          child: RepaintBoundary(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ValueListenableBuilder<DateTime>(
                valueListenable: _timeNotifier,
                builder: (context, now, _) {
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 0.95,
                            end: 1.0,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey<int>(_settings.fontStyle),
                      child: _buildTimeDisplay(
                        now,
                        primaryColor,
                        secondaryColor,
                        isDark,
                        forceHideSeconds: split,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (split)
          Flexible(
            flex: 2,
            child: RepaintBoundary(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ValueListenableBuilder<DateTime>(
                  valueListenable: _timeNotifier,
                  builder: (context, now, _) {
                    final secText = now.second.toString().padLeft(2, '0');
                    final secStyle = TextStyle(
                      color: _effectiveRainbow
                          ? Colors.white.withValues(alpha: 0.9)
                          : secondaryColor,
                      fontSize:
                          (96 * _settings.fontScale * _tabletDisplayScale)
                              .toDouble(),
                      fontWeight: isDark ? FontWeight.w300 : FontWeight.w400,
                      height: 1.05,
                      letterSpacing: 2,
                      fontFamily: 'monospace',
                      fontFeatures: const [FontFeature.tabularFigures()],
                      shadows: _effectiveRainbow ? null : _textShadows,
                    );
                    return _wrapRainbowWithShadow(
                      child: Text(
                        secText,
                        maxLines: 1,
                        softWrap: false,
                        style: secStyle,
                      ),
                      shadowChild: _effectiveRainbow && _settings.rainbowShadow
                          ? Text(
                              secText,
                              maxLines: 1,
                              softWrap: false,
                              style: secStyle.copyWith(
                                color: Colors.transparent,
                                shadows: _rainbowOuterShadows,
                              ),
                            )
                          : null,
                      isDark: isDark,
                    );
                  },
                ),
              ),
            ),
          ),
        SizedBox(height: isPortraitCompact ? 6 : 14),
        Flexible(
          flex: 1,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ValueListenableBuilder<DateInfo>(
              valueListenable: _dateNotifier,
              builder: (context, info, _) {
                final subFontSize = ((isPortraitCompact ? 21.0 : 26.0) *
                        _settings.fontScale *
                        _tabletDisplayScale)
                    .toDouble();
                final strings = AppStrings.of(context);
                // 非中文界面没有农历字段，过滤空项避免出现多余的分隔符。
                final items = <String>[
                  if (info.weekday.trim().isNotEmpty) info.weekday,
                  if (info.lunarDate.trim().isNotEmpty) info.lunarDate,
                  if (_settings.showGregorianDate &&
                      info.gregorianDate.trim().isNotEmpty)
                    info.gregorianDate,
                  if (_settings.showSolarTermAndFestival &&
                      (info.solarTermOrFestival ?? '').isNotEmpty)
                    info.solarTermOrFestival!,
                ];

                final countdownText = _buildCountdownText(_lastDate);
                final extraItems = <String>[
                  if (_settings.showYearProgress)
                    strings.t('year_progress', <String, String>{
                      'p': '${info.yearProgressPercent}',
                    }),
                  if (countdownText != null) countdownText,
                ];

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _announceNow,
                      child: Builder(
                        builder: (_) {
                          final infoText = items.join('   ·   ');
                          final infoStyle = TextStyle(
                            color: _effectiveRainbow
                                ? Colors.white.withValues(alpha: 0.85)
                                : secondaryColor,
                            fontSize: subFontSize,
                            fontWeight:
                                isDark ? FontWeight.w400 : FontWeight.w500,
                            letterSpacing: 1.2,
                            shadows: _effectiveRainbow ? null : _textShadows,
                          );
                          return _wrapRainbowWithShadow(
                            child: Text(
                              infoText,
                              maxLines: 1,
                              softWrap: false,
                              style: infoStyle,
                            ),
                            shadowChild:
                                _effectiveRainbow && _settings.rainbowShadow
                                    ? Text(
                                        infoText,
                                        maxLines: 1,
                                        softWrap: false,
                                        style: infoStyle.copyWith(
                                          color: Colors.transparent,
                                          shadows: _rainbowOuterShadows,
                                        ),
                                      )
                                    : null,
                            isDark: isDark,
                          );
                        },
                      ),
                    ),
                    if (extraItems.isNotEmpty) ...[
                      SizedBox(height: isPortraitCompact ? 3 : 5),
                      Text(
                        extraItems.join('  ·  '),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: secondaryColor.withValues(alpha: 0.72),
                          fontSize: subFontSize * 0.65,
                          letterSpacing: 1.2,
                          shadows: _textShadows,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );

    // 壁纸文字增强样式：0 无 / 1 柔和投影 / 2 磨砂玻璃卡片 / 3 磨砂玻璃底框
    final int wallpaperCardStyle =
        _hasActiveWallpaper ? _settings.wallpaperCardStyle : 0;

    Widget decorateCard(Widget child) {
      switch (wallpaperCardStyle) {
        case 2:
          return ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: (isDark ? Colors.black : Colors.white).withValues(
                    alpha: 0.36,
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: (isDark ? Colors.white : Colors.black).withValues(
                      alpha: 0.16,
                    ),
                  ),
                ),
                child: child,
              ),
            ),
          );
        case 3:
          // 轻量底框：更小的模糊半径与留白，只把文字从壁纸上“托起一层”。
          return ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: (isDark ? Colors.black : Colors.white).withValues(
                    alpha: 0.18,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: (isDark ? Colors.white : Colors.black).withValues(
                      alpha: 0.08,
                    ),
                  ),
                ),
                child: child,
              ),
            ),
          );
        default:
          return child;
      }
    }

    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    // 顶部天气 / 预警 / 快捷同一行，按时钟缩放预留安全高度，
    // 让大时钟只在该区域以下居中，避免数字压住顶部图标。
    final hudIcon = (16 * _settings.weatherFontScale.clamp(0.8, 2.5)).clamp(
      14.0,
      40.0,
    );
    final topReserve = isPortraitCompact
        ? (10 + hudIcon + 14).clamp(56.0, 96.0)
        : ((isTablet ? 20.0 : 14.0) + hudIcon + 16.0);
    final bottomReserve = isPortraitCompact ? 34.0 : (isTablet ? 28.0 : 16.0);
    final horizontalPad = isPortraitCompact ? 18.0 : (isTablet ? 48.0 : 24.0);
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPad,
          topReserve,
          horizontalPad,
          bottomReserve,
        ),
        child: decorateCard(content),
      ),
    );
  }

  /// 左上角电池状态（图标 + 百分比）。

  /// 顶部闹钟时间（未开启任何闹钟时不占位）。

  /// 天气 + 预警图标同行（仅时钟主页显示，同一条水平中线对齐）。

  /// 左上状态簇：闹钟 + 天气（挂防烧屏漂移）。
  /// 横屏按屏宽比例限宽；竖屏 [compact] 时宽度交给父级 Expanded，
  /// 与右侧快捷栏组成同一弹性行，避免窄屏互相重叠。

  /// 竖屏快捷栏可见时需要为其预留的宽度（按钮 40 + 间距 8）。
  double _quickControlsReservedWidth() {
    // 竖屏快捷栏严格只保留设置图标；日期行仍可直接触发完整播报。
    return 40.0;
  }

  List<String> _activeWallpaperPlaylist(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width >= size.height;
    return WallpaperStorageService.resolvePlaylist(
      isLandscape: isLandscape,
      landscapeCustom: _settings.wallpaperLandscapePaths,
      portraitCustom: _settings.wallpaperPortraitPaths,
      legacyPaths: _settings.wallpaperPaths,
    );
  }


  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkEffective(context);
    // 记录天气动态视频是否可见，并据此决定主页前景明暗（跟随壁纸亮度）。
    _weatherVideoVisibleCache = _isWeatherVideoVisible(context);
    final homeDark = _homeForegroundDark(isDark);
    final bgColor = isDark ? const Color(0xFF000000) : const Color(0xFFFAFAFA);

    // 刘海/挖孔屏横屏时左右安全区往往不对称，会让 SafeArea 内的居中时钟整体偏向一侧。
    // 这里只把居中时钟内容按物理屏幕中心做水平修正；天气、电量等贴边元素仍留在安全区内。
    final _mediaPadding = MediaQuery.of(context).padding;
    final _clockCenterDx = (_mediaPadding.right - _mediaPadding.left) / 2;

    final screenSize = MediaQuery.sizeOf(context);
    // 竖屏（含平板竖屏）顶部空间紧张：天气与快捷栏改为避让式布局，
    // 秒数提示气泡下移；横屏床头布局维持原定位。
    final isPortraitLayout = screenSize.height > screenSize.width;

    return Scaffold(
      backgroundColor: bgColor,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onScreenTap,
        onLongPress: _onLongPress,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 背景层（静态壁纸/星空）随防烧屏策略做细微整体漂移，
            // 避免固定照片或背景图案在同一组像素上长期点亮。
            ValueListenableBuilder<Offset>(
              valueListenable: _burnInOffsetNotifier,
              builder: (context, offset, child) {
                final bgAnimDuration = _settings.powerSavingMode
                    ? Duration.zero
                    : const Duration(milliseconds: 1400);
                // 背景层会随防烧屏漂移平移；cover 视频/壁纸在裁剪后没有富余
                // 像素，直接平移会在对侧露出黑底。按最大漂移量做等比“出血”
                // 放大，保证任意漂移位置都铺满整个屏幕。
                final shortestSide = MediaQuery.sizeOf(context).shortestSide;
                final bleedScale = _settings.burnInProtection
                    ? 1.0 +
                        2.0 *
                            (_settings.burnInShiftPixels.clamp(2.0, 12.0) +
                                2.0) /
                            shortestSide
                    : 1.0;
                return TweenAnimationBuilder<Offset>(
                  tween: Tween<Offset>(end: offset),
                  duration: bgAnimDuration,
                  curve: Curves.easeInOutCubic,
                  child: child,
                  builder: (context, animOffset, inner) => Transform.translate(
                    offset: animOffset,
                    child: Transform.scale(scale: bleedScale, child: inner),
                  ),
                );
              },
              child: _buildBackgroundLayers(isDark),
            ),
            SafeArea(
              child: Builder(
                builder: (context) {
                  final staticPrimary = _resolvePrimaryColor(homeDark);
                  final primaryColor = staticPrimary;

                  return Stack(
                    children: [
                      Transform.translate(
                        offset: Offset(_clockCenterDx, 0),
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _isLockedNotifier,
                          builder: (context, isLocked, _) {
                            final staticToolPrimary = _resolveToolColor(isDark);
                            final staticToolSecondary =
                                staticToolPrimary.withValues(
                              alpha: _settings.burnInProtection ? 0.72 : 0.85,
                            );
                            // 倒计时与秒表始终严格采用“倒计时与秒针常用颜色”当前生效颜色，
                            // 不受壁纸明暗反转或流光彩虹覆盖影响。
                            final fixedToolPrimary = _settings.redNightVision
                                ? const Color(0xFFD32F2F)
                                : (_settings.powerSavingMode
                                    ? Color(_settings.toolAccentColorValue)
                                        .withValues(alpha: 0.65)
                                    : Color(_settings.toolAccentColorValue));
                            final fixedToolSecondary =
                                fixedToolPrimary.withValues(
                              alpha: _settings.burnInProtection ? 0.72 : 0.85,
                            );

                            final burnInAnimDuration = _settings.powerSavingMode
                                ? Duration.zero
                                : const Duration(milliseconds: 1400);
                            return ValueListenableBuilder<Offset>(
                              valueListenable: _burnInOffsetNotifier,
                              builder: (context, offset, child) {
                                return TweenAnimationBuilder<Offset>(
                                  tween: Tween<Offset>(end: offset),
                                  duration: burnInAnimDuration,
                                  curve: Curves.easeInOutCubic,
                                  child: child,
                                  builder: (context, animOffset, inner) {
                                    return Transform.translate(
                                      offset: animOffset,
                                      child: inner,
                                    );
                                  },
                                );
                              },
                              child: PageView(
                                controller: _pageController,
                                onPageChanged: (index) {
                                  if (_currentPage != index) {
                                    setState(() {
                                      _currentPage = index;
                                    });
                                    _configureRainbow();
                                    _syncTickPlayback();
                                  }
                                },
                                physics: isLocked
                                    ? const NeverScrollableScrollPhysics()
                                    : const BouncingScrollPhysics(),
                                children: [
                                  TickerMode(
                                    enabled: _currentPage == 0,
                                    child: RepaintBoundary(
                                      child: AnimatedBuilder(
                                        animation: _rainbowController,
                                        builder: (context, _) {
                                          final p = _resolvePrimaryColor(
                                            homeDark,
                                          );
                                          final s = p.withValues(
                                            alpha: _settings.burnInProtection
                                                ? 0.72
                                                : 0.85,
                                          );
                                          return _buildClockPage(
                                            p,
                                            s,
                                            homeDark,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  TickerMode(
                                    enabled: _currentPage == 1,
                                    child: RepaintBoundary(
                                      child: _effectiveToolRainbow &&
                                              _currentPage == 1
                                          ? AnimatedBuilder(
                                              animation: _rainbowController,
                                              builder: (context, _) {
                                                final tp = _resolveToolColor(
                                                  isDark,
                                                );
                                                final ts = tp.withValues(
                                                  alpha:
                                                      _settings.burnInProtection
                                                          ? 0.72
                                                          : 0.85,
                                                );
                                                return PomodoroView(
                                                  primaryColor: tp,
                                                  secondaryColor: ts,
                                                  fontScale: (_settings
                                                              .fontScale *
                                                          _tabletDisplayScale)
                                                      .toDouble(),
                                                  activeShaderBuilder:
                                                      (bounds) =>
                                                          _buildRainbowShader(
                                                    bounds,
                                                    isDark,
                                                    smokeMode: true,
                                                  ),
                                                  showRainbowShadow:
                                                      _settings.rainbowShadow,
                                                  onCompletedSpeak:
                                                      _settings.hourlyVoice
                                                          ? () => _voiceService
                                                                  .speakText(
                                                                AppStrings.of(
                                                                  context,
                                                                ).t(
                                                                  't_countdown_done',
                                                                ),
                                                                languageCode:
                                                                    _settings
                                                                        .languageCode,
                                                              )
                                                          : null,
                                                );
                                              },
                                            )
                                          : PomodoroView(
                                              primaryColor: fixedToolPrimary,
                                              secondaryColor:
                                                  fixedToolSecondary,
                                              fontScale: (_settings.fontScale *
                                                      _tabletDisplayScale)
                                                  .toDouble(),
                                              onCompletedSpeak: _settings
                                                      .hourlyVoice
                                                  ? () =>
                                                      _voiceService.speakText(
                                                        AppStrings.of(
                                                          context,
                                                        ).t(
                                                          't_countdown_done',
                                                        ),
                                                        languageCode: _settings
                                                            .languageCode,
                                                      )
                                                  : null,
                                            ),
                                    ),
                                  ),
                                  TickerMode(
                                    enabled: _currentPage == 2,
                                    child: RepaintBoundary(
                                      child: _effectiveToolRainbow &&
                                              _currentPage == 2
                                          ? AnimatedBuilder(
                                              animation: _rainbowController,
                                              builder: (context, _) {
                                                final tp = _resolveToolColor(
                                                  isDark,
                                                );
                                                final ts = tp.withValues(
                                                  alpha:
                                                      _settings.burnInProtection
                                                          ? 0.72
                                                          : 0.85,
                                                );
                                                return StopwatchView(
                                                  primaryColor: tp,
                                                  secondaryColor: ts,
                                                  fontScale: (_settings
                                                              .fontScale *
                                                          _tabletDisplayScale)
                                                      .toDouble(),
                                                  activeShaderBuilder:
                                                      (bounds) =>
                                                          _buildRainbowShader(
                                                    bounds,
                                                    isDark,
                                                    smokeMode: true,
                                                  ),
                                                  showRainbowShadow:
                                                      _settings.rainbowShadow,
                                                );
                                              },
                                            )
                                          : StopwatchView(
                                              primaryColor: fixedToolPrimary,
                                              secondaryColor:
                                                  fixedToolSecondary,
                                              fontScale: (_settings.fontScale *
                                                      _tabletDisplayScale)
                                                  .toDouble(),
                                            ),
                                    ),
                                  ),
                                  TickerMode(
                                    enabled:
                                        _currentPage == 3 && _isAppForeground,
                                    child: RepaintBoundary(
                                      child: _effectiveToolRainbow &&
                                              _currentPage == 3 &&
                                              _isAppForeground
                                          ? AnimatedBuilder(
                                              animation: _rainbowController,
                                              builder: (context, _) {
                                                final tp = _resolveToolColor(
                                                  isDark,
                                                );
                                                final ts = tp.withValues(
                                                  alpha:
                                                      _settings.burnInProtection
                                                          ? 0.72
                                                          : 0.85,
                                                );
                                                // 世界时钟与主页共用同一套 RGB 模式（含烟雾流彩）。
                                                return WorldClockView(
                                                  isActive: true,
                                                  primaryZoneId: _settings
                                                      .worldClockPrimaryId,
                                                  secondaryZoneId: _settings
                                                      .worldClockSecondaryId,
                                                  customZones: _settings
                                                      .worldClockCustomZones,
                                                  showDayNight: _settings
                                                      .worldClockShowDayNight,
                                                  is24Hour: _settings.is24Hour,
                                                  ntpOffsetMs:
                                                      _settings.ntpOffsetMs,
                                                  primaryColor: tp,
                                                  secondaryColor: ts,
                                                  isDark: isDark,
                                                  activeShaderBuilder:
                                                      (bounds) =>
                                                          _buildRainbowShader(
                                                    bounds,
                                                    isDark,
                                                    smokeMode: true,
                                                  ),
                                                  showRainbowShadow:
                                                      _settings.rainbowShadow,
                                                  frostedGlass:
                                                      !_settings
                                                          .powerSavingMode,
                                                  onSwapZones: () {
                                                    final swapped =
                                                        _settings.copyWith(
                                                      worldClockPrimaryId: _settings
                                                          .worldClockSecondaryId,
                                                      worldClockSecondaryId:
                                                          _settings
                                                              .worldClockPrimaryId,
                                                    );
                                                    _updateSettings(
                                                      swapped,
                                                      persist: true,
                                                    );
                                                  },
                                                );
                                              },
                                            )
                                          : WorldClockView(
                                              isActive: _currentPage == 3 &&
                                                  _isAppForeground,
                                              primaryZoneId:
                                                  _settings.worldClockPrimaryId,
                                              secondaryZoneId: _settings
                                                  .worldClockSecondaryId,
                                              customZones: _settings
                                                  .worldClockCustomZones,
                                              showDayNight: _settings
                                                  .worldClockShowDayNight,
                                              is24Hour: _settings.is24Hour,
                                              ntpOffsetMs:
                                                  _settings.ntpOffsetMs,
                                              primaryColor: staticToolPrimary,
                                              secondaryColor:
                                                  staticToolSecondary,
                                              isDark: isDark,
                                              frostedGlass:
                                                  !_settings.powerSavingMode,
                                              onSwapZones: () {
                                                final swapped =
                                                    _settings.copyWith(
                                                  worldClockPrimaryId: _settings
                                                      .worldClockSecondaryId,
                                                  worldClockSecondaryId:
                                                      _settings
                                                          .worldClockPrimaryId,
                                                );
                                                _updateSettings(
                                                  swapped,
                                                  persist: true,
                                                );
                                              },
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        top: 64,
                        bottom: 24,
                        right: 0,
                        width: 72,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onVerticalDragStart: _onBrightnessDragStart,
                          onVerticalDragUpdate: _onBrightnessDragUpdate,
                          onVerticalDragEnd: _onBrightnessDragEnd,
                        ),
                      ),
                      // 左上：闹钟 + 天气（左对齐，与左下角电池左边缘对齐）。
                      // 竖屏时快捷栏弹出会占据右上，天气区用 AnimatedPositioned
                      // 平滑让出右侧宽度，避免与按钮重叠；横屏维持原比例限宽定位。
                      if (isPortraitLayout)
                        ValueListenableBuilder<bool>(
                          valueListenable: _showControlsNotifier,
                          builder: (context, controlsVisible, _) {
                            final reserved = _quickControlsReservedWidth();
                            return AnimatedPositioned(
                              duration: Duration(
                                milliseconds:
                                    _settings.powerSavingMode ? 0 : 220,
                              ),
                              curve: Curves.easeOutCubic,
                              top: 10,
                              left: 14,
                              right: controlsVisible ? 16 + reserved + 10 : 14,
                              child: _buildTopStatusCluster(
                                primaryColor,
                                homeDark,
                                compact: true,
                              ),
                            );
                          },
                        )
                      else
                        Positioned(
                          top: MediaQuery.sizeOf(context).shortestSide >= 600
                              ? 20
                              : 14,
                          left: MediaQuery.sizeOf(context).shortestSide >= 600
                              ? 28
                              : 18,
                          child: _buildTopStatusCluster(
                            primaryColor,
                            homeDark,
                            compact: false,
                          ),
                        ),
                      // 底部：电池图标与电量（位置可选靠左 / 居中 / 靠右）。
                      Positioned(
                        bottom: MediaQuery.sizeOf(context).shortestSide >= 600
                            ? 20
                            : 14,
                        left: 0,
                        right: 0,
                        child: ValueListenableBuilder<Offset>(
                          valueListenable: _statusBurnInOffsetNotifier,
                          builder: (context, offset, child) {
                            return TweenAnimationBuilder<Offset>(
                              // 位于屏幕底部，防烧屏位移取反使其朝屏幕内侧移动。
                              tween: Tween<Offset>(
                                end: Offset(-offset.dx, -offset.dy),
                              ),
                              duration: _settings.powerSavingMode
                                  ? Duration.zero
                                  : const Duration(milliseconds: 1400),
                              curve: Curves.easeInOutCubic,
                              child: child,
                              builder: (context, animOffset, inner) {
                                return Transform.translate(
                                  offset: animOffset,
                                  child: inner,
                                );
                              },
                            );
                          },
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal:
                                  MediaQuery.sizeOf(context).shortestSide >= 600
                                      ? 28
                                      : 18,
                            ),
                            child: Row(
                              mainAxisAlignment: _settings.batteryAlign == 1
                                  ? MainAxisAlignment.center
                                  : (_settings.batteryAlign == 2
                                      ? MainAxisAlignment.end
                                      : MainAxisAlignment.start),
                              children: [
                                // 电池仅在时钟主页（第 1 页）显示，
                                // 滑动到倒计时/秒表/世界时钟时淡出隐藏。
                                AnimatedOpacity(
                                  opacity: (_settings.showBattery &&
                                          _currentPage == 0)
                                      ? 1.0
                                      : 0.0,
                                  duration: _settings.powerSavingMode
                                      ? Duration.zero
                                      : const Duration(milliseconds: 220),
                                  child: _settings.showBattery
                                      ? _buildBatteryStatus(homeDark)
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        // 电池靠右时上移，避免与锁屏提示重叠。
                        bottom: (MediaQuery.sizeOf(context).shortestSide >= 600
                                ? 20
                                : 14) +
                            (_settings.batteryAlign == 2 &&
                                    _settings.showBattery &&
                                    _currentPage == 0
                                ? 22
                                : 0),
                        right: MediaQuery.sizeOf(context).shortestSide >= 600
                            ? 28
                            : 18,
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _isLockedNotifier,
                          builder: (context, isLocked, _) {
                            return AnimatedSwitcher(
                              duration: _settings.powerSavingMode
                                  ? Duration.zero
                                  : const Duration(milliseconds: 240),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: !isLocked
                                  ? const SizedBox.shrink(
                                      key: ValueKey('unlocked'),
                                    )
                                  : ValueListenableBuilder<Offset>(
                                      key: const ValueKey('locked'),
                                      valueListenable:
                                          _statusBurnInOffsetNotifier,
                                      builder: (context, offset, child) {
                                        return TweenAnimationBuilder<Offset>(
                                          tween: Tween<Offset>(
                                            end: Offset(-offset.dx, -offset.dy),
                                          ),
                                          duration: _settings.powerSavingMode
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 1400,
                                                ),
                                          curve: Curves.easeInOutCubic,
                                          child: child,
                                          builder:
                                              (context, animOffset, inner) {
                                            return Transform.translate(
                                              offset: animOffset,
                                              child: inner,
                                            );
                                          },
                                        );
                                      },
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.lock_outline_rounded,
                                            size: 14,
                                            color: primaryColor.withValues(
                                              alpha: 0.4,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            AppStrings.of(context)
                                                .t('t_locked_hint'),
                                            style: TextStyle(
                                              color: primaryColor.withValues(
                                                alpha: 0.4,
                                              ),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            );
                          },
                        ),
                      ),
                      ValueListenableBuilder<String?>(
                        valueListenable: _activeAlarmNotifier,
                        builder: (context, alarmTime, _) {
                          if (alarmTime == null) return const SizedBox.shrink();
                          return Positioned(
                            bottom: 20,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: ElevatedButton.icon(
                                onPressed: _dismissAlarm,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor:
                                      isDark ? Colors.black : Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 12,
                                  ),
                                ),
                                icon: const Icon(Icons.alarm_off_rounded),
                                label: Text(
                                  AppStrings.of(context).toastAlarm(alarmTime),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      Positioned(
                        // 时钟主页：大号时间占据中上部，顶部天气簇下方仍会
                        // 压到数字；改为放到日期行下方的底部留白区并居中，
                        // 横屏取屏高比例、竖屏抬到电池/手势条上方。其他页面
                        // 没有超大时钟，维持原有居中偏上位置。
                        top: _currentPage == 0
                            ? null
                            : (isPortraitLayout
                                ? screenSize.height * 0.24
                                : (28.0 +
                                        24.0 *
                                            _settings.weatherFontScale
                                                .clamp(0.9, 2.5))
                                    .clamp(62.0, screenSize.height * 0.28)),
                        bottom: _currentPage == 0
                            ? (isPortraitLayout
                                ? MediaQuery.paddingOf(context).bottom + 76
                                : (screenSize.height * 0.08).clamp(
                                    28.0,
                                    84.0,
                                  ))
                            : null,
                        left: 0,
                        right: 0,
                        child: Align(
                          alignment: Alignment.center,
                          child: RepaintBoundary(
                            child: ValueListenableBuilder<String?>(
                              valueListenable: _toastNotifier,
                              builder: (context, msg, _) {
                                final visible = msg != null;
                                if (visible) {
                                  _lastToastMessage = msg;
                                }
                                final displayText =
                                    visible ? msg : _lastToastMessage;
                                return IgnorePointer(
                                  child: AnimatedSlide(
                                    offset: visible
                                        ? Offset.zero
                                        : const Offset(0, -0.25),
                                    duration: const Duration(milliseconds: 220),
                                    curve: visible
                                        ? Curves.easeOutCubic
                                        : Curves.easeInCubic,
                                    child: AnimatedScale(
                                      scale: visible ? 1.0 : 0.94,
                                      duration: const Duration(
                                        milliseconds: 220,
                                      ),
                                      curve: visible
                                          ? Curves.easeOutCubic
                                          : Curves.easeInCubic,
                                      child: AnimatedOpacity(
                                        opacity: visible ? 1.0 : 0.0,
                                        duration: const Duration(
                                          milliseconds: 220,
                                        ),
                                        curve: visible
                                            ? Curves.easeOutCubic
                                            : Curves.easeInCubic,
                                        child: displayText.isEmpty
                                            ? const SizedBox.shrink()
                                            : Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 16,
                                                  vertical: 7,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isDark
                                                      ? const Color(0xD91A1D24)
                                                      : const Color(0xD9111827),
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  border: Border.all(
                                                    color: isDark
                                                        ? const Color(
                                                            0x2EFFFFFF,
                                                          )
                                                        : const Color(
                                                            0x1FFFFFFF,
                                                          ),
                                                    width: 0.8,
                                                  ),
                                                ),
                                                child: Text(
                                                  displayText,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
                                                    letterSpacing: 0.2,
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: MediaQuery.sizeOf(context).shortestSide >= 600
                            ? 20
                            : 14,
                        right: MediaQuery.sizeOf(context).shortestSide >= 600
                            ? 28
                            : 18,
                        child: ValueListenableBuilder<bool>(
                          valueListenable: _showControlsNotifier,
                          builder: (context, visible, _) {
                            return IgnorePointer(
                              ignoring: !visible,
                              child: AnimatedScale(
                                scale: visible ? 1.0 : 0.96,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                child: AnimatedOpacity(
                                  opacity: visible ? 1.0 : 0.0,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // 天气信息过长可能与快捷图标冲突时，自动仅保留设置图标。
                                      Builder(
                                        builder: (ctx) {
                                          // 冲突时由天气/预警自动淡出让位；横竖屏均完整显示可用快捷图标，
                                          // 尺寸与天气同等缩放，且去掉外圈毛玻璃圆底边框。
                                          final showExtras =
                                              _currentPage == 0 &&
                                                  _settings.showQuickControls;
                                          final qScale = _settings
                                              .weatherFontScale
                                              .clamp(0.8, 2.5);
                                          // 与天气 / 预警图标共用同一基准尺寸。
                                          final qSize = (16.0 * qScale).clamp(
                                            14.0,
                                            40.0,
                                          );
                                          final btnDim = qSize + 12.0;
                                          final btnStyle = IconButton.styleFrom(
                                            backgroundColor: Colors.transparent,
                                            minimumSize: Size(btnDim, btnDim),
                                            padding: EdgeInsets.zero,
                                            side: BorderSide.none,
                                          );

                                          // 拥挤时锁定按钮优先让位，
                                          // 设置按钮始终保留。
                                          final shortestSide =
                                              MediaQuery.sizeOf(context)
                                                  .shortestSide;
                                          final sidePad =
                                              shortestSide >= 600 ? 56.0 : 36.0;
                                          final wxData = _weatherData;
                                          final alertCount = _settings
                                                  .alertEnabled
                                              ? _alertPresenter.alerts.length
                                              : 0;
                                          final density = resolveHudDensity(
                                            availableWidth:
                                                MediaQuery.sizeOf(context)
                                                        .width -
                                                    sidePad,
                                            scale: qScale,
                                            weatherVisible: _currentPage == 0 &&
                                                _settings.weatherEnabled &&
                                                wxData != null,
                                            alertVisible: _currentPage == 0 &&
                                                alertCount > 0,
                                            extrasEnabled: showExtras,
                                            // 预警条已加灾害名称，预算需包含标签宽度。
                                            alertExtraWidth: _currentPage ==
                                                        0 &&
                                                    alertCount > 0
                                                ? alertLabelReserveWidth(
                                                    _alertPresenter.alerts,
                                                    _settings.weatherFontScale,
                                                  )
                                                : 0,
                                          );
                                          // 竖排靠右：锁屏在上（与顶部天气行同高），
                                          // 设置在其正下方，二者同一竖线、同尺寸缩放。
                                          return Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              if (showExtras &&
                                                  density.showLock) ...[
                                                IconButton(
                                                  onPressed: _toggleScreenLock,
                                                  tooltip: AppStrings.of(ctx)
                                                      .t('t_lock_tooltip'),
                                                  icon: AppGlassIcon(
                                                    kind: AppGlassIconKind
                                                        .lockOpen,
                                                    size: qSize,
                                                    isDark: isDark,
                                                    redNightVision: _settings
                                                        .redNightVision,
                                                  ),
                                                  style: btnStyle,
                                                ),
                                                SizedBox(height: 2 * qScale),
                                              ],
                                              IconButton(
                                                onPressed: _openSettings,
                                                tooltip: AppStrings.of(ctx)
                                                    .t('t_settings_tooltip'),
                                                icon: AppGlassIcon(
                                                  kind:
                                                      AppGlassIconKind.settings,
                                                  size: qSize,
                                                  isDark: isDark,
                                                  redNightVision:
                                                      _settings.redNightVision,
                                                ),
                                                style: btnStyle,
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      // 天气预警已迁移为左上角与当前天气同一水平线对齐的多图标条（WeatherAlertIconStrip），
                      // 此处不再渲染遮挡时钟的顶部横幅或右上角单圆点角标。
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}


