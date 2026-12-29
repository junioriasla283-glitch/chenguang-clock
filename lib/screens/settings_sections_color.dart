part of 'settings_screen.dart';

/// 设置页「_settingsColor」板块的界面代码（拆分自原 build() 的连续片段）。

extension _SettingsSectionColor on _SettingsScreenState {
/// 4. 色彩与流光特效
  List<Widget> _settingsColor({
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Color currentColor,
    required double rVal,
    required double gVal,
    required double bVal,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      // 4. 色彩与流光特效
      _buildSection(
        id: 'color',
        icon: Icons.auto_awesome_rounded,
        accent: const Color(0xFFEC4899),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.gradient_rounded,
              const Color(0xFFEC4899),
            ),
            title: Text(
              _t('s_rainbow_title'),
              key: _anchorKey('rainbow'),
            ),
            subtitle: _sub(
              _current.powerSavingMode
                  ? _t('s_color_paused_power')
                  : (_current.rainbowSpeed == 2
                        ? _t('s_rainbow_smoke_sub')
                        : _t('s_rainbow_flow_sub')),
            ),
            value: _current.rainbowMode,
            onChanged: (v) =>
                _update(_current.copyWith(rainbowMode: v)),
          ),
          if (_current.rainbowMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                0,
                16,
                12,
              ),
              child: Wrap(
                spacing: 10,
                children: [
                  ChoiceChip(
                    label: Text(_t('s_rainbow_breathe')),
                    selected: _current.rainbowSpeed == 0,
                    onSelected: (_) => _update(
                      _current.copyWith(rainbowSpeed: 0),
                    ),
                  ),
                  ChoiceChip(
                    label: Text(_t('s_rainbow_flow')),
                    selected: _current.rainbowSpeed == 1,
                    onSelected: (_) => _update(
                      _current.copyWith(rainbowSpeed: 1),
                    ),
                  ),
                  ChoiceChip(
                    label: Text(_t('s_rainbow_smoke')),
                    selected: _current.rainbowSpeed == 2,
                    onSelected: (_) => _update(
                      _current.copyWith(rainbowSpeed: 2),
                    ),
                  ),
                ],
              ),
            ),
          if (_current.rainbowMode ||
              _current.toolRainbowMode)
            SwitchListTile(
              secondary: _buildSubIcon(
                Icons.layers_outlined,
                const Color(0xFFEC4899),
              ),
              title: Text(_t('s_rainbow_shadow_title')),
              subtitle: _sub(_t('s_rainbow_shadow_sub')),
              value: _current.rainbowShadow,
              onChanged: (v) =>
                  _update(_current.copyWith(rainbowShadow: v)),
            ),
          if (!_current.rainbowMode) ...[
            thinDivider(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildSubHeader(
                          Icons.color_lens_rounded,
                          const Color(0xFFF43F5E),
                          _t('s_rainbow_fixed_title'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 64,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.black
                              : Colors.white,
                          borderRadius: BorderRadius.circular(
                            8,
                          ),
                          border: Border.all(
                            color: dividerColor,
                          ),
                        ),
                        child: Text(
                          '12:34',
                          style: TextStyle(
                            color:
                                !isDark &&
                                    currentColor
                                            .computeLuminance() >
                                        0.65
                                ? const Color(0xFF141414)
                                : currentColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: _SettingsScreenState._colorPresets.map((preset) {
                      final selected =
                          _current.textColorValue ==
                          preset.value;
                      return GestureDetector(
                        onTap: () => _update(
                          _current.copyWith(
                            textColorValue: preset.value,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Color(preset.value),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: selected
                                      ? fgColor
                                      : dividerColor,
                                  width: selected ? 3 : 1,
                                ),
                              ),
                              child: selected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      color: Colors.black,
                                      size: 20,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _t(preset.key),
                              style: TextStyle(
                                fontSize: 11,
                                color: selected
                                    ? fgColor
                                    : subFgColor,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _t('s_rgb_custom_title'),
                    style: TextStyle(
                      fontSize: 13,
                      color: subFgColor,
                    ),
                  ),
                  Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          _t('s_red'),
                          style: TextStyle(
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: rVal,
                          min: 0,
                          max: 255,
                          activeColor: Colors.redAccent,
                          onChanged: (v) =>
                              _updateRgb(r: v.round()),
                        ),
                      ),
                      SizedBox(
                        width: 34,
                        child: Text('${rVal.round()}'),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          _t('s_green'),
                          style: TextStyle(
                            color: Colors.green,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: gVal,
                          min: 0,
                          max: 255,
                          activeColor: Colors.green,
                          onChanged: (v) =>
                              _updateRgb(g: v.round()),
                        ),
                      ),
                      SizedBox(
                        width: 34,
                        child: Text('${gVal.round()}'),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          _t('s_blue'),
                          style: TextStyle(
                            color: Colors.blueAccent,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: bVal,
                          min: 0,
                          max: 255,
                          activeColor: Colors.blueAccent,
                          onChanged: (v) =>
                              _updateRgb(b: v.round()),
                        ),
                      ),
                      SizedBox(
                        width: 34,
                        child: Text('${bVal.round()}'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          thinDivider(),
          SwitchListTile(
            secondary: _buildSubIcon(
              Icons.auto_fix_high_rounded,
              const Color(0xFF8B5CF6),
            ),
            title: Text(
              _t('s_tool_rgb_title'),
              key: _anchorKey('rgb'),
            ),
            subtitle: _sub(
              _current.powerSavingMode
                  ? _t('s_rainbow_paused_power')
                  : _t('s_tool_rgb_sub'),
            ),
            value: _current.toolRainbowMode,
            onChanged: (v) => _update(
              _current.copyWith(toolRainbowMode: v),
            ),
          ),
          if (!_current.toolRainbowMode) ...[
            thinDivider(),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSubHeader(
                    Icons.palette_rounded,
                    Color(0xFF38BDF8),
                    _t('s_tool_colors_title'),
                  ),
                  SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children:
                        [
                          (
                            key: 's_color_plain_white',
                            value: 0xFFFFFFFF,
                          ),
                          (
                            key: 's_color_coral',
                            value: 0xFFFF5252,
                          ),
                          (
                            key: 's_color_amber',
                            value: 0xFFFF9800,
                          ),
                          (
                            key: 's_color_aurora',
                            value: 0xFF38BDF8,
                          ),
                          (
                            key: 's_color_emerald',
                            value: 0xFF34D399,
                          ),
                          (
                            key: 's_color_star_purple',
                            value: 0xFFA78BFA,
                          ),
                        ].map((preset) {
                          final selected =
                              _current.toolAccentColorValue ==
                              preset.value;
                          final swatchColor = Color(
                            preset.value,
                          );
                          final checkColor =
                              swatchColor.computeLuminance() >
                                  0.55
                              ? Colors.black
                              : Colors.white;
                          return GestureDetector(
                            onTap: () => _update(
                              _current.copyWith(
                                toolAccentColorValue:
                                    preset.value,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: swatchColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selected
                                          ? fgColor
                                          : dividerColor,
                                      width: selected ? 3 : 1,
                                    ),
                                  ),
                                  child: selected
                                      ? Icon(
                                          Icons.check_rounded,
                                          color: checkColor,
                                          size: 18,
                                        )
                                      : null,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _t(preset.key),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: selected
                                        ? fgColor
                                        : subFgColor,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),

    ];
  }
}
