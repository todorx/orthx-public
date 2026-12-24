/// Julian/Gregorian calendar math used by the offline orthocal engine.
/// Ported from orthocal-python `calendarium/datetools.py` (MIT).
library;

int gregorianToJdn(int year, int month, int day) {
  final a = (14 - month) ~/ 12;
  final y = year + 4800 - a;
  final m = month + 12 * a - 3;
  return day +
      (153 * m + 2) ~/ 5 +
      365 * y +
      y ~/ 4 -
      y ~/ 100 +
      y ~/ 400 -
      32045;
}

int julianToJdn(int year, int month, int day) {
  final a = (14 - month) ~/ 12;
  final y = year + 4800 - a;
  final m = month + 12 * a - 3;
  return day + (153 * m + 2) ~/ 5 + 365 * y + y ~/ 4 - 32083;
}

(int, int, int) jdnToGregorian(int jdn) {
  final a = jdn + 32044;
  final b = (4 * a + 3) ~/ 146097;
  final c = a - 146097 * b ~/ 4;
  final d = (4 * c + 3) ~/ 1461;
  final e = c - 1461 * d ~/ 4;
  final m = (5 * e + 2) ~/ 153;
  return (
    100 * b + d - 4800 + m ~/ 10,
    m + 3 - 12 * (m ~/ 10),
    e - (153 * m + 2) ~/ 5 + 1,
  );
}

(int, int, int) jdnToJulian(int jdn) {
  final c = jdn + 32082;
  final d = (4 * c + 3) ~/ 1461;
  final e = c - 1461 * d ~/ 4;
  final m = (5 * e + 2) ~/ 153;
  return (
    d - 4800 + m ~/ 10,
    m + 3 - 12 * (m ~/ 10),
    e - (153 * m + 2) ~/ 5 + 1,
  );
}

(int, int, int) gregorianToJulian(int year, int month, int day) =>
    jdnToJulian(gregorianToJdn(year, month, day));

/// JDN of Pascha (Julian reckoning) for the given church year.
int computePaschaJdn(int year) {
  final a = year % 4;
  final b = year % 7;
  final c = year % 19;
  final d = (19 * c + 15) % 30;
  final e = (2 * a + 4 * b - d + 34) % 7;
  final month = (d + e + 114) ~/ 31;
  final day = (d + e + 114) % 31 + 1;
  return julianToJdn(year, month, day);
}

/// Distance of a Julian calendar date from Pascha, plus the church year.
/// Year drops back one if distance < -77.
(int, int) computeJulianPaschaDistance(int year, int month, int day) {
  final jdn = julianToJdn(year, month, day);
  var y = year;
  var distance = jdn - computePaschaJdn(y);
  if (distance < -77) {
    y -= 1;
    distance = jdn - computePaschaJdn(y);
  }
  return (distance, y);
}

/// 0 = Sunday .. 6 = Saturday.
int weekdayFromPdist(int distance) => distance % 7;

(int, int, int, int) surroundingWeekends(int distance) {
  final weekday = weekdayFromPdist(distance);
  final saturdayBefore = distance - weekday - 1;
  final sundayBefore = distance - 7 + ((7 - weekday) % 7);
  final saturdayAfter = distance + 7 - ((weekday + 1) % 7);
  final sundayAfter = distance + 7 - weekday;
  return (saturdayBefore, sundayBefore, saturdayAfter, sundayAfter);
}
