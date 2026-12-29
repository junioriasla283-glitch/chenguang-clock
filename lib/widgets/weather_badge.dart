import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/weather_service.dart';
import 'micro_weather_icon.dart';

/// Pure borderless inline weather display (no pill/capsule/background).
/// Shows only the dynamic [MicroWeatherIcon], city/condition text, thermometer
/// icon + temperature, and water-drop icon + humidity directly on OLED black.
class WeatherBadge extends StatelessWidget {
  final WeatherData data;
  final double scale;
  final bool isDark;
  final bool redNightVision;
  final bool powerSavingMode;

  /// 点击左侧天气图标：打开天气详情。参数为点击点全局坐标，
  /// 供详情卡片做“从图标展开”的过渡动画。
  final ValueChanged<Offset>? onIconTap;

  /// 点击图标右侧的天气信息：仅触发刷新。
  final VoidCallback? onInfoTap;

  const WeatherBadge({
    super.key,
    required this.data,
    required this.scale,
    required this.isDark,
    required this.redNightVision,
    required this.powerSavingMode,
    this.onIconTap,
    this.onInfoTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = scale.clamp(0.8, 2.5);
    final dimFactor = powerSavingMode ? 0.72 : 1.0;

    final kind = resolveMicroWeatherKind(
      condition: data.condition,
      weatherCode: data.weatherCode,
    );
    final condColor = resolveWeatherKindColor(
      kind,
      isDark: isDark,
      redNightVision: redNightVision,
    );
    final strings = AppStrings.of(context);
    // 中文沿用接口原文，其他语言按图标语义本地化。
    final conditionText = localizedWeatherCondition(
      strings,
      raw: data.condition,
      weatherCode: data.weatherCode,
    );

    final Color tempIconColor = resolveTemperatureIconColor(
      data.temperatureC,
      isDark: isDark,
      redNightVision: redNightVision,
    );
    final Color humidityIconColor = resolveHumidityIconColor(
      data.humidity,
      isDark: isDark,
      redNightVision: redNightVision,
    );

    final Color textColor = redNightVision
        ? const Color(0xFFD32F2F).withValues(alpha: 0.88 * dimFactor)
        : (isDark
            ? Colors.white.withValues(alpha: 0.86 * dimFactor)
            : const Color(0xFF1E293B).withValues(alpha: 0.90 * dimFactor));
    // 暗背景用浅色字时补一层深色投影，避免压在雪景/夜景高光上发糊。
    final List<Shadow>? textShadows = isDark
        ? const <Shadow>[
            Shadow(
              color: Color(0x8C000000),
              blurRadius: 8,
              offset: Offset(0, 1),
            ),
          ]
        : null;
    final Color subTextColor = redNightVision
        ? const Color(0xFFD32F2F).withValues(alpha: 0.72 * dimFactor)
        : (isDark
            ? Colors.white.withValues(alpha: 0.68 * dimFactor)
            : const Color(0xFF475569).withValues(alpha: 0.82 * dimFactor));

    // 天气文字随严重程度变色：平稳天气保持常规次要色，降水 / 大风 /
    // 雷暴等逐步过渡到蓝、橙、红；红夜模式统一由红色体系接管。
    final severityAccent = redNightVision
        ? null
        : resolveWeatherTextAccent(
            kind,
            isDark: isDark,
          )?.withValues(alpha: dimFactor);
    final conditionColor = severityAccent ?? subTextColor;
    final severe = weatherSeverity(kind) == WeatherSeverity.severe;
    final tempValueColor = (!redNightVision && severe && severityAccent != null)
        ? severityAccent
        : textColor;

    final fontSize = 13.0 * s;
    final iconSize = 14.5 * s;
    Offset? iconTapCenter;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => iconTapCenter = details.globalPosition,
          onTap: () => onIconTap?.call(iconTapCenter ?? Offset.zero),
          child: MicroWeatherIcon(
            kind: kind,
            size: 16.0 * s,
            color: condColor.withValues(alpha: dimFactor),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onInfoTap,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: 4.5 * s),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(
                  data.city,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: textColor,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    shadows: textShadows,
                  ),
                ),
              ),
              SizedBox(width: 3.5 * s),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  conditionText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: conditionColor,
                    fontSize: fontSize * 0.92,
                    fontWeight: severe ? FontWeight.w700 : FontWeight.w600,
                    height: 1.15,
                    shadows: textShadows,
                  ),
                ),
              ),
              SizedBox(width: 9.0 * s),
              Icon(
                Icons.thermostat_rounded,
                size: iconSize,
                color: tempIconColor.withValues(alpha: dimFactor),
              ),
              SizedBox(width: 1.5 * s),
              Text(
                '${data.temperatureC.round()}°',
                style: TextStyle(
                  color: tempValueColor,
                  fontSize: fontSize,
                  fontWeight: severe ? FontWeight.w800 : FontWeight.w600,
                  height: 1.15,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  shadows: textShadows,
                ),
              ),
              SizedBox(width: 8.5 * s),
              Icon(
                Icons.water_drop_rounded,
                size: iconSize * 0.88,
                color: humidityIconColor.withValues(alpha: dimFactor),
              ),
              SizedBox(width: 2.0 * s),
              Text(
                '${data.humidity}%',
                style: TextStyle(
                  color: subTextColor,
                  fontSize: fontSize * 0.94,
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  shadows: textShadows,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
