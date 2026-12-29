import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_strings.dart';

class WorldZoneOption {
  final String id;
  final String city;
  final int offsetMinutes;

  const WorldZoneOption({
    required this.id,
    required this.city,
    required this.offsetMinutes,
  });

  String get offsetLabel {
    final sign = offsetMinutes >= 0 ? '+' : '-';
    final absMin = offsetMinutes.abs();
    final h = absMin ~/ 60;
    final m = absMin % 60;
    if (m == 0) return 'UTC$sign$h';
    return 'UTC$sign$h:${m.toString().padLeft(2, '0')}';
  }

  String encode() => '$city|$offsetMinutes';

  static WorldZoneOption? decode(String raw) {
    final parts = raw.split('|');
    if (parts.length != 2) return null;
    final city = parts[0].trim();
    final offset = int.tryParse(parts[1].trim());
    if (city.isEmpty || offset == null || offset < -720 || offset > 840) {
      return null;
    }
    return WorldZoneOption(id: 'custom:$city:$offset', city: city, offsetMinutes: offset);
  }
}

const List<WorldZoneOption> kWorldClockPresets = [
  WorldZoneOption(id: 'Asia/Shanghai', city: '北京 / 上海', offsetMinutes: 480),
  WorldZoneOption(id: 'Asia/Tokyo', city: '东京', offsetMinutes: 540),
  WorldZoneOption(id: 'Asia/Singapore', city: '新加坡', offsetMinutes: 480),
  WorldZoneOption(id: 'Asia/Dubai', city: '迪拜', offsetMinutes: 240),
  WorldZoneOption(id: 'Europe/London', city: '伦敦', offsetMinutes: 0),
  WorldZoneOption(id: 'Europe/Paris', city: '巴黎', offsetMinutes: 60),
  WorldZoneOption(id: 'America/New_York', city: '纽约', offsetMinutes: -300),
  WorldZoneOption(id: 'America/Los_Angeles', city: '洛杉矶', offsetMinutes: -480),
  WorldZoneOption(id: 'Australia/Sydney', city: '悉尼', offsetMinutes: 600),
];

WorldZoneOption resolveWorldZone(String id, List<String> customEncoded) {
  for (final p in kWorldClockPresets) {
    if (p.id == id) return p;
  }
  for (final raw in customEncoded) {
    final dec = WorldZoneOption.decode(raw);
    if (dec != null && dec.id == id) return dec;
  }
  return kWorldClockPresets.first;
}

List<WorldZoneOption> allWorldZones(List<String> customEncoded) {
  final list = <WorldZoneOption>[...kWorldClockPresets];
  for (final raw in customEncoded) {
    final dec = WorldZoneOption.decode(raw);
    if (dec != null && !list.any((e) => e.id == dec.id)) {
      list.add(dec);
    }
  }
  return list;
}

/// Dual-timezone World Clock page.
/// Strict lifecycle rule: draws and ticks ONLY when [isActive] is true
/// (current page visible AND app in foreground). Immediately stops when inactive.
class WorldClockView extends StatefulWidget {
  final bool isActive;
  final String primaryZoneId;
  final String secondaryZoneId;
  final List<String> customZones;
  final bool showDayNight;
  final bool is24Hour;
  final int ntpOffsetMs;
  final Color primaryColor;
  final Color secondaryColor;
  final bool isDark;
  final VoidCallback onSwapZones;
  final Shader Function(Rect bounds)? activeShaderBuilder;
  final bool showRainbowShadow;

  /// 是否使用磨砂玻璃卡片（半透明 + 背景虚化）。
  ///
  /// 省电模式下传 false：只保留半透明底色、不做实时虚化，
  /// 少一层全屏模糊采样，长时间挂桌面更省电。
  final bool frostedGlass;

  const WorldClockView({
    super.key,
    required this.isActive,
    required this.primaryZoneId,
    required this.secondaryZoneId,
    required this.customZones,
    required this.showDayNight,
    required this.is24Hour,
    required this.ntpOffsetMs,
    required this.primaryColor,
    required this.secondaryColor,
    required this.isDark,
    required this.onSwapZones,
    this.activeShaderBuilder,
    this.showRainbowShadow = false,
    this.frostedGlass = true,
  });

  @override
  State<WorldClockView> createState() => _WorldClockViewState();
}

class _WorldClockViewState extends State<WorldClockView> {
  Timer? _timer;
  late DateTime _nowUtc;

  @override
  void initState() {
    super.initState();
    _nowUtc = _adjustedUtc();
    if (widget.isActive) {
      _startTimer();
    }
  }

  @override
  void didUpdateWidget(covariant WorldClockView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _nowUtc = _adjustedUtc();
      _startTimer();
    } else if (!widget.isActive && oldWidget.isActive) {
      _stopTimer();
    } else if (widget.isActive && widget.ntpOffsetMs != oldWidget.ntpOffsetMs) {
      _nowUtc = _adjustedUtc();
    }
  }

  DateTime _adjustedUtc() =>
      DateTime.now().toUtc().add(Duration(milliseconds: widget.ntpOffsetMs));

  void _startTimer() {
    _stopTimer();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !widget.isActive) {
        _stopTimer();
        return;
      }
      setState(() {
        _nowUtc = _adjustedUtc();
      });
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }

  Widget _buildZoneCard(
    WorldZoneOption zone, {
    required String label,
    required bool compact,
    required double timeSize,
    required double labelSize,
  }) {
    final local = _nowUtc.add(Duration(minutes: zone.offsetMinutes));
    final isDay = local.hour >= 6 && local.hour < 18;
    final h24 = local.hour;
    final displayHour = widget.is24Hour
        ? h24
        : (h24 % 12 == 0 ? 12 : h24 % 12);
    final timeStr =
        '${displayHour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}:${local.second.toString().padLeft(2, '0')}';
    final period = widget.is24Hour ? '' : (h24 < 12 ? ' AM' : ' PM');
    // 日期与星期按当前界面语言渲染，避免出现「12月18日 · 周五」这类中文格式。
    final intlName = AppStrings.intlLocaleName(
        AppStrings.fromLocale(Localizations.localeOf(context)));
    final dateStr =
        '${DateFormat.MMMd(intlName).format(local)} · '
        '${DateFormat.E(intlName).format(local)}';

    // 磨砂玻璃：深色下用「低透明度烟灰 + 真实虚化」，既能透出后面的视频/壁纸，
    // 又保证白色时间的对比度；浅色下用半透明白，避免变成一块实心灰卡片。
    final List<Color> glassFill = widget.isDark
        ? const [Color(0x40000000), Color(0x14000000)]
        : const [Color(0xD9FFFFFF), Color(0x99FFFFFF)];
    final border = widget.isDark
        ? const Color(0x33FFFFFF)
        : const Color(0x14000000);
    final radius = BorderRadius.circular(20);

    final Widget content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 18 : 26,
        vertical: compact ? 14 : 22,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: glassFill,
        ),
        borderRadius: radius,
        border: Border.all(color: border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$label · '
                '${AppStrings.of(context).worldCity(zone.id, zone.city)}',
                style: TextStyle(
                  color: widget.secondaryColor,
                  fontSize: labelSize,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: widget.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  zone.offsetLabel,
                  style: TextStyle(
                    color: widget.secondaryColor,
                    fontSize: 11,
                  ),
                ),
              ),
              if (widget.showDayNight) ...[
                const SizedBox(width: 6),
                Icon(
                  isDay ? Icons.wb_sunny_outlined : Icons.nightlight_outlined,
                  size: 15,
                  color: isDay
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF818CF8),
                ),
              ],
            ],
          ),
          SizedBox(height: compact ? 8 : 12),
          RepaintBoundary(
            child: FittedBox(
            fit: BoxFit.scaleDown,
            child: widget.activeShaderBuilder != null
                ? (widget.showRainbowShadow
                    ? Stack(
                        alignment: Alignment.center,
                        children: [
                          Text(
                            '$timeStr$period',
                            style: TextStyle(
                              color: Colors.transparent,
                              fontSize: timeSize,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              shadows: const [
                                Shadow(
                                  color: Color(0x99000000),
                                  blurRadius: 10,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                          ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: widget.activeShaderBuilder!,
                            child: Text(
                              '$timeStr$period',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: timeSize,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: widget.activeShaderBuilder!,
                        child: Text(
                          '$timeStr$period',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: timeSize,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ))
                : Text(
                    '$timeStr$period',
                    style: TextStyle(
                      color: widget.primaryColor,
                      fontSize: compact ? 44 : 58,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
            ),
          ),
          SizedBox(height: compact ? 4 : 6),
          Text(
            dateStr,
            style: TextStyle(
              color: widget.secondaryColor.withValues(alpha: 0.8),
              fontSize: labelSize - 2,
            ),
          ),
        ],
      ),
    );

    // 磨砂玻璃：背景做真实虚化，卡片本身半透明叠在上面；
    // 省电模式退化为纯半透明，避免持续全屏模糊采样。
    //
    // 注意：投影必须放在 ClipRRect 外层。把 boxShadow 放进虚化层里，
    // 背景采样会把投影和卡片自己的内容一起再糊一遍，出现「重影边框」。
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: widget.isDark ? 0.22 : 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: widget.frostedGlass
          ? ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: content,
              ),
            )
          : ClipRRect(borderRadius: radius, child: content),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = resolveWorldZone(widget.primaryZoneId, widget.customZones);
    final secondary =
        resolveWorldZone(widget.secondaryZoneId, widget.customZones);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        // 仅在横屏宽幅（手机横屏 / 平板横屏）时左右分栏；
        // 平板竖屏与手机竖屏改为上下排列，避免两张卡片被挤成窄条。
        final isWide = w >= 700 && w > h;
        final compact = h < 420;
        final shortest = w < h ? w : h;
        // 时间字号按可用空间分级，外层 FittedBox 仍会等比缩小兜底。
        double timeSize;
        if (compact) {
          timeSize = 40;
        } else if (isWide && w >= 1000) {
          timeSize = 80;
        } else if (!isWide && w < h && shortest >= 700) {
          timeSize = 62;
        } else if (!isWide) {
          timeSize = 42;
        } else {
          timeSize = 56;
        }
        final labelSize = compact ? 13.0 : (timeSize >= 60 ? 17.0 : 15.0);

        final swapBtn = IconButton(
          onPressed: widget.onSwapZones,
          tooltip: AppStrings.of(context).t('wc_switch_zone'),
          icon: Icon(
            isWide ? Icons.swap_horiz_rounded : Icons.swap_vert_rounded,
            color: widget.secondaryColor,
            size: shortest >= 600 ? 30 : 26,
          ),
        );

        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: shortest >= 600 ? 32 : 20,
              vertical: compact ? 8 : 16,
            ),
            child: isWide
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: _buildZoneCard(
                          primary,
                          label: AppStrings.of(context).t('wc_primary_short'),
                          compact: compact,
                          timeSize: timeSize,
                          labelSize: labelSize,
                        ),
                      ),
                      const SizedBox(width: 10),
                      swapBtn,
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildZoneCard(
                          secondary,
                          label: AppStrings.of(context).t('wc_secondary_short'),
                          compact: compact,
                          timeSize: timeSize,
                          labelSize: labelSize,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: _buildZoneCard(
                          primary,
                          label: AppStrings.of(context).t('wc_primary_short'),
                          compact: compact,
                          timeSize: timeSize,
                          labelSize: labelSize,
                        ),
                      ),
                      swapBtn,
                      Flexible(
                        child: _buildZoneCard(
                          secondary,
                          label: AppStrings.of(context).t('wc_secondary_short'),
                          compact: compact,
                          timeSize: timeSize,
                          labelSize: labelSize,
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
