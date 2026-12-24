import 'package:flutter_test/flutter_test.dart';
import 'package:pravoslaven/data/orthocal_engine/calendar_math.dart';

/// Guards the Julian reckoning the whole app is built on.
///
/// The expected values here are external facts, not output captured from this
/// engine, so the test fails if the maths drifts rather than agreeing with a
/// regression. Orthodox Pascha dates are the published ones; the Julian
/// offsets are the calendar's own definition.
void main() {
  group('Pascha', () {
    // Orthodox Pascha in the civil (Gregorian) calendar.
    const paschaGregorian = <int, (int, int)>{
      2020: (4, 19),
      2021: (5, 2),
      2022: (4, 24),
      2023: (4, 16),
      2024: (5, 5),
      2025: (4, 20),
      2026: (4, 12),
      2027: (5, 2),
      2028: (4, 16),
      2029: (4, 8),
      2030: (4, 28),
      2035: (4, 29),
    };

    test('falls on the published date every year', () {
      paschaGregorian.forEach((year, expected) {
        final (y, m, d) = jdnToGregorian(computePaschaJdn(year));
        expect(
          (y, m, d),
          (year, expected.$1, expected.$2),
          reason: 'Pascha $year',
        );
      });
    });

    test('is always a Sunday', () {
      for (var year = 2020; year <= 2040; year++) {
        // JDN 0 was a Monday, so a Sunday is jdn % 7 == 6.
        expect(computePaschaJdn(year) % 7, 6, reason: 'Pascha $year');
      }
    });

    test('pdist is 0 on Pascha and 39 on Ascension', () {
      for (var year = 2020; year <= 2035; year++) {
        final pascha = computePaschaJdn(year);
        final (py, pm, pd) = jdnToJulian(pascha);
        expect(
          computeJulianPaschaDistance(py, pm, pd).$1,
          0,
          reason: 'Pascha $year',
        );

        final (ay, am, ad) = jdnToJulian(pascha + 39);
        expect(
          computeJulianPaschaDistance(ay, am, ad).$1,
          39,
          reason: 'Ascension $year',
        );
      }
    });
  });

  group('Julian conversion', () {
    test('the gap is 13 days now and widens to 14 in March 2100', () {
      // Christmas: 7 January civil is 25 December on the church calendar.
      expect(gregorianToJulian(2026, 1, 7), (2025, 12, 25));
      expect(gregorianToJulian(2100, 2, 28), (2100, 2, 15));
      // 2100 is a leap year on the Julian calendar but not on the Gregorian,
      // so Julian 29 February exists and is what pushes the gap to 14 days.
      expect(gregorianToJulian(2100, 3, 14), (2100, 2, 29));
      expect(gregorianToJulian(2100, 3, 15), (2100, 3, 1));
    });

    test('round-trips through the Julian day number', () {
      for (var jdn = 2458849; jdn < 2458849 + 4000; jdn += 37) {
        final (gy, gm, gd) = jdnToGregorian(jdn);
        expect(gregorianToJdn(gy, gm, gd), jdn);
        final (jy, jm, jd) = jdnToJulian(jdn);
        expect(julianToJdn(jy, jm, jd), jdn);
      }
    });

    test('weekdayFromPdist agrees with the civil weekday', () {
      for (var year = 2020; year <= 2030; year++) {
        final pascha = computePaschaJdn(year);
        for (final offset in [0, 1, 7, 39, 49, -48]) {
          final (y, m, d) = jdnToGregorian(pascha + offset);
          // DateTime: Monday = 1 .. Sunday = 7. Engine: Sunday = 0.
          final civil = DateTime(y, m, d).weekday % 7;
          expect(
            weekdayFromPdist(offset),
            civil,
            reason: '$year pdist $offset',
          );
        }
      }
    });
  });
}
