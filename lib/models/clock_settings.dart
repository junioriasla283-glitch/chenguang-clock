class ClockSettings {
  final int themeMode; // 0: 跟随系统, 1: 深色(纯黑OLED), 2: 浅色(日间高对比)
  final bool is24Hour;
  final bool showSeconds;
  final bool showGregorianDate;
  final bool showSolarTermAndFestival;
  final bool showBattery;
  final int batteryAlign; // 0: 靠左, 1: 居中, 2: 靠右
  final bool portraitSplitSeconds; // 竖屏：时:分在上、整数秒单独在下
  final bool powerSavingMode;
  final bool allowAutoRotate;
  final int fontStyle; // 0: 现代等宽, 1: 极简细体, 2: 七段数码管, 3: 复古翻页, 4: 极简指针+钟摆
  final double fontScale;
  final bool useCustomBrightness;
  final double brightness;
  final bool burnInProtection;
  final int textColorValue;
  final bool rainbowMode;
  final int rainbowSpeed; // 0: 慢速呼吸, 1: 流畅幻彩, 2: 烟雾流彩
  final bool rainbowShadow; // RGB流光外阴影开关（默认false=锐利无光晕）
  final bool toolRainbowMode; // 倒计时/秒表/秒针流光RGB开关
  final int toolAccentColorValue; // 倒计时/秒表/秒针常用固定颜色
  final bool hourlyVibrate;
  final bool hourlyVoice;
  final bool hourlyChime;
  final int voiceStartHour;
  final int voiceEndHour;
  final bool nightModeEnabled;
  final int nightStartHour;
  final int nightEndHour;
  final double nightBrightness;
  final bool alarm1Enabled;
  final int alarm1Hour;
  final int alarm1Minute;
  final bool alarm2Enabled;
  final int alarm2Hour;
  final int alarm2Minute;
  final bool showYearProgress;
  final bool starfieldEnabled;
  final int starfieldStyle; // 0: 经典微星, 1: 银河星尘, 2: 极光流星
  final bool wallpaperEnabled;

  /// 按当前天气程序生成动态壁纸背景，默认关闭；不影响自定义照片壁纸。
  final bool weatherWallpaperEnabled;
  final List<String> wallpaperPaths; // 兼容旧版通用列表
  final List<String> wallpaperLandscapePaths; // 自定义横屏壁纸（最多 20 张）
  final List<String> wallpaperPortraitPaths; // 自定义竖屏壁纸（最多 20 张）
  final int wallpaperIndex;
  final double wallpaperDim;
  final double wallpaperBlur; // 自定义壁纸模糊度 0.0~1.0（默认 0%）
  final int wallpaperCardStyle; // 0: 无, 1: 柔和投影, 2: 磨砂玻璃卡片, 3: 磨砂玻璃底框
  final int wallpaperRotateMinutes; // 0: 不轮播；按分钟/小时/天换算后存储
  final int wallpaperRotateUnit; // 0: 分钟, 1: 小时, 2: 天
  final int wallpaperTransition; // 0: 缓慢淡入淡出, 1: 左右淡入淡出
  final bool nightPureBlackWallpaper;
  final bool redNightVision;
  final bool showCountdown;
  final String countdownTitle;
  final String countdownDateIso;
  final bool showQuickControls;
  final bool weatherEnabled;
  final String weatherCity;
  final double weatherLat;
  final double weatherLon;
  final String weatherProvider;
  final bool weatherAutoLocate;
  final double weatherFontScale;

  /// 自动刷新间隔（小时），默认 3 小时；打开软件时始终额外刷新一次。
  final int weatherRefreshHours;

  /// 天气矢量图标轻量动效开关，默认开启；省电模式下仍会自动停。
  final bool weatherMotionEnabled;

  /// 实拍天气视频色调：color=彩色（默认），gray=黑白灰，
  /// auto=夜间自动灰、白天彩色。红色夜视模式优先级高于此设置。
  final String weatherVideoTone;

  /// 灾害预警图标动效独立开关，默认开启；省电模式下仍会自动停。
  final bool alertMotionEnabled;

  /// 天气预警提醒总开关，默认开启。
  final bool alertEnabled;

  /// 前台预警轮询间隔（分钟）。
  final int alertPollMinutes;

  /// 界面语言代码（见 AppStrings.supportedCodes），首次安装自动跟随系统语言。
  final String languageCode;
  final int ntpOffsetMs;
  final bool ntpAutoSync;
  final int ntpLastSyncMs; // 上次成功自动对时的 epoch ms（每 3 天自动同步一次）

  /// 自定义日期时间：开启后时钟显示「本地时间 + [customTimeOffsetMs]」。
  final bool customTimeEnabled;
  final int customTimeOffsetMs;
  final bool tickSoundEnabled;
  final double tickSoundVolume;
  final int tickSoundStyle; // 0: 经典滴答, 1: 石英, 2: 复古怀表, 3: 轻触
  final bool announceEnabled; // 定时/自定义时段播报总开关（默认关闭）
  final bool announceWeather; // 天气语音播报独立开关（默认关闭）
  final bool announceDate; // 日期语音播报独立开关（默认关闭）
  final int announceStartHour; // 天气/日期自定义播报起始小时
  final int announceEndHour; // 天气/日期自定义播报结束小时
  final int announceIntervalMinutes; // 自定义播报间隔（分钟，不得超过时段总时长）
  final bool voiceFollowSystem; // 语音语言跟随系统语言
  final bool voiceOnlineFallback; // 系统缺少语音包时允许联网合成
  final List<String> announceTimes; // 自定义定时播报时刻 "HH:MM" 列表
  final int burnInIntervalMinutes;
  final double burnInShiftPixels;
  final String worldClockPrimaryId;
  final String worldClockSecondaryId;
  final bool worldClockShowDayNight;
  final List<String> worldClockCustomZones;

  const ClockSettings({
    this.themeMode = 1,
    this.is24Hour = true,
    this.showSeconds = true,
    this.showGregorianDate = true,
    this.showSolarTermAndFestival = true,
    this.showBattery = false,
    this.batteryAlign = 0,
    this.portraitSplitSeconds = true,
    this.powerSavingMode = false,
    this.allowAutoRotate = false,
    this.fontStyle = 0,
    this.fontScale = 1.3,
    this.useCustomBrightness = false,
    this.brightness = 0.85,
    this.burnInProtection = true,
    this.textColorValue = 0xFFFFFFFF,
    this.rainbowMode = true,
    this.rainbowSpeed = 0,
    this.rainbowShadow = false,
    this.toolRainbowMode = false,
    this.toolAccentColorValue = 0xFFFFFFFF,
    this.hourlyVibrate = false,
    this.hourlyVoice = false,
    this.hourlyChime = false,
    this.voiceStartHour = 8,
    this.voiceEndHour = 22,
    this.nightModeEnabled = false,
    this.nightStartHour = 23,
    this.nightEndHour = 7,
    this.nightBrightness = 0.15,
    this.alarm1Enabled = false,
    this.alarm1Hour = 7,
    this.alarm1Minute = 0,
    this.alarm2Enabled = false,
    this.alarm2Hour = 8,
    this.alarm2Minute = 0,
    this.showYearProgress = false,
    this.starfieldEnabled = false,
    this.starfieldStyle = 0,
    this.wallpaperEnabled = false,
    this.weatherWallpaperEnabled = true,
    this.wallpaperPaths = const [],
    this.wallpaperLandscapePaths = const [],
    this.wallpaperPortraitPaths = const [],
    this.wallpaperIndex = 0,
    this.wallpaperDim = 0.0,
    this.wallpaperBlur = 0.0,
    this.wallpaperCardStyle = 3,
    this.wallpaperRotateMinutes = 15,
    this.wallpaperRotateUnit = 0,
    this.wallpaperTransition = 0,
    this.nightPureBlackWallpaper = true,
    this.redNightVision = false,
    this.showCountdown = false,
    this.countdownTitle = '纪念日',
    this.countdownDateIso = '2027-01-01',
    this.showQuickControls = true,
    this.weatherEnabled = true,
    this.weatherCity = '北京',
    this.weatherLat = 39.9042,
    this.weatherLon = 116.4074,
    this.weatherProvider = 'uapi',
    this.weatherAutoLocate = true,
    this.weatherFontScale = 1.8,
    this.weatherRefreshHours = 3,
    this.weatherMotionEnabled = true,
    this.weatherVideoTone = 'color',
    this.alertMotionEnabled = true,
    this.alertEnabled = true,
    this.alertPollMinutes = 20,
    this.languageCode = 'zh',
    this.ntpOffsetMs = 0,
    this.ntpAutoSync = true,
    this.ntpLastSyncMs = 0,
    this.customTimeEnabled = false,
    this.customTimeOffsetMs = 0,
    this.tickSoundEnabled = false,
    this.tickSoundVolume = 0.35,
    this.tickSoundStyle = 0,
    this.announceEnabled = false,
    this.announceWeather = false,
    this.announceDate = false,
    this.announceStartHour = 8,
    this.announceEndHour = 22,
    this.announceIntervalMinutes = 60,
    this.voiceFollowSystem = true,
    this.voiceOnlineFallback = true,
    this.announceTimes = const [],
    this.burnInIntervalMinutes = 2,
    this.burnInShiftPixels = 6.0,
    this.worldClockPrimaryId = 'Asia/Shanghai',
    this.worldClockSecondaryId = 'America/New_York',
    this.worldClockShowDayNight = true,
    this.worldClockCustomZones = const [],
  });

  /// 返回自定义播报时段的总分钟数（支持跨午夜，如 22:00 ~ 06:00）。
  int get announceWindowMinutes {
    final start = announceStartHour.clamp(0, 23);
    final end = announceEndHour.clamp(0, 23);
    if (start == end) return 24 * 60;
    final diff = end > start ? (end - start) : (24 - start + end);
    return diff * 60;
  }

  /// 当前播报间隔是否与时段合法兼容。
  bool get isAnnounceIntervalValid =>
      announceIntervalMinutes >= 5 &&
      announceIntervalMinutes <= announceWindowMinutes;

  ClockSettings copyWith({
    int? themeMode,
    bool? is24Hour,
    bool? showSeconds,
    bool? showGregorianDate,
    bool? showSolarTermAndFestival,
    bool? showBattery,
    int? batteryAlign,
    bool? portraitSplitSeconds,
    bool? powerSavingMode,
    bool? allowAutoRotate,
    int? fontStyle,
    double? fontScale,
    bool? useCustomBrightness,
    double? brightness,
    bool? burnInProtection,
    int? textColorValue,
    bool? rainbowMode,
    int? rainbowSpeed,
    bool? rainbowShadow,
    bool? toolRainbowMode,
    int? toolAccentColorValue,
    bool? hourlyVibrate,
    bool? hourlyVoice,
    bool? hourlyChime,
    int? voiceStartHour,
    int? voiceEndHour,
    bool? nightModeEnabled,
    int? nightStartHour,
    int? nightEndHour,
    double? nightBrightness,
    bool? alarm1Enabled,
    int? alarm1Hour,
    int? alarm1Minute,
    bool? alarm2Enabled,
    int? alarm2Hour,
    int? alarm2Minute,
    bool? showYearProgress,
    bool? starfieldEnabled,
    int? starfieldStyle,
    bool? wallpaperEnabled,
    bool? weatherWallpaperEnabled,
    List<String>? wallpaperPaths,
    List<String>? wallpaperLandscapePaths,
    List<String>? wallpaperPortraitPaths,
    int? wallpaperIndex,
    double? wallpaperDim,
    double? wallpaperBlur,
    int? wallpaperCardStyle,
    int? wallpaperRotateMinutes,
    int? wallpaperRotateUnit,
    int? wallpaperTransition,
    bool? nightPureBlackWallpaper,
    bool? redNightVision,
    bool? showCountdown,
    String? countdownTitle,
    String? countdownDateIso,
    bool? showQuickControls,
    bool? weatherEnabled,
    String? weatherCity,
    double? weatherLat,
    double? weatherLon,
    String? weatherProvider,
    bool? weatherAutoLocate,
    double? weatherFontScale,
    int? weatherRefreshHours,
    bool? weatherMotionEnabled,
    String? weatherVideoTone,
    bool? alertMotionEnabled,
    bool? alertEnabled,
    int? alertPollMinutes,
    String? languageCode,
    int? ntpOffsetMs,
    bool? ntpAutoSync,
    int? ntpLastSyncMs,
    bool? customTimeEnabled,
    int? customTimeOffsetMs,
    bool? tickSoundEnabled,
    double? tickSoundVolume,
    int? tickSoundStyle,
    bool? announceEnabled,
    bool? announceWeather,
    bool? announceDate,
    int? announceStartHour,
    int? announceEndHour,
    int? announceIntervalMinutes,
    bool? voiceFollowSystem,
    bool? voiceOnlineFallback,
    List<String>? announceTimes,
    int? burnInIntervalMinutes,
    double? burnInShiftPixels,
    String? worldClockPrimaryId,
    String? worldClockSecondaryId,
    bool? worldClockShowDayNight,
    List<String>? worldClockCustomZones,
  }) {
    return ClockSettings(
      themeMode: themeMode ?? this.themeMode,
      is24Hour: is24Hour ?? this.is24Hour,
      showSeconds: showSeconds ?? this.showSeconds,
      showGregorianDate: showGregorianDate ?? this.showGregorianDate,
      showSolarTermAndFestival:
          showSolarTermAndFestival ?? this.showSolarTermAndFestival,
      showBattery: showBattery ?? this.showBattery,
      batteryAlign: batteryAlign ?? this.batteryAlign,
      portraitSplitSeconds: portraitSplitSeconds ?? this.portraitSplitSeconds,
      powerSavingMode: powerSavingMode ?? this.powerSavingMode,
      allowAutoRotate: allowAutoRotate ?? this.allowAutoRotate,
      fontStyle: fontStyle ?? this.fontStyle,
      fontScale: fontScale ?? this.fontScale,
      useCustomBrightness: useCustomBrightness ?? this.useCustomBrightness,
      brightness: brightness ?? this.brightness,
      burnInProtection: burnInProtection ?? this.burnInProtection,
      textColorValue: textColorValue ?? this.textColorValue,
      rainbowMode: rainbowMode ?? this.rainbowMode,
      rainbowSpeed: rainbowSpeed ?? this.rainbowSpeed,
      rainbowShadow: rainbowShadow ?? this.rainbowShadow,
      toolRainbowMode: toolRainbowMode ?? this.toolRainbowMode,
      toolAccentColorValue: toolAccentColorValue ?? this.toolAccentColorValue,
      hourlyVibrate: hourlyVibrate ?? this.hourlyVibrate,
      hourlyVoice: hourlyVoice ?? this.hourlyVoice,
      hourlyChime: hourlyChime ?? this.hourlyChime,
      voiceStartHour: voiceStartHour ?? this.voiceStartHour,
      voiceEndHour: voiceEndHour ?? this.voiceEndHour,
      nightModeEnabled: nightModeEnabled ?? this.nightModeEnabled,
      nightStartHour: nightStartHour ?? this.nightStartHour,
      nightEndHour: nightEndHour ?? this.nightEndHour,
      nightBrightness: nightBrightness ?? this.nightBrightness,
      alarm1Enabled: alarm1Enabled ?? this.alarm1Enabled,
      alarm1Hour: alarm1Hour ?? this.alarm1Hour,
      alarm1Minute: alarm1Minute ?? this.alarm1Minute,
      alarm2Enabled: alarm2Enabled ?? this.alarm2Enabled,
      alarm2Hour: alarm2Hour ?? this.alarm2Hour,
      alarm2Minute: alarm2Minute ?? this.alarm2Minute,
      showYearProgress: showYearProgress ?? this.showYearProgress,
      starfieldEnabled: starfieldEnabled ?? this.starfieldEnabled,
      starfieldStyle: starfieldStyle ?? this.starfieldStyle,
      wallpaperEnabled: wallpaperEnabled ?? this.wallpaperEnabled,
      weatherWallpaperEnabled:
          weatherWallpaperEnabled ?? this.weatherWallpaperEnabled,
      wallpaperPaths: wallpaperPaths ?? this.wallpaperPaths,
      wallpaperLandscapePaths:
          wallpaperLandscapePaths ?? this.wallpaperLandscapePaths,
      wallpaperPortraitPaths:
          wallpaperPortraitPaths ?? this.wallpaperPortraitPaths,
      wallpaperIndex: wallpaperIndex ?? this.wallpaperIndex,
      wallpaperDim: wallpaperDim ?? this.wallpaperDim,
      wallpaperBlur: wallpaperBlur ?? this.wallpaperBlur,
      wallpaperCardStyle: wallpaperCardStyle ?? this.wallpaperCardStyle,
      wallpaperRotateMinutes:
          wallpaperRotateMinutes ?? this.wallpaperRotateMinutes,
      wallpaperRotateUnit: wallpaperRotateUnit ?? this.wallpaperRotateUnit,
      wallpaperTransition: wallpaperTransition ?? this.wallpaperTransition,
      nightPureBlackWallpaper:
          nightPureBlackWallpaper ?? this.nightPureBlackWallpaper,
      redNightVision: redNightVision ?? this.redNightVision,
      showCountdown: showCountdown ?? this.showCountdown,
      countdownTitle: countdownTitle ?? this.countdownTitle,
      countdownDateIso: countdownDateIso ?? this.countdownDateIso,
      showQuickControls: showQuickControls ?? this.showQuickControls,
      weatherEnabled: weatherEnabled ?? this.weatherEnabled,
      weatherCity: weatherCity ?? this.weatherCity,
      weatherLat: weatherLat ?? this.weatherLat,
      weatherLon: weatherLon ?? this.weatherLon,
      weatherProvider: weatherProvider ?? this.weatherProvider,
      weatherAutoLocate: weatherAutoLocate ?? this.weatherAutoLocate,
      weatherFontScale: weatherFontScale ?? this.weatherFontScale,
      weatherRefreshHours: weatherRefreshHours ?? this.weatherRefreshHours,
      weatherMotionEnabled: weatherMotionEnabled ?? this.weatherMotionEnabled,
      weatherVideoTone: weatherVideoTone ?? this.weatherVideoTone,
      alertMotionEnabled: alertMotionEnabled ?? this.alertMotionEnabled,
      alertEnabled: alertEnabled ?? this.alertEnabled,
      alertPollMinutes: alertPollMinutes ?? this.alertPollMinutes,
      languageCode: languageCode ?? this.languageCode,
      ntpOffsetMs: ntpOffsetMs ?? this.ntpOffsetMs,
      ntpAutoSync: ntpAutoSync ?? this.ntpAutoSync,
      ntpLastSyncMs: ntpLastSyncMs ?? this.ntpLastSyncMs,
      customTimeEnabled: customTimeEnabled ?? this.customTimeEnabled,
      customTimeOffsetMs: customTimeOffsetMs ?? this.customTimeOffsetMs,
      tickSoundEnabled: tickSoundEnabled ?? this.tickSoundEnabled,
      tickSoundVolume: tickSoundVolume ?? this.tickSoundVolume,
      tickSoundStyle: tickSoundStyle ?? this.tickSoundStyle,
      announceEnabled: announceEnabled ?? this.announceEnabled,
      announceWeather: announceWeather ?? this.announceWeather,
      announceDate: announceDate ?? this.announceDate,
      announceStartHour: announceStartHour ?? this.announceStartHour,
      announceEndHour: announceEndHour ?? this.announceEndHour,
      announceIntervalMinutes:
          announceIntervalMinutes ?? this.announceIntervalMinutes,
      voiceFollowSystem: voiceFollowSystem ?? this.voiceFollowSystem,
      voiceOnlineFallback: voiceOnlineFallback ?? this.voiceOnlineFallback,
      announceTimes: announceTimes ?? this.announceTimes,
      burnInIntervalMinutes:
          burnInIntervalMinutes ?? this.burnInIntervalMinutes,
      burnInShiftPixels: burnInShiftPixels ?? this.burnInShiftPixels,
      worldClockPrimaryId: worldClockPrimaryId ?? this.worldClockPrimaryId,
      worldClockSecondaryId:
          worldClockSecondaryId ?? this.worldClockSecondaryId,
      worldClockShowDayNight:
          worldClockShowDayNight ?? this.worldClockShowDayNight,
      worldClockCustomZones:
          worldClockCustomZones ?? this.worldClockCustomZones,
    );
  }
}
