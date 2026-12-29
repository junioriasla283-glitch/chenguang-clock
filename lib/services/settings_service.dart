import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/clock_settings.dart';
import 'app_log.dart';

class SettingsService {
  static const _kThemeMode = 'clock_theme_mode';
  static const _kIs24Hour = 'clock_is_24_hour';
  static const _kShowSeconds = 'clock_show_seconds';
  static const _kShowGregorian = 'clock_show_gregorian';
  static const _kShowSolarTermFestival = 'clock_show_solar_term_festival';
  static const _kShowBattery = 'clock_show_battery';
  static const _kBatteryAlign = 'clock_battery_align';
  static const _kPowerSavingMode = 'clock_power_saving_mode';
  static const _kAllowAutoRotate = 'clock_allow_auto_rotate';
  static const _kFontStyle = 'clock_font_style';
  static const _kFontScale = 'clock_font_scale';
  static const _kUseCustomBrightness = 'clock_use_custom_brightness';
  static const _kBrightness = 'clock_brightness';
  static const _kBurnInProtection = 'clock_burn_in_protection';
  static const _kWarmWhiteLegacy = 'clock_warm_white';
  static const _kTextColorValue = 'clock_text_color_value';
  static const _kRainbowMode = 'clock_rainbow_mode';
  static const _kRainbowSpeed = 'clock_rainbow_speed';
  static const _kRainbowShadow = 'clock_rainbow_shadow';
  static const _kToolRainbowMode = 'clock_tool_rainbow_mode';
  static const _kToolAccentColorValue = 'clock_tool_accent_color_value';
  static const _kHourlyVibrate = 'clock_hourly_vibrate';
  static const _kHourlyVoice = 'clock_hourly_voice';
  static const _kHourlyChime = 'clock_hourly_chime';
  static const _kVoiceStartHour = 'clock_voice_start_hour';
  static const _kVoiceEndHour = 'clock_voice_end_hour';
  static const _kNightModeEnabled = 'clock_night_mode_enabled';
  static const _kNightStartHour = 'clock_night_start_hour';
  static const _kNightEndHour = 'clock_night_end_hour';
  static const _kNightBrightness = 'clock_night_brightness';
  static const _kAlarm1Enabled = 'clock_alarm1_enabled';
  static const _kAlarm1Hour = 'clock_alarm1_hour';
  static const _kAlarm1Minute = 'clock_alarm1_minute';
  static const _kAlarm2Enabled = 'clock_alarm2_enabled';
  static const _kAlarm2Hour = 'clock_alarm2_hour';
  static const _kAlarm2Minute = 'clock_alarm2_minute';
  static const _kShowYearProgress = 'clock_show_year_progress';
  static const _kStarfieldEnabled = 'clock_starfield_enabled';
  static const _kStarfieldStyle = 'clock_starfield_style';
  static const _kWallpaperPathLegacy = 'clock_wallpaper_path';
  static const _kWallpaperEnabled = 'clock_wallpaper_enabled';
  static const _kWeatherWallpaperEnabled = 'clock_weather_wallpaper_enabled';
  // v1.32.10：天气动态壁纸默认开启，并把老设备已持久化的关闭态同步一次。
  static const _kWeatherWallpaperDefaultV120 =
      'clock_weather_wallpaper_default_v120';
  static const _kWallpaperPaths = 'clock_wallpaper_paths';
  static const _kWallpaperLandscapePaths = 'clock_wallpaper_landscape_paths';
  static const _kWallpaperPortraitPaths = 'clock_wallpaper_portrait_paths';
  static const _kWallpaperIndex = 'clock_wallpaper_index';
  static const _kWallpaperDim = 'clock_wallpaper_dim';
  static const _kWallpaperBlur = 'clock_wallpaper_blur';

  /// 一次性迁移标记：清理旧版默认写入的 15% 壁纸模糊缓存，归零为 0%。
  static const _kWallpaperBlurZeroMigrated =
      'clock_wallpaper_blur_zero_migrated_v251';

  /// 一次性迁移标记：v2.6.0 起自定义壁纸默认「磨砂玻璃底框 + 遮罩 0%」。
  static const _kWallpaperPanelMigrated = 'clock_wallpaper_panel_migrated_v260';
  static const _kWallpaperCardStyle = 'clock_wallpaper_card_style';
  static const _kWallpaperRotateMinutes = 'clock_wallpaper_rotate_minutes';
  static const _kWallpaperRotateUnit = 'clock_wallpaper_rotate_unit';
  static const _kWallpaperTransition = 'clock_wallpaper_transition';
  static const _kNightPureBlackWallpaper = 'clock_night_pure_black_wallpaper';
  static const _kRedNightVision = 'clock_red_night_vision';
  static const _kShowCountdown = 'clock_show_countdown';
  static const _kCountdownTitle = 'clock_countdown_title';
  static const _kCountdownDateIso = 'clock_countdown_date_iso';
  static const _kShowQuickControls = 'clock_show_quick_controls';
  static const _kWeatherEnabled = 'clock_weather_enabled';
  static const _kWeatherCity = 'clock_weather_city';
  static const _kWeatherLat = 'clock_weather_lat';
  static const _kWeatherLon = 'clock_weather_lon';
  static const _kWeatherProvider = 'clock_weather_provider';
  static const _kWeatherAutoLocate = 'clock_weather_auto_locate';
  static const _kWeatherFontScale = 'clock_weather_font_scale';
  // v1.32.8：顶部天气/预警/图标缩放统一对齐到新默认 180% 的一次性迁移标记。
  static const _kWeatherScaleDefaultV118 = 'clock_weather_scale_default_v118';
  static const _kWeatherRefreshHours = 'clock_weather_refresh_hours';
  static const _kWeatherMotionEnabled = 'clock_weather_motion_enabled';
  static const _kWeatherVideoTone = 'clock_weather_video_tone';
  static const _kAlertMotionEnabled = 'clock_alert_motion_enabled';
  static const _kAlertEnabled = 'clock_alert_enabled';
  static const _kAlertPollMinutes = 'clock_alert_poll_minutes';
  static const _kAlertDefaultMigrated = 'clock_alert_default_migrated_v1151';
  static const _kLanguageCode = 'clock_language_code';
  static const _kNtpOffsetMs = 'clock_ntp_offset_ms';
  static const _kNtpAutoSync = 'clock_ntp_auto_sync';
  static const _kNtpLastSyncMs = 'clock_ntp_last_sync_ms';

  /// 一次性迁移标记：老版本默认关闭自动对时，本次起默认开启。
  static const _kNtpAutoSyncMigrated = 'clock_ntp_auto_sync_migrated_v2';
  // v1.32.12：时钟主体字号默认拉到最大档 130% 的一次性迁移标记。
  static const _kClockFontMaxMigratedV122 = 'clock_font_max_default_v122';

  // v2.16.5：时钟主体字号再次统一到最大档 130%。部分设备在 v1.32.12 之前
  // 就已把 100% 写进本地存档（或迁移标记先于写入生效），实际一直停在 100%。
  // 这里再对齐一次；标记写入后用户手动调整的字号永久保留。
  static const _kClockFontMaxMigratedV2165 = 'clock_font_max_default_v2165';
  static const _kDefaultsMigratedV1160 = 'clock_defaults_migrated_v1160';
  static const _kCustomTimeEnabled = 'clock_custom_time_enabled';
  static const _kCustomTimeOffsetMs = 'clock_custom_time_offset_ms';
  static const _kTickSoundEnabled = 'clock_tick_sound_enabled';
  static const _kTickSoundVolume = 'clock_tick_sound_volume';
  static const _kTickSoundStyle = 'clock_tick_sound_style';
  static const _kAnnounceEnabled = 'clock_announce_enabled';
  static const _kAnnounceWeather = 'clock_announce_weather';
  static const _kAnnounceDate = 'clock_announce_date';
  static const _kAnnounceStartHour = 'clock_announce_start_hour';
  static const _kAnnounceEndHour = 'clock_announce_end_hour';
  static const _kAnnounceIntervalMinutes = 'clock_announce_interval_minutes';
  static const _kVoiceFollowSystem = 'clock_voice_follow_system';
  static const _kVoiceOnlineFallback = 'clock_voice_online_fallback';
  static const _kAnnounceTimes = 'clock_announce_times';
  static const _kPortraitSplitSeconds = 'clock_portrait_split_seconds';
  static const _kBurnInIntervalMinutes = 'clock_burn_in_interval_minutes';
  static const _kBurnInShiftPixels = 'clock_burn_in_shift_pixels';
  static const _kWorldClockPrimaryId = 'clock_world_primary_id';
  static const _kWorldClockSecondaryId = 'clock_world_secondary_id';
  static const _kWorldClockShowDayNight = 'clock_world_show_day_night';
  static const _kWorldClockCustomZones = 'clock_world_custom_zones';

  /// 根据系统语言推断首次安装默认语言（不支持时回退 en）。
  static String detectSystemLanguageCode() {
    try {
      final locale = WidgetsBinding.instance.platformDispatcher.locale;
      final detected = AppStrings.fromLocale(locale);
      if (AppStrings.isSupported(detected)) return detected;
    } catch (_) {}
    return 'zh';
  }

  Future<ClockSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('clock_show_quick_style_button');
    // 清理已废弃的旧预警横幅偏好键。
    await Future.wait([
      prefs.remove('clock_alert_normal_duration_sec'),
      prefs.remove('clock_alert_repeat_interval_min'),
      prefs.remove('clock_alert_silent_minutes'),
      prefs.remove('clock_alert_only_when_active'),
    ]);

    if (prefs.getBool(_kNtpAutoSyncMigrated) != true) {
      await prefs.setBool(_kNtpAutoSync, true);
      await prefs.setBool(_kNtpAutoSyncMigrated, true);
    }

    if (prefs.getBool(_kAlertDefaultMigrated) != true) {
      await prefs.setBool(_kAlertEnabled, true);
      await prefs.setBool(_kAlertDefaultMigrated, true);
    }

    if (prefs.getBool(_kWallpaperBlurZeroMigrated) != true) {
      await prefs.setDouble(_kWallpaperBlur, 0.0);
      await prefs.setBool(_kWallpaperBlurZeroMigrated, true);
    }

    // v2.6.0：自定义壁纸的文字增强默认改为轻量磨砂底框，遮罩默认 0%；
    // 老用户同样一次性迁移，迁移后仍可在设置里自行调整。
    if (prefs.getBool(_kWallpaperPanelMigrated) != true) {
      await prefs.setInt(_kWallpaperCardStyle, 3);
      await prefs.setDouble(_kWallpaperDim, 0.0);
      await prefs.setBool(_kWallpaperPanelMigrated, true);
    }

    if (prefs.getBool(_kDefaultsMigratedV1160) != true) {
      await prefs.setBool(_kDefaultsMigratedV1160, true);
      if (!prefs.containsKey(_kWeatherRefreshHours)) {
        await prefs.setInt(_kWeatherRefreshHours, 3);
      }
      if (!prefs.containsKey(_kWeatherFontScale)) {
        // 历史版本此处误写为 2.0，导致新安装默认是 200% 而非设计默认；
        // 现统一为 1.8（180%）。老设备另由下方 v118 迁移对齐。
        await prefs.setDouble(_kWeatherFontScale, 1.8);
      }
      if (!prefs.containsKey(_kWallpaperEnabled)) {
        await prefs.setBool(_kWallpaperEnabled, false);
      }
    }

    // v1.32.8：天气、自然灾害预警与顶部图标的缩放默认调整为 180%。
    // 仅在升级后执行一次：把历史已持久化的旧档位（如 170%/200%）对齐到
    // 1.8；迁移标记写入后，用户之后手动调整的值会永久保留，不再被覆盖。
    if (prefs.getBool(_kWeatherScaleDefaultV118) != true) {
      await prefs.setDouble(_kWeatherFontScale, 1.8);
      await prefs.setBool(_kWeatherScaleDefaultV118, true);
    }

    // v1.32.10：天气动态壁纸默认开启。仅在升级 / 首次启动时同步一次，
    // 把历史持久化的关闭态（false）与未设置态统一写为 true；迁移标记写入后，
    // 用户之后在设置页手动关闭的选择会永久保留，不再被覆盖。
    if (prefs.getBool(_kWeatherWallpaperDefaultV120) != true) {
      await prefs.setBool(_kWeatherWallpaperEnabled, true);
      await prefs.setBool(_kWeatherWallpaperDefaultV120, true);
    }

    // v1.32.12：时钟主体字号默认拉到最大档 130%。一次性把历史持久化的
    // 旧档位对齐到 1.3；标记写入后，用户再手动调整的字号永久保留。
    if (prefs.getBool(_kClockFontMaxMigratedV122) != true) {
      await prefs.setDouble(_kFontScale, 1.3);
      await prefs.setBool(_kClockFontMaxMigratedV122, true);
    }

    // v2.16.5：把整块时钟主体（数字、日期、倒计时、秒表）按最大档 130% 显示。
    // 同样的“只执行一次”策略：标记写入后，用户手动调小的字号会被保留。
    if (prefs.getBool(_kClockFontMaxMigratedV2165) != true) {
      await prefs.setDouble(_kFontScale, 1.3);
      await prefs.setBool(_kClockFontMaxMigratedV2165, true);
    }

    int? savedColor = prefs.getInt(_kTextColorValue);
    if (savedColor == null) {
      final legacyWarm = prefs.getBool(_kWarmWhiteLegacy) ?? false;
      savedColor = legacyWarm ? 0xFFFFF4E0 : 0xFFFFFFFF;
    }

    var paths = prefs.getStringList(_kWallpaperPaths) ?? <String>[];
    if (paths.isEmpty) {
      final legacyPath = prefs.getString(_kWallpaperPathLegacy) ?? '';
      if (legacyPath.isNotEmpty) {
        paths = [legacyPath];
      }
    }

    final savedLang = prefs.getString(_kLanguageCode);
    final initialLang = (savedLang != null && savedLang.isNotEmpty)
        ? AppStrings.normalize(savedLang)
        : detectSystemLanguageCode();

    return ClockSettings(
      themeMode: (prefs.getInt(_kThemeMode) ?? 1).clamp(0, 2),
      is24Hour: prefs.getBool(_kIs24Hour) ?? true,
      showSeconds: prefs.getBool(_kShowSeconds) ?? true,
      showGregorianDate: prefs.getBool(_kShowGregorian) ?? true,
      showSolarTermAndFestival: prefs.getBool(_kShowSolarTermFestival) ?? true,
      showBattery: prefs.getBool(_kShowBattery) ?? false,
      portraitSplitSeconds: prefs.getBool(_kPortraitSplitSeconds) ?? true,
      batteryAlign: (prefs.getInt(_kBatteryAlign) ?? 0).clamp(0, 2),
      powerSavingMode: prefs.getBool(_kPowerSavingMode) ?? false,
      allowAutoRotate: prefs.getBool(_kAllowAutoRotate) ?? false,
      fontStyle: (prefs.getInt(_kFontStyle) ?? 0).clamp(0, 4),
      fontScale: (prefs.getDouble(_kFontScale) ?? 1.3).clamp(0.7, 1.3),
      useCustomBrightness: prefs.getBool(_kUseCustomBrightness) ?? false,
      brightness: (prefs.getDouble(_kBrightness) ?? 0.85).clamp(0.05, 1.0),
      burnInProtection: prefs.getBool(_kBurnInProtection) ?? true,
      textColorValue: savedColor,
      rainbowMode: prefs.getBool(_kRainbowMode) ?? true,
      rainbowSpeed: (prefs.getInt(_kRainbowSpeed) ?? 0).clamp(0, 2),
      rainbowShadow: prefs.getBool(_kRainbowShadow) ?? false,
      toolRainbowMode: prefs.getBool(_kToolRainbowMode) ?? false,
      toolAccentColorValue: prefs.getInt(_kToolAccentColorValue) ?? 0xFFFFFFFF,
      hourlyVibrate: prefs.getBool(_kHourlyVibrate) ?? false,
      hourlyVoice: prefs.getBool(_kHourlyVoice) ?? false,
      hourlyChime: prefs.getBool(_kHourlyChime) ?? false,
      voiceStartHour: (prefs.getInt(_kVoiceStartHour) ?? 8).clamp(0, 23),
      voiceEndHour: (prefs.getInt(_kVoiceEndHour) ?? 22).clamp(0, 23),
      nightModeEnabled: prefs.getBool(_kNightModeEnabled) ?? false,
      nightStartHour: (prefs.getInt(_kNightStartHour) ?? 23).clamp(0, 23),
      nightEndHour: (prefs.getInt(_kNightEndHour) ?? 7).clamp(0, 23),
      nightBrightness: (prefs.getDouble(_kNightBrightness) ?? 0.15).clamp(
        0.05,
        1.0,
      ),
      alarm1Enabled: prefs.getBool(_kAlarm1Enabled) ?? false,
      alarm1Hour: (prefs.getInt(_kAlarm1Hour) ?? 7).clamp(0, 23),
      alarm1Minute: (prefs.getInt(_kAlarm1Minute) ?? 0).clamp(0, 59),
      alarm2Enabled: prefs.getBool(_kAlarm2Enabled) ?? false,
      alarm2Hour: (prefs.getInt(_kAlarm2Hour) ?? 8).clamp(0, 23),
      alarm2Minute: (prefs.getInt(_kAlarm2Minute) ?? 0).clamp(0, 59),
      showYearProgress: prefs.getBool(_kShowYearProgress) ?? false,
      starfieldEnabled: prefs.getBool(_kStarfieldEnabled) ?? false,
      starfieldStyle: (prefs.getInt(_kStarfieldStyle) ?? 0).clamp(0, 2),
      wallpaperEnabled: prefs.getBool(_kWallpaperEnabled) ?? false,
      weatherWallpaperEnabled: prefs.getBool(_kWeatherWallpaperEnabled) ?? true,
      wallpaperPaths: paths,
      wallpaperLandscapePaths:
          prefs.getStringList(_kWallpaperLandscapePaths) ?? <String>[],
      wallpaperPortraitPaths:
          prefs.getStringList(_kWallpaperPortraitPaths) ?? <String>[],
      wallpaperIndex: prefs.getInt(_kWallpaperIndex) ?? 0,
      wallpaperDim: (prefs.getDouble(_kWallpaperDim) ?? 0.0).clamp(0.0, 0.9),
      wallpaperBlur: (prefs.getDouble(_kWallpaperBlur) ?? 0.0).clamp(0.0, 1.0),
      wallpaperCardStyle: (prefs.getInt(_kWallpaperCardStyle) ?? 3).clamp(0, 3),
      wallpaperRotateMinutes: (prefs.getInt(_kWallpaperRotateMinutes) ?? 15)
          .clamp(0, 43200),
      wallpaperRotateUnit: (prefs.getInt(_kWallpaperRotateUnit) ?? 0).clamp(
        0,
        2,
      ),
      wallpaperTransition: (prefs.getInt(_kWallpaperTransition) ?? 0).clamp(
        0,
        1,
      ),
      nightPureBlackWallpaper: prefs.getBool(_kNightPureBlackWallpaper) ?? true,
      redNightVision: prefs.getBool(_kRedNightVision) ?? false,
      showCountdown: prefs.getBool(_kShowCountdown) ?? false,
      countdownTitle: prefs.getString(_kCountdownTitle) ?? '纪念日',
      countdownDateIso: prefs.getString(_kCountdownDateIso) ?? '2027-01-01',
      showQuickControls: prefs.getBool(_kShowQuickControls) ?? true,
      weatherEnabled: prefs.getBool(_kWeatherEnabled) ?? true,
      weatherCity: prefs.getString(_kWeatherCity) ?? '北京',
      weatherLat: prefs.getDouble(_kWeatherLat) ?? 39.9042,
      weatherLon: prefs.getDouble(_kWeatherLon) ?? 116.4074,
      weatherProvider: _normalizeProvider(prefs.getString(_kWeatherProvider)),
      weatherAutoLocate: prefs.getBool(_kWeatherAutoLocate) ?? true,
      weatherFontScale: (prefs.getDouble(_kWeatherFontScale) ?? 1.8).clamp(
        0.8,
        2.5,
      ),
      weatherRefreshHours: (prefs.getInt(_kWeatherRefreshHours) ?? 3).clamp(
        1,
        24,
      ),
      weatherMotionEnabled: prefs.getBool(_kWeatherMotionEnabled) ?? true,
      weatherVideoTone: prefs.getString(_kWeatherVideoTone) ?? 'color',
      // 预警动效开关为新增项；老版本只有一个总开关，若曾被关闭则沿用。
      alertMotionEnabled:
          prefs.getBool(_kAlertMotionEnabled) ??
          (prefs.getBool(_kWeatherMotionEnabled) ?? true),
      alertEnabled: prefs.getBool(_kAlertEnabled) ?? true,
      alertPollMinutes: (prefs.getInt(_kAlertPollMinutes) ?? 20).clamp(5, 120),
      languageCode: initialLang,
      ntpOffsetMs: prefs.getInt(_kNtpOffsetMs) ?? 0,
      ntpAutoSync: prefs.getBool(_kNtpAutoSync) ?? true,
      ntpLastSyncMs: prefs.getInt(_kNtpLastSyncMs) ?? 0,
      customTimeEnabled: prefs.getBool(_kCustomTimeEnabled) ?? false,
      customTimeOffsetMs: prefs.getInt(_kCustomTimeOffsetMs) ?? 0,
      tickSoundEnabled: prefs.getBool(_kTickSoundEnabled) ?? false,
      tickSoundVolume: (prefs.getDouble(_kTickSoundVolume) ?? 0.35).clamp(
        0.0,
        1.0,
      ),
      tickSoundStyle: (prefs.getInt(_kTickSoundStyle) ?? 0).clamp(0, 3),
      announceEnabled: prefs.getBool(_kAnnounceEnabled) ?? false,
      announceWeather: prefs.getBool(_kAnnounceWeather) ?? false,
      announceDate: prefs.getBool(_kAnnounceDate) ?? false,
      announceStartHour: (prefs.getInt(_kAnnounceStartHour) ?? 8).clamp(0, 23),
      announceEndHour: (prefs.getInt(_kAnnounceEndHour) ?? 22).clamp(0, 23),
      announceIntervalMinutes: (prefs.getInt(_kAnnounceIntervalMinutes) ?? 60)
          .clamp(5, 1440),
      voiceFollowSystem: prefs.getBool(_kVoiceFollowSystem) ?? true,
      voiceOnlineFallback: prefs.getBool(_kVoiceOnlineFallback) ?? true,
      announceTimes: _normalizeAnnounceTimes(
        prefs.getStringList(_kAnnounceTimes),
      ),
      burnInIntervalMinutes: (prefs.getInt(_kBurnInIntervalMinutes) ?? 2).clamp(
        1,
        10,
      ),
      burnInShiftPixels: (prefs.getDouble(_kBurnInShiftPixels) ?? 6.0).clamp(
        2.0,
        12.0,
      ),
      worldClockPrimaryId:
          prefs.getString(_kWorldClockPrimaryId) ?? 'Asia/Shanghai',
      worldClockSecondaryId:
          prefs.getString(_kWorldClockSecondaryId) ?? 'America/New_York',
      worldClockShowDayNight: prefs.getBool(_kWorldClockShowDayNight) ?? true,
      worldClockCustomZones:
          prefs.getStringList(_kWorldClockCustomZones) ?? <String>[],
    );
  }

  static String _normalizeProvider(String? raw) {
    switch (raw) {
      case 'uapi':
      case 'open_meteo':
      case 'met_no':
        return raw!;
      default:
        return 'uapi';
    }
  }

  static List<String> _normalizeAnnounceTimes(List<String>? raw) {
    if (raw == null) return const [];
    final out = <String>{};
    for (final s in raw) {
      final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s.trim());
      if (m == null) continue;
      final h = int.parse(m.group(1)!);
      final min = int.parse(m.group(2)!);
      if (h < 0 || h > 23 || min < 0 || min > 59) continue;
      out.add(
        '${h.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}',
      );
    }
    final list = out.toList()..sort();
    return list;
  }

  /// 最近一次保存是否失败；界面读一次就清零，避免反复提示。
  bool _saveFailed = false;

  bool consumeSaveFailure() {
    final bool failed = _saveFailed;
    _saveFailed = false;
    return failed;
  }

  Future<void> save(ClockSettings settings) async {
    try {
      await _saveAll(settings);
      _saveFailed = false;
    } catch (e, s) {
      // 保存失败必须留痕：否则只表现为"下次打开设置又还原了"，无从查起。
      _saveFailed = true;
      AppLog.instance.errorWithStack('settings', '设置保存失败', e, s);
    }
  }

  Future<void> _saveAll(ClockSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setInt(_kThemeMode, settings.themeMode),
      prefs.setBool(_kIs24Hour, settings.is24Hour),
      prefs.setBool(_kShowSeconds, settings.showSeconds),
      prefs.setBool(_kShowGregorian, settings.showGregorianDate),
      prefs.setBool(_kShowSolarTermFestival, settings.showSolarTermAndFestival),
      prefs.setBool(_kShowBattery, settings.showBattery),
      prefs.setBool(_kPortraitSplitSeconds, settings.portraitSplitSeconds),
      prefs.setInt(_kBatteryAlign, settings.batteryAlign),
      prefs.setBool(_kPowerSavingMode, settings.powerSavingMode),
      prefs.setBool(_kAllowAutoRotate, settings.allowAutoRotate),
      prefs.setInt(_kFontStyle, settings.fontStyle),
      prefs.setDouble(_kFontScale, settings.fontScale),
      prefs.setBool(_kUseCustomBrightness, settings.useCustomBrightness),
      prefs.setDouble(_kBrightness, settings.brightness),
      prefs.setBool(_kBurnInProtection, settings.burnInProtection),
      prefs.setInt(_kTextColorValue, settings.textColorValue),
      prefs.setBool(_kRainbowMode, settings.rainbowMode),
      prefs.setInt(_kRainbowSpeed, settings.rainbowSpeed),
      prefs.setBool(_kRainbowShadow, settings.rainbowShadow),
      prefs.setBool(_kToolRainbowMode, settings.toolRainbowMode),
      prefs.setInt(_kToolAccentColorValue, settings.toolAccentColorValue),
      prefs.setBool(_kHourlyVibrate, settings.hourlyVibrate),
      prefs.setBool(_kHourlyVoice, settings.hourlyVoice),
      prefs.setBool(_kHourlyChime, settings.hourlyChime),
      prefs.setInt(_kVoiceStartHour, settings.voiceStartHour),
      prefs.setInt(_kVoiceEndHour, settings.voiceEndHour),
      prefs.setBool(_kNightModeEnabled, settings.nightModeEnabled),
      prefs.setInt(_kNightStartHour, settings.nightStartHour),
      prefs.setInt(_kNightEndHour, settings.nightEndHour),
      prefs.setDouble(_kNightBrightness, settings.nightBrightness),
      prefs.setBool(_kAlarm1Enabled, settings.alarm1Enabled),
      prefs.setInt(_kAlarm1Hour, settings.alarm1Hour),
      prefs.setInt(_kAlarm1Minute, settings.alarm1Minute),
      prefs.setBool(_kAlarm2Enabled, settings.alarm2Enabled),
      prefs.setInt(_kAlarm2Hour, settings.alarm2Hour),
      prefs.setInt(_kAlarm2Minute, settings.alarm2Minute),
      prefs.setBool(_kShowYearProgress, settings.showYearProgress),
      prefs.setBool(_kStarfieldEnabled, settings.starfieldEnabled),
      prefs.setInt(_kStarfieldStyle, settings.starfieldStyle),
      prefs.setBool(_kWallpaperEnabled, settings.wallpaperEnabled),
      prefs.setBool(
        _kWeatherWallpaperEnabled,
        settings.weatherWallpaperEnabled,
      ),
      prefs.setStringList(_kWallpaperPaths, settings.wallpaperPaths),
      prefs.setStringList(
        _kWallpaperLandscapePaths,
        settings.wallpaperLandscapePaths,
      ),
      prefs.setStringList(
        _kWallpaperPortraitPaths,
        settings.wallpaperPortraitPaths,
      ),
      prefs.setInt(_kWallpaperIndex, settings.wallpaperIndex),
      prefs.setDouble(_kWallpaperDim, settings.wallpaperDim),
      prefs.setDouble(_kWallpaperBlur, settings.wallpaperBlur),
      prefs.setInt(_kWallpaperCardStyle, settings.wallpaperCardStyle),
      prefs.setInt(_kWallpaperRotateMinutes, settings.wallpaperRotateMinutes),
      prefs.setInt(_kWallpaperRotateUnit, settings.wallpaperRotateUnit),
      prefs.setInt(_kWallpaperTransition, settings.wallpaperTransition),
      prefs.setBool(
        _kNightPureBlackWallpaper,
        settings.nightPureBlackWallpaper,
      ),
      prefs.setBool(_kRedNightVision, settings.redNightVision),
      prefs.setBool(_kShowCountdown, settings.showCountdown),
      prefs.setString(_kCountdownTitle, settings.countdownTitle),
      prefs.setString(_kCountdownDateIso, settings.countdownDateIso),
      prefs.setBool(_kShowQuickControls, settings.showQuickControls),
      prefs.setBool(_kWeatherEnabled, settings.weatherEnabled),
      prefs.setString(_kWeatherCity, settings.weatherCity),
      prefs.setDouble(_kWeatherLat, settings.weatherLat),
      prefs.setDouble(_kWeatherLon, settings.weatherLon),
      prefs.setString(_kWeatherProvider, settings.weatherProvider),
      prefs.setBool(_kWeatherAutoLocate, settings.weatherAutoLocate),
      prefs.setDouble(_kWeatherFontScale, settings.weatherFontScale),
      prefs.setInt(_kWeatherRefreshHours, settings.weatherRefreshHours),
      prefs.setBool(_kWeatherMotionEnabled, settings.weatherMotionEnabled),
      prefs.setString(_kWeatherVideoTone, settings.weatherVideoTone),
      prefs.setBool(_kAlertMotionEnabled, settings.alertMotionEnabled),
      prefs.setBool(_kAlertEnabled, settings.alertEnabled),
      prefs.setInt(_kAlertPollMinutes, settings.alertPollMinutes),
      prefs.setString(_kLanguageCode, settings.languageCode),
      prefs.setInt(_kNtpOffsetMs, settings.ntpOffsetMs),
      prefs.setBool(_kNtpAutoSync, settings.ntpAutoSync),
      prefs.setInt(_kNtpLastSyncMs, settings.ntpLastSyncMs),
      prefs.setBool(_kCustomTimeEnabled, settings.customTimeEnabled),
      prefs.setInt(_kCustomTimeOffsetMs, settings.customTimeOffsetMs),
      prefs.setBool(_kTickSoundEnabled, settings.tickSoundEnabled),
      prefs.setDouble(_kTickSoundVolume, settings.tickSoundVolume),
      prefs.setInt(_kTickSoundStyle, settings.tickSoundStyle),
      prefs.setBool(_kAnnounceEnabled, settings.announceEnabled),
      prefs.setBool(_kAnnounceWeather, settings.announceWeather),
      prefs.setBool(_kAnnounceDate, settings.announceDate),
      prefs.setInt(_kAnnounceStartHour, settings.announceStartHour),
      prefs.setInt(_kAnnounceEndHour, settings.announceEndHour),
      prefs.setInt(_kAnnounceIntervalMinutes, settings.announceIntervalMinutes),
      prefs.setBool(_kVoiceFollowSystem, settings.voiceFollowSystem),
      prefs.setBool(_kVoiceOnlineFallback, settings.voiceOnlineFallback),
      prefs.setStringList(_kAnnounceTimes, settings.announceTimes),
      prefs.setInt(_kBurnInIntervalMinutes, settings.burnInIntervalMinutes),
      prefs.setDouble(_kBurnInShiftPixels, settings.burnInShiftPixels),
      prefs.setString(_kWorldClockPrimaryId, settings.worldClockPrimaryId),
      prefs.setString(_kWorldClockSecondaryId, settings.worldClockSecondaryId),
      prefs.setBool(_kWorldClockShowDayNight, settings.worldClockShowDayNight),
      prefs.setStringList(
        _kWorldClockCustomZones,
        settings.worldClockCustomZones,
      ),
    ]);
  }
}
