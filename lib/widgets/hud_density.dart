/// 顶部 HUD（天气 / 预警 / 快捷图标）在横向空间不足时的快捷入口密度。
///
/// 规则（产品确认）：
/// - 设置图标永远保留，避免拥挤时无法进入设置；
/// - 空间紧张时先隐藏「锁定」快捷图标；
/// - 天气文字与预警不换行，由天气区自身缩放/省略处理剩余宽度。
class HudDensity {
  /// 是否显示「锁定」快捷图标。
  final bool showLock;

  const HudDensity({required this.showLock});

  /// 宽度充足：锁定 + 设置都显示。
  static const HudDensity full = HudDensity(showLock: true);

  /// 空间不足：只保留设置。
  static const HudDensity settingsOnly = HudDensity(showLock: false);

  @override
  bool operator ==(Object other) =>
      other is HudDensity && other.showLock == showLock;

  @override
  int get hashCode => showLock.hashCode;
}

/// 根据可用宽度与天气缩放估算「锁定」快捷图标的显隐。
///
/// 所有宽度均为逻辑像素的线性估算：天气文字组、预警角标组、设置按钮为
/// 必须保留的“底座”，锁定按钮按余量加入。估算偏保守，真实文本略宽时由
/// 天气区的 FittedBox 等比缩小兜底，不会产生溢出。
HudDensity resolveHudDensity({
  required double availableWidth,
  required double scale,
  required bool weatherVisible,
  required bool alertVisible,

  /// 方案 A“图标 + 灾害名称”相对纯图标额外需要的横向空间（已含缩放）。
  double alertExtraWidth = 0,
  bool extrasEnabled = true,
}) {
  if (!extrasEnabled) return HudDensity.settingsOnly;

  final s = scale.clamp(0.8, 2.5);

  // 天气：城市 + 现象 + 温度 + 湿度的典型内容宽度（约 205 基准）。
  final weatherW = weatherVisible ? 205.0 * s : 0.0;
  // 预警：最多 2 个聚合图标 + 角标 / “+N”，加上方案 A 灾害名称预留。
  final alertW = alertVisible ? 66.0 * s + alertExtraWidth : 0.0;
  // 天气与预警之间、天气组与右侧按钮之间的间隔。
  final gapW = (weatherVisible || alertVisible) ? 30.0 * s : 0.0;
  // 单个图标按钮（视觉图标 16*s + 点击内边距 12）与按钮间距 8。
  final unitBtn = 16.0 * s + 20.0;

  // 设置按钮恒在；底座 = 天气 + 预警 + 间隔 + 设置。
  final baseW = weatherW + alertW + gapW + unitBtn;

  if (availableWidth >= baseW + unitBtn) {
    return HudDensity.full;
  }
  return HudDensity.settingsOnly;
}
