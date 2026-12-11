import 'dart:ui';

import 'package:flutter/material.dart';

/// Edge that carries the bright hairline of the liquid-glass surface.
enum LiquidGlassHighlight { top, bottom, end }

/// Frosted iOS-like bar. Photos behind it stay visible through the blur.
class LiquidGlassBar extends StatelessWidget {
  const LiquidGlassBar({super.key, required this.child, this.highlight = LiquidGlassHighlight.top});

  final Widget child;
  final LiquidGlassHighlight highlight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = (isDark ? const Color(0xFF1A1A1C) : const Color(0xFFF7F7F8)).withValues(alpha: isDark ? 0.52 : 0.58);
    final bright = Colors.white.withValues(alpha: isDark ? 0.30 : 0.92);
    final brightSide = BorderSide(color: bright, width: 0.8);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tint,
            border: Border(
              top: highlight == LiquidGlassHighlight.top ? brightSide : BorderSide.none,
              bottom: highlight == LiquidGlassHighlight.bottom ? brightSide : BorderSide.none,
              right: highlight == LiquidGlassHighlight.end ? brightSide : BorderSide.none,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
