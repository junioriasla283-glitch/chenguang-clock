/// 按“年月日时分”去重的前台分钟触发器。
///
/// 与限制 `second <= 2` 的写法不同：即使定时器因卡顿或冷启动在该分钟
/// 第 3 秒之后才第一次执行，也能完成一次检查；同一个分钟内不会重复触发。
class MinuteTriggerGate {
  String? _lastMinuteKey;

  static String keyOf(DateTime time) =>
      '${time.year}-${time.month}-${time.day}-${time.hour}-${time.minute}';

  /// 当前时间进入一个新的分钟时返回 true，并记录该分钟。
  bool shouldTrigger(DateTime time) {
    final key = keyOf(time);
    if (key == _lastMinuteKey) return false;
    _lastMinuteKey = key;
    return true;
  }

  /// 清除已记录分钟，主要用于测试或需要强制重新评估的场景。
  void reset() => _lastMinuteKey = null;
}
