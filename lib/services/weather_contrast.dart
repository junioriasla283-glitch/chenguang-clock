import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// 天气视频文字对比度：按片段预先分析的文字区亮度，决定时钟前景用深色还是浅色。
///
/// 视频无法在端上低成本逐帧取像素，而素材是固定且循环的，因此亮度在构建期
/// 用 ffmpeg 采样生成 `assets/weather/contrast.json`（中心/顶/底带的感知亮度）。
/// 运行时只按当前片段 ID 查表，并通过 [ChangeNotifier] 通知时钟页与背景渐变切换。
///
/// 现状（v2.9.0 起）：亮度分析仍然在跑、阈值仍然可达，但**不再用来改字色**。
/// 时钟主页按产品要求恒定使用浅色字 + 深色投影，背景恒定深色压暗遮罩，
/// 不随片段亮度、也不随系统主题切换；主题明暗只对设置菜单生效。
/// 这里的分析结果现在只作为后台数据保留，若将来要恢复自适应再启用。
class WeatherContrast extends ChangeNotifier {
  WeatherContrast._();

  static final WeatherContrast instance = WeatherContrast._();

  /// 中心带亮度阈值（0..1）。
  ///
  /// 纯数学上白字/黑字的等对比临界在 0.27 左右，但实际还有背景遮罩参与：
  /// 暗模式中部压暗约 54%，亮模式中部提亮约 35%。取 0.50 后，
  /// 临界附近的实测对比仍 >= 3.3:1（大字标准 3:1），亮片段则 >= 7:1。
  static const double lightThreshold = 0.50;

  /// id -> 中心文字带亮度。
  final Map<String, double> _center = <String, double>{};

  /// id -> 分区亮度（top/center/bottom/all），供需要分区适配时使用。
  final Map<String, Map<String, double>> _bands =
      <String, Map<String, double>>{};

  bool _loaded = false;
  String? _clipId;
  bool _lightBackground = false;

  /// 当前片段是否为“亮背景”（true 时应使用深色前景）。
  bool get lightBackground => _lightBackground;

  /// 当前片段 ID。
  String? get clipId => _clipId;

  /// 测试用：直接以 id->中心亮度 映射构造。
  @visibleForTesting
  factory WeatherContrast.forLuma(Map<String, double> center,
      {double threshold = lightThreshold}) {
    final WeatherContrast c = WeatherContrast._();
    c._center.addAll(center);
    c._thresholdOverride = threshold;
    c._loaded = true;
    return c;
  }

  double? _thresholdOverride;

  double get _threshold => _thresholdOverride ?? lightThreshold;

  /// 从 asset 加载亮度表；重复调用安全，失败时保持空表（全部按暗背景）。
  Future<void> load() async {
    if (_loaded) return;
    try {
      final String raw =
          await rootBundle.loadString('assets/weather/contrast.json');
      loadFromJsonString(raw);
    } catch (_) {
      // 清单缺失不影响播放：退回保守的深色背景 + 白字。
      _loaded = true;
    }
  }

  /// 解析亮度表 JSON（也可用于测试）。
  @visibleForTesting
  void loadFromJsonString(String raw) {
    try {
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      final Map<String, dynamic> clips =
          json['clips'] as Map<String, dynamic>? ?? const <String, dynamic>{};
      _center.clear();
      _bands.clear();
      clips.forEach((String id, dynamic value) {
        if (value is Map<String, dynamic>) {
          final double c = (value['center'] as num?)?.toDouble() ?? 0;
          _center[id] = c;
          _bands[id] = <String, double>{
            'center': c,
            'top': (value['top'] as num?)?.toDouble() ?? c,
            'bottom': (value['bottom'] as num?)?.toDouble() ?? c,
            'all': (value['all'] as num?)?.toDouble() ?? c,
          };
        } else if (value is num) {
          _center[id] = value.toDouble();
        }
      });
      final double? t = (json['lightThreshold'] as num?)?.toDouble();
      if (t != null) _thresholdOverride = t;
      _loaded = true;
      _lightBackground = isLightClip(_clipId);
    } catch (_) {
      _loaded = true;
    }
  }

  /// 某片段中心带亮度；未知返回 null。
  double? lumaFor(String id) => _center[id];

  /// 纯判定：给定中心亮度是否属于亮背景。
  bool isLightLuma(double luma) => luma >= _threshold;

  /// 某片段是否应使用深色前景；未知片段按暗背景（false）。
  bool isLightClip(String? id) {
    if (id == null) return false;
    final double? l = _center[id];
    if (l == null) return false;
    return isLightLuma(l);
  }

  /// 播放层在当前片段变化时调用。仅在明暗模式翻转时通知，避免频繁重建。
  void setClip(String? id) {
    if (id == _clipId) return;
    _clipId = id;
    final bool next = isLightClip(id);
    if (next == _lightBackground) return;
    _lightBackground = next;
    notifyListeners();
  }
}
