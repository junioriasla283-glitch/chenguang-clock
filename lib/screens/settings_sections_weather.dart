part of 'settings_screen.dart';

/// 设置页「天气与预警」板块（由原 wallpaper_weather 大板块按分节拆出）。

extension _SettingsWeatherSection on _SettingsScreenState {
  /// 7. 天气与预警（卡片外壳）
  List<Widget> _settingsWeather({
    required AppStrings strings,
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      _buildSection(
        id: 'weather',
        icon: Icons.public_rounded,
        accent: const Color(0xFF38BDF8),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          ..._wMaster(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
          if (_current.weatherEnabled) ..._wBasic(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
          if (_current.weatherEnabled) ..._wCity(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
          if (_current.weatherEnabled) ..._wRefresh(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
          ..._wAlert(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
        ],
      ),
    ];
  }

  /// 桌面天气总开关
  List<Widget> _wMaster({
    required AppStrings strings,
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      SwitchListTile(
        secondary: _buildSubIcon(
          Icons.cloud_outlined,
          const Color(0xFF0EA5E9),
        ),
        title: Text(
          strings.t('w_master'),
          key: _anchorKey('wmaster'),
        ),
        subtitle: _sub(
          _current.weatherEnabled
              ? _weatherSubtitle(strings)
              : strings.t('w_master_sub_off'),
        ),
        value: _current.weatherEnabled,
        onChanged: (v) {
          _rebuild(() {
            _weatherStatus = '';
            _lastWeatherResult = null;
          });
          _update(_current.copyWith(weatherEnabled: v));
        },
      ),
    ];
  }

  /// 自动定位、图标动效、实拍背景色调
  List<Widget> _wBasic({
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
        SwitchListTile(
          secondary: _buildSubIcon(
            Icons.my_location_rounded,
            const Color(0xFF22C55E),
          ),
          title: Text(strings.t('w_auto')),
          subtitle: _sub(strings.t('w_auto_sub')),
          value: _current.weatherAutoLocate,
          onChanged: (v) {
            unawaited(
              _enableAutoLocate(v, _current.weatherEnabled),
            );
          },
        ),
        thinDivider(),
        SwitchListTile(
          secondary: _buildSubIcon(
            Icons.animation_rounded,
            const Color(0xFFA78BFA),
          ),
          title: Text(
            strings.t('w_motion'),
            key: _anchorKey('wmotion'),
          ),
          subtitle: _sub(strings.t('w_motion_sub')),
          value: _current.weatherMotionEnabled,
          onChanged: (v) => _update(
            _current.copyWith(weatherMotionEnabled: v),
          ),
        ),
        thinDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            12,
            16,
            4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.filter_b_and_w_rounded,
                    size: 16,
                    color: subFgColor,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      strings.t('w_video_tone_title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: fgColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                strings.t('w_video_tone_sub'),
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: subFgColor,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final tone in const [
                    'color',
                    'gray',
                    'auto',
                  ])
                    ChoiceChip(
                      label: Text(
                        strings.t('w_tone_$tone'),
                      ),
                      selected:
                          _current.weatherVideoTone ==
                          tone,
                      onSelected: (_) => _update(
                        _current.copyWith(
                          weatherVideoTone: tone,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
    ];
  }

  /// 手动选择城市、天气与预警图标大小
  List<Widget> _wCity({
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
        ListTile(
          leading: _buildSubIcon(
            Icons.location_city_outlined,
            const Color(0xFF38BDF8),
          ),
          title: Text(
            strings.t('w_city'),
            key: _anchorKey('wcity'),
          ),
          subtitle: _sub(
            strings.weatherCitySub(
              _current.weatherCity,
              _current.weatherAutoLocate,
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _pickWeatherCity,
        ),
        thinDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            10,
            16,
            4,
          ),
          child: Row(
            children: [
              Flexible(
                child: Text(
                  strings.weatherFontLabel(
                    (_current.weatherFontScale * 100)
                        .round(),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: subFgColor,
                    fontSize: 12.5,
                  ),
                ),
              ),
              Expanded(
                child: Slider(
                  value: _current.weatherFontScale.clamp(
                    0.8,
                    2.5,
                  ),
                  min: 0.8,
                  max: 2.5,
                  onChanged: (v) => _update(
                    _current.copyWith(
                      weatherFontScale: v,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  /// 刷新间隔、天气数据源、立即刷新
  List<Widget> _wRefresh({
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
        // 自动刷新间隔：默认 3 小时，可按需加密或放宽。
        Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            12,
            16,
            8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 16,
                    color: subFgColor,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      strings.t('w_interval'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: fgColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    strings.hoursUnit(
                      _current.weatherRefreshHours,
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: subFgColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final h in const [
                    1,
                    2,
                    3,
                    4,
                    6,
                    8,
                    12,
                    24,
                  ])
                    ChoiceChip(
                      label: Text(strings.hoursUnit(h)),
                      selected:
                          _current.weatherRefreshHours ==
                          h,
                      onSelected: (_) => _update(
                        _current.copyWith(
                          weatherRefreshHours: h,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                strings.t('w_interval_sub'),
                style: TextStyle(
                  fontSize: 12,
                  color: subFgColor,
                ),
              ),
            ],
          ),
        ),
        thinDivider(),
        // 数据源：三选一，其余两个自动作为备用。
        Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            12,
            16,
            8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.cloud_sync_rounded,
                    size: 16,
                    color: subFgColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      strings.t('w_source'),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: fgColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final id in weatherProviderIds)
                    ChoiceChip(
                      label: Text(
                        _providerLabel(strings, id),
                      ),
                      selected:
                          _current.weatherProvider == id,
                      onSelected: (_) {
                        _rebuild(() {
                          _weatherStatus = '';
                          _lastWeatherResult = null;
                        });
                        _update(
                          _current.copyWith(
                            weatherProvider: id,
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        thinDivider(),
        ListTile(
          leading: _buildSubIcon(
            Icons.refresh_rounded,
            const Color(0xFF10B981),
          ),
          title: Text(strings.t('w_refresh')),
          subtitle: _sub(
            strings.weatherRefreshSub(
              _providerLabel(
                strings,
                _current.weatherProvider,
              ),
            ),
          ),
          onTap: _manualRefreshWeather,
        ),
    ];
  }
}
