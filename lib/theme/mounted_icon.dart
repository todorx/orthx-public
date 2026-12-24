import 'package:flutter/material.dart';

import 'app_theme.dart';

/// An icon shown as a mounted print: a portrait tile with a light border (as
/// of a mat) and a soft shadow. The picture is cropped toward the top, where
/// the faces are.
///
/// Pass [border] as the mat colour: a cream on the always-red day card,
/// `c.surface` on the page. [onTap] makes it a button for a screen reader as
/// well as a finger; without it the icon is an image with the label
/// "Икона: [name]".
class MountedIcon extends StatelessWidget {
  const MountedIcon({
    super.key,
    required this.asset,
    required this.name,
    required this.border,
    this.width = 76,
    this.height = 100,
    this.radius = 10,
    this.borderWidth = 3,
    this.onTap,
    this.heroTag,
  });

  /// The bundled image.
  final String asset;

  /// The saint or feast it depicts, for the screen reader.
  final String name;

  /// The mat around the picture.
  final Color border;
  final double width;
  final double height;
  final double radius;
  final double borderWidth;
  final VoidCallback? onTap;

  /// When given (and animations are on), the frame flies between pages.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final inner = radius - borderWidth > 0 ? radius - borderWidth : 0.0;
    Widget frame = DecoratedBox(
      decoration: BoxDecoration(
        color: border,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(borderWidth),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(inner),
          child: Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.7),
            width: double.infinity,
            height: double.infinity,
            cacheWidth: (width * ratio).round(),
            // A missing file must not take the page down with it.
            errorBuilder:
                (context, error, stack) => ColoredBox(
                  color: context.colors.primaryTint,
                  child: const SizedBox.expand(),
                ),
          ),
        ),
      ),
    );
    if (heroTag != null && !MediaQuery.disableAnimationsOf(context)) {
      frame = Hero(tag: heroTag!, child: frame);
    }
    final sized = SizedBox(width: width, height: height, child: frame);
    return Semantics(
      label: 'Икона: $name',
      image: true,
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child:
          onTap == null
              ? sized
              : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: sized,
              ),
    );
  }
}
