import 'dart:convert';
import 'dart:io';

import '../models/weather_city.dart';

/// 全球城市检索：内置离线目录 + 在线全球地名搜索（Open-Meteo Geocoding，免密钥）。
///
/// - 中文城市名优先命中内置目录；内置目录未收录时仍可直接按名称交给天气接口查询。
/// - 英文 / 当地语言城市名走在线搜索，可检索全球任意城市并返回中文名与经纬度。
class WeatherCityRepository {
  static const Duration _timeout = Duration(seconds: 8);

  /// 离线目录模糊搜索（城市名或国家/地区名包含关键词）。
  static List<WeatherCity> searchLocal(String query, {int limit = 40}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const <WeatherCity>[];
    return kPresetCities
        .where((c) =>
            c.name.toLowerCase().contains(q) ||
            c.region.toLowerCase().contains(q))
        .take(limit)
        .toList();
  }

  /// 在线全球城市搜索，返回中文城市名 + 国家/地区 + 经纬度。
  static Future<List<WeatherCity>> searchOnline(
    String query, {
    int count = 20,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const <WeatherCity>[];

    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = _timeout;
      final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': q,
        'count': '$count',
        'language': 'zh',
        'format': 'json',
      });
      final req = await client.getUrl(uri).timeout(_timeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final resp = await req.close().timeout(_timeout);
      if (resp.statusCode != 200) return const <WeatherCity>[];
      final body = await resp.transform(utf8.decoder).join().timeout(_timeout);
      final map = jsonDecode(body) as Map<String, dynamic>;
      final results = map['results'];
      if (results is! List) return const <WeatherCity>[];

      final cities = <WeatherCity>[];
      final seen = <String>{};
      for (final raw in results) {
        if (raw is! Map) continue;
        final name = (raw['name'] as String?)?.trim() ?? '';
        final lat = (raw['latitude'] as num?)?.toDouble();
        final lon = (raw['longitude'] as num?)?.toDouble();
        if (name.isEmpty || lat == null || lon == null) continue;
        final country = (raw['country'] as String?)?.trim() ?? '';
        final admin1 = (raw['admin1'] as String?)?.trim() ?? '';
        final region = country == '中国' ? admin1 : country;
        final key = '$name|$lat|$lon';
        if (!seen.add(key)) continue;
        cities.add(WeatherCity(
          name: name,
          region: region,
          lat: lat,
          lon: lon,
        ));
      }
      return cities;
    } catch (_) {
      return const <WeatherCity>[];
    } finally {
      client?.close(force: true);
    }
  }

  /// 把只有名称的城市解析为带经纬度的城市（供 Open-Meteo 等按坐标取数的接口使用）。
  static Future<WeatherCity?> resolveByName(String name) async {
    final results = await searchOnline(name, count: 1);
    if (results.isEmpty) return null;
    return results.first;
  }
}
