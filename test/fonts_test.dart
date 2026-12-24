import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/theme/app_theme.dart';

/// A family named in the theme but missing from pubspec.yaml falls back to the
/// platform font without any error, so it is checked here.
void main() {
  test('every family the theme names is declared and its files exist', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final declared = <String, List<String>>{};
    String? family;
    for (final line in pubspec.split('\n')) {
      final f = RegExp(r'^\s*-\s*family:\s*(.+?)\s*$').firstMatch(line);
      if (f != null) {
        family = f.group(1);
        declared[family!] = [];
        continue;
      }
      final a = RegExp(r'^\s*-\s*asset:\s*(assets/fonts/\S+)').firstMatch(line);
      if (a != null && family != null) declared[family]!.add(a.group(1)!);
    }

    final named = {fontUi, fontSerif, fontDyslexic};
    for (final name in named) {
      expect(declared.containsKey(name), isTrue, reason: '$name not declared');
      expect(declared[name], isNotEmpty, reason: '$name has no asset');
      for (final asset in declared[name]!) {
        expect(File(asset).existsSync(), isTrue, reason: '$asset is missing');
      }
    }
  });

  test('no family the theme does not use is left bundled', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('PT Sans'), isFalse);
    expect(pubspec.contains('PT Serif'), isFalse);
  });

  test('weights are set on the variable axis as well as on fontWeight', () {
    final style = uiTextStyle(15, weight: 600);
    expect(style.fontWeight, FontWeight.w600);
    expect(style.fontVariations, [const FontVariation('wght', 600)]);
    // Lora stops at 700, Manrope at 800.
    expect(
      appTextStyle(family: fontSerif, size: 15, weight: 800).fontVariations,
      [const FontVariation('wght', 700)],
    );
    expect(uiTextStyle(15, weight: 800).fontVariations, [
      const FontVariation('wght', 800),
    ]);
  });
}
