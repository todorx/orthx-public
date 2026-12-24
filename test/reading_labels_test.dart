import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/screens/calendar/readings.dart';

void main() {
  final bundle =
      jsonDecode(
            File(
              'assets/data/orthocal_lectionary_slavic.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final rows = (bundle['r'] as List).cast<List>();
  final latin = RegExp('[A-Za-z]');

  test('every reading description in the lectionary shows in Macedonian', () {
    final left = {
      for (final r in rows)
        if ((r[2] as String).isNotEmpty &&
            latin.hasMatch(localizeReadingDescription(r[2] as String)))
          r[2] as String,
    };
    expect(left, isEmpty);
    expect(
      localizeReadingDescription('Transfiguration'),
      'Преображение Господово',
    );
    expect(localizeReadingDescription('3rd Reading'), '3. читање');
  });

  test('every reading source in the lectionary shows in Macedonian', () {
    final left = {
      for (final r in rows)
        if (latin.hasMatch(localizeReadingSource(r[1] as String)))
          r[1] as String,
    };
    expect(left, isEmpty);
    expect(localizeReadingSource('3rd Matins Gospel'), '3. Утринско Евангелие');
    expect(
      localizeReadingSource('12th Passion Gospel'),
      '12. Страсно Евангелие',
    );
  });

  test('the lectionary no longer carries the Florovsky memorial', () {
    final names = (bundle['c'] as List).cast<List>().map((c) => c[1]);
    expect(names.where((n) => '$n'.contains('Florovsky')), isEmpty);
  });
}
