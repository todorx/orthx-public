import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'app_widgets.dart';

/// A pulsing wrapper for placeholder shapes: the opacity drifts between 1 and
/// 0.55 over 1.2 s, ease in-out. It stands still when the system asks for
/// fewer animations.
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.child});

  final Widget child;

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final Animation<double> _opacity = Tween<double>(
    begin: 1,
    end: 0.55,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  bool _animating = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _animating) {
      _controller.stop();
      _controller.value = 0;
      _animating = false;
    } else if (!still && !_animating) {
      _controller.repeat(reverse: true);
      _animating = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_animating) return widget.child;
    return FadeTransition(opacity: _opacity, child: widget.child);
  }
}

/// A rounded bar, the stand-in for a line of text.
class SkeletonBar extends StatelessWidget {
  const SkeletonBar({super.key, this.width, this.height = 12});

  /// A fraction of the available width when below 1, else logical pixels;
  /// all of it when null.
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.line,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: SizedBox(height: height, width: double.infinity),
    );
    final w = width;
    if (w == null) return bar;
    if (w <= 1) return FractionallySizedBox(widthFactor: w, child: bar);
    return SizedBox(width: w, child: bar);
  }
}

/// Placeholder rows shaped like the real ones (a card with a small label bar
/// over a title bar), pulsing gently. Read by a screen reader as
/// [semanticLabel] alone, and a live region so it is heard when it appears.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    required this.semanticLabel,
    this.count = 3,
    this.spacing = AppSpace.s,
  });

  final String semanticLabel;
  final int count;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: SkeletonPulse(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) SizedBox(height: spacing),
              const SkeletonCard(),
            ],
          ],
        ),
      ),
    );
  }
}

/// One placeholder card: a short label bar over a longer title bar.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: 14),
      constraints: BoxConstraints(minHeight: 66),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBar(width: 0.3, height: 10),
          SizedBox(height: 10),
          SkeletonBar(width: 0.7, height: 14),
        ],
      ),
    );
  }
}
