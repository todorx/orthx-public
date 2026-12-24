import 'package:flutter/material.dart';

import 'app_theme.dart';

/// A rubric: the small red capitals a service book prints over a text
/// ("ТРОПАР", "КОНДАК", "ГЛАС 4"). It is a heading for a screen reader.
class Rubric extends StatelessWidget {
  const Rubric(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: label,
      excludeSemantics: true,
      child: Text(
        label.toUpperCase(),
        style: uiTextStyle(
          AppType.caption,
          weight: 600,
          letterSpacing: 1.2,
          color: context.colors.primaryText,
        ),
      ),
    );
  }
}

/// The text of a prayer split from its closing "Амин.", which is set apart in
/// the red: ([body], [amen]). [amen] is null when the text does not end so.
({String body, String? amen}) splitAmen(String text) {
  final match = RegExp(
    r'^(.*?)\s*(?<!\p{L})(Амин\.?)\s*$',
    dotAll: true,
    unicode: true,
  ).firstMatch(text.trim());
  if (match == null || match.group(1)!.isEmpty) {
    return (body: text.trim(), amen: null);
  }
  return (body: match.group(1)!, amen: match.group(2)!);
}
