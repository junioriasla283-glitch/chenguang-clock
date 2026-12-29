part of 'clock_screen.dart';

/// 时钟页的状态区：电池、闹钟、天气与顶部状态簇。
extension _ClockScreenStatus on _ClockScreenState {
  Widget _buildBatteryStatus(bool isDark) {
    return ValueListenableBuilder<({int level, BatteryState state})?>(
      valueListenable: _batteryNotifier,
      builder: (context, info, _) {
        if (info == null) {
          return const SizedBox.shrink();
        }
        final charging = info.state == BatteryState.charging ||
            info.state == BatteryState.full;
        // Battery sizing is independent from the user-configured weather font scale.
        const batScale = 1.05;
        final dimFactor = _settings.powerSavingMode ? 0.72 : 1.0;
        final batBaseColor = _settings.redNightVision
            ? const Color(0xFFD32F2F)
            : (info.level <= 20 && !charging
                ? (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626))
                : (charging
                    ? (isDark
                        ? const Color(0xFF34D399)
                        : const Color(0xFF059669))
                    : (isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF475569))));
        final batTextColor = _settings.redNightVision
            ? const Color(0xFFD32F2F).withValues(alpha: 0.78 * dimFactor)
            : (isDark
                ? Colors.white.withValues(alpha: 0.74 * dimFactor)
                : const Color(0xFF334155).withValues(alpha: 0.85 * dimFactor));
        return Padding(
          padding: EdgeInsets.zero,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MicroBatteryIcon(
                level: info.level,
                charging: charging,
                size: 16.0 * batScale,
                color: batBaseColor.withValues(
                  alpha: (_settings.burnInProtection ? 0.78 : 0.90) * dimFactor,
                ),
              ),
              SizedBox(width: 4.0 * batScale),
              Text(
                '${info.level}%',
                style: TextStyle(
                  color: batTextColor,
                  fontSize: 12.6 * batScale,
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAlarmStatus(Color primaryColor) {
    if (!_settings.alarm1Enabled && !_settings.alarm2Enabled) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.alarm,
          size: 16,
          color: primaryColor.withValues(alpha: 0.78),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            [
              if (_settings.alarm1Enabled)
                '${_settings.alarm1Hour.toString().padLeft(2, '0')}:${_settings.alarm1Minute.toString().padLeft(2, '0')}',
              if (_settings.alarm2Enabled)
                '${_settings.alarm2Hour.toString().padLeft(2, '0')}:${_settings.alarm2Minute.toString().padLeft(2, '0')}',
            ].join(' / '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primaryColor.withValues(alpha: 0.78),
              fontSize: 13,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHomeWeatherStatus(bool isDark) {
    if (_currentPage != 0) {
      return const SizedBox.shrink();
    }
    final activeAlerts = _settings.alertEnabled
        ? _alertPresenter.alerts
        : const <WeatherAlert>[];
    if (!_settings.weatherEnabled && activeAlerts.isEmpty) {
      return const SizedBox.shrink();
    }
    final weatherContent = _settings.weatherEnabled
        ? AnimatedSwitcher(
            duration: _settings.powerSavingMode
                ? Duration.zero
                : const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: FittedBox(
              key: ValueKey(
                _weatherData != null
                    ? 'weather_data'
                    : (_weatherLoading
                        ? 'weather_loading'
                        : (_weatherFailed ? 'weather_failed' : 'weather_idle')),
              ),
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: _weatherData != null
                  ? WeatherBadge(
                      data: _weatherData!,
                      scale: _settings.weatherFontScale,
                      // 纯色文字跟随视频亮度，不受流光渐变影响。
                      isDark: _plainForegroundDark(isDark),
                      redNightVision: _settings.redNightVision,
                      powerSavingMode: _settings.powerSavingMode,
                      onIconTap: _onWeatherDetailTap,
                      onInfoTap: _onWeatherInfoTap,
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (details) =>
                              _onWeatherDetailTap(details.globalPosition),
                          child: MicroWeatherIcon(
                            kind: MicroWeatherKind.overcast,
                            size: 15.0 *
                                _settings.weatherFontScale.clamp(0.8, 2.5),
                            color: _settings.redNightVision
                                ? const Color(0xCCD32F2F)
                                : (isDark
                                    ? Colors.white60
                                    : const Color(0xFF475569)),
                          ),
                        ),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _onWeatherInfoTap,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const SizedBox(width: 5),
                              Text(
                                _weatherLoading
                                    ? AppStrings.of(context).t('wb_loading')
                                    : AppStrings.of(context).t(
                                        _weatherFailed
                                            ? 'wb_retry'
                                            : 'wb_fetch',
                                      ),
                                style: TextStyle(
                                  color: _settings.redNightVision
                                      ? const Color(0xCCD32F2F)
                                      : (isDark
                                          ? Colors.white70
                                          : const Color(0xFF334155)),
                                  fontSize: 12.0 *
                                      _settings.weatherFontScale.clamp(
                                        0.8,
                                        2.5,
                                      ),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          )
        : null;
    Widget buildAlertStrip({bool showLabels = true}) => WeatherAlertIconStrip(
          alerts: activeAlerts,
          scale: _settings.weatherFontScale,
          isDark: isDark,
          redNightVision: _settings.redNightVision,
          powerSavingMode: _settings.powerSavingMode,
          showLabels: showLabels,
        );
    final alertStrip = buildAlertStrip();
    final s = _settings.weatherFontScale.clamp(0.8, 2.5);
    final hasWeather = weatherContent != null;
    final hasAlerts = activeAlerts.isNotEmpty;
    final dividerColor = _settings.redNightVision
        ? const Color(0x33D32F2F)
        : (isDark
            ? Colors.white.withValues(alpha: 0.18)
            : Colors.black.withValues(alpha: 0.18));

    final isPortrait = homeWeatherStacksAlertsBelow(MediaQuery.sizeOf(context));
    if (isPortrait) {
      // 竖屏模式：自然灾害预警图标排在天气图标正下方，并与天气图标左边缘竖线对齐。
      return Column(
        key: const ValueKey<String>('home-weather-alerts-below'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasWeather) weatherContent,
          if (hasAlerts) ...[
            if (hasWeather) SizedBox(height: 6 * s),
            // 预警从同行改到下方后失去横屏的 FittedBox 缩容保护，
            // 这里补一层 scaleDown：多类预警叠加长灾害名（如“地质灾害”）
            // 在窄竖屏也不会横向溢出，仍与天气图标左边缘对齐。
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: alertStrip,
            ),
          ],
        ],
      );
    }

    // 横屏模式：天气、分隔线、预警按自然尺寸保持同一行，不单独压缩天气。
    // - 平板/宽屏横屏空间充足：始终显示全部「图标 + 角标 + 名称」；
    // - 手机横屏：以右侧快捷设置图标列左边缘为边界判断是否铺满；
    //   未顶到快捷设置图标时显示「图标 + 角标 + 名称」，顶到后自动退化为仅显示「图标 + 角标」。
    final mqSize = MediaQuery.sizeOf(context);
    final shortestSide = mqSize.shortestSide;
    final isWideLandscape = shortestSide >= 600 || mqSize.width >= 900;
    bool iconsOnly = false;
    if (hasAlerts && !isWideLandscape) {
      final weatherW = hasWeather ? 205.0 * s : 0.0;
      final dividerW = (hasWeather && hasAlerts) ? 1.6 + 22 * s : 0.0;
      final labelsW = alertLabelReserveWidth(activeAlerts, s);
      // 右侧快捷栏为竖排一列，实际水平占位 = btnDim + 页面左右边距 + 安全间距。
      final qSize = (16.0 * s).clamp(14.0, 40.0);
      final btnDim = qSize + 12.0;
      const sidePad = 36.0;
      const gapToQuickControls = 12.0;
      final availableBeforeQuick =
          (mqSize.width - sidePad - btnDim - gapToQuickControls).clamp(
        120.0,
        mqSize.width,
      );
      final needed = weatherW + dividerW + labelsW;
      iconsOnly = needed > availableBeforeQuick;
    }
    return FittedBox(
      key: const ValueKey<String>('home-weather-alerts-inline'),
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (hasWeather) weatherContent,
          if (hasWeather && hasAlerts)
            Container(
              width: 1.6,
              height: 20 * s,
              margin: EdgeInsets.symmetric(horizontal: 11 * s),
              color: dividerColor,
            ),
          if (hasAlerts) buildAlertStrip(showLabels: !iconsOnly),
        ],
      ),
    );
  }

  Widget _buildTopStatusCluster(
    Color primaryColor,
    bool isDark, {
    required bool compact,
  }) {
    return ValueListenableBuilder<Offset>(
      valueListenable: _statusBurnInOffsetNotifier,
      builder: (context, offset, child) {
        return TweenAnimationBuilder<Offset>(
          tween: Tween<Offset>(end: offset),
          duration: _settings.powerSavingMode
              ? Duration.zero
              : const Duration(milliseconds: 1400),
          curve: Curves.easeInOutCubic,
          child: child,
          builder: (context, animOffset, inner) {
            return Transform.translate(offset: animOffset, child: inner);
          },
        );
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: compact
              ? double.infinity
              : () {
                  final mq = MediaQuery.sizeOf(context);
                  final isTablet = mq.shortestSide >= 600;
                  final qSize =
                      (16.0 * _settings.weatherFontScale.clamp(0.8, 2.5)).clamp(
                    14.0,
                    40.0,
                  );
                  final btnDim = qSize + 12.0;
                  final sidePad = isTablet ? 56.0 : 36.0;
                  const gapToQuickControls = 12.0;
                  return (mq.width - sidePad - btnDim - gapToQuickControls)
                      .clamp(160.0, mq.width);
                }(),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 闹钟状态与天气一致，仅在时钟主页显示。
            if (_currentPage == 0) _buildAlarmStatus(primaryColor),
            if ((_settings.alarm1Enabled || _settings.alarm2Enabled) &&
                _currentPage == 0 &&
                _settings.weatherEnabled)
              const SizedBox(height: 7),
            if (MediaQuery.sizeOf(context).height >
                MediaQuery.sizeOf(context).width)
              ValueListenableBuilder<bool>(
                valueListenable: _showControlsNotifier,
                builder: (context, controlsVisible, _) => AnimatedOpacity(
                  opacity: controlsVisible ? 0.0 : 1.0,
                  duration: _settings.powerSavingMode
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeInOutCubic,
                  child: IgnorePointer(
                    ignoring: controlsVisible,
                    child: _buildHomeWeatherStatus(isDark),
                  ),
                ),
              )
            else
              _buildHomeWeatherStatus(isDark),
          ],
        ),
      ),
    );
  }
}
