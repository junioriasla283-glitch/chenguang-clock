import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_log.dart';
import '../widgets/micro_weather_icon.dart';
import '../widgets/weather_video_pool.dart';

/// CDN manifest 中的单段素材描述。
class WeatherClipMeta {
  final String id;
  final String weather;
  final String file;
  final int size;
  final String sha256;
  final double duration;

  const WeatherClipMeta({
    required this.id,
    required this.weather,
    required this.file,
    required this.size,
    required this.sha256,
    required this.duration,
  });

  factory WeatherClipMeta.fromJson(Map<String, dynamic> json) {
    return WeatherClipMeta(
      id: json['id'] as String,
      weather: json['weather'] as String? ?? '',
      file: json['file'] as String? ?? '${json['id']}.mp4',
      size: (json['size'] as num?)?.toInt() ?? 0,
      sha256: json['sha256'] as String? ?? '',
      duration: (json['duration'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// 云端素材清单。baseUrl 为空时只使用已缓存文件，不发起下载。
class WeatherMediaManifest {
  final int version;
  final String baseUrl;

  /// 备用线路（海外镜像等）。与 [baseUrl] 指向同一批文件，
  /// 端上启动时对各线路测速并挑最快的一条，见
  /// [WeatherMediaRepository.candidateBases]。
  final List<String> mirrors;
  final List<WeatherClipMeta> clips;

  WeatherMediaManifest({
    required this.version,
    required this.baseUrl,
    this.mirrors = const <String>[],
    required this.clips,
  }) {
    index();
  }

  factory WeatherMediaManifest.parse(String raw) {
    final Map<String, dynamic> json = jsonDecode(raw) as Map<String, dynamic>;
    final List<dynamic> list = json['clips'] as List<dynamic>? ?? const [];
    final List<dynamic> mirrorList =
        json['mirrors'] as List<dynamic>? ?? const <dynamic>[];
    return WeatherMediaManifest(
      version: (json['manifestVersion'] as num?)?.toInt() ?? 1,
      baseUrl: (json['baseUrl'] as String? ?? '').trim(),
      mirrors: mirrorList
          .whereType<String>()
          .map((String e) => e.trim())
          .where((String e) => e.isNotEmpty)
          .toList(growable: false),
      clips: list
          .map(
            (dynamic e) => WeatherClipMeta.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  late final Map<String, WeatherClipMeta> byId = <String, WeatherClipMeta>{
    for (final WeatherClipMeta c in clips) c.id: c,
  };

  late final Map<String, List<WeatherClipMeta>> byWeather =
      <String, List<WeatherClipMeta>>{}..addEntries(
        WeatherVideoPool.pools.keys.map(
          (MicroWeatherKind k) => MapEntry<String, List<WeatherClipMeta>>(
            WeatherVideoPool.weatherKey(k),
            <WeatherClipMeta>[],
          ),
        ),
      );

  WeatherClipMeta? operator [](String id) => byId[id];

  void index() {
    byId
      ..clear()
      ..addEntries(<MapEntry<String, WeatherClipMeta>>[
        for (final WeatherClipMeta c in clips)
          MapEntry<String, WeatherClipMeta>(c.id, c),
      ]);
    byWeather.clear();
    for (final WeatherClipMeta c in clips) {
      byWeather.putIfAbsent(c.weather, () => <WeatherClipMeta>[]).add(c);
    }
  }
}

/// 下载器签名：把 [url] 完整写入 [target]（调用方负责临时文件与校验）。
typedef WeatherDownloader = Future<void> Function(String url, File target);

/// 天气视频的下载、校验、本地缓存与淘汰。
///
/// - 所有片段都来自云端清单（assets/weather/manifest.json 仅作首次启动的目录），
///   下载后缓存在应用私有支持目录，无需存储权限；尚未下载或无网时停在深色底；
/// - 下载完成以文件大小与 manifest 对齐为准（sha256 由发布侧工具校验，
///   端上避免对数十 MB 视频再做一次全量哈希耗电）；
/// - 下载失败/播放损坏自动清理并重试，最多 [_maxRetry] 次；
/// - 缓存超过 [maxCacheBytes] 时按最久修改时间淘汰。
class WeatherMediaRepository extends ChangeNotifier {
  WeatherMediaRepository({
    String? baseUrlOverride,
    Directory? cacheDir,
    WeatherDownloader? downloader,
    this.maxCacheBytes = 120 * 1024 * 1024,
    HttpClient? httpClient,
  }) : _baseUrlOverride = baseUrlOverride,
       _cacheDirInjected = cacheDir,
       _downloader = downloader,
       _httpClient = httpClient;


  /// 全局单例，供 Widget 与测试使用。
  static final WeatherMediaRepository instance = WeatherMediaRepository();


  static const String cdnBaseFromBuild = String.fromEnvironment(
    'WEATHER_CDN_BASE',
  );

  /// 最近一次「云端核对成功」的自然日（yyyy-M-d）。
  /// 有它就能做到「每天自动核对一次」：同一天内重复调用直接跳过，不发请求。
  static const String _kLastCheckDay = 'clock_media_check_day';

  final String? _baseUrlOverride;
  final Directory? _cacheDirInjected;
  final WeatherDownloader? _downloader;
  final HttpClient? _httpClient;
  final int maxCacheBytes;

  Directory? _dir;
  WeatherMediaManifest? _manifest;

  /// 本次运行挑中的最快线路（为空表示还没测过）。
  String? _chosenBase;
  bool _probed = false;

  final Map<String, File> _ready = <String, File>{};
  final Set<String> _queued = <String>{};
  final Map<String, int> _retries = <String, int>{};

  /// 最近一次下载/清单请求失败的简述（供设置页自检展示）。
  String? _lastError;
  DateTime? _lastErrorAt;

  String? get lastError => _lastError;
  DateTime? get lastErrorAt => _lastErrorAt;

  /// 已下载就绪、可播放的片段数（自检弹窗口径）。全部下载完成时与总数对齐。
  int get readyClipCount => _ready.length;

  int get totalClipCount => _manifest?.clips.length ?? 0;

  /// 尚需下载的片段数：清单里还没有本地缓存的段。
  int get missingOnlineCount {
    final WeatherMediaManifest? m = _manifest;
    if (m == null) return 0;
    return m.clips
        .where((WeatherClipMeta c) => !_ready.containsKey(c.id))
        .length;
  }
  final List<String> _queue = <String>[];
  int _active = 0;
  bool _started = false;
  Future<void>? _refreshInFlight;

  WeatherMediaManifest? get manifest => _manifest;

  /// 测试用：直接注入清单与缓存目录，跳过 rootBundle/path_provider。
  Future<void> initForTest(Directory dir, WeatherMediaManifest manifest) async {
    _dir = dir;
    if (!_dir!.existsSync()) _dir!.createSync(recursive: true);
    _manifest = manifest..index();
    _scanCache();
    _started = true;
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      if (_cacheDirInjected != null) {
        _dir = _cacheDirInjected;
      } else {
        final Directory base = await getApplicationSupportDirectory();
        _dir = Directory('${base.path}/weather_pool');
      }
      if (!_dir!.existsSync()) _dir!.createSync(recursive: true);
      await _loadBundledManifest();
      _scanCache();
      notifyListeners();
      unawaited(refreshRemoteManifest());
    } catch (e, st) {
      // 目录/清单初始化失败时保持“无视频”状态，时钟主界面不受影响；
      // 但必须把 _started 复位，否则本进程内后续任何一次 start() 都会
      // 被开头的 `if (_started) return` 直接挡掉，视频永远起不来。
      _started = false;
      AppLog.instance.errorWithStack(
        'media',
        '素材仓库初始化失败，稍后重试',
        e,
        st,
      );
    }
  }

  Future<void> _loadBundledManifest() async {
    try {
      final String raw = await rootBundle.loadString(
        'assets/weather/manifest.json',
      );
      final WeatherMediaManifest loaded = WeatherMediaManifest.parse(raw)
        ..index();
      _manifest = loaded;
    } catch (_) {
      _manifest = null;
    }
  }

  /// 远端 manifest 可更新素材清单与 baseUrl；失败静默沿用本地清单。
  ///
  /// - 默认按自然日节流：当天已经核对成功过就直接返回，一次网络请求都不发，
  ///   满足「视频资源每天自动检测一次」；
  /// - [force] 为 true 时无视节流，供「素材自检」和手动刷新使用。
  Future<void> refreshRemoteManifest({bool force = false}) {
    // 复用正在进行的同一次刷新：启动流程与投放流程 await 到的是同一个结果，
    // 避免「刚发起刷新就返回，prefetchAll 拿到旧清单」的竞态。
    final Future<void>? inflight = _refreshInFlight;
    if (inflight != null) return inflight;
    final Future<void> task = _doRefreshRemoteManifest(force: force)
        .whenComplete(() {
      _refreshInFlight = null;
    });
    _refreshInFlight = task;
    return task;
  }

  Future<void> _doRefreshRemoteManifest({bool force = false}) async {
    final String? base = baseUrl;
    if (base == null || _dir == null) return;
    // 今天已经核对成功过：直接跳过，不重复联网。
    if (!force && await _checkedToday()) return;
    // 自己开的连接必须自己关：注入的 client 由调用方负责，不能在这里关掉。
    final bool ownsClient = _httpClient == null;
    final HttpClient client = _httpClient ?? HttpClient();
    try {
      // 主源拉不到（海外连国内域名常见）就换镜像再试：
      // 清单只有几 KB，多试一条线路代价很小。
      final List<String> bases = candidateBases;
      final List<String> tryBases = bases.isEmpty ? <String>[base] : bases;
      String? body;
      for (final String b in tryBases) {
        body = await _fetchManifestText(client, b);
        if (body != null) break;
      }
      if (body == null) {
        _noteError('manifest 拉取失败（各线路均不可用）');
        AppLog.instance.warn('media', '清单拉取失败：全部线路不可用');
        return;
      }
      final WeatherMediaManifest remote = WeatherMediaManifest.parse(body)
        ..index();
      // 版本保护：远端清单不许比当前清单更旧。
      final int localVersion = _manifest?.version ?? 0;
      if (remote.clips.isNotEmpty && remote.version >= localVersion) {
        _applyRemoteManifest(remote);
        // 以云端为准：清单里已经没有的片段（云端删掉的），本地文件真删。
        await pruneToManifest();
        await _markCheckedToday();
        _lastError = null;
        _lastErrorAt = null;
      }
    } catch (e) {
      // 离线或 CDN 未配置：继续使用本地清单与已缓存文件。
      AppLog.instance.warn('media', '清单拉取异常，沿用现有清单', e);
    } finally {
      if (ownsClient) client.close(force: true);
    }
  }

  /// 从某条线路取清单文本；非 200 / 超时 / 异常都返回 null。
  Future<String?> _fetchManifestText(HttpClient client, String base) async {
    try {
      final HttpClientRequest req = await client.getUrl(
        Uri.parse('$base/manifest.json'),
      );
      req.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final HttpClientResponse resp = await req.close().timeout(
        const Duration(seconds: 15),
      );
      if (resp.statusCode != 200) {
        AppLog.instance.warn(
          'media',
          '清单拉取失败 HTTP ${resp.statusCode}（${Uri.parse(base).host}）',
        );
        return null;
      }
      return await resp
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      AppLog.instance.warn('media', '清单拉取异常（${Uri.parse(base).host}）', e);
      return null;
    }
  }

  /// 用远端清单替换当前清单并重新扫描缓存。
  void _applyRemoteManifest(WeatherMediaManifest remote) {
    _manifest = remote;
    _scanCache();
    notifyListeners();
  }

  /// 测试用：直接应用一份远端 manifest 文本（模拟 CDN 刷新成功）。
  @visibleForTesting
  void applyRemoteManifestForTest(String body) {
    final WeatherMediaManifest remote = WeatherMediaManifest.parse(body)
      ..index();
    if (remote.clips.isNotEmpty) _applyRemoteManifest(remote);
  }

  /// 编译参数 > 显式注入 > 远端/本地 manifest 中的 baseUrl。
  String? get baseUrl {
    const String defined = cdnBaseFromBuild;
    if (defined.isNotEmpty) return _normalizeBase(defined);
    if (_baseUrlOverride != null && _baseUrlOverride.isNotEmpty) {
      return _normalizeBase(_baseUrlOverride);
    }
    final String? m = _manifest?.baseUrl;
    if (m != null && m.isNotEmpty) return _normalizeBase(m);
    return null;
  }

  static String _normalizeBase(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  /// 拼接片段下载地址。清单的 `file` 本身是 http(s) 绝对地址时直接使用
  /// （可用于每段指向不同对象存储/临时直链）；否则按 baseUrl 相对拼接。
  String? urlFor(WeatherClipMeta meta) => urlForBase(meta, baseUrl);

  /// 按指定线路拼接片段地址（[meta.file] 为绝对地址时忽略线路）。
  String? urlForBase(WeatherClipMeta meta, String? base) {
    final String f = meta.file;
    if (f.startsWith('http://') || f.startsWith('https://')) return f;
    if (base == null || base.isEmpty) return null;
    return '${_normalizeBase(base)}/$f';
  }

  /// 所有候选线路：主源（baseUrl）+ 清单里的 mirrors，去重保序。
  ///
  /// 主源是国内腾讯云 COS，mirrors 是海外镜像（jsDelivr 等）。
  /// 海外用户走 COS 会绕半个地球，所以下载前先测速再定线路。
  List<String> get candidateBases {
    final List<String> out = <String>[];
    void add(String? raw) {
      if (raw == null) return;
      final String u = _normalizeBase(raw.trim());
      if (u.isEmpty || out.contains(u)) return;
      out.add(u);
    }

    add(baseUrl);
    for (final String m in _manifest?.mirrors ?? const <String>[]) {
      add(m);
    }
    return out;
  }

  /// 测速样本大小：单段素材普遍 1~3MB，取 256KB 够分辨线路快慢，
  /// 又不会为了测速多耗流量。
  static const int _probeBytes = 256 * 1024;

  /// 按速度从快到慢排好的线路；只有一条时直接返回，不做多余请求。
  Future<List<String>> _orderedBases() async {
    final List<String> bases = candidateBases;
    if (bases.length < 2) return bases;
    final String? chosen = _chosenBase;
    if (_probed && chosen != null && bases.contains(chosen)) {
      return <String>[chosen, ...bases.where((String b) => b != chosen)];
    }
    final WeatherClipMeta? probeClip = _probeClip();
    if (probeClip == null) return bases;
    final Map<String, double> speed = <String, double>{};
    for (final String b in bases) {
      final double s = await _probeOne(b, probeClip);
      if (s > 0) speed[b] = s;
    }
    _probed = true;
    if (speed.isEmpty) return bases;
    final List<String> fast = speed.keys.toList()
      ..sort((String a, String b) => speed[b]!.compareTo(speed[a]!));
    final List<String> ordered = <String>[
      ...fast,
      ...bases.where((String b) => !speed.containsKey(b)),
    ];
    _chosenBase = ordered.first;
    AppLog.instance.info(
      'media',
      '线路测速：${ordered.map((String b) => '${Uri.parse(b).host}=${(speed[b] ?? 0).toStringAsFixed(0)}B/ms').join('，')}',
    );
    return ordered;
  }

  /// 测速用片段：清单里体积最小的相对路径片段（各线路都有同一个文件）。
  WeatherClipMeta? _probeClip() {
    final List<WeatherClipMeta> clips =
        _manifest?.clips ?? const <WeatherClipMeta>[];
    WeatherClipMeta? best;
    for (final WeatherClipMeta c in clips) {
      final String f = c.file;
      if (f.startsWith('http://') || f.startsWith('https://')) continue;
      if (c.size <= 0) continue;
      if (best == null || c.size < best.size) best = c;
    }
    return best;
  }

  /// 拉一小段样本量速度（字节/毫秒）。首字节之后的耗时才算，
  /// 免得把 TLS 握手那种一两百毫秒的固定开销当成线路慢。
  Future<double> _probeOne(String base, WeatherClipMeta clip) async {
    final String? url = urlForBase(clip, base);
    if (url == null) return 0;
    final bool ownsClient = _httpClient == null;
    final HttpClient client = _httpClient ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 5);
    try {
      final HttpClientRequest req = await client.getUrl(Uri.parse(url));
      req.headers.set(
        HttpHeaders.rangeHeader,
        'bytes=0-${_probeBytes - 1}',
      );
      final HttpClientResponse resp = await req.close().timeout(
        const Duration(seconds: 8),
      );
      if (resp.statusCode != 200 && resp.statusCode != 206) return 0;
      final Stopwatch sw = Stopwatch()..start();
      int bytes = 0;
      int? firstByteAt;
      await for (final List<int> chunk in resp.timeout(
        const Duration(seconds: 8),
      )) {
        firstByteAt ??= sw.elapsedMilliseconds;
        bytes += chunk.length;
        if (bytes >= _probeBytes) break;
      }
      final int ms = sw.elapsedMilliseconds - (firstByteAt ?? sw.elapsedMilliseconds);
      if (bytes < 48 * 1024 || ms <= 0) return 0;
      return bytes / ms;
    } catch (e) {
      AppLog.instance.warn('media', '线路测速失败 ${Uri.parse(base).host}', e);
      return 0;
    } finally {
      if (ownsClient) client.close(force: true);
    }
  }

  /// 线路故障后清掉测速结论，下次重新比一遍。
  void _invalidateChosenBase(String base) {
    if (_chosenBase == base) {
      _chosenBase = null;
      _probed = false;
    }
  }


  /// 某类天气当前**可播**的片段 ID：已下载就绪的缓存段。
  ///
  /// 一段都没就绪（未下载/无网/失败）时返回空列表，播放层停在深色底，
  /// 不影响时钟。按素材池顺序返回，顺序器再洗牌。
  List<String> readyIdsFor(MicroWeatherKind kind) {
    return idsFor(kind)
        .where((String id) => _ready.containsKey(id))
        .toList(growable: false);
  }

  /// 某类天气已下载就绪的文件片段。
  List<String> downloadedIdsFor(MicroWeatherKind kind) {
    return idsFor(kind)
        .where((String id) => _ready.containsKey(id))
        .toList(growable: false);
  }

  /// 某类天气当前的片段 ID 顺序：**以云端清单为准**。
  ///
  /// - 清单里该类有片段时，直接按清单顺序返回（云端新增片段无需重装 APK）；
  /// - 清单缺失/该类为空时，退回 [WeatherVideoPool] 的内置硬编码池兜底。
  List<String> idsFor(MicroWeatherKind kind) {
    final List<WeatherClipMeta>? metas =
        _manifest?.byWeather[WeatherVideoPool.weatherKey(kind)];
    if (metas == null || metas.isEmpty) return WeatherVideoPool.idsFor(kind);
    return metas.map((WeatherClipMeta c) => c.id).toList(growable: false);
  }

  /// 当前生效清单的版本号（0 表示还没有清单）。
  int get manifestVersion => _manifest?.version ?? 0;

  File? fileFor(String id) => _ready[id];

  bool isQueued(String id) => _queued.contains(id);

  /// 是否还有片段在排队/下载中（自检弹窗用它判断“还在跑”）。
  bool get busy => _queued.isNotEmpty || _active > 0;

  /// 进入某类天气时调用：把该天气**缺失**的片段排入下载队列（已有的跳过）。
  Future<void> ensureKind(MicroWeatherKind kind) async {
    if (!_started) await start();
    final WeatherMediaManifest? m = _manifest;
    if (m == null || _dir == null) return;
    final String key = WeatherVideoPool.weatherKey(kind);
    final List<WeatherClipMeta> metas =
        m.byWeather[key] ?? const <WeatherClipMeta>[];
    for (final WeatherClipMeta meta in metas) {
      if (_ready.containsKey(meta.id) || _queued.contains(meta.id)) continue;
      if (urlFor(meta) == null) continue; // 无 baseUrl 且非绝对地址：仅用缓存
      _enqueue(meta.id);
    }
  }

  void _enqueue(String id) {
    if (_queued.contains(id)) return;
    _queued.add(id);
    _queue.add(id);
    _pump();
  }

  /// 同时下载的段数。原来是 1（逐段下），首启要下几十段太慢；
  /// 改成 2 路：明显提速，又不会像全并发那样互相抢带宽。
  static const int _maxConcurrentDownloads = 2;

  void _pump() {
    while (_active < _maxConcurrentDownloads && _queue.isNotEmpty) {
      final String id = _queue.removeAt(0);
      _active++;
      unawaited(
        _downloadOne(id).whenComplete(() {
          _active--;
          _pump();
        }),
      );
    }
  }

  Future<void> _downloadOne(String id) async {
    final WeatherClipMeta? meta = _manifest?[id];
    final Directory? dir = _dir;
    final String? url = meta == null ? null : urlFor(meta);
    if (meta == null || url == null || dir == null) {
      _queued.remove(id);
      return;
    }
    final File finalFile = File('${dir.path}/${meta.id}.mp4');
    final File tmp = File('${dir.path}/${meta.id}.part');
    try {
      await _fetchClip(meta, tmp);
      final int size = await tmp.length();
      if (meta.size > 0 && size != meta.size) {
        throw const HttpException('size mismatch');
      }
      // 大小对得上仍可能是坏文件，再核对一次指纹。
      if (meta.sha256.isNotEmpty) {
        final String actual = await _sha256Of(tmp);
        if (actual.toLowerCase() != meta.sha256.toLowerCase()) {
          throw const HttpException('sha256 mismatch');
        }
      }
      if (finalFile.existsSync()) finalFile.deleteSync();
      tmp.renameSync(finalFile.path);
      _ready[id] = finalFile;
      _retries.remove(id);
      unawaited(_evictIfNeeded());
      notifyListeners();
    } catch (e) {
      if (tmp.existsSync()) {
        try {
          tmp.deleteSync();
        } catch (_) {}
      }
      final int retry = (_retries[id] ?? 0) + 1;
      _retries[id] = retry;
      _noteError('$id: $e');
      AppLog.instance.error('media', '下载失败 $id（第 $retry 次）', e);
      // 退避重试：1s / 3s / 8s，最多三次；仍失败则等下次进入该天气再试。
      if (retry <= 3) {
        const List<int> backoff = <int>[1, 3, 8];
        final int delaySec = backoff[(retry - 1).clamp(0, 2)];
        Timer(Duration(seconds: delaySec), () {
          if (!_queued.contains(id)) _enqueue(id);
        });
      }
    } finally {
      _queued.remove(id);
    }
  }

  /// 取回一段素材：按测速顺序挑线路，失败自动换下一条（国内→COS，
  /// 海外→镜像，谁快用谁；某条挂了立刻退到另一条）。
  Future<void> _fetchClip(WeatherClipMeta meta, File tmp) async {
    final String f = meta.file;
    final bool absolute =
        f.startsWith('http://') || f.startsWith('https://');
    final WeatherDownloader? custom = _downloader;
    if (custom != null) {
      final String? url = urlFor(meta);
      if (url == null) throw const HttpException('no url');
      await custom(url, tmp);
      return;
    }
    final List<String> bases = absolute
        ? const <String>['']
        : await _orderedBases();
    if (bases.isEmpty) throw const HttpException('no url');
    Object? lastError;
    for (final String base in bases) {
      final String? url = absolute ? f : urlForBase(meta, base);
      if (url == null) continue;
      try {
        if (tmp.existsSync()) tmp.deleteSync();
        await _httpDownload(url, tmp);
        return;
      } catch (e) {
        lastError = e;
        if (!absolute) _invalidateChosenBase(base);
      }
    }
    throw lastError ?? const HttpException('no url');
  }

  Future<void> _httpDownload(String url, File target) async {
    // 每次下载自己开一条连接，下载完立刻关，避免几十段素材把句柄耗光。
    final bool ownsClient = _httpClient == null;
    final HttpClient client = _httpClient ?? HttpClient();
    try {
      final HttpClientRequest req = await client.getUrl(Uri.parse(url));
      final HttpClientResponse resp = await req.close().timeout(
        const Duration(seconds: 60),
      );
      if (resp.statusCode != 200) {
        _noteError('HTTP ${resp.statusCode}');
        throw HttpException('HTTP ${resp.statusCode}');
      }
      final IOSink sink = target.openWrite();
      try {
        await resp.pipe(sink).timeout(const Duration(seconds: 60));
      } finally {
        await sink.close();
      }
    } finally {
      if (ownsClient) client.close(force: true);
    }
  }

  /// 播放器报告文件损坏：删除缓存并重试下载（最多 2 次）。
  Future<void> reportPlaybackFailure(String id) async {
    final File? f = _ready.remove(id);
    if (f != null && f.existsSync()) {
      try {
        f.deleteSync();
      } catch (_) {}
    }
    notifyListeners();
    final int retry = (_retries[id] ?? 0) + 1;
    final WeatherClipMeta? meta = _manifest?[id];
    if (retry <= 2 && meta != null && urlFor(meta) != null) {
      _retries[id] = retry;
      _enqueue(id);
    }
  }

  void _noteError(String msg) {
    _lastError = msg;
    _lastErrorAt = DateTime.now();
    notifyListeners();
  }

  Future<String> _sha256Of(File f) async {
    final Digest digest = await sha256.bind(f.openRead()).first;
    return digest.toString();
  }

  /// 把所有尚未就绪的片段排入下载队列。供首次启动预热与「素材自检」复用。
  Future<void> prefetchAll() async {
    if (!_started) await start();
    final WeatherMediaManifest? m = _manifest;
    if (m == null || _dir == null) return;
    for (final WeatherClipMeta meta in m.clips) {
      if (_ready.containsKey(meta.id) || _queued.contains(meta.id)) continue;
      if (urlFor(meta) == null) continue;
      _enqueue(meta.id);
    }
  }

  /// 设置页「素材自检」：立即返回，由弹窗监听进度；
  /// 后台刷新清单并把缺失片段全部排入队列。
  Future<void> beginSelfCheck() async {
    AppLog.instance.info('media', '素材自检开始');
    _lastError = null;
    _lastErrorAt = null;
    await start();
    // 自检是用户主动点的，跳过每天一次的节流，当场以云端为准对齐。
    await refreshRemoteManifest(force: true);
    await pruneToManifest();
    await prefetchAll();
  }

  /// 以云端清单为准，清理本机缓存里「清单上已经没有」的片段。
  ///
  /// 保留规则（缺一不可）：
  /// 1. 清单里仍然存在的片段一律保留，哪怕还没下载完（下载中的 .part 也留）；
  /// 2. 正在播放的片段跳过，避免删除播放器正读着的文件。
  /// 其余 .mp4 与残留 .part 全部删除，实现「云端删了本地也删」。
  Future<void> pruneToManifest() async {
    final Directory? dir = _dir;
    final WeatherMediaManifest? m = _manifest;
    if (dir == null || m == null || !dir.existsSync()) return;
    final Set<String> keep = <String>{
      for (final WeatherClipMeta c in m.clips) c.id,
    };
    int removed = 0;
    try {
      for (final File f in dir.listSync().whereType<File>()) {
        final String name = f.uri.pathSegments.last;
        final bool isClip = name.endsWith('.mp4');
        final bool isPart = name.endsWith('.part');
        if (!isClip && !isPart) continue;
        final String id = isClip
            ? name.substring(0, name.length - 4)
            : name.substring(0, name.length - 5);
        if (isClip && keep.contains(id)) continue;
        // 下载中的临时文件跟随队列走；队列没了就是垃圾。
        if (isPart && _queued.contains(id)) continue;
        if (_activePlayIds.contains(id)) continue;
        try {
          f.deleteSync();
          removed++;
        } catch (_) {}
        _ready.remove(id);
      }
      if (removed > 0) {
        AppLog.instance.info('media', '按云端清单清理本地残留 $removed 个');
      }
      notifyListeners();
    } catch (_) {
      // 清理失败不影响播放与后续核对。
    }
  }

  static String _todayKey() {
    final DateTime n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  Future<bool> _checkedToday() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getString(_kLastCheckDay) == _todayKey();
    } catch (_) {
      return false; // 读不到就当作没核对过，宁可多查一次。
    }
  }

  Future<void> _markCheckedToday() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLastCheckDay, _todayKey());
    } catch (_) {
      // 记录失败只会导致下次多查一次，不影响功能。
    }
  }

  void _scanCache() {
    _ready.clear();
    final Directory? dir = _dir;
    final WeatherMediaManifest? m = _manifest;
    if (dir == null || m == null || !dir.existsSync()) return;
    for (final WeatherClipMeta meta in m.clips) {
      final File f = File('${dir.path}/${meta.id}.mp4');
      if (!f.existsSync()) continue;
      if (meta.size > 0) {
        try {
          if (f.lengthSync() != meta.size) {
            f.deleteSync();
            continue;
          }
        } catch (_) {
          continue;
        }
      }
      _ready[meta.id] = f;
    }
  }

  /// LRU 淘汰：超上限时按修改时间从旧到新删除，直到低于上限的 80%。
  Future<void> _evictIfNeeded() async {
    final Directory? dir = _dir;
    if (dir == null) return;
    try {
      final List<File> files = dir
          .listSync()
          .whereType<File>()
          .where((File f) => f.path.endsWith('.mp4'))
          .toList();
      int total = files.fold<int>(0, (int s, File f) => s + f.lengthSync());
      if (total <= maxCacheBytes) return;
      files.sort(
        (File a, File b) =>
            a.statSync().modified.compareTo(b.statSync().modified),
      );
      final int target = (maxCacheBytes * 0.8).round();
      for (final File f in files) {
        if (total <= target) break;
        final String id = f.uri.pathSegments.last.replaceAll('.mp4', '');
        // 正在播放的文件不删（播放层持有句柄）。
        if (_activePlayIds.contains(id)) continue;
        final int len = f.lengthSync();
        f.deleteSync();
        _ready.remove(id);
        total -= len;
      }
    } catch (_) {
      // 淘汰失败不影响播放。
    }
  }

  /// 当前播放层持有的片段，避免淘汰正在读的文件。
  ///
  /// 交叉淡入期间**新旧两段同时被播放器持有**（AnimatedSwitcher 旧子节点
  /// 还会活 520ms），所以这里必须是集合：只保护新的那段，旧的会在淡出
  /// 中途被 LRU 删掉，表现就是切片时黑闪一下。
  final Set<String> _activePlayIds = <String>{};

  /// 当前被播放层保护的片段（只读，供测试与自检）。
  @visibleForTesting
  Set<String> get protectedPlayIds => Set<String>.unmodifiable(_activePlayIds);

  void markPlaying(String? id) => markPlayingAll(<String?>[id]);

  /// 一次登记多段“正在被播放器持有”的片段（交叉淡入时传新旧两段）。
  void markPlayingAll(Iterable<String?> ids) {
    _activePlayIds
      ..clear()
      ..addAll(ids.whereType<String>());
  }

  /// 测试用：立即跑一次 LRU 淘汰（正常由下载完成回调触发）。
  @visibleForTesting
  Future<void> debugEvictNow() => _evictIfNeeded();
}
