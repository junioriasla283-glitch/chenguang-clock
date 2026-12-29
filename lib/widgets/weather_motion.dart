import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// 动效通道：天气图标与灾害预警图标各自独立开关。
enum MotionChannel { weather, alert }

/// 天气 / 预警矢量图标的共享循环动效总线。
///
/// 整个 App 只跑一个 [Ticker]，所有图标通过 [Listenable] 复用同一条单调
/// 推进的“基准时钟”，避免主页、7 日列表、预警条、详情弹窗各自启动
/// AnimationController。
///
/// 这里刻意不直接暴露 0..1 相位：不同天气类型、不同预警等级需要不同速度，
/// 各绘制方用 `(clock * 速率) % 1` 自行派生循环相位。单调时钟不会因倍频
/// 取模在整圈回绕处产生跳变，且周期函数在 0/1 处姿态一致，循环无缝。
///
/// 天气与预警分别维护时钟、播放状态：
/// - [weatherClock] / [weatherActive] 服务天气图标；
/// - [alertClock] / [alertActive] 服务预警图标（含明暗呼吸）。
///
/// 省电策略（由宿主 [ClockScreen] 汇总后调用
/// [setWeatherActive] / [setAlertActive]）：用户关闭对应开关、省电模式、
/// 后台 / 锁屏、进入设置等子页面时立即停止并把时钟归零，图标回到静态姿态。
///
/// 在 `flutter test` 环境下即使被要求开启也不启动帧回调，避免
/// `pumpAndSettle` 因无限动画超时。
class WeatherMotion extends ChangeNotifier {
  WeatherMotion._();

  static final WeatherMotion instance = WeatherMotion._();

  /// 基准速度为 1.0 时一个完整循环的时长（毫秒）。
  static const int basePeriodMs = 4200;

  Ticker? _ticker;
  Duration? _lastElapsed;
  double _weatherClock = 0;
  double _alertClock = 0;
  bool _weatherActive = false;
  bool _alertActive = false;

  /// 天气通道累计走过的基准周期数（单调递增，停止时归零）。
  double get weatherClock => _weatherClock;

  /// 预警通道累计走过的基准周期数（单调递增，停止时归零）。
  double get alertClock => _alertClock;

  /// 任一通道是否在播放（仅表示共享 Ticker 是否应运行）。
  bool get active => _weatherActive || _alertActive;
  bool get weatherActive => _weatherActive;
  bool get alertActive => _alertActive;

  static bool get _runningInTests =>
      Platform.environment['FLUTTER_TEST'] == '1';

  /// 绑定 Ticker。宿主 State 在 initState 调用一次；不依赖 TickerProvider，
  /// 因此弹窗路由覆盖主页时共享时钟仍可继续（详情弹窗内图标也要动）。
  void ensureTicker() {
    _ticker ??= Ticker(_onTick);
  }

  void _onTick(Duration elapsed) {
    final last = _lastElapsed ?? elapsed;
    var dtMs = (elapsed - last).inMilliseconds;
    _lastElapsed = elapsed;
    // 首帧、后台恢复或异常长帧时用一个小步长兜底，避免一次跳一整圈。
    if (dtMs <= 0 || dtMs > 200) dtMs = 16;

    final advance = dtMs / basePeriodMs;
    if (_weatherActive) _weatherClock += advance;
    if (_alertActive) _alertClock += advance;
    notifyListeners();
  }

  /// 开关天气通道（设置开关 / 省电 / 前后台 / 子页面汇总后调用）。
  void setWeatherActive(bool shouldActive) =>
      _setChannel(MotionChannel.weather, shouldActive);

  /// 开关预警通道。
  void setAlertActive(bool shouldActive) =>
      _setChannel(MotionChannel.alert, shouldActive);

  void _setChannel(MotionChannel channel, bool shouldActive) {
    ensureTicker();

    if (channel == MotionChannel.weather) {
      if (_weatherActive == shouldActive && !_runningInTests) return;
      _weatherActive = shouldActive;
      if (!shouldActive) _weatherClock = 0;
    } else {
      if (_alertActive == shouldActive && !_runningInTests) return;
      _alertActive = shouldActive;
      if (!shouldActive) _alertClock = 0;
    }

    if (!_runningInTests) _refreshTicker();
    notifyListeners();
  }

  void _refreshTicker() {
    final shouldRun = _weatherActive || _alertActive;
    final ticker = _ticker;
    if (ticker == null) return;
    if (shouldRun && !ticker.isActive) {
      _lastElapsed = null;
      ticker.start();
    } else if (!shouldRun && ticker.isActive) {
      _lastElapsed = null;
      ticker.stop();
    }
  }

  /// 同时开关两个通道（进入后台 / 打开设置 / 销毁等整体停用场景）。
  void setActive(bool shouldActive) {
    setWeatherActive(shouldActive);
    setAlertActive(shouldActive);
  }

  /// 宿主销毁时仅停止帧回调；单例与监听关系保留，便于下一个页面/测试复用。
  void detach() {
    _weatherActive = false;
    _alertActive = false;
    _weatherClock = 0;
    _alertClock = 0;
    _lastElapsed = null;
    _ticker?.stop();
  }
}
