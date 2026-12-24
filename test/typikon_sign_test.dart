import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/theme/app_theme.dart';
import 'package:pravoslaven/theme/typikon_sign.dart';

void main() {
  test('Pascha and the twelve great feasts of 2026 have the sign', () {
    final feasts = [
      DateTime(2026, 1, 7), // Рождество Христово
      DateTime(2026, 1, 19), // Богојавление
      DateTime(2026, 2, 15), // Сретение
      DateTime(2026, 4, 5), // Цветници
      DateTime(2026, 4, 7), // Благовештение
      DateTime(2026, 4, 12), // Велигден
      DateTime(2026, 5, 21), // Вознесение
      DateTime(2026, 5, 31), // Педесетница
      DateTime(2026, 8, 19), // Преображение
      DateTime(2026, 8, 28), // Успение
      DateTime(2026, 9, 21), // Рождество на Богородица
      DateTime(2026, 9, 27), // Крстовден
      DateTime(2026, 12, 4), // Воведение
    ];
    for (final date in feasts) {
      expect(TypikonRank.ofDate(date), TypikonRank.greatFeast, reason: '$date');
    }
    var count = 0;
    for (
      var d = DateTime(2026);
      d.year == 2026;
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      if (TypikonRank.ofDate(d) != null) count++;
    }
    expect(count, feasts.length);
  });

  test(
    'feasts the MPC keeps in red but that are not great feasts have none',
    () {
      for (final date in [
        DateTime(2026, 11, 21), // Аранѓеловден
        // Апостол Матеј, which the lectionary ranks a great feast.
        DateTime(2026, 11, 29),
        DateTime(2026, 12, 8), // Свети Климент Охридски
        DateTime(2026, 12, 19), // Свети Никола
        DateTime(2026, 7, 12), // Петровден
        DateTime(2026, 8, 2), // Илинден
      ]) {
        expect(TypikonRank.ofDate(date), isNull, reason: '$date');
      }
    },
  );

  test('each rank is named in Macedonian', () {
    expect(TypikonRank.sixStichera.spoken, 'служба со шест стихири');
    expect(TypikonRank.doxology.spoken, 'служба со големо славословие');
    expect(TypikonRank.polyeleos.spoken, 'полиелеј');
    expect(TypikonRank.vigil.spoken, 'бдение');
    expect(TypikonRank.greatFeast.spoken, 'голем празник');
    expect(TypikonRank.vigil.dayLabel, 'празник со бдение');
  });

  for (final dark in [false, true]) {
    testWidgets('a sign names itself and paints, dark: $dark', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(darkTheme: dark),
          home: Scaffold(
            body: Column(
              children: [
                for (final rank in TypikonRank.values) TypikonSign(rank: rank),
              ],
            ),
          ),
        ),
      );
      for (final rank in TypikonRank.values) {
        expect(find.bySemanticsLabel(rank.spoken), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
      handle.dispose();
    });
  }
}
