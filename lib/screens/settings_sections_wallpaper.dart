part of 'settings_screen.dart';

/// 设置页「壁纸与星空氛围」板块（由原 wallpaper_weather 大板块按分节拆出）。

extension _SettingsWallpaperSection on _SettingsScreenState {
  /// 6. 壁纸与星空氛围（卡片外壳）
  List<Widget> _settingsWallpaper({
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
        id: 'wallpaper',
        icon: Icons.wallpaper_rounded,
        accent: const Color(0xFFA855F7),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          ..._wallBase(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
          ..._wallList(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
          ..._wallPlayback(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
          ..._wallCleanup(strings: strings, isDark: isDark, cardBg: cardBg, fgColor: fgColor, subFgColor: subFgColor, dividerColor: dividerColor, thinDivider: thinDivider),
        ],
      ),
    ];
  }

  /// 壁纸基础：星空背景、相册壁纸、天气动态壁纸、素材自检与添加按钮
  List<Widget> _wallBase({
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
          Icons.nights_stay_outlined,
          const Color(0xFF8B5CF6),
        ),
        title: Text(
          _t('s_starfield_title'),
          key: _anchorKey('starfield'),
        ),
        subtitle: _sub(_t('s_starfield_sub')),
        value: _current.starfieldEnabled,
        onChanged: (v) => _update(
          _current.copyWith(starfieldEnabled: v),
        ),
      ),
      if (_current.starfieldEnabled)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            0,
            16,
            12,
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final entry in [
                (0, _t('sf_style_0')),
                (1, _t('sf_style_1')),
                (2, _t('sf_style_2')),
              ])
                ChoiceChip(
                  label: Text(entry.$2),
                  selected:
                      _current.starfieldStyle == entry.$1,
                  onSelected: (_) => _update(
                    _current.copyWith(
                      starfieldStyle: entry.$1,
                    ),
                  ),
                ),
            ],
          ),
        ),
      thinDivider(),
      SwitchListTile(
        secondary: _buildSubIcon(
          Icons.wallpaper_rounded,
          const Color(0xFFA855F7),
        ),
        title: Text(
          _t('s_wallpaper_title'),
          key: _anchorKey('mywp'),
        ),
        subtitle: _sub(
          _t('wp_custom_sub', {
                'l': '${_current.wallpaperLandscapePaths.length}',
                'p': '${_current.wallpaperPortraitPaths.length}',
              }) +
              _wallpaperUsageSuffix,
        ),
        value: _current.wallpaperEnabled,
        onChanged: (v) => _update(
          _current.copyWith(wallpaperEnabled: v),
        ),
      ),
      SwitchListTile(
        secondary: _buildSubIcon(
          Icons.cloud_rounded,
          const Color(0xFF38BDF8),
        ),
        title: Text(
          _t('wp_weather_scene_title'),
          key: _anchorKey('wpscene'),
        ),
        subtitle: _sub(_t('wp_weather_scene_sub')),
        value: _current.weatherWallpaperEnabled,
        onChanged: (v) => _update(
          _current.copyWith(weatherWallpaperEnabled: v),
        ),
      ),
      ListTile(
        leading: _buildSubIcon(
          Icons.health_and_safety_rounded,
          const Color(0xFF22D3EE),
        ),
        title: Text(_t('s_media_check_title')),
        subtitle: _sub(_t('s_media_check_sub')),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          size: 20,
        ),
        onTap: _runMediaSelfCheck,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () =>
                  _pickAndCropCustomWallpaper(
                    landscape: true,
                  ),
              icon: const Icon(
                Icons.crop_landscape_rounded,
                size: 18,
              ),
              label: Text(
                _t('wp_add_land', {
                  'n':
                      '${_current.wallpaperLandscapePaths.length}',
                }),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () =>
                  _pickAndCropCustomWallpaper(
                    landscape: false,
                  ),
              icon: const Icon(
                Icons.crop_portrait_rounded,
                size: 18,
              ),
              label: Text(
                _t('wp_add_port', {
                  'n':
                      '${_current.wallpaperPortraitPaths.length}',
                }),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  /// 壁纸列表：横屏 / 竖屏相册列表与单张管理
  List<Widget> _wallList({
    required AppStrings strings,
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      if (_current.wallpaperLandscapePaths.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            0,
            16,
            8,
          ),
          child: SizedBox(
            height: 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount:
                  _current.wallpaperLandscapePaths.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final p =
                    _current.wallpaperLandscapePaths[idx];
                final activeIdx = _current.wallpaperIndex
                    .clamp(
                      0,
                      _current
                              .wallpaperLandscapePaths
                              .length -
                          1,
                    );
                final isSelected = idx == activeIdx;
                final isUsing =
                    isSelected &&
                    _current.wallpaperEnabled;
                final borderCol = isUsing
                    ? const Color(0xFF38BDF8)
                    : isSelected
                    ? const Color(0xFF94A3B8)
                    : dividerColor;
                return Stack(
                  children: [
                    GestureDetector(
                      onTap: () => _selectCustomWallpaper(
                        landscape: true,
                        index: idx,
                      ),
                      child: Container(
                        width: 88,
                        height: 50,
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(8),
                          border: Border.all(
                            color: borderCol,
                            width: isSelected ? 2.2 : 1.0,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.file(
                          File(p),
                          width: 88,
                          height: 50,
                          // 缩略图只按显示尺寸解码，避免几千万像素原图整张进内存。
                          cacheWidth: 176,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Container(
                                width: 88,
                                height: 50,
                                color: Colors.white10,
                              ),
                        ),
                      ),
                    ),
                    if (isSelected)
                      Positioned(
                        left: 3,
                        bottom: 3,
                        child: IgnorePointer(
                          child: Container(
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                            decoration: BoxDecoration(
                              color: isUsing
                                  ? const Color(
                                      0xE60284C7,
                                    )
                                  : Colors.black87,
                              borderRadius:
                                  BorderRadius.circular(
                                    5,
                                  ),
                            ),
                            child: Text(
                              isUsing
                                  ? _t('s_in_use')
                                  : _t('s_selected'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight:
                                    FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () =>
                            _removeCustomWallpaper(
                              landscape: true,
                              index: idx,
                            ),
                        child: Container(
                          padding: const EdgeInsets.all(
                            2,
                          ),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      if (_current.wallpaperPortraitPaths.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            0,
            16,
            8,
          ),
          child: SizedBox(
            height: 70,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount:
                  _current.wallpaperPortraitPaths.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final p =
                    _current.wallpaperPortraitPaths[idx];
                final activeIdx = _current.wallpaperIndex
                    .clamp(
                      0,
                      _current
                              .wallpaperPortraitPaths
                              .length -
                          1,
                    );
                final isSelected = idx == activeIdx;
                final isUsing =
                    isSelected &&
                    _current.wallpaperEnabled;
                final borderCol = isUsing
                    ? const Color(0xFF38BDF8)
                    : isSelected
                    ? const Color(0xFF94A3B8)
                    : dividerColor;
                return Stack(
                  children: [
                    GestureDetector(
                      onTap: () => _selectCustomWallpaper(
                        landscape: false,
                        index: idx,
                      ),
                      child: Container(
                        width: 44,
                        height: 68,
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(8),
                          border: Border.all(
                            color: borderCol,
                            width: isSelected ? 2.2 : 1.0,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.file(
                          File(p),
                          width: 44,
                          height: 68,
                          // 同上：按显示尺寸解码。
                          cacheWidth: 88,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Container(
                                width: 44,
                                height: 68,
                                color: Colors.white10,
                              ),
                        ),
                      ),
                    ),
                    if (isSelected)
                      Positioned(
                        left: 2,
                        right: 2,
                        bottom: 3,
                        child: IgnorePointer(
                          child: Container(
                            alignment: Alignment.center,
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 2,
                                  vertical: 1,
                                ),
                            decoration: BoxDecoration(
                              color: isUsing
                                  ? const Color(
                                      0xE60284C7,
                                    )
                                  : Colors.black87,
                              borderRadius:
                                  BorderRadius.circular(
                                    4,
                                  ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                isUsing
                                    ? _t('s_in_use')
                                    : _t('s_selected'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 8.5,
                                  fontWeight:
                                      FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () =>
                            _removeCustomWallpaper(
                              landscape: false,
                              index: idx,
                            ),
                        child: Container(
                          padding: const EdgeInsets.all(
                            2,
                          ),
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
    ];
  }

  /// 播放表现：转场方式、轮播周期、壁纸模糊度
  List<Widget> _wallPlayback({
    required AppStrings strings,
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: Text(_t('wp_trans_fade')),
              selected: _current.wallpaperTransition == 0,
              onSelected: (_) => _update(
                _current.copyWith(wallpaperTransition: 0),
              ),
            ),
            ChoiceChip(
              label: Text(_t('wp_trans_slide')),
              selected: _current.wallpaperTransition == 1,
              onSelected: (_) => _update(
                _current.copyWith(wallpaperTransition: 1),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              _t('wp_cycle_label'),
              style: TextStyle(
                fontSize: 12.5,
                color: subFgColor,
              ),
            ),
            for (final opt in [
              (0, 0, _t('wp_cycle_off')),
              (5, 0, _t('unit_min', {'n': '5'})),
              (15, 0, _t('unit_min', {'n': '15'})),
              (60, 1, _t('unit_hour', {'n': '1'})),
              (360, 1, _t('unit_hour', {'n': '6'})),
              (1440, 2, _t('unit_day', {'n': '1'})),
            ])
              ChoiceChip(
                label: Text(opt.$3),
                selected:
                    _current.wallpaperRotateMinutes ==
                    opt.$1,
                onSelected: (_) => _update(
                  _current.copyWith(
                    wallpaperRotateMinutes: opt.$1,
                    wallpaperRotateUnit: opt.$2,
                  ),
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSubHeader(
              Icons.blur_on_rounded,
              const Color(0xFF38BDF8),
              _t('s_wallpaper_blur_label', <
                String,
                String
              >{
                'p':
                    '${(_current.wallpaperBlur * 100).round()}',
              }),
            ),
            Slider(
              value: _current.wallpaperBlur.clamp(
                0.0,
                1.0,
              ),
              min: 0.0,
              max: 1.0,
              divisions: 20,
              activeColor: fgColor,
              onChanged: _current.wallpaperEnabled
                  ? (v) => _update(
                      _current.copyWith(wallpaperBlur: v),
                    )
                  : null,
            ),
          ],
        ),
      ),
    ];
  }

  /// 批量操作与夜间纯黑壁纸
  List<Widget> _wallCleanup({
    required AppStrings strings,
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    required Widget Function() thinDivider,
  }) {
    return <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (_current.wallpaperPaths.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => _update(
                      _current.copyWith(
                        wallpaperPaths: [],
                        wallpaperIndex: 0,
                        wallpaperEnabled: false,
                      ),
                    ),
                    icon: const Icon(
                      Icons.delete_sweep_outlined,
                      size: 18,
                    ),
                    label: Text(_t('s_wallpaper_clear')),
                  ),
              ],
            ),
            if (_current.wallpaperPaths.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 84,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount:
                      _current.wallpaperPaths.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: 10),
                  itemBuilder: (context, idx) {
                    final path =
                        _current.wallpaperPaths[idx];
                    final activeIdx = _current
                        .wallpaperIndex
                        .clamp(
                          0,
                          _current.wallpaperPaths.length -
                              1,
                        );
                    final isSelected = idx == activeIdx;
                    final isUsing =
                        isSelected &&
                        _current.wallpaperEnabled;
                    final borderColor = isUsing
                        ? const Color(0xFF38BDF8)
                        : isSelected
                        ? const Color(0xFF94A3B8)
                        : dividerColor;
                    return Stack(
                      children: [
                        GestureDetector(
                          onTap: () =>
                              _selectWallpaperAt(idx),
                          child: Container(
                            width: 112,
                            height: 84,
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(
                                    12,
                                  ),
                              border: Border.all(
                                color: borderColor,
                                width: isSelected
                                    ? 2.2
                                    : 1.0,
                              ),
                              color: isDark
                                  ? const Color(
                                      0xFF1F1F26,
                                    )
                                  : const Color(
                                      0xFFE5E7EB,
                                    ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.file(
                              File(path),
                              fit: BoxFit.cover,
                              cacheWidth: 240,
                              errorBuilder:
                                  (_, __, ___) => Center(
                                    child: Icon(
                                      Icons
                                          .broken_image_outlined,
                                      color: subFgColor,
                                    ),
                                  ),
                            ),
                          ),
                        ),
                        if (isSelected)
                          Positioned(
                            left: 5,
                            bottom: 5,
                            child: IgnorePointer(
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                decoration: BoxDecoration(
                                  color: isUsing
                                      ? const Color(
                                          0xE60284C7,
                                        )
                                      : Colors.black87,
                                  borderRadius:
                                      BorderRadius.circular(
                                        6,
                                      ),
                                ),
                                child: Text(
                                  isUsing
                                      ? _t('s_in_use')
                                      : _t('s_selected'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight:
                                        FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () =>
                                _removeWallpaperAt(idx),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration:
                                  const BoxDecoration(
                                    color: Colors.black87,
                                    shape:
                                        BoxShape.circle,
                                  ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
            if (_current.wallpaperEnabled &&
                (_current
                        .wallpaperLandscapePaths
                        .isNotEmpty ||
                    _current
                        .wallpaperPortraitPaths
                        .isNotEmpty ||
                    _current
                        .wallpaperPaths
                        .isNotEmpty)) ...[
              const SizedBox(height: 14),
              _buildSubHeader(
                Icons.blur_on_rounded,
                const Color(0xFFC084FC),
                _t('s_wallpaper_text_style_title'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(_t('s_none')),
                    selected:
                        _current.wallpaperCardStyle == 0,
                    onSelected: (_) => _update(
                      _current.copyWith(
                        wallpaperCardStyle: 0,
                      ),
                    ),
                  ),
                  ChoiceChip(
                    label: Text(
                      _t('s_wallpaper_style_soft'),
                    ),
                    selected:
                        _current.wallpaperCardStyle == 1,
                    onSelected: (_) => _update(
                      _current.copyWith(
                        wallpaperCardStyle: 1,
                      ),
                    ),
                  ),
                  ChoiceChip(
                    label: Text(
                      _t('s_wallpaper_style_frosted'),
                    ),
                    selected:
                        _current.wallpaperCardStyle == 2,
                    onSelected: (_) => _update(
                      _current.copyWith(
                        wallpaperCardStyle: 2,
                      ),
                    ),
                  ),
                  ChoiceChip(
                    label: Text(
                      _t('s_wallpaper_style_panel'),
                    ),
                    selected:
                        _current.wallpaperCardStyle == 3,
                    onSelected: (_) => _update(
                      _current.copyWith(
                        wallpaperCardStyle: 3,
                      ),
                    ),
                  ),
                ],
              ),
              if (_current.wallpaperPaths.length > 1) ...[
                SizedBox(height: 14),
                _buildSubHeader(
                  Icons.autorenew_rounded,
                  Color(0xFF38BDF8),
                  _t('s_wallpaper_rotate_chips_title'),
                ),
                SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in [
                      (
                        label: _t('s_rotate_off_chip'),
                        mins: 0,
                      ),
                      (label: _t('s_min1'), mins: 1),
                      (label: _t('s_min5'), mins: 5),
                      (label: _t('s_min15'), mins: 15),
                      (label: _t('s_min30'), mins: 30),
                      (label: _t('s_hour1'), mins: 60),
                      (label: _t('s_hour3'), mins: 180),
                    ])
                      ChoiceChip(
                        label: Text(item.label),
                        selected:
                            _current
                                .wallpaperRotateMinutes ==
                            item.mins,
                        onSelected: (_) => _update(
                          _current.copyWith(
                            wallpaperRotateMinutes:
                                item.mins,
                          ),
                        ),
                      ),
                    ChoiceChip(
                      label: Text(
                        _current.wallpaperRotateMinutes >
                                    0 &&
                                !const [
                                  1,
                                  5,
                                  15,
                                  30,
                                  60,
                                  180,
                                ].contains(
                                  _current
                                      .wallpaperRotateMinutes,
                                )
                            ? _t(
                                's_wallpaper_custom_chip',
                                <String, String>{
                                  'm':
                                      '${_current.wallpaperRotateMinutes}',
                                },
                              )
                            : _t('s_custom'),
                      ),
                      selected:
                          _current.wallpaperRotateMinutes >
                              0 &&
                          !const [
                            1,
                            5,
                            15,
                            30,
                            60,
                            180,
                          ].contains(
                            _current
                                .wallpaperRotateMinutes,
                          ),
                      onSelected: (_) =>
                          _pickCustomRotateMinutes(),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              _buildSubHeader(
                Icons.tonality_rounded,
                const Color(0xFF94A3B8),
                _t('s_wallpaper_dim_label', <
                  String,
                  String
                >{
                  'p':
                      '${(_current.wallpaperDim * 100).round()}',
                }),
              ),
              Slider(
                value: _current.wallpaperDim.clamp(
                  0.0,
                  0.9,
                ),
                min: 0.0,
                max: 0.9,
                divisions: 18,
                activeColor: fgColor,
                onChanged: (v) => _update(
                  _current.copyWith(wallpaperDim: v),
                ),
              ),
            ],
          ],
        ),
      ),
      if (_current.wallpaperEnabled &&
          (_current.wallpaperLandscapePaths.isNotEmpty ||
              _current
                  .wallpaperPortraitPaths
                  .isNotEmpty ||
              _current.wallpaperPaths.isNotEmpty)) ...[
        thinDivider(),
        SwitchListTile(
          secondary: _buildSubIcon(
            Icons.dark_mode_outlined,
            const Color(0xFF64748B),
          ),
          title: Text(_t('s_wallpaper_night_oled')),
          subtitle: _sub(
            _t('s_wallpaper_night_hide', <String, String>{
              'a': _current.nightStartHour
                  .toString()
                  .padLeft(2, '0'),
              'b': _current.nightEndHour
                  .toString()
                  .padLeft(2, '0'),
            }),
          ),
          value: _current.nightPureBlackWallpaper,
          onChanged: (v) => _update(
            _current.copyWith(nightPureBlackWallpaper: v),
          ),
        ),
      ],
    ];
  }
}
