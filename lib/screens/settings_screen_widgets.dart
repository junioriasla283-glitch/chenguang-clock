part of 'settings_screen.dart';

/// 设置页专用的独立小组件（按压反馈、阻尼滚动、素材自检弹窗）。

/// 毛玻璃卡片与导航项的按压缩放反馈组件。
/// 使用 Listener 捕获按下/抬起/取消，不抢占子组件 InkWell/ListTile 的点击手势。
class _SettingsGlassPress extends StatefulWidget {
  const _SettingsGlassPress({required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<_SettingsGlassPress> createState() => _SettingsGlassPressState();
}

class _SettingsGlassPressState extends State<_SettingsGlassPress> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value || !mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.972 : 1.0,
        duration: Duration(milliseconds: _pressed ? 110 : 200),
        curve: _pressed ? Curves.easeOutQuad : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// 设置页上下滑动阻尼滚动物理曲线：丝滑回弹并带柔和阻尼感。
class _DampedSettingsScrollPhysics extends BouncingScrollPhysics {
  const _DampedSettingsScrollPhysics({super.parent});

  @override
  _DampedSettingsScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _DampedSettingsScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  double frictionFactor(double overscrollFraction) {
    final remain = (1.0 - overscrollFraction).clamp(0.0, 1.0);
    return 0.42 * remain * remain;
  }

  @override
  SpringDescription get spring =>
      const SpringDescription(mass: 0.9, stiffness: 180.0, damping: 24.0);
}

/// 天气视频自检弹窗：打开即开始检测，实时刷新进度，可随时关闭。
class _MediaSelfCheckDialog extends StatefulWidget {
  const _MediaSelfCheckDialog({required this.t});

  final String Function(String key, Map<String, String>? args) t;

  @override
  State<_MediaSelfCheckDialog> createState() => _MediaSelfCheckDialogState();
}

class _MediaSelfCheckDialogState extends State<_MediaSelfCheckDialog> {
  final WeatherMediaRepository _repo = WeatherMediaRepository.instance;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_onChanged);
    unawaited(_repo.beginSelfCheck());
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _repo.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool running = _repo.busy;
    return AlertDialog(
      title: Text(widget.t('s_media_check_title', null)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (running) ...[
            Row(
              children: <Widget>[
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(widget.t('s_media_check_running', null)),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Text(
            widget.t('s_media_check_result', <String, String>{
              'n': '${_repo.readyClipCount}',
              't': '${_repo.totalClipCount}',
            }),
          ),
          const SizedBox(height: 8),
          Text(
            widget.t('s_media_check_pending', <String, String>{
              'n': '${_repo.missingOnlineCount}',
            }),
          ),
          const SizedBox(height: 8),
          Text(
            _repo.lastError == null
                ? widget.t('s_media_check_none', null)
                : widget.t('s_media_check_error', <String, String>{
                    'e': _repo.lastError!,
                  }),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.t('s_media_check_close', null)),
        ),
      ],
    );
  }
}
