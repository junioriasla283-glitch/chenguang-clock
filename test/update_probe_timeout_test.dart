import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:oled_landscape_clock/services/app_update_service.dart';

/// 测速阶段的老 bug：服务器把连接挂着不发数据，测速就永远等下去，
/// 界面一直停在 0%，点取消也没反应。这里用一个“只接不回”的本地服务器复现，
/// 要求测速在限定时间内返回 null，而不是把整轮下载拖死。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // flutter_test 默认把所有 HttpClient 请求挡掉（假 400），
    // 这里要测真实网络行为，得把那个拦截关掉。
    HttpOverrides.global = null;
  });

  test('服务器接了不回应：测速 3 秒左右返回 null，不无限等待', () async {
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    // 收到请求就挂着，既不给响应头也不关连接。
    server.listen((HttpRequest request) {});
    addTearDown(() => server.close(force: true));

    final Stopwatch watch = Stopwatch()..start();
    final double? speed = await AppUpdateService.instance.debugProbeSpeed(
      'http://127.0.0.1:${server.port}/chenguang.apk.bin',
    );
    watch.stop();

    expect(speed, isNull);
    expect(
      watch.elapsed.inSeconds,
      lessThanOrEqualTo(6),
      reason: '测速没有按时放弃，仍会把界面卡在 0%',
    );
  });

  test('正常返回数据的线路：测速能拿到速度分', () async {
    final HttpServer server = await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    server.listen((HttpRequest request) async {
      request.response.statusCode = HttpStatus.ok;
      request.response.add(List<int>.filled(65536, 7));
      await request.response.close();
    });
    addTearDown(() => server.close(force: true));

    final double? speed = await AppUpdateService.instance.debugProbeSpeed(
      'http://127.0.0.1:${server.port}/chenguang.apk.bin',
    );
    expect(speed, isNotNull);
    expect(speed!, greaterThan(0));
  });
}
