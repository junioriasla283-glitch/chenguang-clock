import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log.dart';
import 'weather_service.dart';

/// 一次定位结果。
///
/// [city] 只在 IP 定位时可能有值；系统定位只给坐标，城市名留空，
/// 由上层决定是否按城市名做二次筛选。
typedef GeoFix = ({double lat, double lon, String city});

/// 定位服务：系统定位（GPS / Wi-Fi / 基站）优先，IP 定位兜底。
///
/// 两条链路的分工：
/// - **系统定位**：设备坐标，只申请「大致位置」权限（城市级足够，
///   不需要米级精度，也不该让用户为看天气交出精确坐标）；首次会弹系统
///   授权框；结果只缓存在内存（10 分钟），不写盘，避免长期留存位置轨迹。
/// - **IP 定位**：免权限、免密钥，按网络出口判断大概位置，可能因运营商
///   出口被判定成别的城市；缓存 6 小时并写盘，作为彻底兜底。
///
/// 预警必须由本地给出经纬度，所以用 [best]；天气源可以自己在服务端按 IP
/// 定位，所以仍走原来的服务端逻辑。
class LocationService {
  static const String _kFixJson = 'clock_location_fix_json';
  static const String _kFixAtMs = 'clock_location_fix_at_ms';

  /// IP 定位结果有效期。
  static const Duration ttl = Duration(hours: 6);

  /// 断网时允许回退的最旧磁盘缓存时长。
  ///
  /// 6 小时 [ttl] 是“联网时优先用缓存”的窗口；超过它但暂时断网，仍可退回
  /// 上一次结果（总比出厂默认城市准）。但如果已经旧到超过这个上限（长期断网、
  /// 出差后一直没网），就不再拿几天前的 IP 坐标当当前位置，清掉并返回 null，
  /// 让上层转手动城市/不做附近预警，避免一直显示旧城市的天气和预警。
  static const Duration maxStaleAge = Duration(days: 7);

  /// 系统定位结果在内存中的复用时长（连续取点耗电，没必要每次都重取）。
  static const Duration deviceTtl = Duration(minutes: 10);

  /// 系统定位单次取点超时。
  static const Duration deviceTimeout = Duration(seconds: 8);

  final Duration timeout;

  LocationService({this.timeout = const Duration(seconds: 6)});

  /// 全局单例：设置页的权限说明弹窗与时钟页的静默定位共用同一份
  /// 权限状态和内存缓存，避免两处各自 new 导致状态不一致。
  static final LocationService instance = LocationService();

  GeoFix? _memory;
  int _memoryAtMs = 0;

  GeoFix? _deviceMemory;
  int _deviceMemoryAtMs = 0;

  /// 用户在系统弹窗里选了「禁止且不再询问」后，本次运行不再尝试，
  /// 直接走 IP 兜底，避免反复触发无意义的权限调用。
  bool _deviceBlocked = false;

  /// 单元/组件测试环境：没有定位插件通道，直接跳过，避免测试挂起。
  static bool get _underTest => Platform.environment.containsKey('FLUTTER_TEST');

  /// 最佳可用定位：先试系统定位，拿不到再回退 IP。
  ///
  /// [interactive] 为 false（默认，启动/定时刷新等自动链路）时，**绝不主动
  /// 弹出系统定位授权框**：已授权就取点，未授权直接走 IP/缓存，避免用户刚
  /// 同意隐私政策就被系统权限弹窗打断（应用商店审核高频驳回点）。
  /// 只有用户主动点“定位当前城市”或打开自动定位开关等场景，才先展示应用内
  /// 用途说明，再通过 [requestDevicePermission] 显式申请。
  Future<GeoFix?> best({
    bool force = false,
    bool interactive = false,
  }) async {
    final device = await _deviceFix(
      force: force,
      requestPermission: interactive,
    );
    if (device != null) return device;
    return ensure(force: force);
  }

  /// 系统定位权限当前是否已授予（大致/精确均可，本应用只申请大致位置）。
  Future<bool> isDevicePermissionGranted() async {
    if (_underTest) return false;
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.always ||
        p == LocationPermission.whileInUse;
  }

  /// 用户在应用内用途说明弹窗中点“允许”后调用：真正拉起系统授权框。
  /// 返回最终是否获得授权；被拒绝（含永久拒绝）都返回 false，由上层走 IP。
  Future<bool> requestDevicePermission() async {
    if (_underTest || _deviceBlocked) return false;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.deniedForever) {
        _deviceBlocked = true;
        return false;
      }
      return p == LocationPermission.always ||
          p == LocationPermission.whileInUse;
    } catch (e) {
      AppLog.instance.warn('location', '申请定位权限失败', e);
      return false;
    }
  }

  /// 只在内存里缓存系统定位结果，不落盘。
  Future<GeoFix?> _deviceFix({
    bool force = false,
    bool requestPermission = false,
  }) async {
    if (_underTest || _deviceBlocked) return null;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cached = _deviceMemory;
    if (!force &&
        cached != null &&
        nowMs - _deviceMemoryAtMs < deviceTtl.inMilliseconds) {
      return cached;
    }

    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        // 自动链路不替用户做授权决定：未授权就安静回退 IP，
        // 只有显式交互（requestPermission=true）才拉起系统弹窗。
        if (!requestPermission) return null;
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        _deviceBlocked = true;
        return null;
      }
      if (permission == LocationPermission.denied) return null;

      // 先要系统上次的已知位置：秒回，能让预警立刻有坐标；随后再尝试
      // 一次实时取点，成功则覆盖为更新的位置。
      Position? pos = await _awaitPosition(Geolocator.getLastKnownPosition());
      final fresh = await _awaitPosition(
        Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            // 城市级天气只要「大致位置」：低精度走网络定位，更省电，
            // 也不需要用户额外授权精确位置。
            accuracy: LocationAccuracy.low,
            timeLimit: deviceTimeout,
          ),
        ),
      );
      if (fresh != null) pos = fresh;

      if (pos == null) return null;
      if (pos.latitude.abs() < 0.01 && pos.longitude.abs() < 0.01) return null;
      if (pos.latitude.abs() > 90 || pos.longitude.abs() > 180) return null;

      final fix = (lat: pos.latitude, lon: pos.longitude, city: '');
      _deviceMemory = fix;
      _deviceMemoryAtMs = nowMs;
      return fix;
    } catch (e) {
      // 权限拒绝、插件不可用、系统定位被关等回退 IP 定位，但要留痕便于排查。
      AppLog.instance.warn('location', '设备定位失败，回退 IP 定位', e);
      return null;
    }
  }

  /// 给定位插件调用加一层超时：GPS 在室内可能长时间拿不到点，
  /// 超时就当这次没取到，交给上层回退，不让界面一直等。
  static Future<Position?> _awaitPosition(Future<Position?> future) async {
    try {
      return await future.timeout(deviceTimeout);
    } on TimeoutException {
      AppLog.instance.warn('location', '设备定位超时');
      return null;
    } catch (e) {
      AppLog.instance.warn('location', '设备定位异常', e);
      return null;
    }
  }

  /// IP 定位（带 6 小时磁盘缓存）。
  ///
  /// 缓存优先取一次定位结果；[force] 为 true 时强制重新定位。
  Future<GeoFix?> ensure({bool force = false}) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (!force && _memory != null && nowMs - _memoryAtMs < ttl.inMilliseconds) {
      return _memory;
    }

    final prefs = await SharedPreferences.getInstance();
    if (!force) {
      final cached = _decode(prefs.getString(_kFixJson));
      final atMs = prefs.getInt(_kFixAtMs) ?? 0;
      if (cached != null && nowMs - atMs < ttl.inMilliseconds) {
        _memory = cached;
        _memoryAtMs = atMs;
        return cached;
      }
    }

    final client = HttpClient()..connectionTimeout = timeout;
    GeoFix? fresh;
    try {
      fresh = await resolveIpLocation(client, timeout);
    } catch (e) {
      AppLog.instance.warn('location', 'IP 定位失败', e);
      fresh = null;
    } finally {
      client.close(force: true);
    }

    if (fresh != null) {
      _memory = fresh;
      _memoryAtMs = nowMs;
      await prefs.setString(
        _kFixJson,
        jsonEncode(<String, Object>{
          'lat': fresh.lat,
          'lon': fresh.lon,
          'city': fresh.city,
        }),
      );
      await prefs.setInt(_kFixAtMs, nowMs);
      return fresh;
    }

    // 网络失败：在“最旧可接受窗口”内退回上一次定位结果；
    // 太旧（如断网超过 7 天）就清掉，避免长期拿过期城市坐标做天气/预警。
    final staleAtMs = prefs.getInt(_kFixAtMs) ?? 0;
    final stale = _decode(prefs.getString(_kFixJson));
    if (stale != null && _withinMaxAge(staleAtMs, nowMs)) {
      _memory = stale;
      _memoryAtMs = staleAtMs;
      return stale;
    }
    if (stale != null) {
      AppLog.instance.warn(
        'location',
        'IP 定位缓存已超过 ${maxStaleAge.inDays} 天，断网回退也不再使用',
      );
      await prefs.remove(_kFixJson);
      await prefs.remove(_kFixAtMs);
    }
    return null;
  }

  /// 磁盘定位时间戳是否仍在断网回退上限内。时间戳缺失（0）视为不可用。
  static bool _withinMaxAge(int atMs, int nowMs) {
    if (atMs <= 0) return false;
    final ageMs = nowMs - atMs;
    return ageMs >= 0 && ageMs <= maxStaleAge.inMilliseconds;
  }

  /// 测试用：判断给定缓存时间是否还允许断网回退。
  @visibleForTesting
  static bool isStaleCacheUsable(int atMs, {int? nowMs}) =>
      _withinMaxAge(atMs, nowMs ?? DateTime.now().millisecondsSinceEpoch);

  static GeoFix? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      final lat = (map['lat'] as num?)?.toDouble();
      final lon = (map['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;
      if (lat.abs() < 0.01 && lon.abs() < 0.01) return null;
      return (lat: lat, lon: lon, city: (map['city'] ?? '').toString());
    } catch (e) {
      AppLog.instance.warn('location', 'IP 定位解析失败', e);
      return null;
    }
  }
}
