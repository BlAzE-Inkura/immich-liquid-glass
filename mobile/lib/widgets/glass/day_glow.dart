import 'package:flutter/material.dart';
import 'package:immich_mobile/widgets/glass/thumb_hash_color.dart';

/// Soft color wash behind a section. Gradients only, no blur filter.
class DayGlow extends StatelessWidget {
  const DayGlow({
    super.key,
    this.thumbHash,
    this.colors,
    this.child,
    this.primaryCenter = const Alignment(-0.4, -0.6),
    this.secondaryCenter = const Alignment(0.8, 0.9),
    this.smooth = false,
  });

  final String? thumbHash;
  final ({Color primary, Color secondary})? colors;
  final Widget? child;
  final Alignment primaryCenter;
  final Alignment secondaryCenter;

  /// Extra color stops so a large day wash does not band.
  final bool smooth;

  @override
  Widget build(BuildContext context) {
    final glow = colors ?? glassGlowColors(thumbHash);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: primaryCenter,
          radius: 1.2,
          colors: [
            glow.primary.withValues(alpha: 0.35),
            if (smooth) glow.primary.withValues(alpha: 0.18),
            glow.secondary.withValues(alpha: 0.16),
            Colors.transparent,
          ],
          stops: smooth ? const [0, 0.28, 0.55, 1] : const [0, 0.45, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: secondaryCenter,
            radius: 1.05,
            colors: [
              glow.secondary.withValues(alpha: 0.22),
              if (smooth) glow.secondary.withValues(alpha: 0.08),
              Colors.transparent,
            ],
            stops: smooth ? const [0, 0.45, 1] : const [0, 1],
          ),
        ),
        child: child,
      ),
    );
  }
}

/// One glow pair per bucket, so scrolling does not recompute the thumb hash.
class GlassGlowCache {
  static final Map<String, ({Color primary, Color secondary})> _values = {};

  static ({Color primary, Color secondary}) resolve(String bucketKey, String? thumbHash) {
    return _values.putIfAbsent('$bucketKey|$thumbHash', () => glassGlowColors(thumbHash));
  }
}
