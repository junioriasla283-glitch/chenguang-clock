import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/alert_service.dart';
import 'package:oled_landscape_clock/widgets/micro_alert_icon.dart';

WeatherAlert _alert(
  String id,
  AlertLevel level, {
  double distanceKm = 10,
  String? headline,
}) {
  return WeatherAlert(
    id: id,
    headline: headline ?? '某县气象台发布暴雨${level.name}预警',
    description: 'desc-$id',
    level: level,
    distanceKm: distanceKm,
  );
}

void main() {
  group('级别解析', () {
    test('type 末位编码：1 红 / 2 橙 / 3 黄 / 4 蓝', () {
      expect(AlertLevel.fromTypeCode('p0000001'), AlertLevel.red);
      expect(AlertLevel.fromTypeCode('p0000002'), AlertLevel.orange);
      expect(AlertLevel.fromTypeCode('p0000003'), AlertLevel.yellow);
      expect(AlertLevel.fromTypeCode('p0000004'), AlertLevel.blue);
      expect(AlertLevel.fromTypeCode('p0000005'), AlertLevel.white);
      expect(AlertLevel.fromTypeCode('p0011003'), AlertLevel.yellow);
    });

    test('非法 type 返回 null', () {
      expect(AlertLevel.fromTypeCode(null), isNull);
      expect(AlertLevel.fromTypeCode(''), isNull);
      expect(AlertLevel.fromTypeCode('p'), isNull);
      expect(AlertLevel.fromTypeCode('p0000009'), isNull);
    });

    test('标题兜底解析四色', () {
      expect(AlertLevel.fromHeadline('高州市气象台发布寒冷黄色预警[III级/较重]'),
          AlertLevel.yellow);
      expect(AlertLevel.fromHeadline('某地发布暴雨红色预警[I级/特别严重]'),
          AlertLevel.red);
      expect(AlertLevel.fromHeadline('某地发布台风橙色预警[II级/严重]'),
          AlertLevel.orange);
      expect(AlertLevel.fromHeadline('某地发布大风蓝色预警[IV级/一般]'),
          AlertLevel.blue);
      expect(AlertLevel.fromHeadline('某地发布台风白色预警[V级/提醒]'),
          AlertLevel.white);
    });

    test('罗马数字兜底时长的优先，II级 不会被误判成 I级', () {
      expect(AlertLevel.fromHeadline('某地发布暴雨[II级/严重]'), AlertLevel.orange);
      expect(AlertLevel.fromHeadline('某地发布暴雨[III级/较重]'), AlertLevel.yellow);
      expect(AlertLevel.fromHeadline('某地发布暴雨[IV级/一般]'), AlertLevel.blue);
      expect(AlertLevel.fromHeadline('某地发布暴雨[Ⅰ级/特别严重]'), AlertLevel.red);
      expect(AlertLevel.fromHeadline('某地发布预警'), isNull);
    });

    test('严重级别判定', () {
      expect(AlertLevel.red.isSevere, isTrue);
      expect(AlertLevel.orange.isSevere, isTrue);
      expect(AlertLevel.yellow.isSevere, isFalse);
      expect(AlertLevel.blue.isSevere, isFalse);
    });
  });

  group('省份与距离', () {
    test('深圳落在广东省候选里', () {
      final codes = AlertService.provinceCodesFor(22.54, 114.06);
      expect(codes, contains('44'));
    });

    test('北京落在北京候选里', () {
      final codes = AlertService.provinceCodesFor(39.90, 116.40);
      expect(codes, contains('11'));
    });

    test('境外坐标没有候选省份（暂不覆盖）', () {
      expect(AlertService.provinceCodesFor(51.50, -0.12), isEmpty); // 伦敦
      expect(AlertService.provinceCodesFor(35.68, 139.69), isEmpty); // 东京
    });

    test('同点距离为 0，跨城距离在合理量级', () {
      expect(AlertService.distanceKm(22.54, 114.06, 22.54, 114.06), 0);
      final shenzhenToGuangzhou =
          AlertService.distanceKm(22.54, 114.06, 23.13, 113.26);
      expect(shenzhenToGuangzhou, greaterThan(90));
      expect(shenzhenToGuangzhou, lessThan(140));
    });
  });

  group('就近选取', () {
    test('取最近 3 条，按等级从高到低排', () {
      final picked = AlertService.pickAlerts(<WeatherAlert>[
        _alert('a', AlertLevel.yellow, distanceKm: 5),
        _alert('b', AlertLevel.yellow, distanceKm: 8),
        _alert('c', AlertLevel.blue, distanceKm: 12),
        _alert('d', AlertLevel.blue, distanceKm: 40),
      ]);
      expect(picked.map((e) => e.id).toList(), ['a', 'b', 'c']);
    });

    test('远处的高等级预警不会被近处普通预警挤掉', () {
      final picked = AlertService.pickAlerts(<WeatherAlert>[
        _alert('near1', AlertLevel.yellow, distanceKm: 3),
        _alert('near2', AlertLevel.yellow, distanceKm: 4),
        _alert('near3', AlertLevel.yellow, distanceKm: 5),
        _alert('farRed', AlertLevel.red, distanceKm: 260),
      ]);
      expect(picked.first.id, 'farRed');
      expect(picked.any((e) => e.id == 'farRed'), isTrue);
    });

    test('总量上限 maxAlerts', () {
      final picked = AlertService.pickAlerts(<WeatherAlert>[
        for (var i = 0; i < 8; i++)
          _alert('x$i', AlertLevel.orange, distanceKm: i.toDouble()),
      ]);
      expect(picked.length, AlertService.maxAlerts);
    });
  });

  group('横幅状态机', () {
    const config = AlertDisplayConfig(
      enabled: true,
      normalDurationSec: 45,
      repeatIntervalMin: 10,
      silentMinutes: 30,
      onlyWhenActive: true,
    );
    final start = DateTime(2026, 12, 18, 9, 0, 0);

    test('关闭时不显示', () {
      final p = AlertPresenter(
        const AlertDisplayConfig(),
      );
      p.applyAlerts([_alert('a', AlertLevel.red)], start, present: true);
      expect(p.visible, isFalse);
      expect(p.badgeVisible, isFalse);
      expect(p.nextEventAt, isNull);
    });

    test('蓝/黄：播 45 秒后收起，不留角标，30 分钟后回闪', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.yellow)], start, present: true);
      expect(p.visible, isTrue);
      expect(p.nextEventAt, start.add(const Duration(seconds: 45)));

      p.onTimer(start.add(const Duration(seconds: 44)),
          present: true);
      expect(p.visible, isTrue);

      final hiddenAt = start.add(const Duration(seconds: 45));
      p.onTimer(hiddenAt, present: true);
      expect(p.visible, isFalse);
      expect(p.badgeVisible, isFalse);
      final repeatAt = hiddenAt.add(const Duration(minutes: 30));
      expect(p.nextEventAt, repeatAt);

      p.onTimer(repeatAt, present: true);
      expect(p.visible, isTrue);
    });

    test('橙：播 20 秒后收起留角标，10 分钟后回闪', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.orange)], start, present: true);
      expect(p.visible, isTrue);
      expect(p.nextEventAt, start.add(const Duration(seconds: 20)));

      final hiddenAt = start.add(const Duration(seconds: 20));
      p.onTimer(hiddenAt, present: true);
      expect(p.visible, isFalse);
      expect(p.badgeVisible, isTrue);
      final repeatAt = hiddenAt.add(const Duration(minutes: 10));
      expect(p.nextEventAt, repeatAt);

      p.onTimer(repeatAt, present: true);
      expect(p.visible, isTrue);
    });

    test('红：回闪比橙更勤，按统一间隔的一半', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.red)], start, present: true);
      final hiddenAt = start.add(const Duration(seconds: 20));
      p.onTimer(hiddenAt, present: true);
      expect(p.nextEventAt, hiddenAt.add(const Duration(minutes: 5)));
    });

    test('点 ✕ 本轮不再回闪，角标保留', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.red)], start, present: true);
      p.dismiss();
      expect(p.visible, isFalse);
      expect(p.badgeVisible, isTrue);
      expect(p.nextEventAt, isNull);

      // 同一批预警的下一次刷新不应该把它又弹出来。
      p.applyAlerts([_alert('a', AlertLevel.red)],
          start.add(const Duration(minutes: 15)), present: true);
      expect(p.visible, isFalse);
    });

    test('出现新预警时解除 ✕ 静默并立即播报', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.yellow)], start, present: true);
      p.dismiss();
      expect(p.visible, isFalse);

      p.applyAlerts(
        [_alert('a', AlertLevel.yellow), _alert('b', AlertLevel.orange)],
        start.add(const Duration(minutes: 2)),
        present: true,
      );
      expect(p.visible, isTrue);
      expect(p.topLevel, AlertLevel.orange);
    });

    test('无人时普通预警不自动弹，人回来补弹', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.blue)], start, present: false);
      expect(p.visible, isFalse);
      expect(p.nextEventAt, isNull);

      p.onUserActive(start.add(const Duration(minutes: 5)), present: true);
      expect(p.visible, isTrue);
    });

    test('无人时橙红仍然按周期提醒', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.red)], start, present: false);
      expect(p.visible, isTrue);
    });

    test('关掉"有人才弹"后普通预警正常展示', () {
      final p = AlertPresenter(
        const AlertDisplayConfig(
          enabled: true,
          normalDurationSec: 45,
          repeatIntervalMin: 10,
          silentMinutes: 30,
          onlyWhenActive: false,
        ),
      );
      p.applyAlerts([_alert('a', AlertLevel.blue)], start, present: false);
      expect(p.visible, isTrue);
    });

    test('预警解除后横幅与角标一起消失', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.red)], start, present: true);
      p.onTimer(start.add(const Duration(seconds: 20)), present: true);
      expect(p.badgeVisible, isTrue);

      p.applyAlerts(const <WeatherAlert>[],
          start.add(const Duration(minutes: 16)), present: true);
      expect(p.visible, isFalse);
      expect(p.badgeVisible, isFalse);
      expect(p.hasAlerts, isFalse);
      expect(p.nextEventAt, isNull);
    });

    test('展开全文后到点先收起全文，再停留一轮', () {
      final p = AlertPresenter(config);
      p.applyAlerts([_alert('a', AlertLevel.yellow)], start, present: true);
      p.toggleExpanded(start);
      expect(p.expanded, isTrue);
      expect(p.nextEventAt, start.add(AlertDisplayConfig.expandedDuration));

      p.onTimer(start.add(AlertDisplayConfig.expandedDuration),
          present: true);
      expect(p.expanded, isFalse);
      expect(p.visible, isTrue);
      expect(p.nextEventAt,
          start.add(AlertDisplayConfig.expandedDuration + const Duration(seconds: 45)));
    });
  });

  group('距离过滤（只报附近的预警）', () {
    test('普通预警超出 200 公里不展示', () {
      final picked = AlertService.pickAlerts([
        _alert('near', AlertLevel.blue, distanceKm: 12),
        _alert('far', AlertLevel.yellow, distanceKm: 260),
      ]);
      expect(picked.map((e) => e.id), contains('near'));
      expect(picked.map((e) => e.id), isNot(contains('far')));
    });

    test('橙红预警放宽到 300 公里，超过仍然丢弃', () {
      final picked = AlertService.pickAlerts([
        _alert('orange180', AlertLevel.orange, distanceKm: 180),
        _alert('red290', AlertLevel.red, distanceKm: 290),
        _alert('red420', AlertLevel.red, distanceKm: 420),
      ]);
      final ids = picked.map((e) => e.id).toList();
      expect(ids, contains('orange180'));
      expect(ids, contains('red290'));
      expect(ids, isNot(contains('red420')));
    });

    test('附近没有任何预警时返回空列表，而不是拿远处的凑数', () {
      final picked = AlertService.pickAlerts([
        _alert('a', AlertLevel.yellow, distanceKm: 900),
        _alert('b', AlertLevel.blue, distanceKm: 1200),
      ]);
      expect(picked, isEmpty);
    });
  });

  group('城市精确过滤与全品类图标映射', () {
    test('指定 targetCity 时仅保留本市预警，排除邻市气象台预警', () {
      final picked = AlertService.pickAlerts(
        [
          _alert(
            'sz_typhoon',
            AlertLevel.red,
            distanceKm: 5,
            headline: '深圳市气象台发布台风红色预警',
          ),
          _alert(
            'sz_gale',
            AlertLevel.yellow,
            distanceKm: 8,
            headline: '深圳市气象台发布大风黄色预警',
          ),
          _alert(
            'dg_rain',
            AlertLevel.orange,
            distanceKm: 32,
            headline: '东莞市气象台发布暴雨橙色预警',
          ),
          _alert(
            'hz_cold',
            AlertLevel.blue,
            distanceKm: 55,
            headline: '惠州市气象台发布寒冷蓝色预警',
          ),
        ],
        targetCity: '深圳市',
      );
      expect(picked.map((e) => e.id).toList(), ['sz_typhoon', 'sz_gale']);
    });

    test('resolveMicroAlertKind 覆盖台风/暴雨/雷电/大风/沙尘暴等全品类', () {
      expect(resolveMicroAlertKind('深圳市气象台发布超强台风红色预警'), MicroAlertKind.superTyphoon);
      expect(resolveMicroAlertKind('深圳市气象台发布台风红色预警'), MicroAlertKind.typhoon);
      expect(resolveMicroAlertKind('某地发布龙卷风红色预警'), MicroAlertKind.tornado);
      expect(resolveMicroAlertKind('某地发布海啸红色预警'), MicroAlertKind.tsunami);
      expect(resolveMicroAlertKind('某地发布地震预警'), MicroAlertKind.earthquake);
      expect(resolveMicroAlertKind('某地发布山洪橙色预警'), MicroAlertKind.flood);
      expect(resolveMicroAlertKind('某地发布雪崩黄色预警'), MicroAlertKind.avalanche);
      expect(resolveMicroAlertKind('某地发布雷暴橙色预警'), MicroAlertKind.thunderstorm);
      expect(resolveMicroAlertKind('某地发布雷电黄色预警'), MicroAlertKind.lightning);
      expect(resolveMicroAlertKind('某地发布暴雨橙色预警'), MicroAlertKind.heavyRain);
      expect(resolveMicroAlertKind('某地发布大风蓝色预警'), MicroAlertKind.gale);
      expect(resolveMicroAlertKind('某地发布沙尘暴黄色预警'), MicroAlertKind.sandstorm);
      expect(resolveMicroAlertKind('某地发布高温橙色预警'), MicroAlertKind.heatwave);
      expect(resolveMicroAlertKind('某地发布寒冷白色预警'), MicroAlertKind.cold);
      expect(resolveMicroAlertKind('某地发布冰雹橙色预警'), MicroAlertKind.hail);
      expect(resolveMicroAlertKind('某地发布暴雪黄色预警'), MicroAlertKind.blizzard);
      expect(resolveMicroAlertKind('某地发布道路结冰黄色预警'), MicroAlertKind.icing);
      expect(resolveMicroAlertKind('某地发布大雾黄色预警'), MicroAlertKind.fog);
      expect(resolveMicroAlertKind('某地发布霾橙色预警'), MicroAlertKind.haze);
      expect(resolveMicroAlertKind('某地发布霜冻蓝色预警'), MicroAlertKind.frost);
      expect(resolveMicroAlertKind('某地发布干旱黄色预警'), MicroAlertKind.drought);
      expect(resolveMicroAlertKind('某地发布森林火险红色预警'), MicroAlertKind.wildfire);
      expect(resolveMicroAlertKind('某地发布地质灾害橙色预警'), MicroAlertKind.geohazard);
      expect(resolveMicroAlertKind('某地发布未知气象预警'), MicroAlertKind.generic);
    });
  });

  group('城市级 adcode 预警通道', () {
    test('传入 adcode 时只请求该城市接口并解析结果', () async {
      Uri? requested;
      final service = AlertService(
        httpLoader: (Uri uri) async {
          requested = uri;
          return '''
{"code":0,"msg":"success","data":[
  {"id":"440300_1","headline":"深圳市气象台发布强季风蓝色预警","description":"深圳全市大风","type":"p0000004","longitude":114.086,"latitude":22.549}
]}
''';
        },
      );

      final res = await service.fetch(
        lat: 22.54,
        lon: 114.06,
        city: '深圳',
        adcode: '440300',
      );

      expect(requested?.path, '/api/map/alarm');
      expect(requested?.queryParameters['adcode'], '440300');
      expect(res.status, AlertFetchStatus.updated);
      expect(res.alerts, hasLength(1));
      expect(res.alerts.single.headline, contains('深圳'));
      expect(res.alerts.single.level, AlertLevel.blue);
    });

    test('城市接口无数据时返回 empty', () async {
      final service = AlertService(
        httpLoader: (_) async => '{"code":0,"data":[]}',
      );
      final res = await service.fetch(
        lat: 22.54,
        lon: 114.06,
        adcode: '440300',
      );
      expect(res.status, AlertFetchStatus.empty);
      expect(res.alerts, isEmpty);
    });

    test('城市接口失败时返回 networkFailed', () async {
      final service = AlertService(
        httpLoader: (_) async => null,
      );
      final res = await service.fetch(
        lat: 22.54,
        lon: 114.06,
        adcode: '440300',
      );
      expect(res.status, AlertFetchStatus.networkFailed);
    });
  });
}
