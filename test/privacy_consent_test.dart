import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oled_landscape_clock/services/privacy_consent_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('首次启动为未知状态，未同意前不允许联网', () async {
    final service = PrivacyConsentService.instance;
    await service.reset();
    await service.init();

    expect(service.unknown, isTrue);
    expect(service.accepted, isFalse);
    expect(service.networkAllowed, isFalse);
  });

  test('撤回后重新进入隐私门', () async {
    final service = PrivacyConsentService.instance;

    await service.accept();
    expect(service.accepted, isTrue);
    expect(service.networkAllowed, isTrue);

    await service.init();
    expect(service.accepted, isTrue);

    await service.decline();
    expect(service.declined, isTrue);
    expect(service.networkAllowed, isFalse);

    await service.reset();
    expect(service.unknown, isTrue);
  });

  // 隐私政策升级到 v3 后，旧 v1/v2 同意都不能被继承，必须重新征得同意，
  // 同时清理旧键，避免设备上残留过期的同意记录。
  test('政策版本升级后旧版同意标记失效并被清理', () async {
    final service = PrivacyConsentService.instance;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('privacy_consent_v1', 'accepted');
    await prefs.setString('privacy_consent_v2', 'accepted');
    await prefs.remove('privacy_consent_${PrivacyConsentService.version}');

    await service.init();

    expect(service.unknown, isTrue);
    expect(service.accepted, isFalse);
    expect(prefs.containsKey('privacy_consent_v1'), isFalse);
    expect(prefs.containsKey('privacy_consent_v2'), isFalse);

    await service.accept();
    expect(
      prefs.getString('privacy_consent_${PrivacyConsentService.version}'),
      'accepted',
    );
  });

  // 首装用户点「同意」后必须立刻补一次天气素材同步，靠的就是这个回调；
  // 之前回调没挂上，首启要等整点巡检（最坏 1 小时）才会拉动态天气视频。
  test('用户点同意会立刻通知监听者，且回调里能读到已同意', () async {
    final service = PrivacyConsentService.instance;
    await service.reset();
    await service.init();

    bool notifiedAsAccepted = false;
    void listener() {
      if (service.accepted) notifiedAsAccepted = true;
    }

    service.addListener(listener);
    addTearDown(() => service.removeListener(listener));

    expect(notifiedAsAccepted, isFalse);
    await service.accept();
    expect(notifiedAsAccepted, isTrue);
    expect(service.accepted, isTrue);

    // 拒绝不应被误判成同意。
    notifiedAsAccepted = false;
    await service.decline();
    expect(notifiedAsAccepted, isFalse);
  });
}
