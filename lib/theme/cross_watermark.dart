import 'package:flutter/material.dart';

/// The Вељуса cross, white and faint, laid over a red card as a watermark.
/// Place it with a [Positioned] inside a clipped [Stack] so the card's edge
/// cuts it off. Hidden from screen readers.
class CrossWatermark extends StatelessWidget {
  const CrossWatermark({super.key, this.opacity = 0.2});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Opacity(
        opacity: opacity,
        child: Image.asset(
          'assets/images/cross-white.png',
          fit: BoxFit.contain,
          errorBuilder: (context, error, stack) => const SizedBox(),
        ),
      ),
    );
  }
}
