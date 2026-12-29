import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/release_info.dart';
import '../l10n/app_strings.dart';
import '../models/clock_settings.dart';
import '../services/audio_service.dart';
import '../services/ntp_service.dart';
import '../services/voice_service.dart';
import '../services/app_log.dart';
import '../services/log_upload_service.dart';
import '../services/app_update_service.dart';
import '../services/location_service.dart';
import '../services/privacy_consent_service.dart';
import '../services/weather_media_repository.dart';
import '../services/weather_service.dart';
import '../services/wallpaper_storage_service.dart';
import '../widgets/app_glass_icon.dart';
import '../widgets/app_update_widgets.dart';
import '../widgets/gesture_ticker.dart';
import '../widgets/wallpaper_crop_page.dart';
import '../widgets/weather_city_picker.dart';
import '../widgets/world_clock_view.dart';
import 'legal_document_page.dart';
import 'privacy_consent_page.dart';
part 'settings_sections_head.dart';
part 'settings_sections_appearance.dart';
part 'settings_sections_face.dart';
part 'settings_sections_time_display.dart';
part 'settings_sections_color.dart';
part 'settings_sections_scale.dart';
part 'settings_sections_wallpaper.dart';
part 'settings_sections_weather.dart';
part 'settings_sections_alert.dart';
part 'settings_sections_time_sync.dart';
part 'settings_sections_alarm.dart';

part 'settings_screen_dialogs.dart';
part 'settings_screen_widgets.dart';

class SettingsScreen extends StatefulWidget {
  final ClockSettings settings;
  final VoiceService voiceService;
  final AudioService audioService;
  final ValueChanged<ClockSettings> onLiveChanged;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.voiceService,
    required this.audioService,
    required this.onLiveChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _colorPresets = <({String key, int value})>[
    (key: 's_color_pure_white', value: 0xFFFFFFFF),
    (key: 's_color_warm_white', value: 0xFFFFF4E0),
    (key: 's_color_amber_bright', value: 0xFFFFB74D),
    (key: 's_color_geek_green', value: 0xFF69F0AE),
    (key: 's_color_ice_blue', value: 0xFF80D8FF),
    (key: 's_color_coral', value: 0xFFFF6E6E),
  ];

  late ClockSettings _current;
  late final TextEditingController _countdownTitleController;

  /// 自定义壁纸占用字节数；null 表示还没统计出来（异步算，不阻塞首屏）。
  int? _wallpaperBytes;

  /// 「一键上传日志」进行中：按钮转圈并禁用，防重复点。
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _current = widget.settings;
    _countdownTitleController = TextEditingController(
      text: _current.countdownTitle,
    );
    unawaited(_refreshWallpaperUsage());
    _contentController.addListener(_syncTickerVisibility);
  }

  /// 手势条已经整条滚出视野时把轮播定时器停掉，回顶再恢复。
  /// 只切换一个布尔量，不动布局，因此不会引起跳动。
  void _syncTickerVisibility() {
    if (!_contentController.hasClients) return;
    if ((_contentController.offset <= 64) == _tickerOnScreen) return;
    // 滚动位置有时在布局阶段更新，此时 setState 会报“build 期间不能 setState”，
    // 统一挪到帧后再判断一次。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_contentController.hasClients) return;
      final bool onScreen = _contentController.offset <= 64;
      if (onScreen != _tickerOnScreen) {
        setState(() => _tickerOnScreen = onScreen);
      }
    });
  }

  /// 重新统计壁纸占用空间，供设置页副标题展示「已用 XX MB」。
  Future<void> _refreshWallpaperUsage() async {
    final int bytes = await WallpaperStorageService.usageBytes();
    if (!mounted) return;
    setState(() => _wallpaperBytes = bytes);
  }

  /// 把字节数转成好读的大小（1 位小数）。
  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
    }
    if (bytes >= 1024) {
      return '${(bytes / 1024).round()}KB';
    }
    return '${bytes}B';
  }

  /// 壁纸副标题后面的「· 已用 X」；还没统计出来时不显示。
  String get _wallpaperUsageSuffix {
    final int? bytes = _wallpaperBytes;
    if (bytes == null || bytes <= 0) return '';
    return ' · ${AppStrings.of(context).wallpaperUsedSpace(_formatBytes(bytes))}';
  }

  @override
  void dispose() {
    _countdownTitleController.dispose();
    _contentController.removeListener(_syncTickerVisibility);
    _contentController.dispose();
    super.dispose();
  }

  // —— 分类导航 ——

  /// 分类定义：id 是稳定键，标题与短标签由当前语言提供。
  static const _sectionMeta = <({
    String id,
    String group,
    IconData icon,
    AppGlassIconKind glassIcon,
    Color color,
  })>[
    (
      id: 'appearance',
      group: 'appearance',
      icon: Icons.palette_rounded,
      glassIcon: AppGlassIconKind.display,
      color: Color(0xFFEC4899),
    ),
    (
      id: 'face',
      group: 'appearance',
      icon: Icons.watch_later_rounded,
      glassIcon: AppGlassIconKind.clockFormat,
      color: Color(0xFF38BDF8),
    ),
    (
      id: 'color',
      group: 'appearance',
      icon: Icons.auto_awesome_rounded,
      glassIcon: AppGlassIconKind.rainbow,
      color: Color(0xFFA855F7),
    ),
    (
      id: 'scale',
      group: 'appearance',
      icon: Icons.brightness_6_rounded,
      glassIcon: AppGlassIconKind.brightness,
      color: Color(0xFF60A5FA),
    ),
    (
      id: 'wallpaper',
      group: 'appearance',
      icon: Icons.wallpaper_rounded,
      glassIcon: AppGlassIconKind.wallpaper,
      color: Color(0xFF8B5CF6),
    ),
    (
      id: 'weather',
      group: 'features',
      icon: Icons.public_rounded,
      glassIcon: AppGlassIconKind.weather,
      color: Color(0xFFF59E0B),
    ),
    (
      id: 'time',
      group: 'features',
      icon: Icons.schedule_rounded,
      glassIcon: AppGlassIconKind.voiceAnnounce,
      color: Color(0xFF14B8A6),
    ),
    (
      id: 'alarm',
      group: 'features',
      icon: Icons.notifications_active_rounded,
      glassIcon: AppGlassIconKind.alarm,
      color: Color(0xFFEF4444),
    ),
    (
      id: 'quick',
      group: 'system',
      icon: Icons.tune_rounded,
      glassIcon: AppGlassIconKind.quickBar,
      color: Color(0xFF0EA5E9),
    ),
    (
      id: 'general',
      group: 'system',
      icon: Icons.settings_rounded,
      glassIcon: AppGlassIconKind.settings,
      color: Color(0xFF64748B),
    ),
  ];

  /// 左侧分类导航卡片的左外边距。顶部标题条必须把这 12 算进左侧占位，
  /// 否则右栏内容整体被推后 12，顶部的快捷手势条会比下面卡片偏左。
  static const double railMarginLeft = 12.0;

  final Map<String, GlobalKey> _sectionKeys = {};

  // 平板宽屏主从布局：左侧分类导航 + 右侧仅显示选中分类。
  final ScrollController _contentController = ScrollController();
  String _selectedSectionId = _sectionMeta.first.id;
  String _selectedFilterTab = 'all'; // all / appearance / features / system
  bool _mobileHome = true;
  bool _wideLayout = false;
  // 作者声明卡默认只显示一行标题，点击后才展开全文与二维码，缩短设置首屏。
  bool _authorExpanded = false;
  bool _introExpanded = false;
  // 宽屏手势轮播条是否还在视野内。只用于停掉屏幕外的轮播定时器，
  // 不参与布局，所以不会引起任何跳动。
  bool _tickerOnScreen = true;

  // —— 8 大设置系列 ——
  // 底层仍保留原有分区卡片（不搬动大段设置项），仅在导航层把相近分区聚合：
  // “显示”=外观+亮度字号；“时间与报时”=时区校准+闹钟语音。
  static const List<({String id, List<String> members})> _series = [
    (id: 'appearance', members: ['appearance', 'scale']),
    (id: 'face', members: ['face']),
    (id: 'color', members: ['color']),
    (id: 'wallpaper', members: ['wallpaper']),
    (id: 'weather', members: ['weather']),
    (id: 'time', members: ['time', 'alarm']),
    (id: 'quick', members: ['quick']),
    (id: 'general', members: ['general']),
  ];

  List<String> _seriesMembers(String id) {
    for (final s in _series) {
      if (s.id == id) return s.members;
    }
    return <String>[id];
  }

  bool _isSectionVisible(String id) {
    if (!_wideLayout && _mobileHome) return false;
    return _seriesMembers(_selectedSectionId).contains(id);
  }

  void _openMobileSection(String id) {
    setState(() {
      _selectedSectionId = id;
      _mobileHome = false;
    });
    if (_contentController.hasClients) _contentController.jumpTo(0);
  }

  void _backToMobileHome() {
    if (_mobileHome) return;
    setState(() => _mobileHome = true);
    if (_contentController.hasClients) _contentController.jumpTo(0);
  }

  void _handleBack() {
    if (!_wideLayout && !_mobileHome) {
      _backToMobileHome();
      return;
    }
    Navigator.of(context).pop(_current);
  }

  void _selectRailSection(String id) {
    setState(() {
      _selectedSectionId = id;
      _mobileHome = false;
    });
    if (_contentController.hasClients) {
      _contentController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  GlobalKey _keyForSection(String id) =>
      _sectionKeys.putIfAbsent(id, GlobalKey.new);

  // 设置项标题锚点键（预留，供后续快速定位使用）。
  final Map<String, GlobalKey> _anchorKeys = {};

  GlobalKey _anchorKey(String id) => _anchorKeys.putIfAbsent(id, GlobalKey.new);

  /// 卡片容器：用 Material 承载底色与描边。
  /// ListTile / InkWell 的水波纹画在最近的 Material 上，若改用带背景色的
  /// Container，涟漪会被卡片底色遮住（新版 Flutter 会直接断言报警），
  /// 点按也就没有任何视觉反馈。
  Widget _card({
    required Color bg,
    required Color borderColor,
    required Widget child,
    double radius = 16,
    double borderWidth = 0.9,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glassBg = _current.powerSavingMode
        ? bg
        : bg.withValues(alpha: isDark ? 0.28 : 0.44);
    final glassBorder = _current.powerSavingMode
        ? borderColor
        : (isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.72));
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: glassBorder, width: borderWidth),
    );
    final material = Material(
      color: glassBg,
      clipBehavior: Clip.antiAlias,
      shape: shape,
      child: child,
    );
    if (_current.powerSavingMode) return material;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: material,
      ),
    );
  }

  /// 副标题统一截断：手机单列最多 2 行、平板 3 行，
  /// 避免德/西/法语长句把页面撑得更高（中文文案通常 1–2 行，不受影响）。
  Widget _sub(
    String text, {
    TextStyle? style,
    TextAlign? textAlign,
    int? maxLines,
  }) {
    final compactWidth = MediaQuery.sizeOf(context).shortestSide < 600;
    return Text(
      text,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines ?? (compactWidth ? 2 : 3),
      overflow: TextOverflow.ellipsis,
    );
  }

  /// 设置页统一文案取值：任意方法内可直接调用，无需重复取 localizations。
  String _t(String key, [Map<String, String>? args]) {
    // 设置页存在多处 await（选图、选日期、网络），卸载后再取文案会抛断言。
    if (!mounted) return '';
    return AppStrings.of(context).t(key, args);
  }

  void _update(ClockSettings next) {
    setState(() {
      _current = next;
    });
    widget.onLiveChanged(next);
  }

  void _updateRgb({int? r, int? g, int? b}) {
    final c = Color(_current.textColorValue);
    final nr = r ?? (c.r * 255).round();
    final ng = g ?? (c.g * 255).round();
    final nb = b ?? (c.b * 255).round();
    final nextColor = Color.fromARGB(255, nr, ng, nb).toARGB32();
    _update(_current.copyWith(textColorValue: nextColor));
  }

  /// 语言选择：切换后立即生效并持久化，无需重启。

  /// 把偏移量格式化成可读的目标时刻，用于副标题与提示。
  /// setState 的薄封装：拆分到 part 文件里的弹窗方法通过它触发重建，
  /// 语义与直接写 setState 完全一致，只是为了跨文件调用不产生 lint 告警。
  void _rebuild(VoidCallback fn) => setState(fn);

  static String formatCustomTarget(int offsetMs) {
    final t = DateTime.now().add(Duration(milliseconds: offsetMs));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  /// 自定义日期时间：先选日期再选时刻，保存为「相对系统时间的偏移」，
  /// 这样时钟会按正常节奏继续走，而不是钉死在一个时刻上。

  /// 添加一个自定义播报时间点（HH:MM），去重升序。

  void _removeAnnounceTime(String label) {
    final next = [..._current.announceTimes]..remove(label);
    _update(_current.copyWith(announceTimes: next));
  }

  /// 走秒音效音色名（与 audio_service 的 style 0–3 对应）。
  static const List<String> _tickStyleKeys = [
    's_tick_style_mech',
    's_tick_style_quartz',
    's_tick_style_pocket',
    's_tick_style_tap',
  ];

  /// 主源取自设置，其余两个免密钥源自动作为备用。
  WeatherService _buildWeatherService() =>
      createWeatherService(providerId: _current.weatherProvider);

  /// 最近一次刷新的结果（用状态枚举 + 当前语言生成文案，切换语言后自动跟着变）。
  WeatherResult? _lastWeatherResult;

  String _localizedWeatherStatus(AppStrings strings, WeatherResult res) {
    final time = res.cacheTimeLabel ?? '';
    switch (res.status) {
      case WeatherStatus.updated:
        return strings.weatherUpdated(res.data?.city ?? '', time);
      case WeatherStatus.intervalSkipped:
        return res.cacheTimeLabel != null
            ? strings.weatherIntervalCached(res.refreshHours, time)
            : strings.weatherIntervalNoCache(res.refreshHours);
      case WeatherStatus.networkFailedWithCache:
        return strings.weatherNetworkCached(time);
      case WeatherStatus.disabled:
        return strings.t('ws_disabled');
      case WeatherStatus.unavailable:
        return strings.t('ws_unavailable');
      case WeatherStatus.failed:
        return strings.t('ws_failed');
    }
  }

  /// 决定「启用桌面天气」下方的说明文案：最近结果 > 切换提示 > 默认策略说明。
  String _weatherSubtitle(AppStrings strings) {
    final res = _lastWeatherResult;
    if (res != null) return _localizedWeatherStatus(strings, res);
    if (_weatherStatus.isNotEmpty) return _weatherStatus;
    return strings.weatherMasterSubOn(_current.weatherRefreshHours);
  }

  String _providerLabel(AppStrings strings, String providerId) {
    switch (providerId) {
      case 'open_meteo':
        return strings.t('w_src_met');
      case 'met_no':
        return strings.t('w_src_metno');
      default:
        return strings.t('w_src_uapi');
    }
  }

  final _ntpService = NtpService();
  String _weatherStatus = '';
  String _ntpStatus = '';

  void _selectWallpaperAt(int index) {
    if (index < 0 || index >= _current.wallpaperPaths.length) return;
    _update(_current.copyWith(wallpaperEnabled: true, wallpaperIndex: index));
  }

  void _removeWallpaperAt(int index) {
    if (index < 0 || index >= _current.wallpaperPaths.length) return;
    final next = <String>[..._current.wallpaperPaths]..removeAt(index);
    int nextIndex = _current.wallpaperIndex;
    if (next.isEmpty) {
      nextIndex = 0;
    } else if (index < nextIndex) {
      nextIndex -= 1;
    } else if (nextIndex >= next.length) {
      nextIndex = next.length - 1;
    }
    _update(
      _current.copyWith(
        wallpaperPaths: next,
        wallpaperIndex: nextIndex,
        wallpaperEnabled: next.isEmpty ? false : _current.wallpaperEnabled,
      ),
    );
  }

  AppGlassIconKind _mapIconToGlassKind(IconData icon) {
    if (icon == Icons.nights_stay_outlined ||
        icon == Icons.dark_mode_rounded ||
        icon == Icons.bedtime_rounded) {
      return AppGlassIconKind.nightMode;
    }
    if (icon == Icons.wallpaper_rounded || icon == Icons.image_rounded) {
      return AppGlassIconKind.wallpaper;
    }
    if (icon == Icons.notifications_active_rounded ||
        icon == Icons.notifications_rounded) {
      return AppGlassIconKind.chime;
    }
    if (icon == Icons.alarm_rounded || icon == Icons.access_alarm_rounded) {
      return AppGlassIconKind.alarm;
    }
    if (icon == Icons.record_voice_over_rounded ||
        icon == Icons.campaign_rounded ||
        icon == Icons.volume_up_rounded) {
      return AppGlassIconKind.voiceAnnounce;
    }
    if (icon == Icons.graphic_eq_rounded || icon == Icons.music_note_rounded) {
      return AppGlassIconKind.tickSound;
    }
    if (icon == Icons.wb_sunny_outlined ||
        icon == Icons.cloud_rounded ||
        icon == Icons.thermostat_rounded) {
      return AppGlassIconKind.weather;
    }
    if (icon == Icons.warning_amber_rounded ||
        icon == Icons.error_outline_rounded) {
      return AppGlassIconKind.weatherAlert;
    }
    if (icon == Icons.location_on_rounded ||
        icon == Icons.my_location_rounded ||
        icon == Icons.location_city_rounded) {
      return AppGlassIconKind.location;
    }
    if (icon == Icons.sync_rounded || icon == Icons.public_rounded) {
      return AppGlassIconKind.ntpSync;
    }
    if (icon == Icons.schedule_rounded ||
        icon == Icons.access_time_rounded ||
        icon == Icons.edit_calendar_rounded) {
      return AppGlassIconKind.customTime;
    }
    if (icon == Icons.palette_rounded ||
        icon == Icons.auto_awesome_rounded ||
        icon == Icons.gradient_rounded) {
      return AppGlassIconKind.rainbow;
    }
    if (icon == Icons.text_fields_rounded ||
        icon == Icons.font_download_rounded) {
      return AppGlassIconKind.fontStyle;
    }
    if (icon == Icons.brightness_6_rounded ||
        icon == Icons.brightness_high_rounded ||
        icon == Icons.light_mode_rounded) {
      return AppGlassIconKind.brightness;
    }
    if (icon == Icons.visibility_outlined ||
        icon == Icons.remove_red_eye_rounded) {
      return AppGlassIconKind.redNightVision;
    }
    if (icon == Icons.battery_saver_rounded ||
        icon == Icons.energy_savings_leaf_rounded) {
      return AppGlassIconKind.powerSaving;
    }
    if (icon == Icons.battery_std_rounded ||
        icon == Icons.battery_charging_full_rounded) {
      return AppGlassIconKind.battery;
    }
    if (icon == Icons.shield_outlined || icon == Icons.verified_user_rounded) {
      return AppGlassIconKind.burnIn;
    }
    if (icon == Icons.screen_rotation_rounded) {
      return AppGlassIconKind.rotate;
    }
    if (icon == Icons.touch_app_rounded || icon == Icons.swipe_rounded) {
      return AppGlassIconKind.gesture;
    }
    if (icon == Icons.language_rounded || icon == Icons.translate_rounded) {
      return AppGlassIconKind.language;
    }
    if (icon == Icons.restore_rounded || icon == Icons.refresh_rounded) {
      return AppGlassIconKind.reset;
    }
    if (icon == Icons.event_rounded ||
        icon == Icons.calendar_today_rounded ||
        icon == Icons.calendar_month_rounded) {
      return AppGlassIconKind.calendarDate;
    }
    if (icon == Icons.hourglass_bottom_rounded || icon == Icons.timer_rounded) {
      return AppGlassIconKind.countdown;
    }
    if (icon == Icons.linear_scale_rounded) {
      return AppGlassIconKind.yearProgress;
    }
    if (icon == Icons.tune_rounded || icon == Icons.settings_rounded) {
      return AppGlassIconKind.settings;
    }
    if (icon == Icons.info_outline_rounded) {
      return AppGlassIconKind.info;
    }
    if (icon == Icons.auto_fix_high_rounded || icon == Icons.blur_on_rounded) {
      return AppGlassIconKind.starfield;
    }
    return AppGlassIconKind.display;
  }

  void _selectCustomWallpaper({required bool landscape, required int index}) {
    final currentList = landscape
        ? _current.wallpaperLandscapePaths
        : _current.wallpaperPortraitPaths;
    if (index < 0 || index >= currentList.length) return;
    _update(_current.copyWith(wallpaperEnabled: true, wallpaperIndex: index));
  }

  Widget _buildSubIcon(IconData icon, Color color) {
    return AppGlassIcon(
      kind: _mapIconToGlassKind(icon),
      size: 34,
      accentColor: color,
      isDark: Theme.of(context).brightness == Brightness.dark,
      withBadge: true,
    );
  }

  /// 「天气视频自检」：立即弹窗显示“正在自检中”，后台跑完后原地出报告。
  Future<void> _runMediaSelfCheck() async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => _MediaSelfCheckDialog(t: _t),
    );
  }

  /// 「一键上传日志」：把诊断文本直接 PUT 到开发者日志桶（只写密钥）。
  ///
  /// 只在用户点按时触发一次，不做后台自动上报；成功后提示云端编号，
  /// 失败提示原因并引导用「发送诊断信息」手动发送。
  Future<void> _uploadDiagnostics() async {
    if (_uploading) return;
    if (!LogUploadService.configured) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('s_upload_not_configured')),
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }
    setState(() => _uploading = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_t('s_upload_running')),
        duration: const Duration(seconds: 2),
      ),
    );
    final ({bool ok, String message, String objectKey}) res =
        await LogUploadService.upload();
    if (!mounted) return;
    setState(() => _uploading = false);
    final String text = res.ok
        ? _t('s_upload_ok', <String, String>{
            'id': res.objectKey.replaceFirst('logs/', ''),
          })
        : _t('s_upload_failed', <String, String>{'e': res.message});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        duration: Duration(seconds: res.ok ? 5 : 6),
      ),
    );
  }

  /// 「发送诊断信息」：生成 txt 后直接拉起系统分享面板，一步交给微信/QQ/邮件。
  ///
  /// 全程由用户自己选接收方，App 不往任何服务器发东西；分享面板打不开或
  /// 文件没写出来时，退回弹窗（显示保存路径 + 复制全文）。
  Future<void> _exportDiagnostics() async {    final AppStrings s = AppStrings.of(context);
    final ({File? file, String body}) res =
        await AppLog.instance.exportDiagnostics();
    if (!mounted) return;
    final File? file = res.file;
    bool shared = false;
    try {
      final ShareResult result = await SharePlus.instance.share(
        ShareParams(
          files: file == null
              ? null
              : <XFile>[XFile(file.path, mimeType: 'text/plain')],
          // 文件写不出来（极少数机型拿不到目录）时退而求其次直接发正文。
          text: file == null ? res.body : null,
          subject: s.t('s_diag_share_subject'),
        ),
      );
      shared = result.status != ShareResultStatus.unavailable;
    } catch (e) {
      AppLog.instance.warn('diag', 'share sheet failed', e);
    }
    if (!mounted || shared) return;

    final String path = file?.path ?? '';
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(s.t('s_diag_dialog_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              path.isEmpty
                  ? s.t('s_diag_failed')
                  : s.t('s_diag_saved', <String, String>{'p': path}),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.t('s_ok')),
          ),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: res.body));
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_t('s_diag_copied')),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            child: Text(s.t('s_diag_copy')),
          ),
        ],
      ),
    );
  }

  Widget _buildSubHeader(
    IconData icon,
    Color color,
    String title, {
    Widget? trailing,
  }) {
    return Row(
      children: [
        _buildSubIcon(icon, color),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  String _sectionSummary(String id) {
    switch (id) {
      case 'appearance':
        final mode = _t(
          _current.themeMode == 0
              ? 'sum_theme_sys'
              : (_current.themeMode == 1
                  ? 'sum_theme_dark'
                  : 'sum_theme_light'),
        );
        return _current.powerSavingMode
            ? _t('sum_ps_suffix', {'m': mode})
            : mode;
      case 'face':
        // 表盘只负责钟面样式；“24 小时制 / 显示秒”属于显示与快捷类，
        // 摘要按当前钟面样式显示，避免与 quick 的分类内容重复错位。
        const faceKeys = <String>[
          's_face_modern_mono',
          's_face_thin',
          's_face_seven_seg',
          's_face_flip',
          's_face_analog',
        ];
        return _t(faceKeys[_current.fontStyle.clamp(0, 4)]);
      case 'color':
        return _t(_current.rainbowMode ? 'sum_rainbow_on' : 'sum_rainbow_off');
      case 'scale':
        final wPct = (_current.weatherFontScale * 100).round();
        return _t('sum_weather_scale', {'p': '$wPct'});
      case 'wallpaper':
        final hasCustomWp = _current.wallpaperLandscapePaths.isNotEmpty ||
            _current.wallpaperPortraitPaths.isNotEmpty ||
            _current.wallpaperPaths.isNotEmpty;
        if (_current.wallpaperEnabled && hasCustomWp) {
          return _t('sum_wp_custom_only');
        }
        if (_current.weatherWallpaperEnabled) {
          return _t('wp_weather_scene_title');
        }
        if (!_current.wallpaperEnabled) {
          return _t('sum_wp_off');
        }
        return _t('sum_wp_custom_only');
      case 'weather':
        if (!_current.weatherEnabled) return _t('sum_weather_off');
        final city = _current.weatherAutoLocate
            ? _t('sum_auto_loc')
            : (_current.weatherCity.isNotEmpty
                ? _current.weatherCity
                : _t('sum_auto_loc'));
        return _t('sum_weather_refresh', {
          'c': city,
          'h': '${_current.weatherRefreshHours}',
        });
      case 'time':
        return _t(_current.hourlyChime ? 'sum_chime_on' : 'sum_chime_tap');
      case 'alarm':
        final cnt =
            (_current.alarm1Enabled ? 1 : 0) + (_current.alarm2Enabled ? 1 : 0);
        return cnt > 0
            ? _t('sum_alarms_on', {'n': '$cnt'})
            : _t('sum_alarms_off');
      case 'quick':
        // 该类收纳 24 小时制、秒、日期、电量与快捷图标，摘要取最常用的两项。
        final fmt = _t(_current.is24Hour ? 'sum_24h' : 'sum_12h');
        final sec = _t(_current.showSeconds ? 'sum_sec_on' : 'sum_sec_blink');
        return '$fmt · $sec';
      case 'general':
        return AppStrings.nativeNames[_current.languageCode] ?? '';
      default:
        return '';
    }
  }

  Widget _railBlurWrapper(Widget child) {
    if (_current.powerSavingMode) {
      return child;
    }
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
      child: child,
    );
  }

  Widget _buildSection({
    required String id,
    required IconData icon,
    required Color accent,
    required Color cardBg,
    required Color borderColor,
    required Color titleColor,
    required List<Widget> children,
  }) {
    final title = AppStrings.of(context).sectionTitle(id);
    if (!_isSectionVisible(id)) {
      return SizedBox(key: _keyForSection(id), width: double.infinity);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = _current.powerSavingMode;
    return Padding(
      key: _keyForSection(id),
      padding: EdgeInsets.fromLTRB(0, _wideLayout ? 4 : 6, 0, 18),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: Duration(milliseconds: reduceMotion ? 0 : 320),
        curve: Curves.easeOutCubic,
        builder: (context, t, content) {
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * 16),
              child: content,
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 8),
              child: Row(
                children: [
                  AppGlassIcon(
                    kind: _mapIconToGlassKind(icon),
                    size: 30,
                    accentColor: accent,
                    isDark: isDark,
                    withBadge: true,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: titleColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 用 Material 承载卡片底色：ListTile 的水波纹画在最近的
            // Material 上，若这里是带背景色的 Container，点击涟漪会被
            // 卡片底色遮住（新版 Flutter 会直接断言报警）。
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                boxShadow: isDark
                    ? const <BoxShadow>[]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    decoration: BoxDecoration(
                      color: cardBg.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: borderColor.withValues(alpha: 0.95),
                        width: 0.9,
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isDark = _current.redNightVision
        ? true
        : switch (_current.themeMode) {
            1 => true,
            2 => false,
            _ => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
          };

    final bgColor = isDark ? const Color(0xFF070709) : const Color(0xFFF2F4F7);
    final cardBg = isDark ? const Color(0xFF141418) : Colors.white;
    final fgColor = isDark ? Colors.white : const Color(0xFF111827);
    final subFgColor = isDark ? Colors.white60 : const Color(0xFF6B7280);
    final dividerColor =
        isDark ? const Color(0xFF23232A) : const Color(0xFFE5E7EB);
    final dropdownBg = isDark ? const Color(0xFF1C1C22) : Colors.white;

    final currentColor = Color(_current.textColorValue);
    final rVal = (currentColor.r * 255).round().toDouble();
    final gVal = (currentColor.g * 255).round().toDouble();
    final bVal = (currentColor.b * 255).round().toDouble();

    Widget thinDivider() => Divider(
          height: 1,
          thickness: 0.7,
          indent: 16,
          endIndent: 16,
          color: dividerColor,
        );

    final baseTheme = isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);
    final accentPrimary = _current.redNightVision
        ? const Color(0xFFEF4444)
        : const Color(0xFF14B8A6);
    final effectiveTheme = baseTheme.copyWith(
      splashFactory: InkRipple.splashFactory,
      splashColor: accentPrimary.withValues(alpha: isDark ? 0.22 : 0.16),
      highlightColor: accentPrimary.withValues(alpha: isDark ? 0.10 : 0.08),
      scaffoldBackgroundColor: bgColor,
      colorScheme:
          (isDark ? const ColorScheme.dark() : const ColorScheme.light())
              .copyWith(
        surface: cardBg,
        primary: accentPrimary,
        onSurface: fgColor,
      ),
      textTheme: baseTheme.textTheme.apply(
        bodyColor: fgColor,
        displayColor: fgColor,
      ),
      listTileTheme: ListTileThemeData(
        textColor: fgColor,
        subtitleTextStyle: TextStyle(color: subFgColor, fontSize: 12.5),
        iconColor: subFgColor,
      ),
      chipTheme: baseTheme.chipTheme.copyWith(
        labelStyle: TextStyle(color: fgColor),
        secondaryLabelStyle: TextStyle(
          color: _current.redNightVision ? Colors.white : Colors.black87,
          fontWeight: FontWeight.w600,
        ),
        selectedColor: _current.redNightVision
            ? const Color(0xFFDC2626)
            : const Color(0xFF2DD4BF),
        backgroundColor:
            isDark ? const Color(0xFF1F1F26) : const Color(0xFFE5E7EB),
      ),
    );

    // 宽屏判定需要在构建 AppBar 之前完成：宽屏时不用顶部 AppBar，
    // 改为与右栏内容同网格的自定义头部（标题 + 手势轮播条）。
    final mediaQuery = MediaQuery.of(context);
    final safeWidth = mediaQuery.size.width - mediaQuery.padding.horizontal;
    final safeHeight = mediaQuery.size.height - mediaQuery.padding.vertical;
    final isTabletMq = mediaQuery.size.shortestSide >= 600;
    final isLandscapePhoneMq = !isTabletMq &&
        safeWidth >= 720 &&
        safeHeight > 0 &&
        safeWidth >= safeHeight * 1.4;
    final useWideHeader =
        (safeWidth >= 800 && isTabletMq) || isLandscapePhoneMq;
    _wideLayout = useWideHeader;
    final headerTitleStyle = baseTheme.textTheme.titleLarge?.copyWith(
      color: fgColor,
      fontWeight: FontWeight.w700,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Theme(
        data: effectiveTheme,
        child: Scaffold(
          backgroundColor: bgColor,
          appBar: useWideHeader
              ? null
              : AppBar(
                  backgroundColor: bgColor,
                  foregroundColor: fgColor,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  title: Text(
                    strings.settingsTitle,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: _handleBack,
                  ),
                ),
          body: SafeArea(
            // 顶部对齐：横屏手机视口较矮，卡片少的分类（如“系统”）若垂直
            // 居中，切换页签时整列会上下跳动；设置首页统一从顶部开始。
            child: Align(
              alignment: Alignment.topCenter,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final mqSize = MediaQuery.sizeOf(context);
                  final isTablet = mqSize.shortestSide >= 600;
                  final availW = constraints.maxWidth;
                  final availH = constraints.maxHeight;
                  // 平板（含竖屏）与横放的宽屏手机均启用左侧导航主从布局；
                  // 竖屏窄手机仍保留“分类首页 → 详情”单列。
                  final isLandscapePhone = !isTablet &&
                      availW >= 720 &&
                      availH > 0 &&
                      availW >= availH * 1.4;
                  _wideLayout = (availW >= 800 && isTablet) || isLandscapePhone;
                  final railWidth = availW < 980 ? 232.0 : 256.0;
                  final maxContentWidth = _wideLayout
                      ? (availW - railWidth - 24.0)
                          .clamp(640.0, 1120.0)
                          .toDouble()
                      : (availW >= 1080 ? 1020.0 : (isTablet ? 880.0 : 760.0));
                  final hPad = isTablet ? 32.0 : 20.0;
                  final scrollView = SingleChildScrollView(
                    controller: _contentController,
                    physics: const _DampedSettingsScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 宽屏：手势轮播条是滚动内容的第一项，跟手指一起往上走出视野，
                        // 菜单随后一路铺到最顶部，不再被固定顶栏挡住留出空带。
                        if (_wideLayout) ...[
                          GestureTicker(
                            // 完全滚出视野后停掉轮播定时器，不在屏幕外空转。
                            active: _tickerOnScreen,
                            isDark: isDark,
                            cardBg: cardBg,
                            fgColor: fgColor,
                            subFgColor: subFgColor,
                            dividerColor: dividerColor,
                          ),
                          const SizedBox(height: 10),
                        ],
                        ..._settingsHead(
                            strings: strings,
                            isDark: isDark,
                            cardBg: cardBg,
                            fgColor: fgColor,
                            subFgColor: subFgColor,
                            dividerColor: dividerColor,
                            showGestureGuide: !_wideLayout),
                        ..._settingsAppearance(
                            isDark: isDark,
                            cardBg: cardBg,
                            fgColor: fgColor,
                            dividerColor: dividerColor,
                            thinDivider: thinDivider),
                        ..._settingsFace(
                            cardBg: cardBg,
                            fgColor: fgColor,
                            dividerColor: dividerColor),
                        ..._settingsTimeDisplay(
                            cardBg: cardBg,
                            fgColor: fgColor,
                            subFgColor: subFgColor,
                            dividerColor: dividerColor,
                            thinDivider: thinDivider),
                        ..._settingsColor(
                            isDark: isDark,
                            cardBg: cardBg,
                            fgColor: fgColor,
                            subFgColor: subFgColor,
                            dividerColor: dividerColor,
                            currentColor: currentColor,
                            rVal: rVal,
                            gVal: gVal,
                            bVal: bVal,
                            thinDivider: thinDivider),
                        ..._settingsScale(
                            cardBg: cardBg,
                            fgColor: fgColor,
                            dividerColor: dividerColor,
                            dropdownBg: dropdownBg,
                            thinDivider: thinDivider),
                        ..._settingsWallpaper(
                            strings: strings,
                            isDark: isDark,
                            cardBg: cardBg,
                            fgColor: fgColor,
                            subFgColor: subFgColor,
                            dividerColor: dividerColor,
                            thinDivider: thinDivider),
                        ..._settingsWeather(
                            strings: strings,
                            isDark: isDark,
                            cardBg: cardBg,
                            fgColor: fgColor,
                            subFgColor: subFgColor,
                            dividerColor: dividerColor,
                            thinDivider: thinDivider),
                        ..._settingsTimeSync(
                            cardBg: cardBg,
                            fgColor: fgColor,
                            dividerColor: dividerColor,
                            thinDivider: thinDivider),
                        ..._settingsAlarm(
                            cardBg: cardBg,
                            fgColor: fgColor,
                            subFgColor: subFgColor,
                            dividerColor: dividerColor,
                            dropdownBg: dropdownBg,
                            thinDivider: thinDivider),
                      ],
                    ),
                  );
                  if (_wideLayout) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 左栏：顶部固定“返回 + 标题”，下面是分类卡片。
                        // 标题与返回键始终不动，右栏内容可以一直铺到最顶部。
                        SizedBox(
                          width: railWidth + railMarginLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildWideTitleBar(
                                strings: strings,
                                titleStyle: headerTitleStyle,
                              ),
                              Expanded(
                                child: _buildRail(
                                  width: railWidth,
                                  cardBg: cardBg,
                                  dividerColor: dividerColor,
                                  fgColor: fgColor,
                                  subFgColor: subFgColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: maxContentWidth,
                              ),
                              child: scrollView,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxContentWidth),
                    child: scrollView,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 宽屏左栏顶部的“返回 + 标题”行。
  /// 它固定不动，右栏内容滚动时可以一路铺到最顶部，不会被顶栏截出一段空带。
  Widget _buildWideTitleBar({
    required AppStrings strings,
    required TextStyle? titleStyle,
  }) {
    return SizedBox(
      height: kToolbarHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _handleBack,
          ),
          Expanded(
            child: Text(
              strings.settingsTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: titleStyle,
            ),
          ),
        ],
      ),
    );
  }
}
