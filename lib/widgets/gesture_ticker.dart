import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import 'app_glass_icon.dart';

/// 设置页宽屏顶部的「快捷手势」单条轮播条。
///
/// - 进入设置后自动逐条上下切换，每条停留数秒，保证看得清；
/// - 点击整条弹出完整手势说明（长文案 / 小语种也能看全）；
/// - 窄屏不使用本组件，仍在设置内容区展示完整手势卡片。
class GestureTicker extends StatefulWidget {
  final bool isDark;
  final Color cardBg;
  final Color fgColor;
  final Color subFgColor;
  final Color dividerColor;
  final double radius;

  /// 是否正在展示。收起（滚出视线）时传 false，轮播定时器会停掉。
  final bool active;

  const GestureTicker({
    super.key,
    required this.isDark,
    required this.cardBg,
    required this.fgColor,
    required this.subFgColor,
    required this.dividerColor,
    this.radius = 14,
    this.active = true,
  });

  @override
  State<GestureTicker> createState() => _GestureTickerState();
}

class _GestureTickerState extends State<GestureTicker> {
  /// 每条手势停留时间（不含切换动画）。刻意放慢，避免追着文字看。
  static const Duration _dwell = Duration(milliseconds: 3600);
  static const Duration _switchDuration = Duration(milliseconds: 450);

  List<String> _lines = const <String>[];
  int _index = 0;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 语言切换后 AppStrings 变化，这里会重新解析并回到第一条。
    final body = AppStrings.of(context).t('gesture_guide_body');
    final parsed = _parseLines(body);
    if (!_sameLines(parsed, _lines)) {
      _lines = parsed;
      _index = 0;
    }
    _restartTimer();
  }

  @override
  void didUpdateWidget(covariant GestureTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool _sameLines(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// 把多语言文案里的「• 」项目符号去掉，拆成单条轮播文本。
  List<String> _parseLines(String body) {
    return body
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map((e) => e.replaceFirst(RegExp(r'^[•·\-\*]\s*'), ''))
        .toList(growable: false);
  }

  void _restartTimer() {
    _timer?.cancel();
    if (!widget.active) return;
    if (_lines.length <= 1) return;
    _timer = Timer.periodic(_dwell, (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % _lines.length);
    });
  }

  void _showDetail(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: widget.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppGlassIcon(
                      kind: AppGlassIconKind.gesture,
                      size: 28,
                      isDark: widget.isDark,
                      withBadge: true,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: widget.fgColor,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: MaterialLocalizations.of(dialogContext)
                          .closeButtonTooltip,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: widget.subFgColor,
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(
                      body,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.65,
                        color: widget.subFgColor,
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(
                      MaterialLocalizations.of(dialogContext).okButtonLabel,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final title = strings.t('gesture_guide_title');
    final body = strings.t('gesture_guide_body');
    final current = _lines.isEmpty ? '' : _lines[_index % _lines.length];

    return Semantics(
      button: true,
      label: title,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: widget.cardBg.withValues(
              alpha: widget.isDark ? 0.72 : 0.88,
            ),
            child: InkWell(
              onTap: () => _showDetail(title, body),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.radius),
                  border: Border.all(
                    color: widget.dividerColor,
                    width: 0.9,
                  ),
                ),
                child: Row(
                  children: [
                    AppGlassIcon(
                      kind: AppGlassIconKind.gesture,
                      size: 24,
                      isDark: widget.isDark,
                      withBadge: true,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: _switchDuration,
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          final offset = Tween<Offset>(
                            begin: const Offset(0, 0.5),
                            end: Offset.zero,
                          ).animate(animation);
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: offset,
                              child: child,
                            ),
                          );
                        },
                        child: Text(
                          current,
                          key: ValueKey<int>(_index),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: widget.fgColor.withValues(alpha: 0.92),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: widget.subFgColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
