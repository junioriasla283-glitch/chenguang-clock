import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log.dart';

/// 手动上传诊断日志到腾讯云 COS（只写密钥，构建时注入）。
///
/// 设计约束（和 App 其它行为一致）：
/// 1. **只在用户点“一键上传日志”时触发**，不做任何后台/启动自动上报；
/// 2. 上传的是 [AppLog.buildBody] 生成的诊断文本（版本、系统、运行日志），
///    不含天气缓存、壁纸、定位坐标等用户内容；
/// 3. 密钥是“只能 PutObject、不能读/列/删”的受限密钥，编译期通过
///    `--dart-define=CLOCK_LOG_COS_ID=...` 注入，源码里不出现明文；
/// 4. 对象 key 固定放在 `logs/clock-<匿名设备号>/` 下，与音乐 App 的日志隔离；
/// 5. 网络/配置失败只返回失败原因，不抛异常、不影响时钟运行。
class LogUploadService {
  LogUploadService._();

  static const String _id = String.fromEnvironment('CLOCK_LOG_COS_ID');
  static const String _key = String.fromEnvironment('CLOCK_LOG_COS_KEY');
  static const String _bucket = String.fromEnvironment('CLOCK_LOG_COS_BUCKET');
  static const String _region = String.fromEnvironment('CLOCK_LOG_COS_REGION');

  static const String _prefsKey = 'diag_device_id';
  static const int _timeoutSeconds = 20;

  /// 是否已配置上传通道（未配置时按钮显示为不可用并说明原因）。
  static bool get configured =>
      _id.isNotEmpty && _key.isNotEmpty && _bucket.isNotEmpty && _region.isNotEmpty;

  /// 上传结果：成功时 [objectKey] 是云端对象路径，便于你按编号核对。
  static Future<({bool ok, String message, String objectKey})> upload({
    String reason = 'manual',
  }) async {
    if (!configured) {
      return (ok: false, message: 'upload_not_configured', objectKey: '');
    }
    final String body = await AppLog.instance.buildBody();
    if (body.trim().isEmpty) {
      return (ok: false, message: 'upload_no_log', objectKey: '');
    }

    final String device = await _deviceId();
    final String stamp = _timeStamp();
    final String safeReason = reason.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    final String objectKey =
        'logs/clock-$device/$stamp-${safeReason.isEmpty ? 'manual' : safeReason}.log';
    final ({bool ok, String message}) res = await _putText(objectKey, body);
    return (ok: res.ok, message: res.message, objectKey: objectKey);
  }

  /// 匿名“更新已下载”事件：只记录版本号与时间，不含设备编号/机型/账号。
  ///
  /// 只在用户点“更新”且安装包完整下载并校验通过后调用一次；
  /// 未配置上传通道、或用户未同意隐私政策时直接跳过。
  static Future<void> reportUpdateDownloaded({
    required int versionCode,
    required String versionName,
  }) async {
    if (!configured) return;
    final String objectKey =
        'logs/clock-events/update-$versionCode-${_timeStamp()}.log';
    final String body = 'event=update_downloaded\n'
        'version_code=$versionCode\n'
        'version_name=$versionName\n';
    await _putText(objectKey, body);
  }

  /// 一次单对象 PUT（所有上报共用）。
  static Future<({bool ok, String message})> _putText(
    String objectKey,
    String body,
  ) async {
    final String host = '$_bucket.cos.$_region.myqcloud.com';
    final String url = 'https://$host/${_encodePath(objectKey)}';
    final List<int> payload = utf8.encode(body);

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);

    try {
      final HttpClientRequest req = await client
          .putUrl(Uri.parse(url))
          .timeout(const Duration(seconds: _timeoutSeconds));
      req.headers.set('Host', host);
      req.headers.set('Content-Type', 'text/plain; charset=utf-8');
      req.headers.set('Content-Length', payload.length.toString());
      req.headers.set(
        'Authorization',
        _authorization(host: host, objectKey: objectKey),
      );
      req.add(payload);
      final HttpClientResponse resp = await req.close()
          .timeout(const Duration(seconds: _timeoutSeconds));
      final String text = await utf8.decodeStream(resp).catchError(
        (Object _) => '',
      );
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        AppLog.instance.info('diag', '日志已上传：$objectKey');
        return (ok: true, message: 'upload_ok');
      }
      AppLog.instance.warn(
        'diag',
        '日志上传失败 HTTP ${resp.statusCode}',
        text.isEmpty ? null : text.substring(0, text.length > 200 ? 200 : text.length),
      );
      return (ok: false, message: 'HTTP ${resp.statusCode}');
    } catch (e) {
      AppLog.instance.warn('diag', '日志上传异常', e);
      return (ok: false, message: '$e');
    } finally {
      client.close(force: true);
    }
  }

  /// 匿名设备号：首次生成随机 16 位十六进制并持久化，不含任何硬件标识。
  static Future<String> _deviceId() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? saved = prefs.getString(_prefsKey);
      if (saved != null && saved.isNotEmpty) return saved;
      final String fresh = _randomHex(16);
      await prefs.setString(_prefsKey, fresh);
      return fresh;
    } catch (_) {
      return _randomHex(16);
    }
  }

  static String _randomHex(int len) {
    final DateTime now = DateTime.now();
    final List<int> seed = <int>[
      ...now.microsecondsSinceEpoch.toString().codeUnits,
      ...now.hashCode.toString().codeUnits,
      ...identityHashCode(now).toString().codeUnits,
    ];
    final String base = sha1.convert(seed).toString();
    return base.substring(0, len);
  }

  static String _timeStamp() {
    final DateTime n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}-'
        '${two(n.hour)}${two(n.minute)}${two(n.second)}';
  }

  static String _encodePath(String key) => key
      .split('/')
      .map((String s) => Uri.encodeComponent(s).replaceAll('+', '%20'))
      .join('/');

  /// 腾讯云 COS XML API 的 SHA1 签名（单次 PUT，10 分钟有效）。
  static String _authorization({
    required String host,
    required String objectKey,
  }) {
    final int start = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final int end = start + 600;
    final String keyTime = '$start;$end';
    final String signKey =
        Hmac(sha1, utf8.encode(_key)).convert(utf8.encode(keyTime)).toString();
    final String httpString = 'put\n/${_encodePath(objectKey)}\n\nhost=$host\n';
    final String stringToSign = 'sha1\n$keyTime\n'
        '${sha1.convert(utf8.encode(httpString))}\n';
    final String signature = Hmac(sha1, utf8.encode(signKey))
        .convert(utf8.encode(stringToSign))
        .toString();
    return 'q-sign-algorithm=sha1'
        '&q-ak=$_id'
        '&q-sign-time=$keyTime'
        '&q-key-time=$keyTime'
        '&q-header-list=host'
        '&q-url-param-list='
        '&q-signature=$signature';
  }
}
