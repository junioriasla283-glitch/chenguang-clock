part of 'settings_screen.dart';

/// 设置页「_settingsTimeSync」板块的界面代码（拆分自原 build() 的连续片段）。

extension _SettingsSectionTimeSync on _SettingsScreenState {
/// 7. 时间校准与世界时钟
  List<Widget> _settingsTimeSync({
    required Color cardBg,
    required Color fgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      // 7. 时间校准与世界时钟
      _buildSection(
        id: 'time',
        icon: Icons.schedule_rounded,
        accent: const Color(0xFF14B8A6),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          ListTile(
            leading: _buildSubIcon(
              Icons.language_rounded,
              const Color(0xFF6366F1),
            ),
            title: Text(
              _t('s_wc_primary'),
              key: _anchorKey('primarytz'),
            ),
            subtitle: Builder(
              builder: (ctx) {
                final zone = resolveWorldZone(
                  _current.worldClockPrimaryId,
                  _current.worldClockCustomZones,
                );
                return Text(
                  AppStrings.of(ctx)
                      .worldCity(zone.id, zone.city),
                );
              },
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickWorldZone(isPrimary: true),
          ),
          thinDivider(),
          ListTile(
            leading: _buildSubIcon(
              Icons.travel_explore_rounded,
              const Color(0xFF8B5CF6),
            ),
            title: Text(_t('s_wc_secondary')),
            subtitle: Builder(
              builder: (ctx) {
                final zone = resolveWorldZone(
                  _current.worldClockSecondaryId,
                  _current.worldClockCustomZones,
                );
                return Text(
                  AppStrings.of(ctx)
                      .worldCity(zone.id, zone.city),
                );
              },
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: _t('s_add_custom_zone'),
                  icon: const Icon(
                    Icons.add_circle_outline_rounded,
                    size: 20,
                  ),
                  onPressed: _addCustomWorldZone,
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () => _pickWorldZone(isPrimary: false),
          ),
          if (_current.worldClockCustomZones.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                10,
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _current.worldClockCustomZones.map((
                  raw,
                ) {
                  final z = WorldZoneOption.decode(raw);
                  if (z == null)
                    return const SizedBox.shrink();
                  return InputChip(
                    label: Text(
                      '${AppStrings.of(context).worldCity(z.id, z.city)} (${z.offsetLabel})',
                    ),
                    onDeleted: () {
                      final next = _current
                          .worldClockCustomZones
                          .where((e) => e != raw)
                          .toList();
                      _update(
                        _current.copyWith(
                          worldClockCustomZones: next,
                          worldClockPrimaryId:
                              _current.worldClockPrimaryId ==
                                  z.id
                              ? 'Asia/Shanghai'
                              : _current.worldClockPrimaryId,
                          worldClockSecondaryId:
                              _current.worldClockSecondaryId ==
                                  z.id
                              ? 'America/New_York'
                              : _current
                                    .worldClockSecondaryId,
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ),
          ],
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.brightness_6_rounded,
              const Color(0xFFF59E0B),
            ),
            title: Text(_t('s_wc_daynight_title')),
            subtitle: _sub(_t('s_wc_daynight_sub')),
            value: _current.worldClockShowDayNight,
            onChanged: (v) => _update(
              _current.copyWith(worldClockShowDayNight: v),
            ),
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.sync_rounded,
              const Color(0xFF14B8A6),
            ),
            title: Text(
              _t('s_ntp_title'),
              key: _anchorKey('ntp'),
            ),
            subtitle: _sub(
              _ntpStatus.isNotEmpty
                  ? _ntpStatus
                  : _t('s_ntp_offset_line', <String, String>{
                      'v':
                          '${_current.ntpOffsetMs >= 0 ? '+${_current.ntpOffsetMs}' : '${_current.ntpOffsetMs}'}',
                    }),
            ),
            value: _current.ntpAutoSync,
            onChanged: (v) =>
                _update(_current.copyWith(ntpAutoSync: v)),
          ),
          ListTile(
            leading: _buildSubIcon(
              Icons.access_time_filled_rounded,
              const Color(0xFF0D9488),
            ),
            title: Text(_t('s_ntp_sync_now')),
            onTap: _runNtpSync,
          ),
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.edit_calendar_rounded,
              const Color(0xFF7C3AED),
            ),
            title: Text(
              _t('s_custom_time_title'),
              key: _anchorKey('customtime'),
            ),
            subtitle: _sub(
              _current.customTimeEnabled
                  ? _t('s_custom_time_on', <String, String>{
                      't': _SettingsScreenState.formatCustomTarget(
                        _current.customTimeOffsetMs,
                      ),
                    })
                  : _t('s_custom_time_off'),
            ),
            value: _current.customTimeEnabled,
            onChanged: (v) async {
              if (v) {
                await _pickCustomDateTime();
              } else {
                _update(
                  _current.copyWith(customTimeEnabled: false),
                );
              }
            },
          ),
          ListTile(
            leading: _buildSubIcon(
              Icons.more_time_rounded,
              const Color(0xFF0D9488),
            ),
            title: Text(_t('s_custom_time_set')),
            subtitle: _sub(_t('s_custom_time_set_sub')),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pickCustomDateTime,
          ),
        ],
      ),
    ];
  }
}
