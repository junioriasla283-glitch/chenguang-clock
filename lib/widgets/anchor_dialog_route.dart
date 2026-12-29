import 'package:flutter/material.dart';

/// 以 [anchorCenter]（被点击图标的全局中心）为起点的详情弹窗路由。
///
/// 进入时卡片从点击位置缩小、平移并淡入到屏幕中央；关闭时沿原路径收回，
/// 模拟 Material 容器变换（container transform）的观感。不依赖 animations
/// 包，内部仅使用 [PageRouteBuilder] 与位移 / 缩放 / 透明度组合。
///
/// [anchorCenter] 为空时退化为居中的轻微缩放淡入，仍比系统默认弹窗柔和。
Future<T?> showAnchorDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Offset? anchorCenter,
  bool barrierDismissible = true,
  Color? barrierColor,
  Duration expandDuration = const Duration(milliseconds: 300),
  Duration collapseDuration = const Duration(milliseconds: 230),
}) {
  final mediaSize = MediaQuery.sizeOf(context);
  final screenCenter = mediaSize.center(Offset.zero);
  // 弹窗使用对称 inset，中心即屏幕中心；起点位移 = 点击点 - 屏幕中心。
  final delta =
      anchorCenter == null ? Offset.zero : anchorCenter - screenCenter;

  return Navigator.of(context, rootNavigator: true).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.42),
      transitionDuration: expandDuration,
      reverseTransitionDuration: collapseDuration,
      pageBuilder: (context, animation, secondaryAnimation) =>
          builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: const Interval(0.12, 1.0, curve: Curves.easeOut),
            reverseCurve: Curves.easeIn,
          ),
          child: AnimatedBuilder(
            animation: curved,
            builder: (context, _) {
              final e = curved.value;
              // 起点略小并整体平移到点击处；终点回到正中、原始大小。
              final scale = 0.68 + 0.32 * e;
              return Transform.translate(
                offset: delta * (1 - e),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.center,
                  child: child,
                ),
              );
            },
          ),
        );
      },
    ),
  );
}
