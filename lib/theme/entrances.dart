import 'package:flutter/material.dart';

import 'tokens.dart';

/// Plays once when first built: [child] fades from 0.3 to 1 and rises [dy]
/// points, after [delay]. With the phone's "reduce motion" on it is simply
/// there.
class RiseIn extends StatefulWidget {
  const RiseIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 600),
    this.dy = 22,
    this.curve = AppMotion.ease,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double dy;
  final Curve curve;

  @override
  State<RiseIn> createState() => _RiseInState();
}

class _RiseInState extends State<RiseIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
      return;
    }
    final total = widget.delay + widget.duration;
    _controller.duration = total;
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = (widget.delay + widget.duration).inMilliseconds;
    final begin = total == 0 ? 0.0 : widget.delay.inMilliseconds / total;
    final t = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, 1, curve: widget.curve),
    );
    return AnimatedBuilder(
      animation: t,
      child: widget.child,
      builder: (context, child) {
        final v = t.value;
        return Opacity(
          opacity: (0.3 + 0.7 * v).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, widget.dy * (1 - v)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Plays once when first built: [child] grows from [from] to full size (with
/// the springy [AppMotion.pop] curve unless another is given) while fading
/// from 0.3, and optionally turning from [rotateFrom] back to upright.
class PopIn extends StatefulWidget {
  const PopIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 600),
    this.from = 0.8,
    this.rotateFrom = 0,
    this.curve = AppMotion.pop,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double from;

  /// Starting angle in radians; it turns to 0.
  final double rotateFrom;
  final Curve curve;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
      return;
    }
    _controller.duration = widget.delay + widget.duration;
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = (widget.delay + widget.duration).inMilliseconds;
    final begin = total == 0 ? 0.0 : widget.delay.inMilliseconds / total;
    final eased = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, 1, curve: widget.curve),
    );
    final linear = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, 1),
    );
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final v = eased.value;
        return Opacity(
          opacity: (0.3 + 0.7 * linear.value).clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: widget.rotateFrom * (1 - v),
            child: Transform.scale(
              scale: widget.from + (1 - widget.from) * v,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
