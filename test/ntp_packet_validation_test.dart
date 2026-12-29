import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/ntp_service.dart';

Uint8List _packet({
  int first = 0x24, // LI=0, VN=4, mode=server(4)
  int stratum = 2,
  int transmitNtpSec = 0,
}) {
  final data = Uint8List(48);
  data[0] = first;
  data[1] = stratum;
  final bd = ByteData.sublistView(data);
  bd.setUint32(40, transmitNtpSec);
  return data;
}

void main() {
  // 2026-12-22 UTC 附近的 NTP 秒（1900 纪元）。
  final nowNtpSec =
      DateTime.utc(2026, 12, 22).millisecondsSinceEpoch ~/ 1000 +
          2208988800;

  test('合法服务器响应通过基本校验', () {
    expect(NtpService.isValidPacket(_packet(transmitNtpSec: nowNtpSec)), isTrue);
  });

  test('长度不足直接拒绝', () {
    expect(NtpService.isValidPacket(Uint8List(40)), isFalse);
  });

  test('LI=3 未同步告警包拒绝', () {
    // 11 100 100 = 0xE4
    expect(
      NtpService.isValidPacket(
          _packet(first: 0xE4, transmitNtpSec: nowNtpSec)),
      isFalse,
    );
  });

  test('模式不是 server(4) 拒绝（如客户端回包）', () {
    // 00 100 011 = 0x23
    expect(
      NtpService.isValidPacket(
          _packet(first: 0x23, transmitNtpSec: nowNtpSec)),
      isFalse,
    );
  });

  test('stratum=0（KoD/无效）与 >15 拒绝', () {
    expect(
      NtpService.isValidPacket(
          _packet(stratum: 0, transmitNtpSec: nowNtpSec)),
      isFalse,
    );
    expect(
      NtpService.isValidPacket(
          _packet(stratum: 16, transmitNtpSec: nowNtpSec)),
      isFalse,
    );
  });

  test('传输时间戳在合理年份窗口外拒绝（0/1900/2100 后）', () {
    expect(NtpService.isValidPacket(_packet(transmitNtpSec: 0)), isFalse);
    expect(
      NtpService.isValidPacket(
          _packet(transmitNtpSec: 2208988800)), // 1970
      isFalse,
    );
    expect(
      NtpService.isValidPacket(
          _packet(transmitNtpSec: 7400000000)), // 2100 之后
      isFalse,
    );
  });
}
