import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log.dart';

/// 分发渠道开关。
///
/// - `official`（默认）：官网/私聊等自分发安装包，启用应用内下载更新；
/// - `store`：应用商店上架包，更新走商店自身通道，App 内不显示自建更新。
///
/// 构建商店包时加：
/// `flutter build apk --release --dart-define=DISTRIBUTION=store ...`
class UpdateChannel {
  const UpdateChannel._();

  static const String value = String.fromEnvironment(
    'DISTRIBUTION',
    defaultValue: 'official',
  );

  static bool get isStore => value == 'store';

  static bool get isOfficial => !isStore;
}

/// 云端更新清单地址。
///
/// 放在现有素材桶的独立前缀 `chenguang-release/` 下，和天气素材、
/// manifest.json 隔开，避免被素材同步逻辑扫到。可用
/// `--dart-define=UPDATE_MANIFEST_URL=...` 指向测试地址。
class UpdateConfig {
  const UpdateConfig._();

  static const String defaultManifestUrl =
      'https://oled-clock-media-1567795587.cos.ap-guangzhou.myqcloud.com/'
      'chenguang-release/version.json';

  static const String manifestUrl = String.fromEnvironment(
    'UPDATE_MANIFEST_URL',
    defaultValue: defaultManifestUrl,
  );
}

/// 云端 version.json 描述的一个可发布版本。
class UpdateInfo {
  final int versionCode;
  final String versionName;
  final String apkUrl;
  final int fileSize;
  final String sha256;
  final String publishedAt;
  final bool forceUpdate;

  /// 是否为“重大版本”：清单里 `important: true` 时置位。
  /// 弹窗会换成强提示文案（强烈建议升级），但仍然允许“以后再说”，不强制。
  final bool important;
  final int minSupportedCode;

  /// 原始更新说明：可能是字符串、字符串数组，或按语言分组的 Map。
  final Object? releaseNotes;

  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.fileSize,
    required this.sha256,
    required this.publishedAt,
    required this.forceUpdate,
    required this.minSupportedCode,
    required this.releaseNotes,
    this.important = false,
  });

  factory UpdateInfo.fromJson(
    Map<String, dynamic> json, {
    required String baseUrl,
  }) {
    int asInt(Object? v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse('$v') ?? 0;
    }

    String asString(Object? v) => v == null ? '' : '$v';

    final rawUrl = asString(json['apk_url'] ?? json['apkUrl']).trim();
    final resolvedUrl =
        rawUrl.isEmpty ? '' : Uri.parse(baseUrl).resolve(rawUrl).toString();

    return UpdateInfo(
      versionCode: asInt(json['version_code'] ?? json['versionCode']),
      versionName: asString(json['version_name'] ?? json['versionName']),
      apkUrl: resolvedUrl,
      fileSize: asInt(json['file_size'] ?? json['fileSize']),
      sha256: asString(json['sha256']).trim().toLowerCase(),
      publishedAt: asString(json['published_at'] ?? json['publishedAt']),
      forceUpdate: json['force_update'] == true || json['forceUpdate'] == true,
      minSupportedCode: asInt(
        json['min_supported_code'] ?? json['minSupportedCode'],
      ),
      releaseNotes: json['release_notes'] ?? json['releaseNotes'],
      important: json['important'] == true ||
          json['is_important'] == true ||
          json['isImportant'] == true,
    );
  }

  /// 按当前语言取更新说明，缺翻译时回退简体中文、英文，最后取任意非空值。
  String notesFor(String languageCode) {
    final Object? raw = releaseNotes;
    if (raw == null) return '';

    String asText(Object? v) {
      if (v == null) return '';
      if (v is String) return v.trim();
      if (v is List) {
        return v
            .map((Object? e) => '$e'.trim())
            .where((String s) => s.isNotEmpty)
            .join('\n');
      }
      return '$v'.trim();
    }

    if (raw is Map) {
      final String base = languageCode.split('_').first;
      final List<String> candidates = <String>[
        languageCode,
        languageCode.replaceAll('_', '-'),
        base,
        'zh',
        'zh-CN',
        'en',
      ];
      for (final key in candidates) {
        final text = asText(raw[key]);
        if (text.isNotEmpty) return text;
      }
      for (final Object? v in raw.values) {
        final text = asText(v);
        if (text.isNotEmpty) return text;
      }
      return '';
    }

    return asText(raw);
  }
}

enum UpdateStatus {
  /// 云端有更高版本。
  available,

  /// 本机已是最新。
  upToDate,

  /// 云端还没有有效清单（例如尚未发布过 version.json / 404）。
  unavailable,

  /// 网络或解析错误。
  failure,
}

class UpdateCheckResult {
  final UpdateStatus status;
  final UpdateInfo? info;
  final String? error;

  const UpdateCheckResult(this.status, {this.info, this.error});
}

/// 清单 HTTP 响应（便于测试注入假实现）。
class ManifestResponse {
  final int statusCode;
  final String body;

  const ManifestResponse(this.statusCode, this.body);
}

typedef ManifestFetcher = Future<ManifestResponse> Function(String url);

class UpdateCancelledException implements Exception {
  @override
  String toString() => 'download cancelled';
}

class UpdateChecksumException implements Exception {
  @override
  String toString() => 'sha256 mismatch';
}

class UpdateDownloadException implements Exception {
  final String message;
  UpdateDownloadException(this.message);

  @override
  String toString() => message;
}

/// 更新相关的本地偏好：自动检查开关、当天被“以后再说”压住的版本、
/// 静默检查的自然日节流。独立于 ClockSettings，避免动到时钟设置大模型。
class UpdatePrefs {
  static const String _kAutoCheck = 'update_auto_check_v1';
  static const String _kLastSilentDate = 'update_last_silent_date_v1';

  /// “以后再说”改为按天生效：记录被压的版本号 + 日期，跨天自动失效。
  static const String _kSnoozeCode = 'update_snooze_code_v2';
  static const String _kSnoozeDate = 'update_snooze_date_v2';

  const UpdatePrefs();

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<bool> autoCheckEnabled() async {
    final p = await _prefs;
    return p.getBool(_kAutoCheck) ?? true;
  }

  Future<void> setAutoCheck(bool value) async {
    final p = await _prefs;
    await p.setBool(_kAutoCheck, value);
  }

  /// 当天是否已对这个版本点过“以后再说”。
  /// 规则：只压今天，明天首次打开照旧提醒；换到更高版本号也立即重新提醒。
  Future<bool> snoozedToday(int code) async {
    final p = await _prefs;
    if (p.getInt(_kSnoozeCode) != code) return false;
    return p.getString(_kSnoozeDate) == _dateKey(DateTime.now());
  }

  /// 记录“今天先不更新”，只对当天有效。
  Future<void> snoozeToday(int code) async {
    final p = await _prefs;
    await p.setInt(_kSnoozeCode, code);
    await p.setString(_kSnoozeDate, _dateKey(DateTime.now()));
  }

  /// 静默检查按自然日节流：当天已尝试过就不再自动请求。
  /// 返回 true 表示今天还没检查过，并顺手打上标记。
  Future<bool> claimSilentCheckToday() async {
    final p = await _prefs;
    final today = _dateKey(DateTime.now());
    if (p.getString(_kLastSilentDate) == today) return false;
    await p.setString(_kLastSilentDate, today);
    return true;
  }

  static String _dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// 检测新版本、下载并校验 APK。安装动作走 [ApkInstaller]。
class AppUpdateService {
  AppUpdateService._();

  static final AppUpdateService instance = AppUpdateService._();

  static const UpdatePrefs prefs = UpdatePrefs();

  /// 本机 versionCode，取自 AppLog.appVersion（形如 `2.16.0+173`）。
  int get currentCode {
    const raw = AppLog.appVersion;
    final plus = raw.indexOf('+');
    if (plus < 0) return 0;
    return int.tryParse(raw.substring(plus + 1).trim()) ?? 0;
  }

  /// 本机版本名（不含构建号）。
  String get currentName {
    const raw = AppLog.appVersion;
    final plus = raw.indexOf('+');
    return plus >= 0 ? raw.substring(0, plus) : raw;
  }

  /// 纯版本比较：远端 code 是否比本机新。单独抽出方便单测。
  static bool isNewerCode(int remoteCode, int currentCode) =>
      remoteCode > currentCode;

  Future<UpdateCheckResult> check({ManifestFetcher? fetcher}) async {
    final ManifestFetcher fetch = fetcher ?? _defaultFetch;
    try {
      final url = _withCacheBust(UpdateConfig.manifestUrl);
      final resp = await fetch(url);

      if (resp.statusCode == HttpStatus.notFound) {
        return const UpdateCheckResult(UpdateStatus.unavailable);
      }
      if (resp.statusCode != HttpStatus.ok) {
        return UpdateCheckResult(
          UpdateStatus.failure,
          error: 'HTTP ${resp.statusCode}',
        );
      }

      final dynamic decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic>) {
        return const UpdateCheckResult(
          UpdateStatus.failure,
          error: 'manifest is not a JSON object',
        );
      }

      final info = UpdateInfo.fromJson(
        decoded,
        baseUrl: UpdateConfig.manifestUrl,
      );
      if (info.versionCode <= 0 || info.apkUrl.isEmpty) {
        // 清单存在但还没填有效版本，按“暂未发布”处理，不报错打扰用户。
        return const UpdateCheckResult(UpdateStatus.unavailable);
      }

      if (isNewerCode(info.versionCode, currentCode)) {
        return UpdateCheckResult(UpdateStatus.available, info: info);
      }
      return const UpdateCheckResult(UpdateStatus.upToDate);
    } catch (e) {
      AppLog.instance.warn('update', '检查更新失败', e);
      return UpdateCheckResult(UpdateStatus.failure, error: '$e');
    }
  }

  /// 下载 APK 到应用私有外部目录，边下边写；完成后校验大小与 SHA-256。
  ///
  /// [onProgress] 回调已下载字节与总字节（总大小未知时为 0）。
  /// [isCancelled] 返回 true 时中止并删除半成品。
  Future<File> downloadApk(
    UpdateInfo info, {
    void Function(int received, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final Directory? base = await getExternalStorageDirectory();
    final Directory dir = base ?? await getTemporaryDirectory();
    final target = File(
      '${dir.path}/chenguang-update-${info.versionCode}.apk',
    );

    // 同一版本之前已下完且校验通过：直接复用，不重复耗流量。
    if (await target.exists() &&
        info.sha256.isNotEmpty &&
        target.lengthSync() == info.fileSize) {
      final String cachedHash = await _sha256OfFile(target);
      if (cachedHash == info.sha256) return target;
    }

    final HttpClient client = HttpClient();
    IOSink? sink;
    bool sinkClosed = false;
    Future<void> closeSink() async {
      if (!sinkClosed) {
        sinkClosed = true;
        try {
          await sink?.close();
        } catch (_) {}
      }
    }

    try {
      final request = await client
          .getUrl(Uri.parse(info.apkUrl))
          .timeout(const Duration(seconds: 20));
      request.followRedirects = true;
      final response = await request.close().timeout(
            const Duration(seconds: 60),
          );

      if (response.statusCode != HttpStatus.ok) {
        throw UpdateDownloadException('HTTP ${response.statusCode}');
      }

      final int total = info.fileSize > 0
          ? info.fileSize
          : (response.contentLength > 0 ? response.contentLength : 0);

      // 用 final 局部变量承接 sink：await 之后 Dart 不会保留对可变
      // `sink` 的非空类型提升，直接用 sink! 又容易在异常路径空指针。
      final IOSink out = target.openWrite();
      sink = out;
      int received = 0;

      await for (final List<int> chunk in response) {
        if (isCancelled?.call() ?? false) {
          throw UpdateCancelledException();
        }
        out.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }

      await out.flush();
      await out.close();
      sinkClosed = true;

      if (info.fileSize > 0 && target.lengthSync() != info.fileSize) {
        throw UpdateDownloadException('文件大小不完整');
      }

      if (info.sha256.isNotEmpty) {
        final actual = await _sha256OfFile(target);
        if (actual != info.sha256) {
          throw UpdateChecksumException();
        }
      }

      return target;
    } catch (e) {
      // 任何失败/取消都关掉句柄并清掉半成品，避免留下损坏的 APK。
      await closeSink();
      if (await target.exists()) {
        try {
          await target.delete();
        } catch (_) {}
      }
      if (e is UpdateCancelledException ||
          e is UpdateChecksumException ||
          e is UpdateDownloadException) {
        rethrow;
      }
      throw UpdateDownloadException('$e');
    } finally {
      client.close(force: true);
    }
  }

  static Future<String> _sha256OfFile(File file) async {
    final Digest digest = await file.openRead().transform(sha256).first;
    return digest.toString();
  }

  static String _withCacheBust(String url) {
    final sep = url.contains('?') ? '&' : '?';
    return '$url${sep}_t=${DateTime.now().millisecondsSinceEpoch}';
  }

  static Future<ManifestResponse> _defaultFetch(String url) async {
    final client = HttpClient();
    try {
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 12));
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close().timeout(
            const Duration(seconds: 12),
          );
      final body = await response.transform(utf8.decoder).join();
      return ManifestResponse(response.statusCode, body);
    } finally {
      client.close(force: true);
    }
  }
}

/// 调起系统安装器；Android 8+ 需要“安装未知应用”权限。
class ApkInstaller {
  const ApkInstaller();

  static const MethodChannel _channel = MethodChannel(
    'com.chenguang.clock/apk_install',
  );

  /// 是否已允许安装未知应用（低版本系统恒为 true）。
  Future<bool> canInstallUnknown() async {
    try {
      return await _channel.invokeMethod<bool>('canInstallUnknown') ?? true;
    } catch (_) {
      return true;
    }
  }

  /// 跳到本应用的“安装未知应用”授权页。
  Future<void> openUnknownSourcesSettings() async {
    try {
      await _channel.invokeMethod<void>('openInstallSettings');
    } catch (e) {
      AppLog.instance.warn('update', '打开未知来源设置失败', e);
    }
  }

  /// 拉起 APK 安装。
  ///
  /// 返回 true 表示已直接拉起系统安装器；false 表示还没授权，
  /// 原生侧已记下待装路径并跳转到授权页，用户授权返回后会自动续装。
  Future<bool> install(String apkPath) async {
    try {
      return await _channel.invokeMethod<bool>(
            'installApk',
            <String, String>{'path': apkPath},
          ) ??
          false;
    } catch (e) {
      AppLog.instance.error('update', '拉起安装器失败', e);
      return false;
    }
  }
}
