part of 'settings_screen.dart';

/// 设置页「_settingsTimeDisplay」板块的界面代码（拆分自原 build() 的连续片段）。

extension _SettingsSectionTimeDisplay on _SettingsScreenState {
/// 3. 时间显示与快捷栏
  List<Widget> _settingsTimeDisplay({
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      // 3. 时间显示与快捷栏
      _buildSection(
        id: 'quick',
        icon: Icons.tune_rounded,
        accent: const Color(0xFF14B8A6),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.schedule_rounded,
              const Color(0xFF0EA5E9),
            ),
            title: Text(_t('s_h24'), key: _anchorKey('h24')),
            subtitle: _sub(
              _current.is24Hour
                  ? _t('s_h24_current')
                  : _t('s_h12_current'),
            ),
            value: _current.is24Hour,
            onChanged: (v) =>
                _update(_current.copyWith(is24Hour: v)),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.timer_rounded,
              const Color(0xFF14B8A6),
            ),
            title: Text(
              _t('s_seconds_title'),
              key: _anchorKey('seconds'),
            ),
            subtitle: _current.powerSavingMode
                ? _sub(_t('s_seconds_hidden_power'))
                : null,
            value: _current.showSeconds,
            onChanged: _current.powerSavingMode
                ? null
                : (v) => _update(
                    _current.copyWith(showSeconds: v),
                  ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.calendar_today_rounded,
              const Color(0xFF3B82F6),
            ),
            title: _sub(_t('s_gregorian_title')),
            value: _current.showGregorianDate,
            onChanged: (v) => _update(
              _current.copyWith(showGregorianDate: v),
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.park_rounded,
              const Color(0xFF22C55E),
            ),
            title: Text(_t('s_terms_title')),
            subtitle: _sub(_t('s_terms_sub')),
            value: _current.showSolarTermAndFestival,
            onChanged: (v) => _update(
              _current.copyWith(showSolarTermAndFestival: v),
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.timelapse_rounded,
              const Color(0xFFF59E0B),
            ),
            title: Text(_t('s_year_progress_title')),
            value: _current.showYearProgress,
            onChanged: (v) => _update(
              _current.copyWith(showYearProgress: v),
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.battery_charging_full_rounded,
              const Color(0xFF84CC16),
            ),
            title: Text(_t('s_battery_title')),
            value: _current.showBattery,
            onChanged: (v) =>
                _update(_current.copyWith(showBattery: v)),
          ),
          if (_current.showBattery)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('s_battery_align_title'),
                    style: TextStyle(
                      color: subFgColor,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        avatar: const Icon(
                          Icons.format_align_left_rounded,
                          size: 16,
                        ),
                        label: Text(_t('s_align_left')),
                        selected: _current.batteryAlign == 0,
                        onSelected: (_) => _update(
                          _current.copyWith(batteryAlign: 0),
                        ),
                      ),
                      ChoiceChip(
                        avatar: const Icon(
                          Icons.format_align_center_rounded,
                          size: 16,
                        ),
                        label: Text(_t('s_align_center')),
                        selected: _current.batteryAlign == 1,
                        onSelected: (_) => _update(
                          _current.copyWith(batteryAlign: 1),
                        ),
                      ),
                      ChoiceChip(
                        avatar: const Icon(
                          Icons.format_align_right_rounded,
                          size: 16,
                        ),
                        label: Text(_t('s_align_right')),
                        selected: _current.batteryAlign == 2,
                        onSelected: (_) => _update(
                          _current.copyWith(batteryAlign: 2),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.dashboard_customize_rounded,
              const Color(0xFF06B6D4),
            ),
            title: Text(
              _t('s_quick_tools_title'),
              key: _anchorKey('quicktools'),
            ),
            subtitle: _sub(_t('s_quick_tools_sub')),
            value: _current.showQuickControls,
            onChanged: (v) => _update(
              _current.copyWith(showQuickControls: v),
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.stay_current_portrait_rounded,
              const Color(0xFF22D3EE),
            ),
            title: Text(
              _t('s_portrait_split_title'),
              key: _anchorKey('split'),
            ),
            subtitle: _sub(_t('s_portrait_split_sub')),
            value: _current.portraitSplitSeconds,
            onChanged: (v) => _update(
              _current.copyWith(portraitSplitSeconds: v),
            ),
          ),
        ],
      ),

    ];
  }
}
