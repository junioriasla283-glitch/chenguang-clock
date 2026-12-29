import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

class FlipClockDisplay extends StatelessWidget {
  final String timeText;
  final String? periodText;
  final Color primaryColor;
  final Color secondaryColor;
  final bool isDark;
  final double height;
  final Shader Function(Rect bounds)? activeShaderBuilder;

  const FlipClockDisplay({
    super.key,
    required this.timeText,
    this.periodText,
    required this.primaryColor,
    required this.secondaryColor,
    required this.isDark,
    required this.height,
    this.activeShaderBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final parts = timeText.split(':');
    final cardBg = isDark ? const Color(0xFF111216) : const Color(0xFFEEEEEE);
    final borderColor = isDark ? const Color(0xFF262A33) : const Color(0xFFD5D5D5);
    final splitLineColor = isDark ? const Color(0xCC000000) : const Color(0x55000000);
    final digitFontSize = height * 0.64;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (periodText != null && periodText!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 8),
            child: Text(
              periodText!,
              style: TextStyle(
                color: secondaryColor,
                fontSize: height * 0.2,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.5,
              ),
            ),
          ),
        for (int i = 0; i < parts.length; i++) ...[
          if (i > 0)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: height * 0.06),
              child: SizedBox(
                height: height,
                child: Center(
                  child: Text(
                    ':',
                    style: TextStyle(
                      color: primaryColor.withValues(alpha: 0.75),
                      fontSize: digitFontSize * 0.85,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          _FlipCard(
            value: parts[i],
            cardWidth: height * 1.12,
            cardHeight: height,
            fontSize: digitFontSize,
            cardBg: cardBg,
            borderColor: borderColor,
            splitLineColor: splitLineColor,
            textColor: primaryColor,
            shaderBuilder: activeShaderBuilder,
          ),
        ],
      ],
    );
  }
}

class _FlipCard extends StatelessWidget {
  final String value;
  final double cardWidth;
  final double cardHeight;
  final double fontSize;
  final Color cardBg;
  final Color borderColor;
  final Color splitLineColor;
  final Color textColor;
  final Shader Function(Rect bounds)? shaderBuilder;

  const _FlipCard({
    required this.value,
    required this.cardWidth,
    required this.cardHeight,
    required this.fontSize,
    required this.cardBg,
    required this.borderColor,
    required this.splitLineColor,
    required this.textColor,
    this.shaderBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final textWidget = Text(
      value,
      key: ValueKey<String>(value),
      style: TextStyle(
        color: shaderBuilder != null ? Colors.white : textColor,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: 1.0,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    final renderedText = shaderBuilder != null
        ? ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: shaderBuilder!,
            child: textWidget,
          )
        : textWidget;

    return RepaintBoundary(
      child: Container(
      width: cardWidth,
      height: cardHeight,
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(cardHeight * 0.14),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, anim) {
              return AnimatedBuilder(
                animation: anim,
                child: child,
                builder: (context, ch) {
                  final angle = (1.0 - anim.value) * (math.pi / 2) * 0.65;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.002)
                      ..rotateX(angle),
                    child: Opacity(
                      opacity: anim.value.clamp(0.0, 1.0),
                      child: ch,
                    ),
                  );
                },
              );
            },
            child: renderedText,
          ),
          Positioned(
            left: 0,
            right: 0,
            child: Container(
              height: 2.2,
              color: splitLineColor,
            ),
          ),
        ],
      ),
      ),
    );
  }
}
