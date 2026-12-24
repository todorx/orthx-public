/// Words and small computations the day and month screens share: Macedonian
/// month and weekday names written out here (so nothing depends on the date
/// symbols having been loaded), the spoken label of a day, and the lay-rule
/// calendar state of a date, remembered.
library;

import '../../data/orthodox_calendar.dart';
import '../../models/calendar.dart';
import '../../theme/typikon_sign.dart';

/// Month names; the nominative and the genitive are spelled alike.
const List<String> _months = [
  'јануари',
  'февруари',
  'март',
  'април',
  'мај',
  'јуни',
  'јули',
  'август',
  'септември',
  'октомври',
  'ноември',
  'декември',
];

const List<String> _monthAbbreviations = [
  'ЈАН',
  'ФЕВ',
  'МАР',
  'АПР',
  'МАЈ',
  'ЈУН',
  'ЈУЛ',
  'АВГ',
  'СЕП',
  'ОКТ',
  'НОЕ',
  'ДЕК',
];

/// Monday first, as [DateTime.weekday] counts.
const List<String> _weekdays = [
  'понеделник',
  'вторник',
  'среда',
  'четврток',
  'петок',
  'сабота',
  'недела',
];

const List<String> _weekdayAbbreviations = [
  'Пон',
  'Вто',
  'Сре',
  'Чет',
  'Пет',
  'Саб',
  'Нед',
];

/// The weekday's initials for the month grid, Monday first.
const List<String> weekdayInitials = ['П', 'В', 'С', 'Ч', 'П', 'С', 'Н'];

/// "ноември".
String monthNameOf(int month) => _months[month - 1];

/// "Ноември".
String monthTitleOf(int month) {
  final name = _months[month - 1];
  return name[0].toUpperCase() + name.substring(1);
}

/// "НОЕ".
String monthAbbreviationOf(int month) => _monthAbbreviations[month - 1];

/// "среда".
String weekdayNameOf(DateTime date) => _weekdays[date.weekday - 1];

/// "Сре".
String weekdayAbbreviationOf(DateTime date) =>
    _weekdayAbbreviations[date.weekday - 1];

/// "11 ноември".
String dayAndMonth(DateTime date) => '${date.day} ${monthNameOf(date.month)}';

/// "Ноември 2026".
String monthAndYear(int year, int month) => '${monthTitleOf(month)} $year';

/// The same civil day, ignoring the time of day.
bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Names of the four long fasts and the one the date falls in, or null when
/// [fastName] is not one of them.
bool isLongFast(String fastName) =>
    fastName.startsWith('Божиќен') ||
    fastName.startsWith('Велигденски') ||
    fastName.startsWith('Петровденски') ||
    fastName.startsWith('Богородичен');

/// What a long fast's first day is called: "Почеток на Божиќниот пост".
String longFastStartTitle(String fastName) {
  if (fastName.startsWith('Божиќен')) return 'Почеток на Божиќниот пост';
  if (fastName.startsWith('Велигденски')) return 'Почеток на Великиот пост';
  if (fastName.startsWith('Петровденски')) {
    return 'Почеток на Петровденскиот пост';
  }
  return 'Почеток на Богородичниот пост';
}

/// What a screen reader says about a day: "11 ноември, среда, пост со риба".
/// A day of a long fast also names it, since the mark alone says only how
/// strictly the day is kept. A [rank] (the sign the grid draws) is said too:
/// "празник со бдение".
String dayLabel(DateTime date, DailyCalendarState state, {TypikonRank? rank}) {
  final buffer = StringBuffer('${dayAndMonth(date)}, ${weekdayNameOf(date)}');
  if (state.fastType != FastType.noFast) {
    buffer.write(', ${state.fastType.displayName.toLowerCase()}');
    if (isLongFast(state.fastName)) buffer.write(', ${state.fastName}');
  }
  if (state.feastName != null) buffer.write(', празник: ${state.feastName}');
  if (rank != null) buffer.write(', ${rank.dayLabel}');
  return buffer.toString();
}

final Map<int, DailyCalendarState> _layStates = {};

/// The calendar state of [date] by the rule kept in the world, remembered: the
/// month grid and the week strip ask for the same days over and over.
DailyCalendarState layState(DateTime date) {
  final key = date.year * 10000 + date.month * 100 + date.day;
  final known = _layStates[key];
  if (known != null) return known;
  if (_layStates.length > 800) _layStates.clear();
  return _layStates[key] = OrthodoxCalendar.getCalendarState(
    DateTime(date.year, date.month, date.day),
  );
}
