part of 'settings_screen.dart';

/// 设置页「自然灾害预警」区块（属于天气卡片，由原 wallpaper_weather 大板块拆出）。

extension _SettingsAlertSection on _SettingsScreenState {
  /// 自然灾害预警图标与预警动效
  List<Widget> _wAlert({
    required AppStrings strings,
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      thinDivider(),
      // 天气预警：独立总开关，默认开启；关闭后不请求、不打扰。
      SwitchListTile(
        secondary: _buildSubIcon(
          Icons.notifications_active_outlined,
          const Color(0xFFF97316),
        ),
        title: Text(
          strings.t('al_master'),
          key: _anchorKey('almaster'),
        ),
        subtitle: _sub(
          _current.alertEnabled
              ? strings.t('al_master_sub_on')
              : strings.t('al_master_sub_off'),
        ),
        value: _current.alertEnabled,
        onChanged: (v) =>
            _update(_current.copyWith(alertEnabled: v)),
      ),
      if (_current.alertEnabled) ...[
        thinDivider(),
        SwitchListTile(
          secondary: _buildSubIcon(
            Icons.bolt_rounded,
            const Color(0xFFFBBF24),
          ),
          title: Text(
            strings.t('w_alert_motion'),
            key: _anchorKey('alertmotion'),
          ),
          subtitle: _sub(strings.t('w_alert_motion_sub')),
          value: _current.alertMotionEnabled,
          onChanged: (v) => _update(
            _current.copyWith(alertMotionEnabled: v),
          ),
        ),
      ],
      // 预警改为与天气同行对齐的常驻图标（出现显示、解除淡出），原横幅停留/静默/回闪选项已精简移除。
      thinDivider(),
    ];
  }
}
