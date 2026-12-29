import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

class NtpSyncResult {
  final bool success;
  final int offsetMs;
  final String message;

  /// 机器可读的状态码，UI 层据此取本地化文案：
  /// ok / fail / badAddr / timeout / noNet
  final String code;

  const NtpSyncResult({
    required this.success,
    required this.offsetMs,
    required this.message,
    required this.code,
  });
}

/// Pure-Dart NTP & HTTPS Date-header time sync client (zero extra dependencies).
///
/// - Selects closest regional servers first based on the auto-located city/region.
/// - Matches socket address family (IPv4/IPv6) so DNS responses never throw.
/// - Automatically falls back to HTTPS `Date` header RTT-compensated sync when
///   carrier/Wi-Fi firewalls block UDP port 123.
class NtpService {
  static const List<String> _chinaServers = [
    'ntp.aliyun.com',
    'ntp.tencent.com',
    'cn.pool.ntp.org',
    'ntp1.aliyun.com',
    'time.asia.apple.com',
    'pool.ntp.org',
  ];

  static const List<String> _globalServers = [
    'pool.ntp.org',
    'time.cloudflare.com',
    'time.apple.com',
    'time.google.com',
    'time.windows.com',
    'ntp.aliyun.com',
  ];

  static const List<String> _chinaHttpTimeUrls = [
    'https://www.aliyun.com',
    'https://www.baidu.com',
    'https://www.apple.com',
  ];

  static const List<String> _globalHttpTimeUrls = [
    'https://www.cloudflare.com',
    'https://www.apple.com',
    'https://www.google.com',
  ];

  static const int _ntpEpochOffsetSeconds = 2208988800; // 1900 -> 1970

  /// 单元/组件测试环境。flutter_test 使用虚拟时钟，真实网络会让测试挂起。
  static bool get _underTest => Platform.environment.containsKey('FLUTTER_TEST');

  /// 根据城市名粗略判断是否位于中国大陆/港澳台区域（以优先命中低延迟节点）。
  static bool isChinaRegion(String? regionCity, {double? lat, double? lon}) {
    if (lat != null && lon != null && lat >= 17.0 && lat <= 54.5 && lon >= 73.0 && lon <= 135.5) {
      return true;
    }
    final city = (regionCity ?? '').trim();
    if (city.isEmpty) return true; // 默认优先国内可达节点，海外随后自动回退。
    return RegExp(r'[\u4e00-\u9fa5]').hasMatch(city);
  }

  Future<NtpSyncResult> sync({
    Duration timeout = const Duration(seconds: 3),
    String? regionCity,
    double? lat,
    double? lon,
  }) async {
    if (_underTest) {
      return const NtpSyncResult(
        success: false,
        offsetMs: 0,
        message: '测试环境跳过网络对时',
        code: 'noNet',
      );
    }

    final chinaFirst = isChinaRegion(regionCity, lat: lat, lon: lon);
    final udpServers = chinaFirst ? _chinaServers : _globalServers;
    final httpUrls = chinaFirst ? _chinaHttpTimeUrls : _globalHttpTimeUrls;

    // 1. 优先尝试区域 UDP NTP（毫秒级精度）
    for (final host in udpServers) {
      final result = await _queryServer(host, timeout);
      if (result.success) return result;
    }

    // 2. UDP 123 被运营商/路由器防火墙拦截时，自动回退 HTTPS Date 响应头对时
    for (final url in httpUrls) {
      final result = await _queryHttpsDate(url, timeout);
      if (result.success) return result;
    }

    return const NtpSyncResult(
      success: false,
      offsetMs: 0,
      message: 'NTP 与 HTTP 对时均失败（网络不可用或超时），已保持本地时间不变',
      code: 'fail',
    );
  }

  Future<NtpSyncResult> _queryServer(String host, Duration timeout) async {
    RawDatagramSocket? socket;
    StreamSubscription<RawSocketEvent>? sub;
    try {
      final addresses = await InternetAddress.lookup(host).timeout(timeout);
      if (addresses.isEmpty) {
        return const NtpSyncResult(
          success: false,
          offsetMs: 0,
          message: '无法解析 NTP 服务器地址',
          code: 'badAddr',
        );
      }

      // 优先选择 IPv4；若仅有 IPv6，则绑定对应 IPv6 套接字，避免地址族不匹配抛异常。
      final target = addresses.firstWhere(
        (a) => a.type == InternetAddressType.IPv4,
        orElse: () => addresses.first,
      );
      final bindAddr = target.type == InternetAddressType.IPv6
          ? InternetAddress.anyIPv6
          : InternetAddress.anyIPv4;

      socket = await RawDatagramSocket.bind(bindAddr, 0);
      final packet = Uint8List(48);
      packet[0] = 0x1B; // LI = 0, VN = 3, Mode = 3 (Client)

      final completer = Completer<NtpSyncResult>();
      final t1Ms = DateTime.now().millisecondsSinceEpoch;
      sub = socket.listen((event) {
        if (event == RawSocketEvent.read && !completer.isCompleted) {
          final dg = socket?.receive();
          final t4Ms = DateTime.now().millisecondsSinceEpoch;
          if (dg != null && dg.data.length >= 48) {
            final parsed = _parseOffsetMs(dg.data, t1Ms, t4Ms);
            if (parsed != null) {
              completer.complete(NtpSyncResult(
                success: true,
                offsetMs: parsed,
                message: '已校准（$host，偏差 ${parsed >= 0 ? '+$parsed' : '$parsed'} ms）',
                code: 'ok',
              ));
            }
          }
        }
      });

      socket.send(packet, target, 123);
      return await completer.future.timeout(
        timeout,
        onTimeout: () => const NtpSyncResult(
          success: false,
          offsetMs: 0,
          message: 'NTP 请求超时，已保持本地时间不变',
          code: 'timeout',
        ),
      );
    } catch (_) {
      return const NtpSyncResult(
        success: false,
        offsetMs: 0,
        message: '无网络权限或连接失败，已保持本地时间不变',
        code: 'noNet',
      );
    } finally {
      await sub?.cancel();
      socket?.close();
    }
  }

  Future<NtpSyncResult> _queryHttpsDate(String url, Duration timeout) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.parse(url);
      final t1Ms = DateTime.now().millisecondsSinceEpoch;
      final req = await client.headUrl(uri).timeout(timeout);
      req.followRedirects = false;
      final resp = await req.close().timeout(timeout);
      final t4Ms = DateTime.now().millisecondsSinceEpoch;
      final dateStr = resp.headers.value(HttpHeaders.dateHeader);
      if (dateStr == null || dateStr.isEmpty) {
        return const NtpSyncResult(
          success: false,
          offsetMs: 0,
          message: 'HTTP 响应缺少 Date 头',
          code: 'fail',
        );
      }
      final parsedDate = HttpDate.parse(dateStr).toUtc();
      // 与 NTP 同样的合理年份窗口，挡掉异常代理/设备返回的畸形 Date 头。
      if (parsedDate.year < 2020 || parsedDate.year >= 2100) {
        return const NtpSyncResult(
          success: false,
          offsetMs: 0,
          message: 'HTTP Date 时间超出合理范围',
          code: 'fail',
        );
      }
      final serverTime = parsedDate;
      // HTTP Date 精度为 1 秒，取服务器整秒中点（+500ms）与本地 RTT 中点对齐。
      final serverMs = serverTime.millisecondsSinceEpoch + 500;
      final localMidMs = (t1Ms + t4Ms) ~/ 2;
      final offset = serverMs - localMidMs;
      return NtpSyncResult(
        success: true,
        offsetMs: offset,
        message: '已校准（HTTPS ${uri.host}，偏差 ${offset >= 0 ? '+$offset' : '$offset'} ms）',
        code: 'ok',
      );
    } catch (_) {
      return const NtpSyncResult(
        success: false,
        offsetMs: 0,
        message: 'HTTPS 对时失败',
        code: 'fail',
      );
    } finally {
      client.close(force: true);
    }
  }

  static int? _parseOffsetMs(Uint8List data, int t1Ms, int t4Ms) {
    if (!isValidPacket(data)) return null;
    final bd = ByteData.sublistView(data);
    final sec = bd.getUint32(40);
    final frac = bd.getUint32(44);
    final serverUnixMs =
        ((sec - _ntpEpochOffsetSeconds) * 1000) + ((frac * 1000) >> 32);
    final localMidMs = (t1Ms + t4Ms) ~/ 2;
    return serverUnixMs - localMidMs;
  }

  /// NTP 响应包合法性校验。
  ///
  /// 以前只看长度和时间戳下限，遇到服务器返回“未同步/拒绝服务（KoD）”包、
  /// 错误模式或畸形时间戳时也会拿来校时，可能把时钟一下子校歪。这里按
  /// RFC 5905 做最基本的几道检查：
  /// - LI=3（告警，时钟未同步）不能作为时间源；
  /// - 版本号应为 3/4，模式必须是 server(4)；
  /// - stratum 为 0 表示 KoD/无效，大于 15 非法；
  /// - 传输时间戳落在 2020-01-01 ~ 2100-01-01 之间，挡掉 1900/0 与溢出值。
  static bool isValidPacket(Uint8List data) {
    if (data.length < 48) return false;
    final first = data[0];
    final leap = (first >> 6) & 0x03;
    final version = (first >> 3) & 0x07;
    final mode = first & 0x07;
    if (leap == 3) return false;
    if (version != 3 && version != 4) return false;
    if (mode != 4) return false;

    final stratum = data[1];
    if (stratum == 0 || stratum > 15) return false;

    final sec = ByteData.sublistView(data).getUint32(40);
    // 2020-01-01 00:00:00 UTC 与 2100-01-01 00:00:00 UTC 的 NTP 秒。
    const minNtpSec = 3786825600;
    const maxNtpSec = 7340332800;
    if (sec < minNtpSec || sec >= maxNtpSec) return false;
    return true;
  }
}
