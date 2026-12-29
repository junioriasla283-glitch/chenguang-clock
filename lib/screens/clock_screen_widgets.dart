part of 'clock_screen.dart';

/// 时钟页里自成一体的独立组件（流光烟雾滤镜、下拉提示）。

/// 烟雾流彩专用多层软雾着色遮罩：
/// 使用 4 团不同频率/相位缓慢漂移的柔和径向色雾叠加融合，
/// 再以 srcIn 裁剪到文字/图形轮廓内，杜绝单层 repeated/mirror 导致的细条纹与发黑。
class _SmokeFlowShaderMask extends StatelessWidget {
  final double phase;
  final bool isDark;
  final Widget child;

  const _SmokeFlowShaderMask({
    required this.phase,
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final t = phase * pi * 2;
    final palette = isDark
        ? const [
            Color(0xFF38BDF8), // 青蓝烟雾
            Color(0xFFA855F7), // 紫罗兰烟雾
            Color(0xFFFB7185), // 柔粉珊瑚烟雾
            Color(0xFFFBBF24), // 琥珀金烟雾
            Color(0xFF34D399), // 薄荷翠烟雾
          ]
        : const [
            Color(0xFF0284C7),
            Color(0xFF7C3AED),
            Color(0xFFE11D48),
            Color(0xFFD97706),
            Color(0xFF059669),
          ];

    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) {
        final safeBounds =
            (bounds.isEmpty || bounds.width <= 0 || bounds.height <= 0)
                ? const Rect.fromLTWH(0, 0, 1, 1)
                : bounds;
        final driftX = sin(t * 0.61) * 0.42;
        final driftY = cos(t * 0.47) * 0.34;
        final angle = t * 0.23;
        final begin = Alignment(
          -cos(angle) * 1.15 + driftX * 0.35,
          -sin(angle) * 0.85 + driftY * 0.35,
        );
        final end = Alignment(
          cos(angle) * 1.15 + driftX * 0.35,
          sin(angle) * 0.85 + driftY * 0.35,
        );

        Color shiftColor(int baseIndex, double offset) {
          final pos =
              (phase * palette.length + baseIndex + offset) % palette.length;
          final i0 = pos.floor() % palette.length;
          final i1 = (i0 + 1) % palette.length;
          final f = pos - pos.floor();
          final smooth = f * f * (3.0 - 2.0 * f);
          return Color.lerp(palette[i0], palette[i1], smooth)!;
        }

        return LinearGradient(
          begin: begin,
          end: end,
          tileMode: TileMode.clamp,
          stops: const [0.0, 0.25, 0.50, 0.75, 1.0],
          colors: [
            shiftColor(0, 0.0),
            shiftColor(1, sin(t * 0.7) * 0.35),
            shiftColor(2, cos(t * 0.5) * 0.40),
            shiftColor(3, sin(t * 0.9) * 0.30),
            shiftColor(4, cos(t * 0.6) * 0.35),
          ],
        ).createShader(safeBounds);
      },
      child: child,
    );
  }
}

/// 天气详情底部“还可继续下滑”的渐隐提示，箭头轻微上下浮动。
class _ScrollMoreHint extends StatefulWidget {
  final String label;
  final Color color;
  final Color gradientColor;
  final Color accent;

  const _ScrollMoreHint({
    required this.label,
    required this.color,
    required this.gradientColor,
    required this.accent,
  });

  @override
  State<_ScrollMoreHint> createState() => _ScrollMoreHintState();
}

class _ScrollMoreHintState extends State<_ScrollMoreHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  late final Animation<double> _offset = Tween<double>(
    begin: -1.5,
    end: 2.5,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 22, bottom: 2),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            widget.gradientColor.withValues(alpha: 0),
            widget.gradientColor,
          ],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.label,
            style: TextStyle(color: widget.color, fontSize: 11.5),
          ),
          const SizedBox(width: 2),
          AnimatedBuilder(
            animation: _offset,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, _offset.value),
              child: child,
            ),
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: widget.accent,
            ),
          ),
        ],
      ),
    );
  }
}
