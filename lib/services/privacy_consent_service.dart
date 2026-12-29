import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 首次启动隐私同意状态。
///
/// - [unknown]：尚未选择，必须先展示隐私门；
/// - [accepted]：同意隐私政策与用户协议，可以发起天气/定位/对时等联网请求；
/// - [declined]：只使用不依赖网络的基础功能。
///
/// 选择结果只保存在本机。撤回同意后重新回到 [unknown]，不删除用户设置。
class PrivacyConsentService extends ChangeNotifier {
  PrivacyConsentService._();

  static final PrivacyConsentService instance = PrivacyConsentService._();

  /// 隐私政策版本。政策发生需要重新征得同意的变更时递增（v2、v3…），
  /// 同意记录按版本分键存储；旧版本的同意不会被当成新版本的同意。
  /// 当前版本对应 legal_content 的更新日期 2026-12-29（v6：新增“更新事件计数”
  /// 条款——更新包下载校验通过后，只上报版本号，不含设备号/机型/账号）。
  static const String version = 'v6';
  static const String policyDate = '2026-12-29';

  static const String _kConsent = 'privacy_consent_$version';

  /// 历史版本键，仅用于升级后清理，不再作为同意依据。
  static const List<String> _kLegacyConsentKeys = <String>[
    'privacy_consent_v1',
    'privacy_consent_v2',
    'privacy_consent_v3',
    'privacy_consent_v4',
    'privacy_consent_v5',
  ];

  bool _initialized = false;
  String _status = 'unknown';

  bool get isInitialized => _initialized;
  bool get accepted => _status == 'accepted';
  bool get declined => _status == 'declined';
  bool get unknown => !_initialized || _status == 'unknown';

  /// 是否允许联网类个人信息处理。
  ///
  /// 未初始化时仅允许单元测试直接构造页面/服务；正式启动流程会先
  /// [init]，未完成初始化前 UI 由隐私门拦截，不会进入时钟主页。
  bool get networkAllowed {
    if (!_initialized) return true;
    return accepted;
  }

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // 清理旧版本同意标记；政策版本升级后老同意不自动继承，需重新征得同意。
      for (final String key in _kLegacyConsentKeys) {
        if (prefs.containsKey(key)) {
          await prefs.remove(key);
        }
      }
      final raw = prefs.getString(_kConsent);
      if (raw == 'accepted' || raw == 'declined') {
        _status = raw!;
      } else {
        _status = 'unknown';
      }
    } catch (_) {
      // 读取失败时按“未选择”处理，由隐私门重新征得同意，避免默认放行。
      _status = 'unknown';
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> accept() => _setStatus('accepted');

  Future<void> decline() => _setStatus('declined');

  /// 撤回同意：清除同意标记并通知根组件重新显示隐私门。
  Future<void> reset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kConsent);
    } finally {
      _status = 'unknown';
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> _setStatus(String value) async {
    _status = value;
    _initialized = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kConsent, value);
    } catch (_) {
      // 内存状态已更新，当前会话按用户选择执行；持久化失败会在下次启动重新询问。
    }
  }
}
