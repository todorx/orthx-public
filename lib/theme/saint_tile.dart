import 'package:flutter/material.dart';

import '../data/saint_icons.dart';
import '../data/saint_initial.dart';
import 'app_theme.dart';

/// The square tile a saint is shown by in a list: a thumbnail of the bundled
/// icon where the set has one for the saint, else the saint's initial in the
/// serif on the pale red. Both are one shape, 48 square with rounded corners.
/// Pure paint: the card around it carries the semantics.
///
/// With [heroTag] (and animations on) an icon thumbnail flies to the icon at
/// the head of the saint's page.
///
/// The images are sourced by tool/fetch_icons.py and credited on the app's
/// website.
class SaintTile extends StatelessWidget {
  const SaintTile({
    super.key,
    required this.name,
    this.size = 48,
    this.heroTag,
  });

  final String name;
  final double size;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initial = Text(
      SaintInitial.of(name),
      style: headingTextStyle(size * 0.46, weight: 600, color: c.primaryText),
    );
    final asset = SaintIcons.assetFor(name);
    final shape = BorderRadius.circular(12);
    Widget tile = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: shape,
        color: c.primaryTint,
        border: asset == null ? null : Border.all(color: c.line),
      ),
      child:
          asset == null
              ? initial
              : Image.asset(
                asset,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.7),
                width: double.infinity,
                height: double.infinity,
                cacheWidth:
                    (size * MediaQuery.devicePixelRatioOf(context)).round(),
                // A missing or unreadable file must not take the page down
                // with it.
                errorBuilder: (context, error, stack) => initial,
              ),
    );
    if (asset != null &&
        heroTag != null &&
        !MediaQuery.disableAnimationsOf(context)) {
      tile = Hero(tag: heroTag!, child: tile);
    }
    return ExcludeSemantics(child: tile);
  }
}
