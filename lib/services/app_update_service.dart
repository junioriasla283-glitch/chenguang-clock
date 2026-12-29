import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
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

  /// 备用下载地址 1：主地址失败时自动换它重试（一般是 Gitee 附件）。
  final String apkUrlBackup;

  /// 备用下载地址 2：清单里的 apk_url_backup2（一般是 GitHub Release）。
  /// 三个地址按顺序只是“候选”，真正用哪个由下载前的实测测速决定。
  final String apkUrlBackup2;
  final int fileSize;
  final String sha256;
  final String publishedAt;
  final bool forceUpdate;

  /// 是否为“重大版本”：清单里 `important: true` 时置位。
  /// 弹窗会换成强提示文案（强烈建议升级），但仍然允许“以后再说”，不强制。
  final bool important;
  final int minSupportedCode;

  /// 清单里数组写法多给的地址（`apk_urls`），一般不用。
  final List<String> extraApkUrls;

  /// 原始更新说明：可能是字符串、字符串数组，或按语言分组的 Map。
  ///
  /// 注意：清单里这段**必须保持短**（三行以内、总字数几十个字）。
  /// 老版本（b186 及以前）的弹窗说明区会被撑高，把「立即下载」挤出屏幕，
  /// 用户就永远点不到升级按钮了。完整说明放 [notesUrl] 指向的网页。
  final Object? releaseNotes;

  /// 完整更新说明：清单里字段 `release_notes_full`，结构同 [releaseNotes]。
  ///
  /// 弹窗优先显示这份，可以写长，弹窗自带滚动、按钮固定。
  /// 老版本只认 [releaseNotes]（短摘要），所以清单里两份都得给：
  /// 短的给老客户端保命，长的给新客户端看全。
  final Object? releaseNotesFull;

  /// 更新说明网页地址（归档用），清单里字段 `notes_url`。
  final String notesUrl;

  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.fileSize,
    this.apkUrlBackup = '',
    this.apkUrlBackup2 = '',
    required this.sha256,
    required this.publishedAt,
    required this.forceUpdate,
    required this.minSupportedCode,
    required this.releaseNotes,
    this.releaseNotesFull,
    this.notesUrl = '',
    this.important = false,
    this.extraApkUrls = const <String>[],
  });

  /// 全部候选下载地址（去空、去重）。顺序只是默认顺序，
  /// 实际下载前会实测每个地址的速度再决定先用哪个。
  List<String> get apkUrls {
    final List<String> out = <String>[];
    for (final String u in <String>[
      apkUrl,
      apkUrlBackup,
      apkUrlBackup2,
      ...extraApkUrls,
    ]) {
      final String t = u.trim();
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }
    return out;
  }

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
    final rawBackup =
        asString(json['apk_url_backup'] ?? json['apkUrlBackup']).trim();
    final resolvedBackup = rawBackup.isEmpty
        ? ''
        : Uri.parse(baseUrl).resolve(rawBackup).toString();
    final rawBackup2 =
        asString(json['apk_url_backup2'] ?? json['apkUrlBackup2']).trim();
    final resolvedBackup2 = rawBackup2.isEmpty
        ? ''
        : Uri.parse(baseUrl).resolve(rawBackup2).toString();
    // 也接受数组写法 apk_urls: ["...", "..."]
    final List<String> extraUrls = <String>[];
    final Object? rawList = json['apk_urls'] ?? json['apkUrls'];
    if (rawList is List) {
      for (final Object? item in rawList) {
        final String t = asString(item).trim();
        if (t.isNotEmpty) {
          extraUrls.add(Uri.parse(baseUrl).resolve(t).toString());
        }
      }
    }

    return UpdateInfo(
      versionCode: asInt(json['version_code'] ?? json['versionCode']),
      versionName: asString(json['version_name'] ?? json['versionName']),
      apkUrl: resolvedUrl,
      apkUrlBackup: resolvedBackup,
      apkUrlBackup2: resolvedBackup2,
      fileSize: asInt(json['file_size'] ?? json['fileSize']),
      sha256: asString(json['sha256']).trim().toLowerCase(),
      publishedAt: asString(json['published_at'] ?? json['publishedAt']),
      forceUpdate: json['force_update'] == true || json['forceUpdate'] == true,
      minSupportedCode: asInt(
        json['min_supported_code'] ?? json['minSupportedCode'],
      ),
      releaseNotes: json['release_notes'] ?? json['releaseNotes'],
      releaseNotesFull: json['release_notes_full'] ?? json['releaseNotesFull'],
      notesUrl: asString(json['notes_url'] ?? json['notesUrl']).trim(),
      extraApkUrls: extraUrls,
      important: json['important'] == true ||
          json['is_important'] == true ||
          json['isImportant'] == true,
    );
  }

  /// 按当前语言取更新说明。
  ///
  /// 优先清单里的完整说明 [releaseNotesFull]，没有再退回短摘要
  /// [releaseNotes]。缺翻译时回退简体中文、英文，最后取任意非空值。
  String notesFor(String languageCode) {
    final String full = _pickNotes(releaseNotesFull, languageCode);
    if (full.isNotEmpty) return full;
    return _pickNotes(releaseNotes, languageCode);
  }

  String _pickNotes(Object? raw, String languageCode) {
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

  /// 本机 versionCode：优先用启动时从系统查到的真实值
  /// （[AppLog.appVersionCode]），查不到再退回编译期常量里的构建号。
  int get currentCode {
    if (AppLog.appVersionCode > 0) return AppLog.appVersionCode;
    final String raw = AppLog.appVersion;
    final int plus = raw.indexOf('+');
    if (plus < 0) return 0;
    return int.tryParse(raw.substring(plus + 1).trim()) ?? 0;
  }

  /// 本机版本名（不含构建号）。
  String get currentName {
    final String raw = AppLog.appVersion;
    final int plus = raw.indexOf('+');
    return plus >= 0 ? raw.substring(0, plus) : raw;
  }

  /// 是否需要更新：只看“清单里的版本是不是跟本机一致”，不做递增比较。
  ///
  /// 规则由用户定：清单永远是当前发布的最新版，点更新就下这一版；
  /// 不再要求远端构建号必须大于本机，避免改漏版本号时出现
  /// “装完还提示有新版本”的死循环，也支持回退到更稳的旧版。
  static bool needsUpdate(int remoteCode, int currentCode) =>
      remoteCode > 0 && remoteCode != currentCode;

  /// 兼容老测试/老调用：语义已并入 [needsUpdate]，仅保留名字。
  static bool isNewerCode(int remoteCode, int currentCode) =>
      needsUpdate(remoteCode, currentCode);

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

      if (needsUpdate(info.versionCode, currentCode)) {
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
  /// 提速做法：
  /// 1. 主地址走腾讯云 COS 直链（同目录下的 `.apk.bin`），明显快于 Gitee 附件；
  /// 2. 服务器支持分段（206）时开 4 路并发分块下载，每路自己写自己那一段；
  /// 3. 主流挂了自动切备用地址（Gitee），用户无感。
  ///
  /// [onProgress] 回调已下载字节与总字节（总大小未知时为 0）。
  /// [isCancelled] 返回 true 时中止并删除半成品。
  Future<File> downloadApk(
    UpdateInfo info, {
    void Function(int received, int total)? onProgress,
    bool Function()? isCancelled,
    void Function(String phase)? onPhase,
  }) async {
    final Directory? base = await getExternalStorageDirectory();
    final Directory dir = base ?? await getTemporaryDirectory();
    final target = File(
      '${dir.path}/chenguang-update-${info.versionCode}.apk',
    );

    // 只保留“清单这一版”的包：别的版本残留一律删掉，
    // 免得点更新却装到上次下载的旧文件。
    await _purgeOtherUpdateApks(dir, info.versionCode);

    // 同一版本之前已下完且校验通过：直接复用，不重复耗流量。
    if (await target.exists() &&
        info.sha256.isNotEmpty &&
        target.lengthSync() == info.fileSize) {
      final String cachedHash = await _sha256OfFile(target);
      if (cachedHash == info.sha256) return target;
    }

    if (info.apkUrls.isEmpty) {
      throw UpdateDownloadException('没有可用的下载地址');
    }
    // 国内走腾讯云、海外走 GitHub，谁快用谁：先各试一小段，按速度排序。
    // 这段要明确告诉界面“在测速”，否则用户看到 0% 会以为卡死。
    onPhase?.call('probe');
    final List<String> urls = await _rankBySpeed(
      info.apkUrls,
      isCancelled: isCancelled,
    );
    if (isCancelled?.call() ?? false) throw UpdateCancelledException();

    final _ProgressThrottle throttle = _ProgressThrottle(onProgress);
    Object? lastError;
    for (final String url in urls) {
      if (isCancelled?.call() ?? false) throw UpdateCancelledException();
      onPhase?.call('download');
      try {
        await _downloadFrom(
          url,
          target,
          info,
          throttle: throttle,
          isCancelled: isCancelled,
        );
        if (info.fileSize > 0 && target.lengthSync() != info.fileSize) {
          throw UpdateDownloadException('文件大小不完整');
        }
        onPhase?.call('verify');
        if (info.sha256.isNotEmpty) {
          final String actual = await _sha256OfFile(target);
          if (actual != info.sha256) throw UpdateChecksumException();
        }
        throttle.emit(info.fileSize, info.fileSize, force: true);
        return target;
      } catch (e) {
        await _deleteQuietly(target);
        if (e is UpdateCancelledException || e is UpdateChecksumException) {
          rethrow;
        }
        lastError = e;
        if (url != urls.last) {
          AppLog.instance.warn('update', '下载源失败，换备用地址重试', e);
        }
      }
    }
    throw UpdateDownloadException('$lastError');
  }

  /// 清掉更新目录里其他版本的安装包，只留当前清单这一版。
  Future<void> _purgeOtherUpdateApks(Directory dir, int keepCode) async {
    try {
      await for (final FileSystemEntity entity in dir.list()) {
        if (entity is! File) continue;
        final String name = entity.uri.pathSegments.last;
        if (!name.startsWith('chenguang-update-') || !name.endsWith('.apk')) {
          continue;
        }
        if (name == 'chenguang-update-$keepCode.apk') continue;
        await entity.delete();
      }
    } catch (_) {
      // 删不掉不影响下载，静默跳过。
    }
  }

  /// 实测各地址的速度，快者在前。测不动或全失败时保持原顺序。
  ///
  /// 逐个测（并发会互相抢带宽、排出来的是假数据）。速度只看“首字节之后
  /// 的传输时间”，否则握手 1 秒的延迟会把 10MB/s 和 2MB/s 的差距盖掉。
  Future<List<String>> _rankBySpeed(
    List<String> urls, {
    bool Function()? isCancelled,
  }) async {
    if (urls.length < 2) return urls;
    // 并行测速：串行的话三条线路最坏要等三份超时，界面会一直停在 0%。
    // 但也不能“等全部测完”——最慢那条能把下载白拖好几秒，
    // 所以最多等 [_probeWindow]，到点就用已经测到的结果先开下。
    final List<double?> probes = List<double?>.filled(urls.length, null);
    final List<Future<void>> pending = <Future<void>>[];
    for (int i = 0; i < urls.length; i++) {
      pending.add(
        _probeSpeed(urls[i], isCancelled: isCancelled).then((double? sc) {
          probes[i] = sc;
        }),
      );
    }
    await Future.wait(pending).timeout(_probeWindow, onTimeout: () {
      return <void>[];
    });
    if (isCancelled?.call() ?? false) throw UpdateCancelledException();
    final Map<String, double> scores = <String, double>{};
    for (int i = 0; i < urls.length; i++) {
      final double? sc = probes[i];
      if (sc != null && sc > 0) scores[urls[i]] = sc;
    }
    if (scores.length < 2) return urls;
    final List<String> ranked = scores.keys.toList()
      ..sort((String a, String b) => scores[b]!.compareTo(scores[a]!));
    for (final String u in urls) {
      if (!ranked.contains(u)) ranked.add(u);
    }
    return ranked;
  }

  /// 测试用入口：直接测某条线路的测速结果，验证“卡住也会按时返回”。
  @visibleForTesting
  Future<double?> debugProbeSpeed(String url) => _probeSpeed(url);

  /// 试拉一小段，返回“字节/毫秒”的速度分；失败或超时返回 null。
  ///
  /// 整体限时 [_probeTimeout]：以前只有建连接设了超时，服务器把数据挂着不发，
  /// 这里就会一直等下去，界面永远 0%，点取消也没反应。
  Future<double?> _probeSpeed(
    String url, {
    bool Function()? isCancelled,
  }) async {
    final double? result = await _probeSpeedOnce(
      url,
      isCancelled: isCancelled,
    ).timeout(_probeTimeout, onTimeout: () => null);
    return result;
  }

  Future<double?> _probeSpeedOnce(
    String url, {
    bool Function()? isCancelled,
  }) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4);
    final Stopwatch watch = Stopwatch()..start();
    try {
      final HttpClientRequest req = await client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 6));
      req.followRedirects = true;
      req.maxRedirects = 5;
      req.headers.set(HttpHeaders.rangeHeader, 'bytes=0-${_probeBytes - 1}');
      final HttpClientResponse res = await req.close().timeout(
            const Duration(seconds: 8),
          );
      if (res.statusCode != HttpStatus.ok &&
          res.statusCode != HttpStatus.partialContent) {
        return null;
      }
      int got = 0;
      int firstByteMs = -1;
      await for (final List<int> chunk in res) {
        if (isCancelled?.call() ?? false) return null;
        if (firstByteMs < 0) firstByteMs = watch.elapsedMilliseconds;
        got += chunk.length;
        if (got >= _probeBytes) break;
      }
      final int totalMs = watch.elapsedMilliseconds;
      if (got <= 0) return null;
      final int streamMs = totalMs - (firstByteMs < 0 ? totalMs : firstByteMs);
      return got / (streamMs <= 0 ? 1 : streamMs);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// 从单个地址下载：先试分段并发，服务器不支持分段就退回单连接。
  Future<void> _downloadFrom(
    String url,
    File target,
    UpdateInfo info, {
    required _ProgressThrottle throttle,
    bool Function()? isCancelled,
  }) async {
    final int total = info.fileSize;
    if (total >= _parallelThresholdBytes) {
      final bool done = await _downloadParallel(
        url,
        target,
        total,
        throttle: throttle,
        isCancelled: isCancelled,
      );
      if (done) return;
    }
    await _downloadSingle(
      url,
      target,
      total,
      throttle: throttle,
      isCancelled: isCancelled,
    );
  }

  /// 单连接顺序下载（服务器不支持分段时的兜底）。
  Future<void> _downloadSingle(
    String url,
    File target,
    int knownTotal, {
    required _ProgressThrottle throttle,
    bool Function()? isCancelled,
  }) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    bool sinkClosed = false;
    try {
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 20));
      request.followRedirects = true;
      request.maxRedirects = 5;
      final response = await request.close().timeout(
            const Duration(seconds: 60),
          );
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateDownloadException('HTTP ${response.statusCode}');
      }
      final int total = knownTotal > 0
          ? knownTotal
          : (response.contentLength > 0 ? response.contentLength : 0);

      final IOSink out = target.openWrite();
      sink = out;
      int received = 0;
      await for (final List<int> chunk in response.timeout(_stallTimeout)) {
        if (isCancelled?.call() ?? false) throw UpdateCancelledException();
        out.add(chunk);
        received += chunk.length;
        throttle.emit(received, total);
      }
      await out.flush();
      await out.close();
      sinkClosed = true;
    } catch (e) {
      if (!sinkClosed) {
        try {
          await sink?.close();
        } catch (_) {}
        sinkClosed = true;
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  /// 4 路分段并发下载。返回 false 表示服务器不支持分段，交给单连接兜底。
  Future<bool> _downloadParallel(
    String url,
    File target,
    int total, {
    required _ProgressThrottle throttle,
    bool Function()? isCancelled,
  }) async {
    const int segments = _parallelConnections;
    final int baseSize = total ~/ segments;
    final List<List<int>> ranges = <List<int>>[];
    for (int i = 0; i < segments; i++) {
      final int start = baseSize * i;
      final int end = (i == segments - 1) ? total - 1 : baseSize * (i + 1) - 1;
      ranges.add(<int>[start, end]);
    }

    final RandomAccessFile raf = await target.open(mode: FileMode.write);
    await raf.truncate(total);

    bool rangeUnsupported = false;
    bool aborted = false;
    bool rafClosed = false;
    Object? failure;
    int received = 0;

    Future<void> worker(List<int> range) async {
      final HttpClient client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15);
      try {
        final request = await client
            .getUrl(Uri.parse(url))
            .timeout(const Duration(seconds: 20));
        request.followRedirects = true;
        request.maxRedirects = 5;
        request.headers.set(
          HttpHeaders.rangeHeader,
          'bytes=${range[0]}-${range[1]}',
        );
        final response = await request.close().timeout(
              const Duration(seconds: 60),
            );
        if (response.statusCode == HttpStatus.ok) {
          // 服务器忽略了 Range，整包返回：放弃并发，交给单连接兜底。
          rangeUnsupported = true;
          aborted = true;
          await response.drain<void>().catchError((_) {});
          return;
        }
        if (response.statusCode != HttpStatus.partialContent) {
          throw UpdateDownloadException('HTTP ${response.statusCode}');
        }
        int pos = range[0];
        await for (final List<int> chunk in response.timeout(_stallTimeout)) {
          if (aborted || rafClosed) return;
          if (isCancelled?.call() ?? false) throw UpdateCancelledException();
          raf.setPositionSync(pos);
          raf.writeFromSync(chunk);
          pos += chunk.length;
          received += chunk.length;
          throttle.emit(received, total);
        }
        if (pos != range[1] + 1) {
          throw UpdateDownloadException('分段长度不符');
        }
      } catch (e) {
        if (!aborted) {
          aborted = true;
          failure = e;
        }
        rethrow;
      } finally {
        client.close(force: true);
      }
    }

    final List<Future<void>> jobs = ranges.map(worker).toList();
    try {
      await Future.wait(jobs, eagerError: true);
    } catch (e) {
      aborted = true;
      // 让还在跑的几路先收尾，再关文件，避免写到已关闭的句柄上。
      await Future.wait(jobs.map((f) => f.catchError((Object _) {})));
      try {
        await raf.close();
      } catch (_) {}
      rafClosed = true;
      if (rangeUnsupported) return false;
      if (failure is UpdateCancelledException) throw UpdateCancelledException();
      throw UpdateDownloadException('${failure ?? e}');
    } finally {
      if (!rafClosed) {
        try {
          await raf.close();
        } catch (_) {}
        rafClosed = true;
      }
    }
    return !rangeUnsupported;
  }

  /// 单条线路测速的整体上限。宁可少一条测速结果，也不能让界面卡住。
  static const Duration _probeTimeout = Duration(milliseconds: 1500);

  /// 下载过程中“多久没收到新数据”就认为这条线路挂了。
  static const Duration _stallTimeout = Duration(seconds: 20);

  static const int _parallelThresholdBytes = 3 * 1024 * 1024;

  /// 只试拉 64KB：够比较快慢，又不至于让用户点完下载先等几秒才见动静。
  static const int _probeBytes = 64 * 1024;

  /// 测速最多等这么久，超了就拿已经测出来的结果先用上，边下边看。
  static const Duration _probeWindow = Duration(milliseconds: 900);
  static const int _parallelConnections = 4;

  static Future<void> _deleteQuietly(File f) async {
    if (await f.exists()) {
      try {
        await f.delete();
      } catch (_) {}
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

/// 进度节流：并發下载时每秒可能回调上千次，节流到约 8 次/秒，
/// 避免 setState 把主线程拖慢、反而显得卡。
class _ProgressThrottle {
  _ProgressThrottle(this.onProgress);

  final void Function(int received, int total)? onProgress;
  final Stopwatch _watch = Stopwatch()..start();
  int _lastMs = -1000;

  void emit(int received, int total, {bool force = false}) {
    final cb = onProgress;
    if (cb == null) return;
    final int now = _watch.elapsedMilliseconds;
    if (!force && now - _lastMs < 120) return;
    _lastMs = now;
    cb(received, total);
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
