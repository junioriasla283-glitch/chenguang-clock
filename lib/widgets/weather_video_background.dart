import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/app_log.dart';
import '../services/weather_contrast.dart';
import '../services/weather_media_repository.dart';
import 'micro_weather_icon.dart';
import 'weather_video_pool.dart';

/// 实拍天气视频动态壁纸（v2.2：视频按需下载，不打包进 APK）。
///
/// - 按 [MicroWeatherKind] 从 [WeatherMediaRepository] 的本地缓存取片，
///   池内随机轮播、避免连续重复，放完一轮再重排；
/// - 当前天气的片段未下载完时保持深色底（时钟仍正常显示），下载完成自动开播；
/// - 静音、单路播放；换片用短交叉淡入，旧片段过渡结束立即释放；
/// - 视频上层叠加纵向压暗渐变，保证 OLED 彩色时钟文字的对比度；
/// - 播放失败自动删除坏文件、重下并跳到下一段；
/// - [animated] 为 false（省电模式）时停在首帧，不持续解码播放。
class WeatherVideoBackground extends StatelessWidget {
  final MicroWeatherKind kind;
  final bool animated;

  /// 是否以黑白灰呈现（实时饱和度降为 0）。
  final bool grayscale;

  const WeatherVideoBackground({
    super.key,
    required this.kind,
    this.animated = true,
    this.grayscale = false,
  });

  /// Rec.709 饱和度矩阵：[s]=1 为原色（单位矩阵），[s]=0 为亮度灰度。
  @visibleForTesting
  static List<double> saturationMatrix(double s) {
    const lr = 0.2126;
    const lg = 0.7152;
    const lb = 0.0722;
    final om = 1 - s;
    return <double>[
      lr * om + s, lg * om, lb * om, 0, 0, //
      lr * om, lg * om + s, lb * om, 0, 0, //
      lr * om, lg * om, lb * om + s, 0, 0, //
      0, 0, 0, 1, 0,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ColoredBox(
        color: const Color(0xFF05070D),
        child: Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: grayscale ? 0.0 : 1.0),
              duration: Duration(milliseconds: animated ? 480 : 0),
              curve: Curves.easeInOutCubic,
              builder: (context, saturation, child) => ColorFiltered(
                colorFilter: ColorFilter.matrix(saturationMatrix(saturation)),
                child: child,
              ),
              child: _WeatherVideoStage(
                kind: kind,
                animated: animated,
              ),
            ),
            // 文字压暗/提亮层：明暗随当前片段亮度联动（见 _AdaptiveWeatherScrim），
            // 与时钟前景黑白切换配套，保证顶部信息、中央数字、日期都有对比。
            const _AdaptiveWeatherScrim(),
          ],
        ),
      ),
    );
  }
}

/// 素材池轮播 + 下载仓库桥接。
class _WeatherVideoStage extends StatefulWidget {
  final MicroWeatherKind kind;
  final bool animated;

  const _WeatherVideoStage({
    required this.kind,
    required this.animated,
  });

  @override
  State<_WeatherVideoStage> createState() => _WeatherVideoStageState();
}

class _WeatherVideoStageState extends State<_WeatherVideoStage> {
  late final WeatherMediaRepository _repo = WeatherMediaRepository.instance;
  late final WeatherClipSequencer _sequencer = WeatherClipSequencer(
    poolOf: (MicroWeatherKind k) => _repo.readyIdsFor(k),
  );

  MicroWeatherKind? _kind;
  String? _clipId;
  int _seenManifestVersion = 0;
  Timer? _fallbackTimer;
  bool _advancedThisClip = false;
  int _consecutiveFailures = 0;

  /// 交叉淡入期间旧片段还会被播放器读 520ms，这段时间必须继续保护它，
  /// 否则素材下载完成触发的 LRU 淘汰会把旧文件删掉，画面黑闪一下。
  Timer? _releasePrevTimer;

  /// AnimatedSwitcher 的过渡时长 + 一点余量。
  static const Duration _fadeWindow = Duration(milliseconds: 620);

  @override
  void initState() {
    super.initState();
    _kind = widget.kind;
    _repo.addListener(_onRepoChanged);
    unawaited(WeatherContrast.instance.load());
    unawaited(_repo.start().then((_) async {
      if (!mounted) return;
      _seenManifestVersion = _repo.manifestVersion;
      await _repo.ensureKind(_kind!);
      _sync(kindChanged: true);
    }));
    _armFallbackTimer();
  }

  @override
  void didUpdateWidget(covariant _WeatherVideoStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.kind != _kind) {
      _kind = widget.kind;
      _advancedThisClip = false;
      _consecutiveFailures = 0;
      _clipId = null;
      unawaited(_repo.ensureKind(_kind!));
      _sync(kindChanged: true);
      _armFallbackTimer();
      return;
    }
    if (widget.animated && !oldWidget.animated) {
      _armFallbackTimer();
    } else if (!widget.animated) {
      _fallbackTimer?.cancel();
      _fallbackTimer = null;
    }
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    _fallbackTimer?.cancel();
    _releasePrevTimer?.cancel();
    super.dispose();
  }

  /// 登记“正在播”的片段：传给 [previous] 时，旧片段在淡出窗口内继续受保护，
  /// 窗口结束自动只保护当前这段，避免长期占着淘汰名额。
  void _markPlaying({String? current, String? previous}) {
    _releasePrevTimer?.cancel();
    _releasePrevTimer = null;
    if (previous == null || previous == current) {
      _repo.markPlaying(current);
      return;
    }
    _repo.markPlayingAll(<String?>[current, previous]);
    _releasePrevTimer = Timer(_fadeWindow, () {
      if (!mounted) return;
      _repo.markPlaying(_clipId);
    });
  }

  void _onRepoChanged() {
    if (!mounted) return;
    // 云端清单换新（版本号变化）时，把该类天气新增的片段重新排进下载队列，
    // 这样以后只在云端加素材、装旧包的用户也能自动补到新片段。
    final int version = _repo.manifestVersion;
    if (version != _seenManifestVersion) {
      _seenManifestVersion = version;
      unawaited(_repo.ensureKind(_kind!));
    }
    _sync();
  }

  /// 根据仓库下载状态决定当前该播哪段：
  /// - 当前片段仍在缓存中：保持不动；
  /// - 天气切换/当前片段失效：从已就绪池中重新取；
  /// - 一段都没下好：显示深色底，等仓库通知。
  void _sync({bool kindChanged = false}) {
    final MicroWeatherKind kind = _kind!;
    final List<String> ready = _repo.readyIdsFor(kind);
    final String? current = _clipId;
    final bool hasCacheFile =
        current != null && (_repo.fileFor(current)?.existsSync() ?? false);
    final bool currentPlayable =
        current != null && ready.contains(current) && hasCacheFile;

    if (currentPlayable && !kindChanged) {
      _markPlaying(current: current);
      return;
    }
    if (ready.isEmpty) {
      if (_clipId != null && mounted) {
        setState(() => _clipId = null);
      }
      _markPlaying();
      return;
    }

    String next;
    if (kindChanged || current == null) {
      next = _sequencer.enter(kind);
    } else {
      try {
        next = _sequencer.advance(kind);
      } catch (_) {
        next = ready.first;
      }
    }
    _advancedThisClip = false;
    _consecutiveFailures = 0;
    // 换片走交叉淡入：旧片段在这次过渡结束前仍被播放器读，必须一起保护。
    _markPlaying(current: next, previous: current);
    if (mounted) setState(() => _clipId = next);
    _armFallbackTimer();
  }

  void _advanceIfNeeded() {
    if (!mounted || !widget.animated || _advancedThisClip) return;
    final MicroWeatherKind kind = _kind!;
    final List<String> ready = _repo.readyIdsFor(kind);
    if (ready.length <= 1) return; // 只有一段时由播放器自身循环。
    _advancedThisClip = true;
    String next;
    try {
      next = _sequencer.advance(kind);
    } catch (_) {
      return;
    }
    if (next == _clipId) return;
    _markPlaying(current: next, previous: _clipId);
    setState(() => _clipId = next);
    _armFallbackTimer();
  }

  Future<void> _onClipFailed() async {
    if (!mounted || _clipId == null) return;
    if (_consecutiveFailures >= 3) return;
    _consecutiveFailures++;
    final String bad = _clipId!;
    AppLog.instance.warn('player', '片段播放失败，已删除并重下：$bad');
    await _repo.reportPlaybackFailure(bad);
    // 仓库删除后会 notify -> _sync 自动改选或等待重下；这里不重复切。
  }

  void _armFallbackTimer() {
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    if (!widget.animated) return;
    _fallbackTimer = Timer(const Duration(seconds: 10), () {
      _advancedThisClip = false;
      _advanceIfNeeded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? id = _clipId;
    // 片段变化后把亮度模式上报给时钟前景（帧后通知，避免在 build 中触发重建）。
    if (WeatherContrast.instance.clipId != id) {
      final String? reported = id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) WeatherContrast.instance.setClip(reported);
      });
    }
    final String? filePath = id == null ? null : _repo.fileFor(id)?.path;
    final String? source = filePath;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 520),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: source == null
          ? const SizedBox.expand(key: ValueKey<String>('weather-empty'))
          : _VideoLayer(
              key: ValueKey<String>(source),
              filePath: filePath,
              animated: widget.animated,
              onNearlyDone: _advanceIfNeeded,
              onFailed: _onClipFailed,
            ),
    );
  }
}

class _VideoLayer extends StatefulWidget {
  /// 本地缓存文件路径。
  final String? filePath;

  final bool animated;
  final VoidCallback? onNearlyDone;
  final VoidCallback? onFailed;

  const _VideoLayer({
    super.key,
    required this.filePath,
    required this.animated,
    this.onNearlyDone,
    this.onFailed,
  });

  @override
  State<_VideoLayer> createState() => _VideoLayerState();
}

/// 天气视频是否允许主动播放/恢复：必须在前台且未开启省电模式。
@visibleForTesting
bool weatherVideoShouldPlay({
  required bool animated,
  required bool appForeground,
}) =>
    animated && appForeground;

class _VideoLayerState extends State<_VideoLayer> with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _ready = false;
  /// 同一片段播放失败只记一次日志，避免刷屏。
  bool _playErrorLogged = false;
  bool _appForeground = true;
  bool _resumeQueued = false;
  bool _notifiedNearlyDone = false;

  bool get _shouldPlay =>
      mounted &&
      weatherVideoShouldPlay(
        animated: widget.animated,
        appForeground: _appForeground,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  Future<void> _open() async {
    final VideoPlayerOptions options = VideoPlayerOptions(mixWithOthers: true);
    final VideoPlayerController controller = VideoPlayerController.file(
      File(widget.filePath!),
      videoPlayerOptions: options,
    );
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.addListener(_onPlayerValueChanged);
      if (_shouldPlay) await controller.play();
      _playErrorLogged = false; // 播放正常后重置，下次真失败还会记。
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      AppLog.instance.warn('player', '片段加载失败', e);
      if (mounted) setState(() => _ready = false);
      await controller.dispose();
      if (identical(_controller, controller)) _controller = null;
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onFailed?.call();
        });
      }
    }
  }

  void _onPlayerValueChanged() {
    if (!mounted) return;
    final VideoPlayerController? c = _controller;
    if (c == null) return;
    final VideoPlayerValue v = c.value;
    if (v.isInitialized &&
        !_notifiedNearlyDone &&
        v.duration > Duration.zero &&
        v.duration - v.position <= const Duration(milliseconds: 700)) {
      _notifiedNearlyDone = true;
      widget.onNearlyDone?.call();
      return;
    }
    if (!_shouldPlay || _resumeQueued) return;
    if (!v.isInitialized || v.isPlaying) return;
    _resumeQueued = true;
    scheduleMicrotask(() {
      _resumeQueued = false;
      unawaited(_ensurePlaying());
    });
  }

  Future<void> _ensurePlaying() async {
    if (!_shouldPlay) return;
    final VideoPlayerController? c = _controller;
    if (c == null || !c.value.isInitialized || c.value.isPlaying) return;
    try {
      await c.play();
    } catch (e) {
      // 同一片段反复重试失败只记一次，避免日志刷屏。
      if (!_playErrorLogged) {
        _playErrorLogged = true;
        AppLog.instance.warn('player', '恢复播放失败', e);
      }
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!_shouldPlay) return;
    final VideoPlayerController? d = _controller;
    if (d != null && d.value.isInitialized && !d.value.isPlaying) {
      try {
        await d.play();
      } catch (e) {
        if (!_playErrorLogged) {
          _playErrorLogged = true;
          AppLog.instance.warn('player', '二次恢复播放失败', e);
        }
      }
    }
  }

  @override
  void didUpdateWidget(covariant _VideoLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.animated) {
      final VideoPlayerController? c = _controller;
      if (c != null && c.value.isInitialized) c.pause();
    } else if (!oldWidget.animated) {
      unawaited(_ensurePlaying());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appForeground = true;
      unawaited(_ensurePlaying());
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _appForeground = false;
      final VideoPlayerController? c = _controller;
      if (c != null && c.value.isInitialized) c.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.removeListener(_onPlayerValueChanged);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VideoPlayerController? c = _controller;
    if (!_ready || c == null || !c.value.isInitialized) {
      return const SizedBox.expand();
    }
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: c.value.size.width,
          height: c.value.size.height,
          child: VideoPlayer(c),
        ),
      ),
    );
  }
}

/// 覆盖在天气视频上的文字对比渐变层。
///
/// 只压「顶部状态行」和「底部日期行」两条窄带，中间大片（时钟区域）几乎不压，
/// 视频该多亮就多亮。历史版本这里是一条从 69% 黑到 54% 黑的全屏渐变，
/// 整段素材都会被压暗一半，是“视频普遍发暗”的主因。
class _AdaptiveWeatherScrim extends StatelessWidget {
  const _AdaptiveWeatherScrim();

  /// 上/下窄带压暗，中间留透。数值经过实机截图抽样：
  /// 顶部 35%、底部 42%，中间两档只有 4%～10%。
  static const List<double> _stops = <double>[0.0, 0.20, 0.42, 0.72, 1.0];
  static const List<Color> _colors = <Color>[
    Color(0x59000000),
    Color(0x1A000000),
    Color(0x0A000000),
    Color(0x14000000),
    Color(0x6B000000),
  ];

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: _stops,
          colors: _colors,
        ),
      ),
    );
  }
}
