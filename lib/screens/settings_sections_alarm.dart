part of 'settings_screen.dart';

/// 设置页「_settingsAlarm」板块的界面代码（拆分自原 build() 的连续片段）。

extension _SettingsSectionAlarm on _SettingsScreenState {
/// 8. 闹钟与整点报时
  List<Widget> _settingsAlarm({
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Color dropdownBg,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      // 8. 闹钟与整点报时
      _buildSection(
        id: 'alarm',
        icon: Icons.notifications_active_rounded,
        accent: const Color(0xFF10B981),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          ListTile(
            leading: _buildSubIcon(
              Icons.alarm_rounded,
              const Color(0xFF10B981),
            ),
            title: Text(
              _t('s_alarm1_row', <String, String>{
                't':
                    '${_current.alarm1Hour.toString().padLeft(2, '0')}:${_current.alarm1Minute.toString().padLeft(2, '0')}',
              }),
            ),
            subtitle: _sub(_t('s_alarm_row_sub')),
            onTap: () => _pickAlarmTime(1),
            trailing: Switch(
              value: _current.alarm1Enabled,
              onChanged: (v) => _update(
                _current.copyWith(alarm1Enabled: v),
              ),
            ),
          ),
          thinDivider(),
          ListTile(
            leading: _buildSubIcon(
              Icons.alarm_add_rounded,
              const Color(0xFF06B6D4),
            ),
            title: Text(
              _t('s_alarm2_row', <String, String>{
                't':
                    '${_current.alarm2Hour.toString().padLeft(2, '0')}:${_current.alarm2Minute.toString().padLeft(2, '0')}',
              }),
            ),
            subtitle: _sub(_t('s_alarm_row_sub')),
            onTap: () => _pickAlarmTime(2),
            trailing: Switch(
              value: _current.alarm2Enabled,
              onChanged: (v) => _update(
                _current.copyWith(alarm2Enabled: v),
              ),
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.vibration_rounded,
              const Color(0xFF10B981),
            ),
            title: Text(_t('s_hourly_vibrate_title')),
            subtitle: _sub(_t('s_hourly_vibrate_sub')),
            value: _current.hourlyVibrate,
            onChanged: (v) =>
                _update(_current.copyWith(hourlyVibrate: v)),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.notifications_active_rounded,
              const Color(0xFFF59E0B),
            ),
            title: Text(
              _t('s_chime_full_title'),
              key: _anchorKey('chime'),
            ),
            subtitle: _sub(_t('s_chime_time_desc')),
            value: _current.hourlyChime,
            onChanged: (v) {
              _update(_current.copyWith(hourlyChime: v));
              if (v) {
                widget.audioService.playPendulumChime();
              }
            },
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.record_voice_over_rounded,
              const Color(0xFF38BDF8),
            ),
            title: Text(
              _t('s_voice_hourly_title'),
              key: _anchorKey('hourly'),
            ),
            subtitle: _sub(
              _t('s_voice_hours_desc', <String, String>{
                'a': _current.voiceStartHour
                    .toString()
                    .padLeft(2, '0'),
                'b': _current.voiceEndHour.toString().padLeft(
                  2,
                  '0',
                ),
              }),
            ),
            value: _current.hourlyVoice,
            onChanged: (v) =>
                _update(_current.copyWith(hourlyVoice: v)),
          ),
          if (_current.hourlyVoice || _current.hourlyChime)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                4,
                16,
                12,
              ),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_t('s_voice_start_label')),
                      _buildHourDropdown(
                        _current.voiceStartHour,
                        dropdownBg,
                        (v) {
                          _update(
                            _current.copyWith(
                              voiceStartHour: v,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_t('s_voice_end_label')),
                      _buildHourDropdown(
                        _current.voiceEndHour,
                        dropdownBg,
                        (v) {
                          _update(
                            _current.copyWith(
                              voiceEndHour: v,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: () => widget.audioService
                        .playPendulumChime(),
                    icon: const Icon(
                      Icons.notifications_active_rounded,
                      size: 18,
                    ),
                    label: Text(_t('s_test_chime')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        widget.voiceService.speakTime(
                          DateTime.now(),
                          is24Hour: _current.is24Hour,
                          languageCode: _current.languageCode,
                          followSystemLanguage:
                              _current.voiceFollowSystem,
                          allowOnlineFallback:
                              _current.voiceOnlineFallback,
                        ),
                    icon: const Icon(
                      Icons.volume_up_outlined,
                      size: 18,
                    ),
                    label: Text(_t('s_test_voice')),
                  ),
                ],
              ),
            ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.volume_up_rounded,
              const Color(0xFFEC4899),
            ),
            title: Text(_t('s_tick_title')),
            subtitle: _sub(_t('s_tick_sub')),
            value: _current.tickSoundEnabled,
            onChanged: (v) => _update(
              _current.copyWith(tickSoundEnabled: v),
            ),
          ),
          if (_current.tickSoundEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                10,
              ),
              child: Row(
                children: [
                  Text(
                    _t('s_tick_volume_label', <
                      String,
                      String
                    >{
                      'p':
                          '${(_current.tickSoundVolume * 100).round()}',
                    }),
                    style: TextStyle(
                      color: subFgColor,
                      fontSize: 12.5,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _current.tickSoundVolume.clamp(
                        0.0,
                        1.0,
                      ),
                      min: 0.0,
                      max: 1.0,
                      onChanged: (v) => _update(
                        _current.copyWith(tickSoundVolume: v),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_current.tickSoundEnabled) ...[
            thinDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _t('s_tick_style_label'),
                      style: TextStyle(
                        color: subFgColor,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  DropdownButton<int>(
                    value: _current.tickSoundStyle,
                    dropdownColor: dropdownBg,
                    underline: const SizedBox.shrink(),
                    borderRadius: BorderRadius.circular(12),
                    items: List.generate(
                      _SettingsScreenState._tickStyleKeys.length,
                      (i) {
                        return DropdownMenuItem<int>(
                          value: i,
                          child: Text(_t(_SettingsScreenState._tickStyleKeys[i])),
                        );
                      },
                    ),
                    onChanged: (v) {
                      if (v != null) {
                        _update(
                          _current.copyWith(
                            tickSoundStyle: v,
                          ),
                        );
                        widget.audioService.previewTickStyle(
                          v,
                          volume: _current.tickSoundVolume,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.record_voice_over_rounded,
              const Color(0xFF8B5CF6),
            ),
            title: Text(
              _t('s_announce_title'),
              key: _anchorKey('announce'),
            ),
            subtitle: _sub(_t('s_announce_sub')),
            value: _current.announceEnabled,
            onChanged: (v) => _update(
              _current.copyWith(announceEnabled: v),
            ),
          ),
          if (_current.announceEnabled ||
              _current.hourlyVoice) ...[
            SwitchListTile(
              dense: true,
              secondary: _buildSubIcon(
                Icons.wb_sunny_rounded,
                const Color(0xFFF59E0B),
              ),
              title: Text(_t('s_announce_weather_title')),
              subtitle: _sub(_t('s_announce_weather_sub')),
              value: _current.announceWeather,
              onChanged: (v) => _update(
                _current.copyWith(announceWeather: v),
              ),
            ),
            SwitchListTile(
              dense: true,
              secondary: _buildSubIcon(
                Icons.calendar_month_rounded,
                const Color(0xFF38BDF8),
              ),
              title: Text(_t('s_announce_date_title')),
              subtitle: _sub(_t('s_announce_date_sub')),
              value: _current.announceDate,
              onChanged: (v) =>
                  _update(_current.copyWith(announceDate: v)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                4,
                16,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('ann_custom_title'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: fgColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment:
                        WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${_current.announceStartHour.toString().padLeft(2, '0')}:00 — ${_current.announceEndHour.toString().padLeft(2, '0')}:00',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: subFgColor,
                        ),
                      ),
                      for (final int min in const [
                        30,
                        60,
                        120,
                        180,
                        360,
                      ])
                        ChoiceChip(
                          label: Text(
                            min < 60
                                ? _t('unit_min', {
                                    'n': '$min',
                                  })
                                : _t('unit_hour', {
                                    'n': '${min ~/ 60}',
                                  }),
                          ),
                          selected:
                              _current
                                  .announceIntervalMinutes ==
                              min,
                          onSelected: (_) {
                            if (min <=
                                _current
                                    .announceWindowMinutes) {
                              _update(
                                _current.copyWith(
                                  announceIntervalMinutes:
                                      min,
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(
                                context,
                              ).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    _t('ann_interval_err'),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                  if (!_current.isAnnounceIntervalValid)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _t('ann_interval_warn'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFFFB7185),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _t('s_announce_window_hint'),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
                        color: subFgColor.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // 独立于定时播报显示，方便点主页日期播报时直接控制语音语言。
          SwitchListTile(
            dense: true,
            secondary: _buildSubIcon(
              Icons.language_rounded,
              const Color(0xFF8B5CF6),
            ),
            title: Text(_t('s_voice_follow_system_title')),
            subtitle: _sub(_t('s_voice_follow_system_sub')),
            value: _current.voiceFollowSystem,
            onChanged: (v) => _update(
              _current.copyWith(voiceFollowSystem: v),
            ),
          ),
          SwitchListTile(
            dense: true,
            secondary: _buildSubIcon(
              Icons.cloud_outlined,
              const Color(0xFF0EA5E9),
            ),
            title: Text(_t('s_voice_online_title')),
            subtitle: _sub(_t('s_voice_online_sub')),
            value: _current.voiceOnlineFallback,
            onChanged: (v) => _update(
              _current.copyWith(voiceOnlineFallback: v),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _clearVoiceCache,
              icon: const Icon(
                Icons.cleaning_services_outlined,
                size: 18,
              ),
              label: Text(_t('s_voice_cache_clear')),
            ),
          ),
          if (_current.announceEnabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _t('s_announce_times_label'),
                    style: TextStyle(
                      color: subFgColor,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _current.announceTimes)
                        Chip(
                          label: Text(t),
                          onDeleted: () =>
                              _removeAnnounceTime(t),
                          backgroundColor: dropdownBg,
                          side: BorderSide(
                            color: subFgColor.withValues(
                              alpha: 0.2,
                            ),
                          ),
                        ),
                      ActionChip(
                        avatar: const Icon(
                          Icons.add,
                          size: 18,
                        ),
                        label: Text(_t('s_announce_add')),
                        onPressed: _pickAnnounceTime,
                        backgroundColor: dropdownBg,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    onPressed: () =>
                        widget.voiceService.announceNow(
                          now: DateTime.now(),
                          languageCode: _current.languageCode,
                          is24Hour: _current.is24Hour,
                          weather: null,
                          withWeather: false,
                          withDate: _current.announceDate,
                          followSystemLanguage:
                              _current.voiceFollowSystem,
                          allowOnlineFallback:
                              _current.voiceOnlineFallback,
                        ),
                    icon: const Icon(
                      Icons.volume_up_outlined,
                      size: 18,
                    ),
                    label: Text(_t('s_announce_test')),
                  ),
                ],
              ),
            ),
        ],
      ),

      if (_isSectionVisible('general')) ...[
        const SizedBox(height: 22),
        _card(
          bg: cardBg,
          borderColor: const Color(0xFFEF4444)
              .withValues(alpha: 0.35),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            leading: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.restart_alt_rounded,
                color: Color(0xFFEF4444),
                size: 20,
              ),
            ),
            title: Text(
              _t('s_reset_title'),
              key: _anchorKey('reset'),
              style: TextStyle(
                color: Color(0xFFEF4444),
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: _sub(
              _t('s_reset_sub'),
              style: TextStyle(
                color: subFgColor,
                fontSize: 12.5,
              ),
            ),
            onTap: _confirmResetDefaults,
          ),
        ),
      ],
    ];
  }
}
