import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log.dart';
import 'weather_city_repository.dart';

export '../models/weather_city.dart';

class DailyForecast {
  final DateTime date;
  final int weatherCode;
  final double maxTempC;
  final double minTempC;

  /// 当日平均相对湿度（%）。部分数据源不提供时为 null。
  final int? humidity;

  /// 数据源直接给出的天气描述（如「小雨」）。存在时优先于按
  /// [weatherCode] 本地映射，避免不同源天气码体系不一致。
  final String? text;

  const DailyForecast({
    required this.date,
    required this.weatherCode,
    required this.maxTempC,
    required this.minTempC,
    this.humidity,
    this.text,
  });

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'weatherCode': weatherCode,
        'maxTempC': maxTempC,
        'minTempC': minTempC,
        'humidity': humidity,
        'text': text,
      };

  static DailyForecast? fromJson(Map<String, dynamic> json) {
    try {
      return DailyForecast(
        date: DateTime.parse(json['date'] as String),
        weatherCode: (json['weatherCode'] as num?)?.toInt() ?? 0,
        maxTempC: (json['maxTempC'] as num).toDouble(),
        minTempC: (json['minTempC'] as num).toDouble(),
        humidity: (json['humidity'] as num?)?.round(),
        text: json['text'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

class WeatherData {
  final String city;
  final double temperatureC;
  final int humidity;
  final int weatherCode;
  final String condition;
  final DateTime updatedAt;
  final bool isFromCache;
  final List<DailyForecast> dailyForecast;

  const WeatherData({
    required this.city,
    required this.temperatureC,
    required this.humidity,
    required this.weatherCode,
    required this.condition,
    required this.updatedAt,
    this.isFromCache = false,
    this.dailyForecast = const <DailyForecast>[],
  });

  double? get todayMaxC =>
      dailyForecast.isNotEmpty ? dailyForecast.first.maxTempC : null;

  double? get todayMinC =>
      dailyForecast.isNotEmpty ? dailyForecast.first.minTempC : null;

  String get formattedUpdateTime {
    final m = updatedAt.month.toString().padLeft(2, '0');
    final d = updatedAt.day.toString().padLeft(2, '0');
    final h = updatedAt.hour.toString().padLeft(2, '0');
    final min = updatedAt.minute.toString().padLeft(2, '0');
    return '$m-$d $h:$min';
  }

  Map<String, dynamic> toJson() => {
        'city': city,
        'temperatureC': temperatureC,
        'humidity': humidity,
        'weatherCode': weatherCode,
        'condition': condition,
        'updatedAt': updatedAt.toIso8601String(),
        'dailyForecast': dailyForecast.map((e) => e.toJson()).toList(),
      };

  static WeatherData? fromJson(
    Map<String, dynamic> json, {
    bool fromCache = true,
  }) {
    try {
      final rawDaily = json['dailyForecast'];
      final daily = <DailyForecast>[];
      if (rawDaily is List) {
        for (final item in rawDaily) {
          if (item is Map<String, dynamic>) {
            final parsed = DailyForecast.fromJson(item);
            if (parsed != null) daily.add(parsed);
          }
        }
      }
      return WeatherData(
        city: json['city'] as String? ?? '未知',
        temperatureC: (json['temperatureC'] as num).toDouble(),
        humidity: (json['humidity'] as num).toInt(),
        weatherCode: (json['weatherCode'] as num?)?.toInt() ?? 0,
        condition: json['condition'] as String? ?? '晴',
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        isFromCache: fromCache,
        dailyForecast: daily,
      );
    } catch (_) {
      return null;
    }
  }

  static String describeWeatherCode(int code) {
    switch (code) {
      case 0:
        return '晴';
      case 1:
        return '少云';
      case 2:
        return '多云';
      case 3:
        return '阴';
      case 45:
        return '雾';
      case 48:
        return '浓雾';
      case 51:
      case 53:
      case 55:
        return '毛毛雨';
      case 56:
      case 57:
        return '冻毛毛雨';
      case 61:
        return '小雨';
      case 63:
        return '中雨';
      case 65:
        return '大雨';
      case 66:
        return '小冻雨';
      case 67:
        return '大冻雨';
      case 71:
        return '小雪';
      case 73:
        return '中雪';
      case 75:
        return '大雪';
      case 77:
        return '雪粒';
      case 80:
        return '小阵雨';
      case 81:
        return '中阵雨';
      case 82:
        return '大阵雨';
      case 85:
        return '小阵雪';
      case 86:
        return '大阵雪';
      case 95:
        return '雷阵雨';
      case 96:
        return '雷雨伴冰雹';
      case 99:
        return '强雷雨';
      default:
        return '多云';
    }
  }
}

/// Weather provider adapter interface (decouples API implementation from UI).
abstract class WeatherProvider {
  String get displayName;
  bool get isAvailable;
  String get unavailableReason;

  /// 本次取数是否发生「开了自动定位但没拿到位置，只能沿用设置里的旧城市」。
  ///
  /// 只有需要客户端自己解析 IP 定位的数据源才会用到；界面据此给用户一句
  /// 明示，避免用户以为自己看到的是当前位置的天气。
  bool get autoLocateFellBack => false;
  Future<WeatherData?> fetchCurrent({
    required String city,
    required double lat,
    required double lon,
    bool autoLocate = false,
  });
}

/// IP 定位结果（城市名 + 经纬度）。
typedef IpLocation = ({String city, double lat, double lon});

/// 网络请求使用的 UA：部分公共服务会拒绝默认 Dart UA，MET 等服务也要求可识别 UA。
const String kWeatherUserAgent =
    'oled_landscape_clock/1.15.2 (personal offline Flutter clock app)';

const Map<String, String> _cityZhMap = {
  'shenzhen': '深圳',
  'beijing': '北京',
  'shanghai': '上海',
  'guangzhou': '广州',
  'hangzhou': '杭州',
  'chengdu': '成都',
  'chongqing': '重庆',
  'wuhan': '武汉',
  "xi'an": '西安',
  'xian': '西安',
  'nanjing': '南京',
  'suzhou': '苏州',
  'changsha': '长沙',
  'tianjin': '天津',
  'zhengzhou': '郑州',
  'qingdao': '青岛',
  'xiamen': '厦门',
  'kunming': '昆明',
  'hong kong': '香港',
  'taipei': '台北',
  'dongguan': '东莞',
  'foshan': '佛山',
  'zhuhai': '珠海',
  'huizhou': '惠州',
  'ningbo': '宁波',
  'wuxi': '无锡',
  'hefei': '合肥',
  'fuzhou': '福州',
  'jinan': '济南',
  'dalian': '大连',
  'shenyang': '沈阳',
  'harbin': '哈尔滨',
  'tokyo': '东京',
  'singapore': '新加坡',
  'london': '伦敦',
  'new york': '纽约',
  'los angeles': '洛杉矶',
};

String _localizeCityName(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  return _cityZhMap[trimmed.toLowerCase()] ?? trimmed;
}

/// 免密钥 HTTPS IP 定位：优先 ipwho.is，失败回退 geojs.io。
/// 由 Open-Meteo 与 MET Norway 两个按坐标取数的源共用。
Future<IpLocation?> resolveIpLocation(
  HttpClient client,
  Duration timeout,
) async {
  try {
    final req =
        await client.getUrl(Uri.https('ipwho.is', '/')).timeout(timeout);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    req.headers.set(HttpHeaders.userAgentHeader, kWeatherUserAgent);
    final resp = await req.close().timeout(timeout);
    if (resp.statusCode == 200) {
      final body = await resp.transform(utf8.decoder).join().timeout(timeout);
      final map = jsonDecode(body) as Map<String, dynamic>;
      final ok = map['success'] != false;
      final lat = (map['latitude'] as num?)?.toDouble();
      final lon = (map['longitude'] as num?)?.toDouble();
      final city = _localizeCityName(map['city']?.toString() ?? '');
      if (ok && lat != null && lon != null && city.isNotEmpty) {
        return (city: city, lat: lat, lon: lon);
      }
    }
  } catch (e) {
    AppLog.instance.warn('weather', 'IP 定位(ipwho.is)失败，换备用源', e);
  }

  try {
    final req = await client
        .getUrl(Uri.https('get.geojs.io', '/v1/ip/geo.json'))
        .timeout(timeout);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    req.headers.set(HttpHeaders.userAgentHeader, kWeatherUserAgent);
    final resp = await req.close().timeout(timeout);
    if (resp.statusCode == 200) {
      final body = await resp.transform(utf8.decoder).join().timeout(timeout);
      final map = jsonDecode(body) as Map<String, dynamic>;
      final lat = double.tryParse(map['latitude']?.toString() ?? '');
      final lon = double.tryParse(map['longitude']?.toString() ?? '');
      final city = _localizeCityName(map['city']?.toString() ?? '');
      if (lat != null && lon != null && city.isNotEmpty) {
        return (city: city, lat: lat, lon: lon);
      }
    }
  } catch (e) {
    AppLog.instance.warn('weather', 'IP 定位(geojs.io)失败', e);
  }

  return null;
}

/// 默认主数据源：UAPI（uapis.cn），中国境内免密钥。
/// [autoLocate] 为 true 时不传城市名，由服务端按 IP 自动定位。
class UapiWeatherProvider implements WeatherProvider {
  final Duration timeout;

  /// UAPI 由服务端按 IP 定位，不存在“客户端没拿到位置”的情况。
  @override
  bool get autoLocateFellBack => false;

  const UapiWeatherProvider({this.timeout = const Duration(seconds: 6)});

  @override
  String get displayName => 'UAPI（中国免密钥）';

  @override
  bool get isAvailable => true;

  @override
  String get unavailableReason => '天气服务当前不可用';

  /// 去掉行政区后缀，使“深圳市”与“深圳”等价。
  static String _normalizePlace(String raw) {
    var s = raw.trim();
    const suffixes = [
      '特别行政区',
      '维吾尔自治区',
      '壮族自治区',
      '回族自治区',
      '自治区',
      '自治州',
      '地区',
      '省',
      '市',
      '区',
      '县',
      '盟',
    ];
    for (final suffix in suffixes) {
      if (s.endsWith(suffix) && s.length > suffix.length) {
        s = s.substring(0, s.length - suffix.length);
        break;
      }
    }
    return s;
  }

  static bool _placeMatches(String requested, Iterable<String> candidates) {
    final target = _normalizePlace(requested);
    if (target.isEmpty) return true;
    for (final candidate in candidates) {
      final c = _normalizePlace(candidate);
      if (c.isEmpty) continue;
      if (c == target || c.contains(target) || target.contains(c)) return true;
    }
    return false;
  }

  @override
  Future<WeatherData?> fetchCurrent({
    required String city,
    required double lat,
    required double lon,
    bool autoLocate = false,
  }) async {
    HttpClient? client;
    final requested = city.trim();
    try {
      final params = <String, String>{'lang': 'zh'};
      if (!autoLocate && requested.isNotEmpty) {
        params['city'] = requested;
      }
      final uri = Uri.https('uapis.cn', '/api/v1/misc/weather', params);
      client = HttpClient()..connectionTimeout = timeout;
      final req = await client.getUrl(uri).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final resp = await req.close().timeout(timeout);
      if (resp.statusCode != 200) return null;
      final body = await resp.transform(utf8.decoder).join().timeout(timeout);
      final map = jsonDecode(body) as Map<String, dynamic>;
      final temp = (map['temperature'] as num?)?.toDouble();
      final hum = (map['humidity'] as num?)?.round();
      final weatherText = (map['weather'] as String?)?.trim() ?? '';
      final iconCode =
          int.tryParse(map['weather_icon']?.toString() ?? '') ?? 100;
      if (temp == null || hum == null) return null;
      final resolvedCity = (map['city'] as String?)?.trim() ?? '';
      final district = (map['district'] as String?)?.trim() ?? '';
      final province = (map['province'] as String?)?.trim() ?? '';

      // UAPI 遇到不认识的境外城市会静默返回最近的大城市；手动选择的全球城市
      // 出现不匹配时，改用按坐标取数的数据源，避免显示错误城市。
      final matched = autoLocate ||
          requested.isEmpty ||
          _placeMatches(requested, [resolvedCity, district, province]);
      if (!matched && (lat != 0 || lon != 0)) {
        final byCoord = await OpenMeteoWeatherProvider().fetchCurrent(
          city: requested,
          lat: lat,
          lon: lon,
        );
        if (byCoord != null) {
          return WeatherData(
            city: requested,
            temperatureC: byCoord.temperatureC,
            humidity: byCoord.humidity,
            weatherCode: byCoord.weatherCode,
            condition: byCoord.condition,
            updatedAt: byCoord.updatedAt,
            dailyForecast: byCoord.dailyForecast,
          );
        }
      }

      final label = autoLocate
          ? (resolvedCity.isNotEmpty
              ? resolvedCity
              : (district.isNotEmpty ? district : requested))
          : (requested.isNotEmpty
              ? requested
              : (resolvedCity.isNotEmpty ? resolvedCity : district));
      return WeatherData(
        city: label,
        temperatureC: temp,
        humidity: hum,
        weatherCode: iconCode,
        condition: weatherText.isNotEmpty ? weatherText : '晴',
        updatedAt: DateTime.now(),
        isFromCache: false,
      );
    } catch (e) {
      AppLog.instance.warn('weather', 'UAPI 实况获取失败 city=$requested', e);
      return null;
    } finally {
      client?.close(force: true);
    }
  }
}

/// 免密钥备用数据源：Open-Meteo。
/// 自动定位时用 IP 定位（ipwho.is → geojs.io）取得真实城市，避免默认北京。
class OpenMeteoWeatherProvider implements WeatherProvider {
  bool _autoLocateFellBack = false;

  @override
  bool get autoLocateFellBack => _autoLocateFellBack;

  final Duration timeout;

  OpenMeteoWeatherProvider({this.timeout = const Duration(seconds: 6)});

  @override
  String get displayName => 'Open-Meteo（免密钥备用）';

  @override
  bool get isAvailable => true;

  @override
  String get unavailableReason => '天气服务当前不可用';

  @override
  Future<WeatherData?> fetchCurrent({
    required String city,
    required double lat,
    required double lon,
    bool autoLocate = false,
  }) async {
    HttpClient? client;
    try {
      _autoLocateFellBack = false;
      client = HttpClient()..connectionTimeout = timeout;
      var targetCity = city;
      var targetLat = lat;
      var targetLon = lon;

      if (autoLocate) {
        final located = await resolveIpLocation(client, timeout);
        if (located != null) {
          targetCity = located.city;
          targetLat = located.lat;
          targetLon = located.lon;
        } else {
          // IP 定位没结果（DNS 挂了/接口超时）：继续用设置里的城市取数，
          // 但把这件事记下来，由界面如实告诉用户“沿用上次城市”。
          _autoLocateFellBack = true;
          AppLog.instance.warn('weather', '自动定位未取到结果，沿用上次城市 $targetCity');
        }
      } else if (targetLat == 0 &&
          targetLon == 0 &&
          targetCity.trim().isNotEmpty) {
        // 仅按城市名选择（全球搜索回退）时，先解析成坐标再请求。
        final resolved = await WeatherCityRepository.resolveByName(targetCity);
        if (resolved == null) return null;
        targetCity = resolved.name;
        targetLat = resolved.lat;
        targetLon = resolved.lon;
      }

      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': targetLat.toStringAsFixed(4),
        'longitude': targetLon.toStringAsFixed(4),
        'current': 'temperature_2m,relative_humidity_2m,weather_code',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min,'
            'relative_humidity_2m_mean',
        'forecast_days': '7',
        'timezone': 'auto',
      });
      final req = await client.getUrl(uri).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final resp = await req.close().timeout(timeout);
      if (resp.statusCode != 200) return null;
      final body = await resp.transform(utf8.decoder).join().timeout(timeout);
      final map = jsonDecode(body) as Map<String, dynamic>;
      final current = map['current'] as Map<String, dynamic>?;
      if (current == null) return null;
      final code = (current['weather_code'] as num?)?.toInt() ?? 0;
      final temp = (current['temperature_2m'] as num?)?.toDouble();
      final hum = (current['relative_humidity_2m'] as num?)?.round();
      if (temp == null) return null;
      final dailyList = <DailyForecast>[];
      final daily = map['daily'] as Map<String, dynamic>?;
      if (daily != null) {
        final times = daily['time'] as List?;
        final codes = daily['weather_code'] as List?;
        final maxes = daily['temperature_2m_max'] as List?;
        final mins = daily['temperature_2m_min'] as List?;
        final humidities = daily['relative_humidity_2m_mean'] as List?;
        if (times != null && codes != null && maxes != null && mins != null) {
          final n = [times.length, codes.length, maxes.length, mins.length]
              .reduce((a, b) => a < b ? a : b);
          for (var i = 0; i < n; i++) {
            final dt = DateTime.tryParse(times[i].toString());
            final c = (codes[i] as num?)?.toInt();
            final hi = (maxes[i] as num?)?.toDouble();
            final lo = (mins[i] as num?)?.toDouble();
            final hum = i < (humidities?.length ?? 0)
                ? (humidities![i] as num?)?.round()
                : null;
            if (dt != null && c != null && hi != null && lo != null) {
              dailyList.add(DailyForecast(
                date: dt,
                weatherCode: c,
                maxTempC: hi,
                minTempC: lo,
                humidity: hum,
              ));
            }
          }
        }
      }
      return WeatherData(
        city: targetCity,
        temperatureC: temp,
        humidity: hum ?? 0,
        weatherCode: code,
        condition: WeatherData.describeWeatherCode(code),
        updatedAt: DateTime.now(),
        isFromCache: false,
        dailyForecast: dailyList,
      );
    } catch (e) {
      AppLog.instance.warn('weather', 'Open-Meteo 实况获取失败 city=$city', e);
      return null;
    } finally {
      client?.close(force: true);
    }
  }
}

/// 第三数据源：MET Norway（挪威气象局 Locationforecast 2.0）。
/// 免密钥、按经纬度取数、全球覆盖；服务条款要求可识别的 User-Agent。
/// 接口返回 symbol_code，转换为 WMO 码后复用既有图标与文案体系。
/// 中国气象局 weather.cma.cn 逐日预报（免密钥、国内可达、中文原文）。
///
/// 仅用于天气详情弹窗补充 7 日：先 `/api/autocomplete` 用城市名换站点号，
/// 再 `/api/weather/view?stationid=` 取 daily。实况与预警仍走各自原有源。
class CmaDailyForecastProvider {
  final Duration timeout;

  const CmaDailyForecastProvider({this.timeout = const Duration(seconds: 8)});

  static double? _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.trim());
    return null;
  }

  static String _stripSuffix(String raw) {
    var s = raw.trim();
    for (final suffix in const ['特别行政区', '维吾尔自治区', '壮族自治区',
      '回族自治区', '自治区', '自治州', '地区', '省', '市', '区', '县']) {
      if (s.endsWith(suffix) && s.length > suffix.length) {
        s = s.substring(0, s.length - suffix.length);
        break;
      }
    }
    return s;
  }

  /// 返回未来逐日预报；任何失败都返回空列表，由上层回退其他源。
  Future<List<DailyForecast>> fetchDaily(String city) async {
    final rawCity = city.trim();
    if (rawCity.isEmpty) return const <DailyForecast>[];
    final shortName = _stripSuffix(rawCity);

    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = timeout;

      Future<Map<String, dynamic>?> getJson(Uri uri) async {
        final req = await client!.getUrl(uri).timeout(timeout);
        req.headers.set(HttpHeaders.acceptHeader, 'application/json');
        // CMA 对 autocomplete/view 路径会校验常见浏览器 UA，自定义 App UA
        // 可能被 WAF 拦截，这里使用移动端浏览器标识并带同源 Referer。
        req.headers.set(
          HttpHeaders.userAgentHeader,
          'Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 '
          'Chrome/120.0 Mobile Safari/537.36',
        );
        req.headers.set(HttpHeaders.refererHeader, 'https://weather.cma.cn/');
        final resp = await req.close().timeout(timeout);
        if (resp.statusCode != 200) return null;
        final body =
            await resp.transform(utf8.decoder).join().timeout(timeout);
        final decoded = jsonDecode(body);
        return decoded is Map<String, dynamic> ? decoded : null;
      }

      // 1) 城市名 -> 站点号。
      final ac = await getJson(Uri.https(
        'weather.cma.cn',
        '/api/autocomplete',
        <String, String>{'q': rawCity},
      ));
      final candidates = (ac?['data'] as List?) ?? const [];
      if (candidates.isEmpty) return const <DailyForecast>[];

      String? stationId;
      int bestScore = -1;
      for (final item in candidates) {
        final parts = item.toString().split('|');
        if (parts.isEmpty || parts.first.isEmpty) continue;
        final id = parts[0];
        final name = parts.length > 1 ? parts[1] : '';
        final country = parts.length > 3 ? parts[3] : '';
        var score = 0;
        if (country.contains('中国')) score += 1;
        if (name == rawCity || name == shortName) {
          score += 4;
        } else if (shortName.isNotEmpty &&
            (name.contains(shortName) || shortName.contains(name))) {
          score += 2;
        }
        if (score > bestScore) {
          bestScore = score;
          stationId = id;
        }
      }
      if (stationId == null || stationId.isEmpty) {
        stationId = candidates.first.toString().split('|').first;
      }

      // 2) 站点 7 日预报。
      final view = await getJson(Uri.https(
        'weather.cma.cn',
        '/api/weather/view',
        <String, String>{'stationid': stationId},
      ));
      final daily =
          (view?['data'] as Map<String, dynamic>?)?['daily'] as List?;
      if (daily == null || daily.isEmpty) return const <DailyForecast>[];

      final result = <DailyForecast>[];
      for (final item in daily) {
        if (item is! Map) continue;
        final dateText = item['date']?.toString() ?? '';
        final date = DateTime.tryParse(dateText.replaceAll('/', '-'));
        final high = _asDouble(item['high']);
        final low = _asDouble(item['low']);
        if (date == null || high == null || low == null) continue;
        final text = item['dayText']?.toString().trim();
        result.add(DailyForecast(
          date: date,
          // CMA dayCode 与 WMO 不同；有中文 text 时 UI 优先用 text。
          weatherCode: (item['dayCode'] as num?)?.toInt() ?? 0,
          maxTempC: high,
          minTempC: low,
          text: (text != null && text.isNotEmpty) ? text : null,
        ));
      }
      return result;
    } catch (e) {
      AppLog.instance.warn('weather', 'CMA 7 日预报获取失败 city=$rawCity', e);
      return const <DailyForecast>[];
    } finally {
      client?.close(force: true);
    }
  }
}

class MetNoWeatherProvider implements WeatherProvider {
  bool _autoLocateFellBack = false;

  @override
  bool get autoLocateFellBack => _autoLocateFellBack;

  final Duration timeout;

  MetNoWeatherProvider({this.timeout = const Duration(seconds: 8)});

  static const String _userAgent = kWeatherUserAgent;

  @override
  String get displayName => 'MET Norway（免密钥备用）';

  @override
  bool get isAvailable => true;

  @override
  String get unavailableReason => '天气服务当前不可用';

  /// 把 MET 的 symbol_code（如 "heavyrainshowers_day"）映射为 WMO 天气码。
  static int wmoFromSymbol(String symbol) {
    final base = symbol.toLowerCase().trim().replaceAll(
          RegExp(r'_(day|night|polartwilight)$'),
          '',
        );
    switch (base) {
      case 'clearsky':
        return 0;
      case 'fair':
        return 1;
      case 'partlycloudy':
        return 2;
      case 'cloudy':
        return 3;
      case 'fog':
        return 45;
      case 'lightrain':
        return 61;
      case 'rain':
        return 63;
      case 'heavyrain':
        return 65;
      case 'lightrainshowers':
        return 80;
      case 'rainshowers':
        return 81;
      case 'heavyrainshowers':
        return 82;
      case 'lightsleet':
      case 'lightsleetshowers':
        return 66;
      case 'sleet':
      case 'sleetshowers':
      case 'heavysleet':
      case 'heavysleetshowers':
        return 67;
      case 'lightsnow':
        return 71;
      case 'snow':
        return 73;
      case 'heavysnow':
        return 75;
      case 'lightsnowshowers':
        return 85;
      case 'snowshowers':
      case 'heavysnowshowers':
        return 86;
      case 'lightrainandthunder':
      case 'rainandthunder':
      case 'rainshowersandthunder':
      case 'lightrainshowersandthunder':
        return 95;
      case 'heavyrainandthunder':
      case 'heavyrainshowersandthunder':
      case 'snowandthunder':
      case 'sleetandthunder':
        return 99;
      default:
        return 2;
    }
  }

  @override
  Future<WeatherData?> fetchCurrent({
    required String city,
    required double lat,
    required double lon,
    bool autoLocate = false,
  }) async {
    HttpClient? client;
    try {
      _autoLocateFellBack = false;
      client = HttpClient()..connectionTimeout = timeout;
      var targetCity = city.trim();
      var targetLat = lat;
      var targetLon = lon;

      if (autoLocate) {
        final located = await resolveIpLocation(client, timeout);
        if (located != null) {
          targetCity = located.city;
          targetLat = located.lat;
          targetLon = located.lon;
        } else {
          // IP 定位没结果（DNS 挂了/接口超时）：继续用设置里的城市取数，
          // 但把这件事记下来，由界面如实告诉用户“沿用上次城市”。
          _autoLocateFellBack = true;
          AppLog.instance.warn('weather', '自动定位未取到结果，沿用上次城市 $targetCity');
        }
      } else if (targetLat == 0 && targetLon == 0 && targetCity.isNotEmpty) {
        final resolved = await WeatherCityRepository.resolveByName(targetCity);
        if (resolved == null) return null;
        targetCity = resolved.name;
        targetLat = resolved.lat;
        targetLon = resolved.lon;
      }
      if (targetLat == 0 && targetLon == 0) return null;

      final uri = Uri.https(
        'api.met.no',
        '/weatherapi/locationforecast/2.0/compact',
        {
          'lat': targetLat.toStringAsFixed(4),
          'lon': targetLon.toStringAsFixed(4),
        },
      );
      final req = await client.getUrl(uri).timeout(timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final resp = await req.close().timeout(timeout);
      if (resp.statusCode != 200) return null;
      final body = await resp.transform(utf8.decoder).join().timeout(timeout);
      final map = jsonDecode(body) as Map<String, dynamic>;
      final properties = map['properties'] as Map<String, dynamic>?;
      final series = properties?['timeseries'] as List<dynamic>?;
      if (series == null || series.isEmpty) return null;
      final first = series.first as Map<String, dynamic>;
      final data = first['data'] as Map<String, dynamic>?;
      final instant = data?['instant'] as Map<String, dynamic>?;
      final details = instant?['details'] as Map<String, dynamic>?;
      final temp = (details?['air_temperature'] as num?)?.toDouble();
      final hum = (details?['relative_humidity'] as num?)?.round();
      if (temp == null) return null;

      var symbol = '';
      for (final key in ['next_1_hours', 'next_6_hours', 'next_12_hours']) {
        final block = data?[key] as Map<String, dynamic>?;
        final summary = block?['summary'] as Map<String, dynamic>?;
        final value = summary?['symbol_code']?.toString() ?? '';
        if (value.isNotEmpty) {
          symbol = value;
          break;
        }
      }
      final wmo = wmoFromSymbol(symbol);
      return WeatherData(
        city: targetCity.isEmpty ? '—' : targetCity,
        temperatureC: temp,
        humidity: hum ?? 0,
        weatherCode: wmo,
        condition: WeatherData.describeWeatherCode(wmo),
        updatedAt: DateTime.now(),
        isFromCache: false,
      );
    } catch (e) {
      AppLog.instance.warn('weather', 'MET Norway 实况获取失败', e);
      return null;
    } finally {
      client?.close(force: true);
    }
  }
}

WeatherProvider buildWeatherProvider({required String providerId}) {
  switch (providerId) {
    case 'open_meteo':
      return OpenMeteoWeatherProvider();
    case 'met_no':
      return MetNoWeatherProvider();
    default:
      return const UapiWeatherProvider();
  }
}

/// 全部数据源（固定顺序），用于构造「主源 + 自动备用」链。
const List<String> weatherProviderIds = <String>[
  'uapi',
  'open_meteo',
  'met_no',
];

/// 主源之外的其余数据源，按固定顺序作为自动备用。
List<WeatherProvider> buildWeatherFallbacks(String primaryId) {
  return <WeatherProvider>[
    for (final id in weatherProviderIds)
      if (id != primaryId) buildWeatherProvider(providerId: id),
  ];
}

/// 统一构造天气服务：主源可切换，其余两个源自动成为备用。
WeatherService createWeatherService({required String providerId}) {
  return WeatherService(
    providerId: providerId,
    provider: buildWeatherProvider(providerId: providerId),
    fallbacks: buildWeatherFallbacks(providerId),
  );
}

/// 刷新结果状态：由 UI 层本地化，服务层不硬编码提示文案。
enum WeatherStatus {
  /// 总开关关闭，未发起请求。
  disabled,

  /// 成功取到新数据。
  updated,

  /// 距上次请求不足设定间隔，未发起请求（可能命中缓存）。
  intervalSkipped,

  /// 所有数据源都失败，退回缓存。
  networkFailedWithCache,

  /// 所有数据源都失败且无缓存。
  failed,

  /// 无可用数据源。
  unavailable,
}

class WeatherResult {
  final WeatherData? data;
  final WeatherStatus status;
  final int refreshHours;

  const WeatherResult({
    required this.data,
    required this.status,
    this.refreshHours = 4,
  });

  /// 缓存数据的更新时间，供提示文案使用。
  String? get cacheTimeLabel => data?.formattedUpdateTime;
}

class WeatherService {
  /// 旧版本使用的全局缓存。v1.15 起按查询条件隔离，避免切换城市后串用缓存。
  static const _kLegacyCacheJson = 'clock_weather_cache_json';

  static const _kCachePrefix = 'clock_weather_cache_v2_';
  static const _kAttemptPrefix = 'clock_weather_last_attempt_v2_';

  /// 当前主数据源 ID，用于区分用户主动切换数据源后的缓存与刷新计时。
  final String providerId;

  /// 最近一次 [refresh] 是否「开了自动定位但没拿到位置、只能沿用旧城市」。
  /// 界面据此给用户一句明示；未发生或未刷新过时为 false。
  bool lastRefreshAutoLocateFellBack = false;

  final WeatherProvider provider;

  /// 兼容旧调用的单备用源。
  final WeatherProvider? fallback;

  /// 额外备用源，按顺序在主源失败后继续尝试。
  final List<WeatherProvider> fallbacks;

  WeatherService({
    WeatherProvider? provider,
    this.providerId = 'custom',
    this.fallback,
    this.fallbacks = const <WeatherProvider>[],
  }) : provider = provider ?? const UapiWeatherProvider();

  /// 实际请求顺序：主源 → 旧备用 → 额外备用（去重）。
  List<WeatherProvider> get chain {
    final list = <WeatherProvider>[provider];
    final single = fallback;
    if (single != null) list.add(single);
    for (final extra in fallbacks) {
      if (!list.contains(extra)) list.add(extra);
    }
    return list;
  }

  static String dayKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// 同一城市/坐标/定位模式/数据源共用缓存；切换其中任一项都不能读取旧查询缓存。
  static String querySignature({
    required String providerId,
    required String city,
    required double lat,
    required double lon,
    required bool autoLocate,
  }) {
    final String raw;
    if (autoLocate) {
      // 自动定位时，设置中的默认城市和坐标不参与实际取数，避免坐标微调产生碎片 key。
      raw = '$providerId|auto';
    } else {
      raw = '$providerId|manual|${city.trim()}|'
          '${lat.toStringAsFixed(3)}|${lon.toStringAsFixed(3)}';
    }
    return sha256.convert(utf8.encode(raw)).toString().substring(0, 24);
  }

  static String cacheKeyFor(String signature) => '$_kCachePrefix$signature';

  static String attemptKeyFor(String signature) => '$_kAttemptPrefix$signature';

  Future<WeatherData?> loadCache({String? signature}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = signature == null ? _kLegacyCacheJson : cacheKeyFor(signature);
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
        final query = decoded['query']?.toString();
        if (signature != null && query != signature) return null;
        return WeatherData.fromJson(
          decoded['data'] as Map<String, dynamic>,
          fromCache: true,
        );
      }
      if (signature != null) return null;
      return WeatherData.fromJson(
        decoded as Map<String, dynamic>,
        fromCache: true,
      );
    } catch (e) {
      AppLog.instance.warn('weather', '本地天气缓存解析失败，按无缓存处理', e);
      return null;
    }
  }

  /// 刷新天气。
  ///
  /// 省电策略：
  /// - `enabled=false` 直接返回，零网络请求。
  /// - `manual=true` 手动刷新，不受间隔限制，但会重置间隔计时。
  /// - `force=true` 冷启动、切换数据源等必须取新数据的场景，跳过间隔判断。
  /// - 其余情况：距上次请求不足 [refreshHours] 小时则不发请求，直接回落缓存。
  Future<WeatherResult> refresh({
    required bool enabled,
    required String city,
    required double lat,
    required double lon,
    bool autoLocate = true,
    bool manual = false,
    bool force = false,
    int refreshHours = 4,
    DateTime? nowOverride,
  }) async {
    final hours = refreshHours.clamp(1, 24);
    if (!enabled) {
      return WeatherResult(
        data: null,
        status: WeatherStatus.disabled,
        refreshHours: hours,
      );
    }

    final signature = querySignature(
      providerId: providerId,
      city: city,
      lat: lat,
      lon: lon,
      autoLocate: autoLocate,
    );
    final cacheKey = cacheKeyFor(signature);
    final attemptKey = attemptKeyFor(signature);
    final cached = await loadCache(signature: signature);
    final providers = chain.where((p) => p.isAvailable).toList();
    if (providers.isEmpty) {
      return WeatherResult(
        data: cached,
        status: WeatherStatus.unavailable,
        refreshHours: hours,
      );
    }

    final now = nowOverride ?? DateTime.now();
    final prefs = await SharedPreferences.getInstance();

    if (!manual && !force) {
      final lastMs = prefs.getInt(attemptKey);
      if (lastMs != null && lastMs > 0) {
        final elapsed = now.difference(
          DateTime.fromMillisecondsSinceEpoch(lastMs),
        );
        // 时钟回拨或时区变更会产生负值，此时按“已到期”处理，避免长期不刷新。
        if (!elapsed.isNegative && elapsed < Duration(hours: hours)) {
          return WeatherResult(
            data: cached,
            status: WeatherStatus.intervalSkipped,
            refreshHours: hours,
          );
        }
      }
    }

    // 无论成功失败都记录本次时间，避免断网时反复请求浪费电量。
    await prefs.setInt(attemptKey, now.millisecondsSinceEpoch);

    WeatherData? fresh;
    lastRefreshAutoLocateFellBack = false;
    for (final p in providers) {
      fresh = await p.fetchCurrent(
        city: city,
        lat: lat,
        lon: lon,
        autoLocate: autoLocate,
      );
      if (fresh != null) {
        lastRefreshAutoLocateFellBack = p.autoLocateFellBack;
        break;
      }
    }

    if (fresh != null) {
      await prefs.setString(
        cacheKey,
        jsonEncode(<String, dynamic>{
          'schema': 2,
          'query': signature,
          'data': fresh.toJson(),
        }),
      );
      return WeatherResult(
        data: fresh,
        status: WeatherStatus.updated,
        refreshHours: hours,
      );
    }

    return WeatherResult(
      data: cached,
      status: cached != null
          ? WeatherStatus.networkFailedWithCache
          : WeatherStatus.failed,
      refreshHours: hours,
    );
  }
}
