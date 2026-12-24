import 'orthocal_engine/calendar_math.dart';
import 'orthodox_calendar.dart';

/// Pascha and the twelve great feasts, the days every Orthodox calendar,
/// the MPC's included, marks as great feasts.
///
/// They are the only service rank the app shows. The MPC publishes its
/// commemorations but no typikon ranks for the other days, and the
/// lectionary's own ranks follow the OCA (it gives the Apostle Matthew a
/// great-feast sign, for one), so polyeleos, vigil and doxology are left out.
bool isGreatFeast(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  final easter = OrthodoxCalendar.getOrthodoxEaster(day.year);
  final fromEaster = day.difference(easter).inDays;
  // Palm Sunday, Pascha, the Ascension and Pentecost.
  if (const {-7, 0, 39, 49}.contains(fromEaster)) return true;
  final (_, month, d) = gregorianToJulian(day.year, day.month, day.day);
  return _fixedGreatFeasts.contains(month * 100 + d);
}

/// The fixed great feasts by their church (Julian) month and day.
const Set<int> _fixedGreatFeasts = {
  908, // Рождество на Пресвета Богородица (Мала Богородица)
  914, // Воздвижение на Чесниот Крст (Крстовден)
  1121, // Воведение на Пресвета Богородица
  1225, // Рождество Христово (Божиќ)
  106, // Богојавление (Водици)
  202, // Сретение Господово
  325, // Благовештение
  806, // Преображение Господово
  815, // Успение на Пресвета Богородица (Голема Богородица)
};
