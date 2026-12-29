import 'dart:math';

import 'micro_weather_icon.dart';

/// 天气视频素材池的**元数据**：13 类天气各 2–3 段不同场景的实拍片段 ID。
///
/// v2.2 起视频不再打包进 APK，而是按天气从 CDN 下载并缓存（见
/// `weather_media_repository.dart`）；这里只保留片段 ID 与轮播顺序逻辑，
/// 实际文件位置由 `manifest.json` 与本地缓存目录决定。
class WeatherVideoPool {
  const WeatherVideoPool._();

  /// 天气类型 → 片段 ID（与 CDN manifest 中的 `id` 一致）。
  static const Map<MicroWeatherKind, List<String>> pools =
      <MicroWeatherKind, List<String>>{
    MicroWeatherKind.sunny: <String>['sun_1', 'sun_2', 'sun_3', 'sun_4', 'sun_5'],
    MicroWeatherKind.partlyCloudy: <String>[
      'partly_cloudy_1',
      'partly_cloudy_2',
      'partly_cloudy_3',
    ],
    MicroWeatherKind.overcast: <String>['overcast_1', 'overcast_2'],
    MicroWeatherKind.lightRain: <String>[
      'light_rain_1',
      'light_rain_2',
      'light_rain_3',
    ],
    MicroWeatherKind.moderateRain: <String>[
      'moderate_rain_1',
      'moderate_rain_2',
      'moderate_rain_3',
    ],
    MicroWeatherKind.heavyRain: <String>['heavy_rain_1', 'heavy_rain_2'],
    MicroWeatherKind.thunderstorm: <String>[
      'thunderstorm_1',
      'thunderstorm_2',
      'thunderstorm_3',
    ],
    MicroWeatherKind.snow: <String>['snow_1', 'snow_2', 'snow_3'],
    MicroWeatherKind.fog: <String>['fog_1', 'fog_2', 'fog_3'],
    MicroWeatherKind.haze: <String>['haze_1', 'haze_2'],
    MicroWeatherKind.wind: <String>['wind_1', 'wind_2', 'wind_3'],
    MicroWeatherKind.clearNight: <String>[
      'clear_night_1',
      'clear_night_2',
      'clear_night_3',
    ],
    MicroWeatherKind.partlyCloudyNight: <String>[
      'partly_cloudy_night_1',
      'partly_cloudy_night_2',
      'partly_cloudy_night_3',
      'partly_cloudy_night_4',
      'partly_cloudy_night_5',
    ],
  };

  /// 未知天气类型时的兜底 ID 池。
  static const List<String> fallback = <String>[
    'partly_cloudy_2',
    'partly_cloudy_3',
  ];

  static List<String> idsFor(MicroWeatherKind? kind) =>
      pools[kind] ?? fallback;

  static int get totalClips =>
      pools.values.fold<int>(0, (int sum, List<String> v) => sum + v.length);

  static Set<String> get allIds => <String>{
        for (final List<String> v in pools.values) ...v,
      };

  /// 枚举名转 manifest 中的天气键。多数为 snake_case 枚举名；
  /// 晴的素材文件沿用历史前缀 `sun`（而非 `sunny`），在此显式对齐。
  static String weatherKey(MicroWeatherKind kind) {
    if (kind == MicroWeatherKind.sunny) return 'sun';
    final String name = kind.name;
    final StringBuffer buf = StringBuffer();
    for (int i = 0; i < name.length; i++) {
      final String ch = name[i];
      if (i > 0 && ch.toUpperCase() == ch) buf.write('_');
      buf.write(ch.toLowerCase());
    }
    return buf.toString();
  }
}

/// 素材池播放顺序控制器（纯 Dart，便于单元测试）。
///
/// 规则：进入某类天气时随机打乱成一轮；依次取片，一轮取完再重排；
/// 重排后首个元素若与上一段相同则交换，避免连续重复；天气切换立即换池。
///
/// v2.2 起调用方传入的是“当前已下载可播”的 ID 集合；未下载完成的片段
/// 不参与本轮抽取，因此弱网下可能只有 1 段可循环播放。
class WeatherClipSequencer {
  WeatherClipSequencer({
    Random? random,
    List<String> Function(MicroWeatherKind) poolOf = WeatherVideoPool.idsFor,
  })  : _random = random ?? Random(),
        _poolOf = poolOf;

  final Random _random;
  final List<String> Function(MicroWeatherKind) _poolOf;
  final Map<MicroWeatherKind, List<String>> _remaining =
      <MicroWeatherKind, List<String>>{};
  String? _last;

  String? get current => _last;

  /// 进入某类天气：丢弃旧池进度，随机取第一段。
  String enter(MicroWeatherKind kind) {
    _remaining.remove(kind);
    _last = null;
    return _draw(kind);
  }

  /// 继续取下一段（一轮播完后自动重排）。
  String advance(MicroWeatherKind kind) => _draw(kind);

  /// 测试用：某类天气本轮还剩几段未播。
  int remainingInRound(MicroWeatherKind kind) =>
      _remaining[kind]?.length ?? 0;

  String _draw(MicroWeatherKind kind) {
    // 每轮都从调用方取“当前可用”集合：下载完成的新片段会在下一轮加入，
    // 已损坏/被淘汰的片段不会继续留在队列里。
    final List<String> source = _poolOf(kind);
    if (source.isEmpty) {
      _remaining.remove(kind);
      throw StateError('天气 $kind 暂无可播放的已缓存片段');
    }
    List<String>? bag = _remaining[kind];
    if (bag == null ||
        bag.isEmpty ||
        bag.length > source.length ||
        !bag.every(source.contains)) {
      bag = List<String>.of(source)..shuffle(_random);
      if (bag.length > 1 && bag.first == _last) {
        final String first = bag.first;
        bag[0] = bag[1];
        bag[1] = first;
      }
      _remaining[kind] = bag;
    }
    final String next = bag.removeAt(0);
    _last = next;
    return next;
  }
}
