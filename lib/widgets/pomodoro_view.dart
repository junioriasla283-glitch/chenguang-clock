import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';

class PomodoroView extends StatefulWidget {
  final Color primaryColor;
  final Color secondaryColor;
  final double fontScale;
  final Shader Function(Rect bounds)? activeShaderBuilder;
  final bool showRainbowShadow;
  final VoidCallback? onCompletedSpeak;

  const PomodoroView({
    super.key,
    required this.primaryColor,
    required this.secondaryColor,
    required this.fontScale,
    this.activeShaderBuilder,
    this.showRainbowShadow = false,
    this.onCompletedSpeak,
  });

  @override
  State<PomodoroView> createState() => _PomodoroViewState();
}

class _PomodoroViewState extends State<PomodoroView>
    with AutomaticKeepAliveClientMixin {
  static const _presetsMinutes = [5, 15, 25, 45];

  int _selectedSeconds = 25 * 60;
  int _remainingSeconds = 25 * 60;
  bool _isRunning = false;
  Timer? _timer;

  @override
  bool get wantKeepAlive => true;

  bool get _isCustomDuration =>
      !_presetsMinutes.any((m) => m * 60 == _selectedSeconds);

  void _selectPreset(int minutes) => _selectDuration(minutes * 60);

  void _selectDuration(int seconds) {
    if (seconds <= 0) return;
    _timer?.cancel();
    setState(() {
      _selectedSeconds = seconds;
      _remainingSeconds = seconds;
      _isRunning = false;
    });
  }

  String _durationLabel(int totalSeconds, AppStrings strings) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    if (m == 0) {
      return strings.t('d_sec_only', <String, String>{'s': '$s'});
    }
    if (s == 0) {
      return strings.t('d_min_only', <String, String>{'m': '$m'});
    }
    return strings.t('d_min_sec', <String, String>{'m': '$m', 's': '$s'});
  }

  String _formatClock(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    if (h > 0) return '${two(h)}:${two(m)}:${two(s)}';
    return '${two(m)}:${two(s)}';
  }

  Future<void> _showCustomDurationDialog() async {
    var minutes = (_selectedSeconds ~/ 60).clamp(0, 180);
    var seconds = _selectedSeconds % 60;

    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final total = minutes * 60 + seconds;
            final canConfirm = total > 0;
            return AlertDialog(
              title: Text(AppStrings.of(context).t('pomo_custom_title')),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 380,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatClock(total),
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: widget.primaryColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _buildDurationSlider(
                        label: AppStrings.of(context).t('s_minute_unit'),
                        value: minutes,
                        max: 180,
                        onChanged: (v) =>
                            setDialogState(() => minutes = v),
                      ),
                      _buildDurationSlider(
                        label: AppStrings.of(context).t('unit_sec'),
                        value: seconds,
                        max: 59,
                        onChanged: (v) =>
                            setDialogState(() => seconds = v),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(AppStrings.of(context).t('s_cancel')),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: widget.primaryColor,
                    foregroundColor: buttonFgColor,
                  ),
                  onPressed: canConfirm
                      ? () => Navigator.of(dialogContext).pop(total)
                      : null,
                  child: Text(AppStrings.of(context).t('s_ok')),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null) {
      _selectDuration(result);
    }
  }

  Color get buttonFgColor =>
      widget.primaryColor.computeLuminance() > 0.5
          ? Colors.black
          : Colors.white;

  Widget _buildDurationSlider({
    required String label,
    required int value,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 40,
          child: Text(
            label,
            style: TextStyle(color: widget.secondaryColor, fontSize: 14),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: max.toDouble(),
            divisions: max,
            label: '$value',
            activeColor: widget.primaryColor,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: TextStyle(
              color: widget.primaryColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  void _toggleStartPause() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() {
        _isRunning = false;
      });
      return;
    }

    if (_remainingSeconds <= 0) {
      _remainingSeconds = _selectedSeconds;
    }

    setState(() {
      _isRunning = true;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
        });
        HapticFeedback.heavyImpact();
        widget.onCompletedSpeak?.call();
      } else {
        setState(() {
          _remainingSeconds -= 1;
        });
      }
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = _selectedSeconds;
      _isRunning = false;
    });
  }

  String _formatRemaining() => _formatClock(_remainingSeconds);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    final fontSize = (isTablet ? 176.0 : 148.0) * widget.fontScale;
    final hasShader = widget.activeShaderBuilder != null;
    final outlineBorderColor = widget.secondaryColor.withValues(alpha: 0.28);

    final timeText = _formatRemaining();
    final baseStyle = TextStyle(
      color: hasShader ? Colors.white : widget.primaryColor,
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: 1.05,
      letterSpacing: 2,
      fontFamily: 'monospace',
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget timeWidget = Text(
      timeText,
      maxLines: 1,
      softWrap: false,
      style: baseStyle,
    );

    if (hasShader) {
      final masked = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: widget.activeShaderBuilder!,
        child: timeWidget,
      );
      timeWidget = widget.showRainbowShadow
          ? Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  timeText,
                  maxLines: 1,
                  softWrap: false,
                  style: baseStyle.copyWith(
                    color: Colors.transparent,
                    shadows: const [
                      Shadow(
                        color: Color(0x99000000),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                masked,
              ],
            )
          : masked;
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppStrings.of(context).t('pomo_hint'),
              style: TextStyle(
                color: widget.secondaryColor.withValues(alpha: 0.65),
                fontSize: isTablet ? 16 : 14,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: RepaintBoundary(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: timeWidget,
                ),
              ),
            ),
            const SizedBox(height: 14),
            // 第一行：时长选择（预设 + 自定义）。
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ..._presetsMinutes.map((min) {
                  final active =
                      _selectedSeconds == min * 60 && !_isRunning;
                  return OutlinedButton(
                    onPressed: () => _selectPreset(min),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: active
                          ? widget.primaryColor
                          : widget.secondaryColor,
                      side: BorderSide(
                        color: active
                            ? widget.primaryColor
                            : outlineBorderColor,
                      ),
                    ),
                    child: Text(AppStrings.of(context)
                        .t('d_min_only', <String, String>{'m': '$min'})),
                  );
                }),
                Builder(
                  builder: (context) {
                    final active = _isCustomDuration && !_isRunning;
                    return OutlinedButton.icon(
                      onPressed: _showCustomDurationDialog,
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: Text(
                        _isCustomDuration
                            ? _durationLabel(_selectedSeconds, AppStrings.of(context))
                            : AppStrings.of(context).t('s_custom'),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: active
                            ? widget.primaryColor
                            : widget.secondaryColor,
                        side: BorderSide(
                          color: active
                              ? widget.primaryColor
                              : outlineBorderColor,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 第二行：开始/暂停、重置。
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: _toggleStartPause,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.primaryColor,
                    foregroundColor: buttonFgColor,
                  ),
                  icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
                  label: Text(AppStrings.of(context)
                      .t(_isRunning ? 'w_pause' : 'w_start')),
                ),
                OutlinedButton(
                  onPressed: _reset,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.secondaryColor,
                    side: BorderSide(color: outlineBorderColor),
                  ),
                  child: Text(AppStrings.of(context).t('w_reset')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
