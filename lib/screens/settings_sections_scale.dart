part of 'settings_screen.dart';

/// 设置页「_settingsScale」板块的界面代码（拆分自原 build() 的连续片段）。

extension _SettingsSectionScale on _SettingsScreenState {
/// 6. 字体缩放与夜间亮度
  List<Widget> _settingsScale({
    required Color cardBg,
    required Color fgColor,
    required Color dividerColor,
    required Color dropdownBg,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      // 6. 字体缩放与夜间亮度
      _buildSection(
        id: 'scale',
        icon: Icons.brightness_6_rounded,
        accent: const Color(0xFF60A5FA),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          ListTile(
            title: _buildSubHeader(
              Icons.format_size_rounded,
              const Color(0xFFF59E0B),
              _t('s_font_scale_label', <String, String>{
                'p': '${(_current.fontScale * 100).round()}',
              }),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: 4, bottom: 2),
                  child: Text(
                    _t('s_font_scale_sub'),
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
                Slider(
                  value: _current.fontScale.clamp(0.7, 1.3),
                  min: 0.7,
                  max: 1.3,
                  divisions: 12,
                  activeColor: fgColor,
                  onChanged: (v) => _update(
                    _current.copyWith(fontScale: v),
                  ),
                ),
              ],
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.brightness_6_rounded,
              const Color(0xFFF59E0B),
            ),
            title: Text(
              _t('s_brightness_title'),
              key: _anchorKey('brightness'),
            ),
            subtitle: _sub(_t('s_brightness_sub')),
            value: _current.useCustomBrightness,
            onChanged: (v) => _update(
              _current.copyWith(useCustomBrightness: v),
            ),
          ),
          if (_current.useCustomBrightness)
            ListTile(
              title: Text(
                _t('s_brightness_label', <String, String>{
                  'p':
                      '${(_current.brightness * 100).round()}',
                }),
              ),
              subtitle: Slider(
                value: _current.brightness.clamp(0.05, 1.0),
                min: 0.05,
                max: 1.0,
                divisions: 19,
                activeColor: fgColor,
                onChanged: (v) =>
                    _update(_current.copyWith(brightness: v)),
              ),
            ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.brightness_3_rounded,
              const Color(0xFF6366F1),
            ),
            title: Text(
              _t('s_night_auto_title'),
              key: _anchorKey('nightauto'),
            ),
            subtitle: _sub(
              _t('s_night_dim_desc', <String, String>{
                'a': _current.nightStartHour
                    .toString()
                    .padLeft(2, '0'),
                'b': _current.nightEndHour.toString().padLeft(
                  2,
                  '0',
                ),
              }),
            ),
            value: _current.nightModeEnabled,
            onChanged: (v) => _update(
              _current.copyWith(nightModeEnabled: v),
            ),
          ),
          if (_current.nightModeEnabled) ...[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
              ),
              child: Row(
                children: [
                  Text(_t('s_night_start_label')),
                  _buildHourDropdown(
                    _current.nightStartHour,
                    dropdownBg,
                    (v) {
                      _update(
                        _current.copyWith(nightStartHour: v),
                      );
                    },
                  ),
                  const SizedBox(width: 24),
                  Text(_t('s_night_end_label')),
                  _buildHourDropdown(
                    _current.nightEndHour,
                    dropdownBg,
                    (v) {
                      _update(
                        _current.copyWith(nightEndHour: v),
                      );
                    },
                  ),
                ],
              ),
            ),
            ListTile(
              title: Text(
                _t('s_night_bright_label', <String, String>{
                  'p':
                      '${(_current.nightBrightness * 100).round()}',
                }),
              ),
              subtitle: Slider(
                value: _current.nightBrightness.clamp(
                  0.05,
                  0.8,
                ),
                min: 0.05,
                max: 0.8,
                divisions: 15,
                activeColor: fgColor,
                onChanged: (v) => _update(
                  _current.copyWith(nightBrightness: v),
                ),
              ),
            ),
          ],
        ],
      ),
    ];
  }
}
