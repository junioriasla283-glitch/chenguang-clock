part of 'settings_screen.dart';

/// 设置页「_settingsAppearance」板块的界面代码（拆分自原 build() 的连续片段）。

extension _SettingsSectionAppearance on _SettingsScreenState {
/// 1. 外观模式与核心保护
  List<Widget> _settingsAppearance({
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      // 1. 外观模式与核心保护
      _buildSection(
        id: 'appearance',
        icon: Icons.palette_rounded,
        accent: const Color(0xFF38BDF8),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              14,
              16,
              10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSubHeader(
                  Icons.contrast_rounded,
                  const Color(0xFF38BDF8),
                  _t('s_appearance'),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(_t('s_theme_system')),
                      selected: _current.themeMode == 0,
                      onSelected: (_) => _update(
                        _current.copyWith(themeMode: 0),
                      ),
                    ),
                    ChoiceChip(
                      label: Text(_t('s_dark_oled')),
                      selected: _current.themeMode == 1,
                      onSelected: (_) => _update(
                        _current.copyWith(themeMode: 1),
                      ),
                    ),
                    ChoiceChip(
                      label: Text(_t('s_light_theme')),
                      selected: _current.themeMode == 2,
                      onSelected: (_) => _update(
                        _current.copyWith(themeMode: 2),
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
              Icons.nightlight_round,
              const Color(0xFFEF4444),
            ),
            title: Text(
              _t('s_night_title'),
              key: _anchorKey('night'),
            ),
            subtitle: _sub(_t('s_night_mode_sub')),
            value: _current.redNightVision,
            onChanged: (v) =>
                _update(_current.copyWith(redNightVision: v)),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.battery_saver_rounded,
              const Color(0xFF10B981),
            ),
            title: Text(
              _t('s_power_save_title'),
              key: _anchorKey('power'),
            ),
            subtitle: _sub(_t('s_power_save_sub')),
            value: _current.powerSavingMode,
            onChanged: (v) => _update(
              _current.copyWith(powerSavingMode: v),
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.screen_rotation_rounded,
              const Color(0xFF6366F1),
            ),
            title: Text(_t('s_rotate_title')),
            subtitle: _sub(
              _current.allowAutoRotate
                  ? _t('s_rotate_on')
                  : _t('s_rotate_off'),
            ),
            value: _current.allowAutoRotate,
            onChanged: (v) => _update(
              _current.copyWith(allowAutoRotate: v),
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.event_available_rounded,
              const Color(0xFFEC4899),
            ),
            title: Text(_t('s_countdown_title')),
            subtitle: _sub(_t('s_countdown_sub')),
            value: _current.showCountdown,
            onChanged: (v) =>
                _update(_current.copyWith(showCountdown: v)),
          ),
          if (_current.showCountdown)
            Container(
              margin: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                12,
              ),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1B1B22)
                    : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: dividerColor,
                  width: 0.7,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _countdownTitleController,
                    maxLength: 16,
                    decoration: InputDecoration(
                      labelText: _t('s_countdown_name'),
                      hintText: _t('s_countdown_hint'),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => _update(
                      _current.copyWith(countdownTitle: v),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t(
                            's_countdown_date',
                            <String, String>{
                              'd': _current.countdownDateIso,
                            },
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _pickCountdownDate,
                        icon: const Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                        ),
                        label: Text(_t('s_pick_date')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.shield_rounded,
              const Color(0xFF8B5CF6),
            ),
            title: Text(
              _t('s_burnin_title'),
              key: _anchorKey('burnin'),
            ),
            subtitle: _sub(_t('s_burnin_sub')),
            value: _current.burnInProtection,
            onChanged: (v) => _update(
              _current.copyWith(burnInProtection: v),
            ),
          ),
          if (_current.burnInProtection)
            Container(
              margin: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                12,
              ),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1B1B22)
                    : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: dividerColor,
                  width: 0.7,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSubHeader(
                    Icons.shield_moon_rounded,
                    const Color(0xFF8B5CF6),
                    _t('s_burnin_strategy_title'),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment:
                        WrapCrossAlignment.center,
                    children: [
                      for (final m in const [2, 3, 5])
                        ChoiceChip(
                          showCheckmark: false,
                          visualDensity:
                              VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize
                                  .shrinkWrap,
                          labelPadding:
                              const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                          label: Text(
                            _t(
                              's_burn_chip',
                              <String, String>{'m': '$m'},
                            ),
                            style: const TextStyle(
                              fontSize: 12.5,
                            ),
                          ),
                          selected:
                              _current
                                  .burnInIntervalMinutes ==
                              m,
                          onSelected: (_) => _update(
                            _current.copyWith(
                              burnInIntervalMinutes: m,
                            ),
                          ),
                        ),
                      Container(
                        width: 1,
                        height: 18,
                        margin: const EdgeInsets.symmetric(
                          horizontal: 2,
                        ),
                        color: dividerColor,
                      ),
                      for (final px in const [4.0, 6.0, 8.0])
                        ChoiceChip(
                          showCheckmark: false,
                          visualDensity:
                              VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize
                                  .shrinkWrap,
                          labelPadding:
                              const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                          label: Text(
                            '±${px.round()}px',
                            style: const TextStyle(
                              fontSize: 12.5,
                            ),
                          ),
                          selected:
                              (_current.burnInShiftPixels -
                                      px)
                                  .abs() <
                              0.1,
                          onSelected: (_) => _update(
                            _current.copyWith(
                              burnInShiftPixels: px,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),

    ];
  }
}
