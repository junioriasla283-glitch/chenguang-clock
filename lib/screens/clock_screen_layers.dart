part of 'clock_screen.dart';

/// 时钟页的背景绘制：流光渐变包裹与整层背景（星空/天气视频/遮罩）。
///
/// 这些方法只依赖 [_ClockScreenState] 的字段与配置，拆分后运行行为不变。
extension _ClockScreenLayers on _ClockScreenState {
  Widget _wrapRainbowShader(Widget child, bool isDark) {
    if (!_effectiveRainbow) return child;
    final masked = _settings.rainbowSpeed == 2
        ? _SmokeFlowShaderMask(phase: _flowPhase, isDark: isDark, child: child)
        : ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => _buildRainbowShader(bounds, isDark),
            child: child,
          );
    if (_hasActiveWallpaper) {
      return Opacity(opacity: 0.84, child: masked);
    }
    return masked;
  }

  Widget _wrapRainbowWithShadow({
    required Widget child,
    Widget? shadowChild,
    required bool isDark,
  }) {
    final masked = _wrapRainbowShader(child, isDark);
    if (!_effectiveRainbow || !_settings.rainbowShadow || shadowChild == null) {
      return masked;
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        shadowChild,
        masked,
      ],
    );
  }

  Widget _buildBackgroundLayers(bool isDark) {
    final playlist = _settings.wallpaperEnabled
        ? _activeWallpaperPlaylist(context)
        : const <String>[];
    final activeWallpaper = playlist.isNotEmpty
        ? playlist[_wallpaperIndex % playlist.length]
        : null;
    final useSlide = _settings.wallpaperTransition == 1;

    // 程序天气背景：仅在用户未设置可播放的照片壁纸、且存在天气数据时补位；
    // 红色夜视模式保持纯红/黑，不叠加彩色场景。
    final weather = _weatherData;
    final showWeatherScene = _settings.weatherWallpaperEnabled &&
        activeWallpaper == null &&
        weather != null &&
        !_settings.redNightVision;

    final weatherKind = weather == null
        ? MicroWeatherKind.overcast
        : resolveMicroWeatherKind(
            condition: weather.condition,
            weatherCode: weather.weatherCode,
          );
    final tone = _settings.weatherVideoTone;
    final hour = DateTime.now().hour;
    final isNightTone = weatherKind == MicroWeatherKind.clearNight ||
        weatherKind == MicroWeatherKind.partlyCloudyNight ||
        hour >= 19 ||
        hour < 6;
    final videoGrayscale = tone == 'gray' || (tone == 'auto' && isNightTone);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (showWeatherScene)
          Positioned.fill(
            child: WeatherVideoBackground(
              kind: weatherKind,
              animated: !_settings.powerSavingMode,
              grayscale: videoGrayscale,
            ),
          ),
        if (activeWallpaper != null)
          RepaintBoundary(
            child: AnimatedSwitcher(
              duration: _settings.powerSavingMode
                  ? Duration.zero
                  : const Duration(milliseconds: 1200),
              switchInCurve: Curves.easeInOutCubic,
              switchOutCurve: Curves.easeInOutCubic,
              layoutBuilder: (currentChild, previousChildren) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    ...previousChildren,
                    if (currentChild != null) currentChild,
                  ],
                );
              },
              transitionBuilder: (child, animation) {
                if (!useSlide) {
                  return FadeTransition(opacity: animation, child: child);
                }
                final isIncoming =
                    child.key == ValueKey<String>(activeWallpaper);
                final slide = Tween<Offset>(
                  begin: isIncoming
                      ? const Offset(0.16, 0.0)
                      : const Offset(-0.10, 0.0),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(position: slide, child: child),
                );
              },
              child: KeyedSubtree(
                key: ValueKey<String>(activeWallpaper),
                child: (_settings.wallpaperEnabled &&
                        _settings.wallpaperBlur > 0)
                    ? ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX:
                              _settings.wallpaperBlur.clamp(0.0, 1.0) * 28.0,
                          sigmaY:
                              _settings.wallpaperBlur.clamp(0.0, 1.0) * 28.0,
                        ),
                        child:
                            WallpaperStorageService.isAssetPath(activeWallpaper)
                                ? Image.asset(
                                    activeWallpaper,
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                    cacheWidth: MediaQuery.sizeOf(context)
                                                .shortestSide >=
                                            600
                                        ? 1920
                                        : 1280,
                                    width: double.infinity,
                                    height: double.infinity,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  )
                                : Image.file(
                                    File(activeWallpaper),
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                    cacheWidth: MediaQuery.sizeOf(context)
                                                .shortestSide >=
                                            600
                                        ? 1920
                                        : 1280,
                                    width: double.infinity,
                                    height: double.infinity,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  ),
                      )
                    : (WallpaperStorageService.isAssetPath(activeWallpaper)
                        ? Image.asset(
                            activeWallpaper,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            cacheWidth:
                                MediaQuery.sizeOf(context).shortestSide >= 600
                                    ? 1920
                                    : 1280,
                            width: double.infinity,
                            height: double.infinity,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          )
                        : Image.file(
                            File(activeWallpaper),
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                            cacheWidth:
                                MediaQuery.sizeOf(context).shortestSide >= 600
                                    ? 1920
                                    : 1280,
                            width: double.infinity,
                            height: double.infinity,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          )),
              ),
            ),
          ),
        if (activeWallpaper != null && _settings.wallpaperDim > 0)
          Container(
            color: (isDark ? Colors.black : Colors.white).withValues(
              alpha: _settings.wallpaperDim,
            ),
          ),
        RepaintBoundary(
          child: StarfieldBackground(
            isDark: isDark,
            enabled: _settings.starfieldEnabled &&
                !_settings.powerSavingMode &&
                !_settings.redNightVision &&
                !showWeatherScene,
            style: _settings.starfieldStyle,
          ),
        ),
      ],
    );
  }
}
