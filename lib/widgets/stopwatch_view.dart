import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

class StopwatchView extends StatefulWidget {
  final Color primaryColor;
  final Color secondaryColor;
  final double fontScale;
  final Shader Function(Rect bounds)? activeShaderBuilder;
  final bool showRainbowShadow;

  const StopwatchView({
    super.key,
    required this.primaryColor,
    required this.secondaryColor,
    required this.fontScale,
    this.activeShaderBuilder,
    this.showRainbowShadow = false,
  });

  @override
  State<StopwatchView> createState() => _StopwatchViewState();
}

class _StopwatchViewState extends State<StopwatchView>
    with AutomaticKeepAliveClientMixin {
  final Stopwatch _stopwatch = Stopwatch();
  final ValueNotifier<Duration> _elapsedNotifier =
      ValueNotifier<Duration>(Duration.zero);
  final List<String> _laps = [];
  Timer? _ticker;
  bool _isTickerEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled;
    if (enabled != _isTickerEnabled) {
      _isTickerEnabled = enabled;
      _syncTicker();
    }
  }

  /// 仅在“秒表运行中且当前页可见”时保留 50ms 刷新；
  /// 滑到其他页面时停掉高频定时器（Stopwatch 本身仍计时），减少空转耗电。
  void _syncTicker() {
    final shouldTick = _stopwatch.isRunning && _isTickerEnabled;
    if (shouldTick && _ticker == null) {
      _startTicker();
    } else if (!shouldTick && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted) return;
      _elapsedNotifier.value = _stopwatch.elapsed;
    });
  }

  @override
  bool get wantKeepAlive => true;

  void _toggle() {
    if (_stopwatch.isRunning) {
      _stopwatch.stop();
      _ticker?.cancel();
      _ticker = null;
      setState(() {});
    } else {
      _stopwatch.start();
      // 若当前页不可见（TickerMode 关闭），先不启动高频刷新，回到本页时由
      // didChangeDependencies -> _syncTicker 自动恢复。
      if (_isTickerEnabled) _startTicker();
      setState(() {});
    }
  }

  void _lap() {
    if (!_stopwatch.isRunning) return;
    setState(() {
      _laps.insert(0, _format(_stopwatch.elapsed));
      if (_laps.length > 4) _laps.removeLast();
    });
  }

  void _reset() {
    _ticker?.cancel();
    _ticker = null;
    _stopwatch.stop();
    _stopwatch.reset();
    _elapsedNotifier.value = Duration.zero;
    setState(() {
      _laps.clear();
    });
  }

  String _format(Duration d) {
    final hours = d.inHours;
    final mins = (d.inMinutes % 60).toString().padLeft(2, '0');
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    final centis = ((d.inMilliseconds % 1000) ~/ 10).toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mins:$secs.$centis';
    }
    return '$mins:$secs.$centis';
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _elapsedNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;
    final fontSize = (isTablet ? 156.0 : 130.0) * widget.fontScale;
    final hasShader = widget.activeShaderBuilder != null;
    final buttonFg = widget.primaryColor.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;
    final outlineBorderColor = widget.secondaryColor.withValues(alpha: 0.28);

    final baseStyle = TextStyle(
      color: hasShader ? Colors.white : widget.primaryColor,
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: 1.05,
      letterSpacing: 2,
      fontFamily: 'monospace',
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget timeWidget = ValueListenableBuilder<Duration>(
      valueListenable: _elapsedNotifier,
      builder: (context, _, __) {
        final timeText = _format(_stopwatch.elapsed);
        final textWidget = Text(
          timeText,
          maxLines: 1,
          softWrap: false,
          style: baseStyle,
        );
        if (!hasShader) return textWidget;
        final masked = ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: widget.activeShaderBuilder!,
          child: textWidget,
        );
        if (!widget.showRainbowShadow) return masked;
        return Stack(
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
        );
      },
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppStrings.of(context).t('sw_hint'),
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
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: _toggle,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.primaryColor,
                    foregroundColor: buttonFg,
                  ),
                  icon: Icon(_stopwatch.isRunning ? Icons.pause : Icons.play_arrow),
                  label: Text(AppStrings.of(context)
                      .t(_stopwatch.isRunning ? 'w_pause' : 'w_start')),
                ),
                OutlinedButton(
                  onPressed: _stopwatch.isRunning ? _lap : null,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.secondaryColor,
                    side: BorderSide(color: outlineBorderColor),
                  ),
                  child: Text(AppStrings.of(context).t('w_lap')),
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
            if (_laps.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                children: List.generate(_laps.length, (i) {
                  return Text(
                    '#${_laps.length - i}  ${_laps[i]}',
                    style: TextStyle(
                      color: widget.secondaryColor.withValues(alpha: 0.7),
                      fontSize: isTablet ? 15 : 13,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  );
                }),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
