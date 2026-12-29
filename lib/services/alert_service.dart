import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'app_log.dart';

/// 中国气象局四色气象预警等级，index 越大越严重。
///
/// CMA 接口 `type` 字段末位与级别一一对应（已在 975 条真实数据上核对）：
/// 1 红色 / 2 橙色 / 3 黄色 / 4 蓝色。
enum AlertLevel {
  white,
  blue,
  yellow,
  orange,
  red;

  /// 橙、红属于严重级别：收起后保留角标并按周期回闪。
  bool get isSevere => index >= AlertLevel.orange.index;

  static AlertLevel? fromTypeCode(String? type) {
    final t = (type ?? '').trim();
    if (t.length < 2) return null;
    switch (t[t.length - 1]) {
      case '1':
        return AlertLevel.red;
      case '2':
        return AlertLevel.orange;
      case '3':
        return AlertLevel.yellow;
      case '4':
        return AlertLevel.blue;
      case '5':
        return AlertLevel.white;
    }
    return null;
  }

  /// 从标题解析级别，作为 `type` 缺失时的兜底。
  /// 标题形如「高州市气象台发布寒冷黄色预警[III级/较重]」。
  static AlertLevel? fromHeadline(String headline) {
    if (headline.contains('红色')) return AlertLevel.red;
    if (headline.contains('橙色')) return AlertLevel.orange;
    if (headline.contains('黄色')) return AlertLevel.yellow;
    if (headline.contains('蓝色')) return AlertLevel.blue;
    if (headline.contains('白色')) return AlertLevel.white;
    // 罗马数字兜底：长的先判，避免「II级」被「I级」或「IV级」被「V级」抢先命中。
    if (headline.contains('Ⅳ') || headline.contains('IV级')) {
      return AlertLevel.blue;
    }
    if (headline.contains('Ⅴ') || headline.contains('V级')) {
      return AlertLevel.white;
    }
    if (headline.contains('Ⅲ') || headline.contains('III级')) {
      return AlertLevel.yellow;
    }
    if (headline.contains('Ⅱ') || headline.contains('II级')) {
      return AlertLevel.orange;
    }
    if (headline.contains('Ⅰ') || headline.contains('I级')) {
      return AlertLevel.red;
    }
    return null;
  }
}

/// 一条正在生效的气象预警。
class WeatherAlert {
  final String id;
  final String headline;
  final String description;
  final AlertLevel level;
  final double? lat;
  final double? lon;
  final String effectiveText;

  /// 与设备坐标的直线距离（公里）；无坐标的预警给一个很大的兜底值。
  final double distanceKm;

  const WeatherAlert({
    required this.id,
    required this.headline,
    required this.description,
    required this.level,
    this.lat,
    this.lon,
    this.effectiveText = '',
    this.distanceKm = 9999,
  });

  bool get hasLocation => lat != null && lon != null;
}

enum AlertFetchStatus {
  /// 拉取成功且匹配到预警。
  updated,

  /// 拉取成功但没有本地可用的预警。
  empty,

  /// 设备不在中国大陆范围，暂不提供预警源。
  outsideChina,

  /// 网络或解析失败。
  networkFailed,
}

class AlertFetchResult {
  final List<WeatherAlert> alerts;
  final AlertFetchStatus status;

  const AlertFetchResult({required this.alerts, required this.status});
}

/// 省份粗略包围盒。仅用于把设备坐标折算成需要拉取的省份列表，
/// 真实筛选靠预警点坐标算距离，因此包围盒允许重叠。
typedef _ProvinceBox = ({
  String code,
  String name,
  double latMin,
  double latMax,
  double lonMin,
  double lonMax,
});

const List<_ProvinceBox> _provinceBoxes = <_ProvinceBox>[
  (code: '11', name: '北京', latMin: 39.44, latMax: 41.06, lonMin: 115.42, lonMax: 117.51),
  (code: '12', name: '天津', latMin: 38.55, latMax: 40.25, lonMin: 116.70, lonMax: 118.06),
  (code: '31', name: '上海', latMin: 30.68, latMax: 31.88, lonMin: 120.85, lonMax: 122.12),
  (code: '81', name: '香港', latMin: 22.15, latMax: 22.56, lonMin: 113.83, lonMax: 114.44),
  (code: '82', name: '澳门', latMin: 22.10, latMax: 22.22, lonMin: 113.52, lonMax: 113.60),
  (code: '71', name: '台湾', latMin: 21.85, latMax: 25.35, lonMin: 119.30, lonMax: 124.60),
  (code: '13', name: '河北', latMin: 36.05, latMax: 42.62, lonMin: 113.45, lonMax: 119.85),
  (code: '14', name: '山西', latMin: 34.58, latMax: 40.75, lonMin: 110.23, lonMax: 114.57),
  (code: '15', name: '内蒙古', latMin: 37.40, latMax: 53.33, lonMin: 97.17, lonMax: 126.07),
  (code: '21', name: '辽宁', latMin: 38.72, latMax: 43.49, lonMin: 118.83, lonMax: 125.78),
  (code: '22', name: '吉林', latMin: 40.87, latMax: 46.30, lonMin: 121.63, lonMax: 131.31),
  (code: '23', name: '黑龙江', latMin: 43.42, latMax: 53.56, lonMin: 121.17, lonMax: 135.09),
  (code: '32', name: '江苏', latMin: 30.75, latMax: 35.13, lonMin: 116.36, lonMax: 121.96),
  (code: '33', name: '浙江', latMin: 27.03, latMax: 31.18, lonMin: 118.02, lonMax: 123.15),
  (code: '34', name: '安徽', latMin: 29.39, latMax: 34.65, lonMin: 114.87, lonMax: 119.65),
  (code: '35', name: '福建', latMin: 23.53, latMax: 28.32, lonMin: 115.84, lonMax: 120.72),
  (code: '36', name: '江西', latMin: 24.49, latMax: 30.08, lonMin: 113.57, lonMax: 118.48),
  (code: '37', name: '山东', latMin: 34.38, latMax: 38.40, lonMin: 114.81, lonMax: 122.71),
  (code: '41', name: '河南', latMin: 31.38, latMax: 36.37, lonMin: 110.36, lonMax: 116.65),
  (code: '42', name: '湖北', latMin: 29.03, latMax: 33.27, lonMin: 108.36, lonMax: 116.13),
  (code: '43', name: '湖南', latMin: 24.64, latMax: 30.13, lonMin: 108.79, lonMax: 114.26),
  (code: '44', name: '广东', latMin: 20.22, latMax: 25.52, lonMin: 109.66, lonMax: 117.32),
  (code: '45', name: '广西', latMin: 20.90, latMax: 26.39, lonMin: 104.44, lonMax: 112.06),
  (code: '46', name: '海南', latMin: 18.15, latMax: 20.15, lonMin: 108.60, lonMax: 111.05),
  (code: '50', name: '重庆', latMin: 28.16, latMax: 32.20, lonMin: 105.28, lonMax: 110.19),
  (code: '51', name: '四川', latMin: 26.05, latMax: 34.31, lonMin: 97.35, lonMax: 108.55),
  (code: '52', name: '贵州', latMin: 24.62, latMax: 29.22, lonMin: 103.60, lonMax: 109.55),
  (code: '53', name: '云南', latMin: 21.14, latMax: 29.25, lonMin: 97.53, lonMax: 106.20),
  (code: '54', name: '西藏', latMin: 26.85, latMax: 36.53, lonMin: 78.39, lonMax: 99.12),
  (code: '61', name: '陕西', latMin: 31.71, latMax: 39.59, lonMin: 105.49, lonMax: 111.25),
  (code: '62', name: '甘肃', latMin: 32.11, latMax: 42.80, lonMin: 92.13, lonMax: 108.71),
  (code: '63', name: '青海', latMin: 31.60, latMax: 39.22, lonMin: 89.35, lonMax: 103.07),
  (code: '64', name: '宁夏', latMin: 35.24, latMax: 39.39, lonMin: 104.28, lonMax: 107.65),
  (code: '65', name: '新疆', latMin: 34.33, latMax: 49.18, lonMin: 73.50, lonMax: 96.38),
];

/// 中国气象局官网公开预警接口（免密钥、无需注册）。
///
/// 实测：`GET https://weather.cma.cn/api/map/alarm?adcode=44` 返回
/// `{msg, code, data:[{id, headline, effective, description, longitude, latitude, type, title}]}`，
/// 无预警时 `data` 为空数组；全国列表约 600KB，故按省拉取后再按距离筛选。
/// 测试可注入的 HTTP 读取器：传入完整 URI，返回响应体；失败返回 null。
typedef AlarmHttpLoader = Future<String?> Function(Uri uri);

class AlertService {
  static const String userAgent =
      'oled_landscape_clock/1.13.0 (personal Flutter clock app)';

  /// 一次最多拉几个候选省份（实测设备坐标最多命中 4 个包围盒）。
  static const int maxProvinces = 4;

  /// 每次最多同时展示几条预警图标（同一城市多种预警并行显示）。
  static const int maxAlerts = 8;

  /// 当预警标题无法解析出城市名时，严格本城兜底的直线距离上限（公里）。
  static const double sameCityFallbackDistanceKm = 35;

  /// 标准化城市名：去除常见行政区划后缀，便于匹配预警标题中的城市名。
  static String normalizeCityName(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    for (final suffix in const [
      '特别行政区',
      '自治区',
      '自治州',
      '市',
      '区',
      '县',
      '省',
    ]) {
      if (s.endsWith(suffix) && s.length > suffix.length + 1) {
        s = s.substring(0, s.length - suffix.length);
        break;
      }
    }
    return s.trim();
  }

  /// 判断预警是否归属当前目标城市。
  static bool matchesCity(WeatherAlert alert, String targetCity) {
    final norm = normalizeCityName(targetCity);
    if (norm.isEmpty) return true;
    final head = alert.headline;
    if (head.contains(norm)) return true;
    final desc = alert.description;
    if (desc.contains(norm)) return true;
    return false;
  }

  /// 距离上限（公里）：普通预警只在附近才展示，避免把同省远处的预警
  /// 推到用户面前；橙/红严重预警适当放宽，但仍排除跨区域噪声。
  static const double maxDistanceKm = 200;

  /// 严重预警（橙/红）的距离上限（公里）。
  static const double maxSevereDistanceKm = 300;

  /// 无法解析坐标时的兜底距离值，视作“距离未知”。
  static const double unknownDistanceKm = 9999;

  final Duration timeout;

  /// 测试注入；生产环境为 null，使用 [HttpClient]。
  final AlarmHttpLoader? httpLoader;

  const AlertService({
    this.timeout = const Duration(seconds: 12),
    this.httpLoader,
  });

  /// 设备坐标落在哪些省的包围盒里。
  static List<String> provinceCodesFor(double lat, double lon) {
    final codes = <String>[];
    for (final box in _provinceBoxes) {
      if (lon >= box.lonMin &&
          lon <= box.lonMax &&
          lat >= box.latMin &&
          lat <= box.latMax) {
        codes.add(box.code);
        if (codes.length >= maxProvinces) break;
      }
    }
    return codes;
  }

  /// Haversine 球面距离（公里）。
  static double distanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return 2 * earthRadiusKm * math.asin(math.min(1.0, math.sqrt(a)));
  }

  static double _toRadians(double deg) => deg * math.pi / 180.0;

  /// 拉取并匹配本地预警。
  ///
  /// 规则：先按距离上限过滤（普通 [maxDistanceKm]、严重
  /// [maxSevereDistanceKm]），再取最近的若干条，橙/红严重预警始终保留，
  /// 避免被几条更近的普通预警挤掉。附近没有预警时返回空列表。
  Future<AlertFetchResult> fetch({
    required double lat,
    required double lon,
    String? city,
    String? adcode,
  }) async {
    // 能解析到地级市 adcode 时直接查市级接口：服务端只返回该城市（含下辖区县）
    // 的预警，避免珠三角等城市密集区域按距离把邻市预警推到用户面前。
    if (adcode != null && adcode.trim().isNotEmpty) {
      return _fetchByAdcode(adcode.trim(), lat, lon);
    }

    final codes = provinceCodesFor(lat, lon);
    if (codes.isEmpty) {
      return const AlertFetchResult(
        alerts: <WeatherAlert>[],
        status: AlertFetchStatus.outsideChina,
      );
    }

    final client = HttpClient()..connectionTimeout = timeout;
    final merged = <String, WeatherAlert>{};
    var anySuccess = false;
    try {
      for (final code in codes) {
        final items = await _fetchProvince(client, code);
        if (items == null) continue;
        anySuccess = true;
        for (final raw in items) {
          final alert = _parse(raw, lat, lon);
          if (alert == null) continue;
          // 同一预警可能同时出现在相邻省份列表里，按 id 去重。
          final kept = merged[alert.id];
          if (kept == null || alert.distanceKm < kept.distanceKm) {
            merged[alert.id] = alert;
          }
        }
      }
    } finally {
      client.close(force: true);
    }

    if (!anySuccess) {
      return const AlertFetchResult(
        alerts: <WeatherAlert>[],
        status: AlertFetchStatus.networkFailed,
      );
    }
    if (merged.isEmpty) {
      return const AlertFetchResult(
        alerts: <WeatherAlert>[],
        status: AlertFetchStatus.empty,
      );
    }
    return AlertFetchResult(
      alerts: pickAlerts(merged.values, targetCity: city),
      status: AlertFetchStatus.updated,
    );
  }

  /// 城市精确筛选 + 就近选取，最后按「等级高→距离近」排序。
  ///
  /// - 传入 [targetCity] 时：仅保留标题或正文归属该城市的预警；若某条预警
  ///   本身不含「某市/某县/某区气象台」前缀，则使用 [sameCityFallbackDistanceKm]
  ///   近距离兜底，杜绝外地预警混入。
  /// - 未传入 [targetCity] 时：保持距离上限过滤（兼容既有单测与无城名场景）。
  static List<WeatherAlert> pickAlerts(
    Iterable<WeatherAlert> all, {
    String? targetCity,
    int maxAlerts = AlertService.maxAlerts,
  }) {
    final normCity = normalizeCityName(targetCity ?? '');
    final Iterable<WeatherAlert> candidates;
    if (normCity.isNotEmpty) {
      final otherCityPattern = RegExp(r'[\u4e00-\u9fa5]{2,8}市气象台');
      candidates = all.where((a) {
        if (matchesCity(a, normCity)) return true;
        // 标题明确写了其他市气象台（如邻市）时直接排除。
        if (otherCityPattern.hasMatch(a.headline)) return false;
        // 省气象台、下辖区/县气象台或无前缀预警，在近距离内予以保留。
        return a.distanceKm <= sameCityFallbackDistanceKm;
      });
    } else {
      candidates = all.where(
        (a) =>
            a.distanceKm <=
            (a.level.isSevere ? maxSevereDistanceKm : maxDistanceKm),
      );
    }

    final near = candidates.toList()
      ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    final picked = <String, WeatherAlert>{};
    if (normCity.isNotEmpty) {
      for (final alert in near) {
        picked[alert.id] = alert;
      }
    } else {
      for (final alert in near.take(3)) {
        picked[alert.id] = alert;
      }
      for (final alert in near) {
        if (alert.level.isSevere) picked[alert.id] = alert;
      }
    }
    final list = picked.values.toList()
      ..sort((a, b) {
        final byLevel = b.level.index.compareTo(a.level.index);
        if (byLevel != 0) return byLevel;
        return a.distanceKm.compareTo(b.distanceKm);
      });
    return List<WeatherAlert>.unmodifiable(list.take(maxAlerts).toList());
  }

  /// 城市级预警：`adcode` 为地级市编码（如深圳 440300），服务端只返回该城
  /// 市及其下辖区县的预警，因此不再做跨城市距离过滤，仅按等级/距离排序。
  Future<AlertFetchResult> _fetchByAdcode(
    String adcode,
    double lat,
    double lon,
  ) async {
    final uri = Uri.https(
      'weather.cma.cn',
      '/api/map/alarm',
      <String, String>{'adcode': adcode},
    );
    final items = await _fetchAlarmList(uri);
    if (items == null) {
      return const AlertFetchResult(
        alerts: <WeatherAlert>[],
        status: AlertFetchStatus.networkFailed,
      );
    }

    final merged = <String, WeatherAlert>{};
    for (final raw in items) {
      final alert = _parse(raw, lat, lon);
      if (alert == null) continue;
      final kept = merged[alert.id];
      if (kept == null || alert.distanceKm < kept.distanceKm) {
        merged[alert.id] = alert;
      }
    }
    if (merged.isEmpty) {
      return const AlertFetchResult(
        alerts: <WeatherAlert>[],
        status: AlertFetchStatus.empty,
      );
    }

    final list = merged.values.toList()
      ..sort((a, b) {
        final byLevel = b.level.index.compareTo(a.level.index);
        if (byLevel != 0) return byLevel;
        return a.distanceKm.compareTo(b.distanceKm);
      });
    return AlertFetchResult(
      alerts: List<WeatherAlert>.unmodifiable(
        list.take(maxAlerts).toList(),
      ),
      status: AlertFetchStatus.updated,
    );
  }

  Future<List<Map<String, dynamic>>?> _fetchProvince(
    HttpClient client,
    String adcode,
  ) {
    final uri = Uri.https(
      'weather.cma.cn',
      '/api/map/alarm',
      <String, String>{'adcode': adcode},
    );
    return _fetchAlarmList(uri, client: client);
  }

  /// 统一的预警列表请求与解码；测试可通过 [httpLoader] 注入假响应。
  Future<List<Map<String, dynamic>>?> _fetchAlarmList(
    Uri uri, {
    HttpClient? client,
  }) async {
    if (httpLoader != null) {
      try {
        final body = await httpLoader!(uri);
        if (body == null || body.isEmpty) return null;
        return _decodeAlarmList(body);
      } catch (e) {
        // 预警拿不到不等于没预警，但必须留痕，否则用户只看到图标不出现。
        AppLog.instance.warn('alert', '预警拉取失败（外部加载器）', e);
        return null;
      }
    }

    final ownClient = client ?? HttpClient()
      ..connectionTimeout = timeout;
    final closeAfter = client == null;
    try {
      final request = await ownClient.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) return null;
      final body =
          await response.transform(utf8.decoder).join().timeout(timeout);
      return _decodeAlarmList(body);
    } catch (e) {
      AppLog.instance.warn('alert', '预警拉取失败', e);
      return null;
    } finally {
      if (closeAfter) ownClient.close(force: true);
    }
  }

  static List<Map<String, dynamic>>? _decodeAlarmList(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) return null;
    if ((decoded['code'] as num?)?.toInt() != 0) return null;
    final data = decoded['data'];
    if (data is! List) return null;
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  static WeatherAlert? _parse(
    Map<String, dynamic> raw,
    double lat,
    double lon,
  ) {
    final id = (raw['id'] ?? '').toString();
    final headline = (raw['headline'] ?? raw['title'] ?? '').toString().trim();
    if (id.isEmpty || headline.isEmpty) return null;
    final level = AlertLevel.fromTypeCode(raw['type']?.toString()) ??
        AlertLevel.fromHeadline(headline);
    if (level == null) return null;

    final alertLat = _toDouble(raw['latitude']);
    final alertLon = _toDouble(raw['longitude']);
    final distance = (alertLat != null && alertLon != null)
        ? distanceKm(lat, lon, alertLat, alertLon)
        : unknownDistanceKm;

    return WeatherAlert(
      id: id,
      headline: headline,
      description: (raw['description'] ?? '').toString().trim(),
      level: level,
      lat: alertLat,
      lon: alertLon,
      effectiveText: (raw['effective'] ?? '').toString().trim(),
      distanceKm: distance,
    );
  }

  static double? _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }
}

/// 横幅表现配置，对应设置页里的 5 个选项。
class AlertDisplayConfig {
  final bool enabled;

  /// 蓝/黄预警停留秒数。
  final int normalDurationSec;

  /// 橙/红收起后的统一回闪间隔（分钟）。
  final int repeatIntervalMin;

  /// 蓝/黄收起后多久再提醒（分钟）。
  final int silentMinutes;

  /// 屏幕长时间无人操作时，是否只让普通预警静默。
  final bool onlyWhenActive;

  const AlertDisplayConfig({
    this.enabled = false,
    this.normalDurationSec = 45,
    this.repeatIntervalMin = 10,
    this.silentMinutes = 30,
    this.onlyWhenActive = true,
  });

  /// 橙/红首轮与每轮回闪的展示时长（固定值，不进设置页）。
  static const Duration severeShowDuration = Duration(seconds: 20);

  /// 展开全文后自动收起的停留时长。
  static const Duration expandedDuration = Duration(seconds: 30);
}

/// 预警横幅的显示 / 静默 / 回闪状态机（纯逻辑，时间外部注入，便于单测）。
///
/// 规则（已与用户定稿）：
/// - 蓝/黄：播 [AlertDisplayConfig.normalDurationSec] 秒后滑出，静默
///   [AlertDisplayConfig.silentMinutes] 分钟再提醒一次，不留角标。
/// - 橙：播 20 秒后滑出，留角标，每 [AlertDisplayConfig.repeatIntervalMin]
///   分钟回闪一轮。
/// - 红：播 20 秒后滑出，留角标，按统一间隔的一半回闪（更勤）。
/// - 点 ✕：本轮不再回闪，角标保留；点横幅：展开全文，再点收起。
/// - 预警解除（列表为空）：横幅与角标一起消失。
class AlertPresenter {
  AlertPresenter([this.config = const AlertDisplayConfig()]);

  AlertDisplayConfig config;

  List<WeatherAlert> _alerts = const <WeatherAlert>[];
  bool _visible = false;
  bool _expanded = false;
  bool _badge = false;
  DateTime? _hideAt;
  DateTime? _nextShowAt;
  final Set<String> _seenIds = <String>{};
  final Set<String> _silencedIds = <String>{};

  List<WeatherAlert> get alerts => _alerts;
  bool get visible => _visible;
  bool get expanded => _expanded;
  bool get badgeVisible => _badge;
  bool get hasAlerts => _alerts.isNotEmpty;
  AlertLevel? get topLevel => _alerts.isEmpty ? null : _alerts.first.level;

  /// 下一次需要唤醒的时刻；`null` 表示当前无需定时器（省电）。
  DateTime? get nextEventAt {
    if (_visible) return _hideAt;
    return _nextShowAt;
  }

  void updateConfig(AlertDisplayConfig next, DateTime now, {bool present = true}) {
    config = next;
    if (!next.enabled) {
      reset();
      return;
    }
    _evaluate(now, present: present);
  }

  void applyAlerts(
    List<WeatherAlert> alerts,
    DateTime now, {
    required bool present,
  }) {
    if (!config.enabled) {
      reset();
      return;
    }
    final list = List<WeatherAlert>.from(alerts)
      ..sort((a, b) {
        final byLevel = b.level.index.compareTo(a.level.index);
        if (byLevel != 0) return byLevel;
        return a.distanceKm.compareTo(b.distanceKm);
      });

    if (list.isEmpty) {
      reset();
      return;
    }

    final ids = list.map((a) => a.id).toSet();
    final brandNew = ids.difference(_seenIds);
    _seenIds
      ..removeWhere((id) => !ids.contains(id))
      ..addAll(ids);

    _alerts = List<WeatherAlert>.unmodifiable(list);

    if (brandNew.isNotEmpty) {
      // 出现新的预警：解除 ✕ 静默，允许立即播报。
      _silencedIds.clear();
      _nextShowAt = null;
      if (_visible) {
        // 已在播报时来了更高等级，按新等级重置展示时长并收起全文。
        _expanded = false;
        _hideAt = now.add(_showDuration(_alerts.first.level));
      }
    }

    _evaluate(now, present: present);
  }

  /// 用户与屏幕发生交互。
  void onUserActive(DateTime now, {bool present = true}) {
    if (!config.enabled || _alerts.isEmpty) return;
    if (_visible) return;
    if (_nextShowAt != null) return; // 静默期内不打断
    _evaluate(now, present: present);
  }

  /// 点击 ✕：本轮不再回闪，角标保留。
  void dismiss() {
    _silencedIds.addAll(_alerts.map((a) => a.id));
    _visible = false;
    _expanded = false;
    _hideAt = null;
    _nextShowAt = null;
    _badge = _alerts.isNotEmpty && _alerts.first.level.isSevere;
  }

  /// 点角标等场景：立刻把横幅叫回来。
  void reveal(DateTime now) {
    if (!config.enabled || _alerts.isEmpty) return;
    _silencedIds.clear();
    _nextShowAt = null;
    _show(now, _alerts.first.level);
  }

  /// 点横幅：展开 / 收起全文。
  void toggleExpanded(DateTime now) {
    if (!_visible || _alerts.isEmpty) {
      reveal(now);
      return;
    }
    _expanded = !_expanded;
    _hideAt = now.add(
      _expanded ? AlertDisplayConfig.expandedDuration : _showDuration(_alerts.first.level),
    );
  }

  /// 到达预定时刻：收起横幅 / 回闪 / 收起全文。
  void onTimer(DateTime now, {required bool present}) {
    if (_visible) {
      final hideAt = _hideAt;
      if (hideAt == null || now.isBefore(hideAt)) return;
      if (_expanded) {
        // 全文展开到点先收起，再按正常时长停留一轮。
        _expanded = false;
        _hideAt = now.add(_showDuration(_alerts.first.level));
        return;
      }
      _hide(now);
      return;
    }
    final at = _nextShowAt;
    if (at == null || now.isBefore(at)) return;
    _evaluate(now, present: present);
  }

  void reset() {
    _alerts = const <WeatherAlert>[];
    _visible = false;
    _expanded = false;
    _badge = false;
    _hideAt = null;
    _nextShowAt = null;
    _seenIds.clear();
    _silencedIds.clear();
  }

  void _evaluate(DateTime now, {required bool present}) {
    if (!config.enabled || _alerts.isEmpty) {
      _visible = false;
      _expanded = false;
      _badge = false;
      _hideAt = null;
      _nextShowAt = null;
      return;
    }

    final top = _alerts.first.level;
    final severe = top.isSevere;

    if (_visible) {
      _badge = false;
      _hideAt ??= now.add(_showDuration(top));
      return;
    }

    _badge = severe;

    // 本轮预警全被用户 ✕ 掉，等预警列表本身有新变化再说。
    if (_alerts.every((a) => _silencedIds.contains(a.id))) {
      _nextShowAt = null;
      return;
    }

    if (_nextShowAt != null && now.isBefore(_nextShowAt!)) return;

    if (config.onlyWhenActive && !present && !severe) {
      // 无人看屏幕时普通预警不打扰；用户回来时 onUserActive 会补弹。
      _nextShowAt = null;
      return;
    }

    _show(now, top);
  }

  void _show(DateTime now, AlertLevel top) {
    _visible = true;
    _expanded = false;
    _badge = false;
    _nextShowAt = null;
    _hideAt = now.add(_showDuration(top));
  }

  void _hide(DateTime now) {
    final top = _alerts.isEmpty ? AlertLevel.blue : _alerts.first.level;
    _visible = false;
    _expanded = false;
    _hideAt = null;
    _badge = top.isSevere;
    _nextShowAt = now.add(_repeatDelay(top));
  }

  Duration _showDuration(AlertLevel level) {
    if (level.isSevere) return AlertDisplayConfig.severeShowDuration;
    final sec = config.normalDurationSec.clamp(10, 180);
    return Duration(seconds: sec);
  }

  Duration _repeatDelay(AlertLevel level) {
    switch (level) {
      case AlertLevel.red:
        // 红色更勤：统一间隔的一半，但不低于 1 分钟。
        final red = math.max(1, config.repeatIntervalMin ~/ 2);
        return Duration(minutes: red);
      case AlertLevel.orange:
        return Duration(minutes: config.repeatIntervalMin.clamp(1, 180));
      case AlertLevel.yellow:
      case AlertLevel.blue:
      case AlertLevel.white:
        return Duration(minutes: config.silentMinutes.clamp(1, 720));
    }
  }
}
