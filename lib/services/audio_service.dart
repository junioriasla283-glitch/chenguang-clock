import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import 'app_log.dart';

/// 秒针走秒音效与摆钟报时服务。
///
/// 修复说明：
/// 旧版使用 `PlayerMode.lowLatency`（Android SoundPool）且未在每次触发前显式
/// 复位播放器状态，导致部分机型仅响两声后静音且与秒针脱节。
/// 现改为双通道 `ReleaseMode.stop` + 播放前显式 `stop()` + 真实秒边界触发，
/// 确保长时间连续运行仍与秒针精准同步。
class AudioService {
  /// 机械款两个音：滴（高）/ 答（低），按秒奇偶交替。
  static const List<String> _mechAssets = [
    'audio/tick_mech.wav',
    'audio/tick_tock.wav',
  ];
  static const Map<int, String> _styleAssets = {
    1: 'audio/tick_quartz.wav',
    2: 'audio/tick_pocket.wav',
    3: 'audio/tick_tap.wav',
  };

  final AudioPlayer _chimePlayer = AudioPlayer();
  final AudioPlayer _tickPlayerA = AudioPlayer();
  final AudioPlayer _tickPlayerB = AudioPlayer();
  final AudioPlayer _previewPlayer = AudioPlayer();

  bool _useA = false;
  bool _tickEnabled = false;
  double _tickVolume = 0.35;
  int _tickStyle = 0;
  int _lastTickSecond = -1;
  bool _tickBusy = false;
  bool _disposed = false;
  int _previewGeneration = 0;

  AudioService() {
    unawaited(_configurePlayers());
  }

  Future<void> _configurePlayers() async {
    try {
      await Future.wait([
        _chimePlayer.setReleaseMode(ReleaseMode.stop),
        _tickPlayerA.setReleaseMode(ReleaseMode.stop),
        _tickPlayerB.setReleaseMode(ReleaseMode.stop),
        _previewPlayer.setReleaseMode(ReleaseMode.stop),
        _tickPlayerA.setPlayerMode(PlayerMode.mediaPlayer),
        _tickPlayerB.setPlayerMode(PlayerMode.mediaPlayer),
        _previewPlayer.setPlayerMode(PlayerMode.mediaPlayer),
      ]);
    } catch (e) {
      // 个别平台忽略特定模式配置，不影响默认播放。
      AppLog.instance.warn('audio', '播放器模式配置失败', e);
    }
  }

  String _assetForStyle(int style, int second) {
    if (style == 0) {
      return _mechAssets[second.isEven ? 0 : 1];
    }
    return _styleAssets[style] ?? _mechAssets[0];
  }

  Future<void> playPendulumChime() async {
    if (_disposed) return;
    try {
      await _chimePlayer.stop();
      await _chimePlayer.setReleaseMode(ReleaseMode.stop);
      await _chimePlayer.setVolume(1.0);
      await _chimePlayer.play(AssetSource('audio/pendulum_chime.wav'));
    } catch (e) {
      AppLog.instance.warn('audio', '摆钟报时音播放失败', e);
    }
  }

  /// 试听走秒音效：连续播放 2 声当前选中音效，让用户立即分辨音色。
  Future<void> previewTickStyle(
    int style, {
    double volume = 0.55,
  }) async {
    if (_disposed) return;
    final gen = ++_previewGeneration;
    final vol = volume.clamp(0.15, 1.0);
    try {
      for (int i = 0; i < 2; i++) {
        if (_disposed || gen != _previewGeneration) return;
        final player = i.isEven ? _previewPlayer : _tickPlayerB;
        final asset = _assetForStyle(style, i);
        await player.stop();
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setVolume(vol);
        await player.play(AssetSource(asset));
        if (i == 0) {
          await Future.delayed(const Duration(milliseconds: 420));
        }
      }
    } catch (e) {
      AppLog.instance.warn('audio', '走秒音效试听失败', e);
    }
  }

  /// 同步走秒开关与参数。真正发声由 [tickOnce] 在每秒节拍边界触发。
  Future<void> syncTickSound({
    required bool shouldPlay,
    required double volume,
    int style = 0,
  }) async {
    _tickEnabled = shouldPlay;
    _tickVolume = volume.clamp(0.0, 1.0);
    _tickStyle = style;
    if (!shouldPlay || _tickVolume <= 0.001) {
      _lastTickSecond = -1;
      await stopTickSound();
    }
  }

  /// 每秒节拍调用一次，播放一次短促滴答，并与 [second] 严格对齐去重。
  Future<void> tickOnce(int second) async {
    if (_disposed || !_tickEnabled || _tickVolume <= 0.001) return;
    if (second == _lastTickSecond) return;
    _lastTickSecond = second;
    if (_tickBusy) return;
    _tickBusy = true;
    try {
      final asset = _assetForStyle(_tickStyle, second);
      final player = _useA ? _tickPlayerB : _tickPlayerA;
      _useA = !_useA;
      await player.stop();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(_tickVolume);
      await player.play(AssetSource(asset));
    } catch (_) {
      // 单次播放失败不应阻塞后续每秒触发。
    } finally {
      _tickBusy = false;
    }
  }

  Future<void> stopTickSound() async {
    _tickEnabled = false;
    _lastTickSecond = -1;
    try {
      await Future.wait([
        _tickPlayerA.stop(),
        _tickPlayerB.stop(),
      ]);
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    _previewGeneration++;
    _chimePlayer.dispose();
    _tickPlayerA.dispose();
    _tickPlayerB.dispose();
    _previewPlayer.dispose();
  }
}
