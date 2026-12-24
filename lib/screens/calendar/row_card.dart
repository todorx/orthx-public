import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/app_widgets.dart';

/// A tappable white card of the day and month pages: an optional [leading]
/// tile, the [child] text column, and a chevron. It grows with its text and
/// is read by a screen reader as one button; [onLongPress] is offered to it
/// as an action too.
class RowCard extends StatelessWidget {
  const RowCard({
    super.key,
    required this.child,
    required this.onTap,
    this.leading,
    this.onLongPress,
    this.radius = AppRadius.card,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpace.l,
      vertical: 10,
    ),
    this.minHeight = 66,
    this.semanticLabel,
    this.showChevron = true,
  });

  final Widget child;
  /// Null for a row that opens nothing: it is then plain, with no chevron.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? leading;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double minHeight;
  final bool showChevron;

  /// What a screen reader says instead of the texts inside.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final box = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 14)],
          Expanded(child: child),
          if (showChevron && onTap != null) ...[
            const SizedBox(width: AppSpace.s),
            ExcludeSemantics(
              child: Icon(Icons.chevron_right, size: 20, color: c.muted),
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return MergeSemantics(child: box);
    return Pressable(
      onTap: onTap!,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          label: semanticLabel,
          excludeSemantics: semanticLabel != null,
          onTap: onTap,
          onLongPress: onLongPress,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onLongPress: onLongPress,
            child: box,
          ),
        ),
      ),
    );
  }
}
