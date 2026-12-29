part of 'settings_screen.dart';

/// 设置页的各类选择器与确认弹窗。
///
/// 这些方法读写的都是 [_SettingsScreenState] 的设置项与保存逻辑，和界面排版无关，
/// 混在排版代码里会把主文件堆到五千多行。用同一 library 的 extension 承载，
/// 私有成员照常可用，运行行为与拆分前完全一致。
/// 设置页的左侧分类栏与分类宫格（纯排版，参数全部由调用方传入）。
extension _SettingsScreenLayout on _SettingsScreenState {
  Widget _buildCategoryGrid({
    required Color cardBg,
    required Color dividerColor,
    required Color fgColor,
    required Color subFgColor,
  }) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tabs = <({String id, String label})>[
      (id: 'all', label: _t('tab_all')),
      (id: 'appearance', label: _t('tab_appearance')),
      (id: 'features', label: _t('tab_features')),
      (id: 'system', label: _t('tab_system')),
    ];
    // 首页只展示 8 大系列；每个系列映射到一个主分区的图标/标题/配色，
    // 合并系列（显示、时间与报时）在进入后连续展示其包含的底层分区。
    final filtered = _SettingsScreenState._series
        .map((s) => _SettingsScreenState._sectionMeta.firstWhere((m) => m.id == s.id))
        .where(
          (m) => _selectedFilterTab == 'all' || m.group == _selectedFilterTab,
        )
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 方案 B：顶部分段分类 Tab（平板居中限宽，避免过度拉伸）
        Align(
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: cardBg.withValues(alpha: isDark ? 0.68 : 0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: dividerColor, width: 0.9),
              ),
              child: Row(
                children: [
                  for (final t in tabs)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (_selectedFilterTab != t.id) {
                            _rebuild(() => _selectedFilterTab = t.id);
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(vertical: 8.5),
                          decoration: BoxDecoration(
                            color: _selectedFilterTab == t.id
                                ? (isDark
                                      ? const Color(0xFF1E3A5F)
                                      : const Color(0xFFE0ECFF))
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 180),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: _selectedFilterTab == t.id
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _selectedFilterTab == t.id
                                  ? (isDark
                                        ? const Color(0xFF93C5FD)
                                        : const Color(0xFF2563EB))
                                  : subFgColor,
                            ),
                            child: Text(t.label, textAlign: TextAlign.center),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        // 双列大图标卡片 + 当前状态摘要。
        // 不再用 AnimatedSize + AnimatedSwitcher：旧网格淡出与新网格淡入叠加时，
        // 容器先按旧高度再缩放到新高度，会在条目较少的“外观/系统”标签产生明显
        // 向下→向上的回弹。直接以顶对齐替换网格，位置从第一帧就稳定。
        LayoutBuilder(
          key: ValueKey<String>(_selectedFilterTab),
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900 ? 3 : 2;
            final compact = constraints.maxWidth < 460;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: compact ? 84 : 88,
              ),
              itemCount: filtered.length,
              itemBuilder: (context, i) {
                final tileMaterial = Material(
                  color: cardBg.withValues(
                    alpha: _current.powerSavingMode
                        ? (isDark ? 0.85 : 0.96)
                        : (isDark ? 0.26 : 0.42),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: _current.powerSavingMode
                          ? dividerColor
                          : (isDark
                                ? Colors.white.withValues(alpha: 0.16)
                                : Colors.white.withValues(alpha: 0.72)),
                      width: 0.9,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    splashFactory: InkRipple.splashFactory,
                    splashColor: filtered[i].color.withValues(alpha: 0.24),
                    highlightColor: filtered[i].color.withValues(alpha: 0.11),
                    onTap: () => _openMobileSection(filtered[i].id),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 10 : 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          AppGlassIcon(
                            kind: filtered[i].glassIcon,
                            size: compact ? 34 : 38,
                            accentColor: filtered[i].color,
                            isDark: isDark,
                            withBadge: true,
                          ),
                          SizedBox(width: compact ? 8 : 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    strings.sectionShort(filtered[i].id),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: compact ? 13.5 : 14.5,
                                      height: 1.15,
                                      fontWeight: FontWeight.w700,
                                      color: fgColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _sectionSummary(filtered[i].id),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: compact ? 10.5 : 11.5,
                                    height: 1.15,
                                    color: subFgColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: compact ? 16 : 18,
                            color: subFgColor.withValues(alpha: 0.65),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
                final blurred = _current.powerSavingMode
                    ? tileMaterial
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                          child: tileMaterial,
                        ),
                      );
                return _SettingsGlassPress(
                  enabled: !_current.powerSavingMode,
                  child: blurred,
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildRail({
    required double width,
    required Color cardBg,
    required Color dividerColor,
    required Color fgColor,
    required Color subFgColor,
  }) {
    final strings = AppStrings.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const ValueKey<String>('settings-rail'),
      width: width,
      margin: const EdgeInsets.fromLTRB(
        _SettingsScreenState.railMarginLeft,
        8,
        0,
        12,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _current.powerSavingMode
            ? cardBg
            : cardBg.withValues(alpha: isDark ? 0.26 : 0.42),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _current.powerSavingMode
              ? dividerColor
              : (isDark
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.72)),
          width: 0.9,
        ),
      ),
      child: _railBlurWrapper(
        SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 标题由顶部 AppBar 统一承载，这里只留间距，避免横屏矮视口重复占高。
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  physics: const _DampedSettingsScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(10, 2, 10, 14),
                  itemCount: _SettingsScreenState._series.length,
                  itemBuilder: (context, i) {
                    final m = _SettingsScreenState._sectionMeta.firstWhere(
                      (x) => x.id == _SettingsScreenState._series[i].id,
                    );
                    final selected = m.id == _selectedSectionId;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: _SettingsGlassPress(
                        enabled: !_current.powerSavingMode,
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            splashFactory: InkRipple.splashFactory,
                            splashColor: m.color.withValues(alpha: 0.26),
                            highlightColor: m.color.withValues(alpha: 0.12),
                            onTap: () => _selectRailSection(m.id),
                            child: AnimatedContainer(
                              duration: Duration(
                                milliseconds: _current.powerSavingMode
                                    ? 0
                                    : 220,
                              ),
                              curve: Curves.easeOutCubic,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                gradient: selected
                                    ? LinearGradient(
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                        colors: [
                                          m.color.withValues(
                                            alpha: isDark ? 0.22 : 0.15,
                                          ),
                                          m.color.withValues(
                                            alpha: isDark ? 0.08 : 0.05,
                                          ),
                                        ],
                                      )
                                    : null,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? m.color.withValues(alpha: 0.42)
                                      : Colors.transparent,
                                  width: 0.9,
                                ),
                              ),
                              child: Row(
                                children: [
                                  AppGlassIcon(
                                    kind: m.glassIcon,
                                    size: 32,
                                    accentColor: m.color,
                                    isDark: isDark,
                                    withBadge: true,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            strings.sectionShort(m.id),
                                            maxLines: 1,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              height: 1.15,
                                              fontWeight: selected
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: selected
                                                  ? fgColor
                                                  : subFgColor,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _sectionSummary(m.id),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            height: 1.15,
                                            color: subFgColor.withValues(
                                              alpha: selected ? 0.95 : 0.7,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension _SettingsScreenDialogs on _SettingsScreenState {
  Widget _buildHourDropdown(
    int value,
    Color dropdownBg,
    ValueChanged<int> onChanged,
  ) {
    return DropdownButton<int>(
      value: value,
      dropdownColor: dropdownBg,
      underline: const SizedBox.shrink(),
      borderRadius: BorderRadius.circular(12),
      items: List.generate(
        24,
        (h) => DropdownMenuItem(
          value: h,
          child: Text('${h.toString().padLeft(2, '0')}:00'),
        ),
      ),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }

  Future<void> _pickLanguage() async {
    final strings = AppStrings.of(context);
    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(strings.t('lang_dialog')),
        children: [
          for (final code in AppStrings.supportedCodes)
            RadioListTile<String>(
              value: code,
              groupValue: _current.languageCode,
              dense: true,
              title: Text(AppStrings.nativeNames[code] ?? code),
              onChanged: (v) => Navigator.of(ctx).pop(v),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Text(
              strings.t('lang_hint'),
              style: const TextStyle(fontSize: 11.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
    if (selected == null || selected == _current.languageCode) return;
    _update(_current.copyWith(languageCode: selected));
  }

  Future<void> _pickAlarmTime(int index) async {
    final initial = index == 1
        ? TimeOfDay(hour: _current.alarm1Hour, minute: _current.alarm1Minute)
        : TimeOfDay(hour: _current.alarm2Hour, minute: _current.alarm2Minute);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    if (index == 1) {
      _update(
        _current.copyWith(
          alarm1Enabled: true,
          alarm1Hour: picked.hour,
          alarm1Minute: picked.minute,
        ),
      );
    } else {
      _update(
        _current.copyWith(
          alarm2Enabled: true,
          alarm2Hour: picked.hour,
          alarm2Minute: picked.minute,
        ),
      );
    }
  }

  Future<void> _clearVoiceCache() async {
    final count = await widget.voiceService.clearSynthesisCache();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t('s_voice_cache_cleared', <String, String>{'n': '$count'}),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _pickCustomDateTime() async {
    final base = _current.customTimeEnabled
        ? DateTime.now().add(
            Duration(milliseconds: _current.customTimeOffsetMs),
          )
        : DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100),
      helpText: _t('s_custom_time_pick_date'),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
      helpText: _t('s_custom_time_pick_time'),
    );
    if (time == null || !mounted) return;
    final target = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final offsetMs = target.difference(DateTime.now()).inMilliseconds;
    _update(
      _current.copyWith(customTimeEnabled: true, customTimeOffsetMs: offsetMs),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _t('s_custom_time_done', <String, String>{
            't': _SettingsScreenState.formatCustomTarget(offsetMs),
          }),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _pickAnnounceTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked == null) return;
    final label =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final set = <String>{..._current.announceTimes, label};
    final sorted = set.toList()..sort();
    _update(_current.copyWith(announceTimes: sorted));
  }

  Future<void> _pickWeatherCity() async {
    if (!PrivacyConsentService.instance.networkAllowed) {
      await showPrivacyRequiredDialog(context);
      return;
    }
    final chosen = await WeatherCityPickerDialog.show(
      context,
      selectedName: _current.weatherCity,
    );
    if (chosen == null) return;
    // 手动选城后自动退出「自动定位」，否则下次刷新会覆盖用户选择。
    _update(
      _current.copyWith(
        weatherCity: chosen.name,
        weatherLat: chosen.lat,
        weatherLon: chosen.lon,
        weatherAutoLocate: false,
      ),
    );
    if (_current.weatherEnabled) {
      await _manualRefreshWeather();
    }
  }

  Future<void> _manualRefreshWeather() async {
    if (!PrivacyConsentService.instance.networkAllowed) {
      await showPrivacyRequiredDialog(context);
      return;
    }
    final res = await _buildWeatherService().refresh(
      enabled: _current.weatherEnabled,
      city: _current.weatherCity,
      lat: _current.weatherLat,
      lon: _current.weatherLon,
      autoLocate: _current.weatherAutoLocate,
      manual: true,
      force: true,
      refreshHours: _current.weatherRefreshHours,
    );
    if (!mounted) return;
    _rebuild(() {
      _lastWeatherResult = res;
      _weatherStatus = '';
    });
    final text = _localizedWeatherStatus(AppStrings.of(context), res);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
    );
  }

  /// 用户主动打开“自动定位”开关：先更新偏好，再做应用内用途说明，
  /// 用户确认后才拉起系统定位授权；取消说明也保留开关（走 IP 兜底）。
  Future<void> _enableAutoLocate(bool enabled, bool weatherEnabled) async {
    _update(_current.copyWith(weatherAutoLocate: enabled));
    if (enabled) {
      await _ensureLocationPermissionWithRationale();
    }
    if (enabled && weatherEnabled) {
      await _manualRefreshWeather();
    }
  }

  /// 首次显式申请系统定位前的用途说明弹窗。已授权时直接返回 true。
  Future<bool> _ensureLocationPermissionWithRationale() async {
    final loc = LocationService.instance;
    if (await loc.isDevicePermissionGranted()) return true;
    if (!mounted) return false;
    final strings = AppStrings.of(context);
    final allow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(strings.t('s_loc_rationale_title')),
        content: Text(strings.t('s_loc_rationale_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.t('s_loc_rationale_later')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(strings.t('s_loc_rationale_allow')),
          ),
        ],
      ),
    );
    if (allow != true) return false;
    return loc.requestDevicePermission();
  }

  Future<void> _runNtpSync() async {
    if (!PrivacyConsentService.instance.networkAllowed) {
      await showPrivacyRequiredDialog(context);
      return;
    }
    _rebuild(() {
      _ntpStatus = _t('s_ntp_syncing');
    });
    final res = await _ntpService.sync(
      regionCity: _current.weatherCity,
      lat: _current.weatherLat,
      lon: _current.weatherLon,
    );
    if (!mounted) return;
    _rebuild(() {
      _ntpStatus = res.success
          ? _t('s_ntp_ok', <String, String>{
              'v': '${res.offsetMs >= 0 ? '+' : ''}${res.offsetMs}',
            })
          : _t(
              res.code == 'badAddr'
                  ? 's_ntp_bad_addr'
                  : res.code == 'timeout'
                  ? 's_ntp_timeout'
                  : res.code == 'noNet'
                  ? 's_ntp_no_net'
                  : 's_ntp_fail',
            );
    });
    if (res.success) {
      _update(_current.copyWith(ntpOffsetMs: res.offsetMs));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _pickWorldZone({required bool isPrimary}) async {
    final options = allWorldZones(_current.worldClockCustomZones);
    final currentId = isPrimary
        ? _current.worldClockPrimaryId
        : _current.worldClockSecondaryId;
    final chosen = await showDialog<WorldZoneOption>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(
          isPrimary ? _t('s_pick_primary_zone') : _t('s_pick_secondary_zone'),
        ),
        children: options
            .map(
              (z) => SimpleDialogOption(
                onPressed: () => Navigator.of(ctx).pop(z),
                child: Row(
                  children: [
                    Icon(
                      z.id == currentId
                          ? Icons.check_circle_rounded
                          : Icons.public_outlined,
                      size: 18,
                      color: z.id == currentId ? const Color(0xFF38BDF8) : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AppStrings.of(context).worldCity(z.id, z.city),
                      ),
                    ),
                    Text(z.offsetLabel, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (chosen == null) return;
    _update(
      isPrimary
          ? _current.copyWith(worldClockPrimaryId: chosen.id)
          : _current.copyWith(worldClockSecondaryId: chosen.id),
    );
  }

  Future<void> _addCustomWorldZone() async {
    final cityCtrl = TextEditingController();
    final offsetCtrl = TextEditingController(text: '8');
    final result = await showDialog<WorldZoneOption>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('s_add_custom_zone')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: cityCtrl,
              decoration: InputDecoration(labelText: _t('s_city_hint')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: offsetCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              decoration: InputDecoration(labelText: _t('s_utc_offset_hint')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_t('s_cancel')),
          ),
          TextButton(
            onPressed: () {
              final city = cityCtrl.text.trim();
              final hours = double.tryParse(offsetCtrl.text.trim());
              if (city.isEmpty || hours == null || hours < -12 || hours > 14) {
                return;
              }
              final offsetMin = (hours * 60).round();
              Navigator.of(ctx).pop(
                WorldZoneOption(
                  id: 'custom:$city:$offsetMin',
                  city: city,
                  offsetMinutes: offsetMin,
                ),
              );
            },
            child: Text(_t('s_add')),
          ),
        ],
      ),
    );
    cityCtrl.dispose();
    offsetCtrl.dispose();
    if (result == null) return;
    final encoded = result.encode();
    final nextList = <String>[
      ..._current.worldClockCustomZones.where((e) => e != encoded),
      encoded,
    ];
    _update(
      _current.copyWith(
        worldClockCustomZones: nextList,
        worldClockSecondaryId: result.id,
      ),
    );
  }

  Future<void> _pickCustomRotateMinutes() async {
    final controller = TextEditingController(
      text: _current.wallpaperRotateMinutes > 0
          ? _current.wallpaperRotateMinutes.toString()
          : '10',
    );
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('s_wallpaper_rotate_title')),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: _t('s_rotate_interval_hint'),
            hintText: _t('s_rotate_interval_example'),
            suffixText: _t('s_minute_unit'),
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(_t('s_cancel')),
          ),
          FilledButton(
            onPressed: () {
              final v = int.tryParse(controller.text.trim());
              if (v == null || v <= 0) {
                Navigator.of(ctx).pop(1);
              } else {
                Navigator.of(ctx).pop(v.clamp(1, 1440));
              }
            },
            child: Text(_t('s_ok')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) {
      _update(_current.copyWith(wallpaperRotateMinutes: result));
    }
  }

  Future<void> _pickCountdownDate() async {
    final initial =
        DateTime.tryParse(_current.countdownDateIso) ?? DateTime(2027, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final iso =
        '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    _update(_current.copyWith(countdownDateIso: iso));
  }

  Future<void> _confirmResetDefaults() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('s_reset_title')),
        content: Text(_t('s_reset_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(_t('s_cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_t('s_reset_confirm_btn')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      const defaults = ClockSettings();
      _countdownTitleController.text = defaults.countdownTitle;
      _weatherStatus = '';
      _lastWeatherResult = null;
      _ntpStatus = '';
      _update(defaults);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('s_reset_done_toast')),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _pickAndCropCustomWallpaper({required bool landscape}) async {
    final currentList = landscape
        ? _current.wallpaperLandscapePaths
        : _current.wallpaperPortraitPaths;
    if (currentList.length >= WallpaperStorageService.maxCustomPerOrientation) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t(landscape ? 'wp_max_land' : 'wp_max_port')),
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    }
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.image);
      final rawPath = result?.files.single.path;
      if (rawPath == null || rawPath.isEmpty || !mounted) return;
      final croppedBytes = await Navigator.of(context).push<Uint8List?>(
        MaterialPageRoute(
          builder: (_) => WallpaperCropPage(
            imageFile: File(rawPath),
            isLandscape: landscape,
            title: _t(landscape ? 'wp_crop_land' : 'wp_crop_port'),
            confirmLabel: _t('wp_crop_save'),
            hintText: _t(landscape ? 'wp_crop_hint_land' : 'wp_crop_hint_port'),
          ),
        ),
      );
      if (croppedBytes == null || croppedBytes.isEmpty || !mounted) return;
      final savedPath = await WallpaperStorageService.saveCroppedImage(
        bytes: croppedBytes,
        landscape: landscape,
      );
      final nextList = <String>[...currentList, savedPath];
      _update(
        landscape
            ? _current.copyWith(
                wallpaperEnabled: true,
                wallpaperLandscapePaths: nextList,
              )
            : _current.copyWith(
                wallpaperEnabled: true,
                wallpaperPortraitPaths: nextList,
              ),
      );
      unawaited(_refreshWallpaperUsage());
    } on WallpaperTooLargeException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('wp_too_large')),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (_) {}
  }

  Future<void> _removeCustomWallpaper({
    required bool landscape,
    required int index,
  }) async {
    final currentList = landscape
        ? _current.wallpaperLandscapePaths
        : _current.wallpaperPortraitPaths;
    if (index < 0 || index >= currentList.length) return;
    final removed = currentList[index];
    await WallpaperStorageService.deleteCustomFile(removed);
    final nextList = <String>[...currentList]..removeAt(index);
    int nextIndex = _current.wallpaperIndex;
    if (nextList.isEmpty) {
      nextIndex = 0;
    } else if (index < nextIndex) {
      nextIndex -= 1;
    } else if (nextIndex >= nextList.length) {
      nextIndex = nextList.length - 1;
    }
    final otherEmpty = landscape
        ? _current.wallpaperPortraitPaths.isEmpty
        : _current.wallpaperLandscapePaths.isEmpty;
    final allEmpty =
        nextList.isEmpty && otherEmpty && _current.wallpaperPaths.isEmpty;
    _update(
      landscape
          ? _current.copyWith(
              wallpaperLandscapePaths: nextList,
              wallpaperIndex: nextIndex,
              wallpaperEnabled: allEmpty ? false : _current.wallpaperEnabled,
            )
          : _current.copyWith(
              wallpaperPortraitPaths: nextList,
              wallpaperIndex: nextIndex,
              wallpaperEnabled: allEmpty ? false : _current.wallpaperEnabled,
            ),
    );
    unawaited(_refreshWallpaperUsage());
  }
}
