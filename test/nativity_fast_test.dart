import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pravoslaven/data/orthodox_calendar.dart';
import 'package:pravoslaven/models/calendar.dart';

/// The MPC's "Правило (типик) за Божикните пости" for 2026/27, day by day:
/// S строг пост, O масло и вино, F риба. The table prints 25.12, 02.01 and
/// 03.01 twice; the second of each is 26.12, 03.01 and 04.01 by the weekdays
/// it names.
const _mpcTable = <String, String>{
  '2026-11-28': 'F',
  '2026-11-29': 'F',
  '2026-11-30': 'O',
  '2026-12-01': 'O',
  '2026-12-02': 'S',
  '2026-12-03': 'O',
  '2026-12-04': 'F',
  '2026-12-05': 'F',
  '2026-12-06': 'F',
  '2026-12-07': 'O',
  '2026-12-08': 'F',
  '2026-12-09': 'O',
  '2026-12-10': 'O',
  '2026-12-11': 'F',
  '2026-12-12': 'F',
  '2026-12-13': 'F',
  '2026-12-14': 'O',
  '2026-12-15': 'O',
  '2026-12-16': 'S',
  '2026-12-17': 'O',
  '2026-12-18': 'F',
  '2026-12-19': 'F',
  '2026-12-20': 'F',
  '2026-12-21': 'O',
  '2026-12-22': 'O',
  '2026-12-23': 'S',
  '2026-12-24': 'O',
  '2026-12-25': 'F',
  '2026-12-26': 'F',
  '2026-12-27': 'F',
  '2026-12-28': 'O',
  '2026-12-29': 'O',
  '2026-12-30': 'O',
  '2026-12-31': 'O',
  '2027-01-01': 'S',
  '2027-01-02': 'F',
  '2027-01-03': 'F',
  '2027-01-04': 'O',
  '2027-01-05': 'F',
  '2027-01-06': 'O',
};

FastType _typeOf(String code) => switch (code) {
  'S' => FastType.strictFast,
  'O' => FastType.oilFast,
  _ => FastType.fishFast,
};

void main() {
  setUpAll(() => initializeDateFormatting('mk'));

  test('every day of the 2026/27 Nativity fast is as the MPC prints it', () {
    for (final entry in _mpcTable.entries) {
      final p = entry.key.split('-').map(int.parse).toList();
      final state = OrthodoxCalendar.getCalendarState(
        DateTime(p[0], p[1], p[2]),
      );
      expect(state.fastType, _typeOf(entry.value), reason: entry.key);
      expect(state.fastName, 'Божиќен Пост (Филипов)', reason: entry.key);
    }
  });

  test('the fast runs from 28 November to Бадник and no further', () {
    String nameOn(DateTime d) => OrthodoxCalendar.getCalendarState(d).fastName;
    expect(nameOn(DateTime(2026, 11, 27)), isNot(startsWith('Божиќен')));
    expect(nameOn(DateTime(2026, 11, 28)), startsWith('Божиќен'));
    expect(nameOn(DateTime(2027, 1, 6)), startsWith('Божиќен'));
    // Божиќ, and the Wednesday and Friday after it, are not fast days.
    expect(
      OrthodoxCalendar.getCalendarState(DateTime(2027, 1, 7)).fastType,
      FastType.noFast,
    );
  });

  test('a feast raises the weekday rule in any year, and never lowers it', () {
    FastType on(int y, int m, int d) =>
        OrthodoxCalendar.getCalendarState(DateTime(y, m, d)).fastType;
    expect(on(2025, 12, 4), FastType.fishFast); // Воведение, a Thursday
    expect(on(2024, 12, 4), FastType.fishFast); // Воведение, a Wednesday
    expect(on(2020, 1, 6), FastType.oilFast); // Бадник, a Monday
    expect(on(2024, 1, 6), FastType.fishFast); // Бадник, a Saturday
    // No feast: the weekday decides, with no stricter days at the end.
    expect(on(2025, 12, 29), FastType.oilFast); // Monday
    expect(on(2025, 12, 31), FastType.strictFast); // Wednesday
  });
}
