// lib/engine/calc/calc_dates.dart
//
// Calendars, day counts and lunar phases for the extended calculator.

import 'dart:math' as math;

import 'calc_number.dart';

int _daysFromEpoch(DateTime t) =>
    DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000;

/// Julian day number of the civil date (at noon).
int julianDayNumber(DateTime t) =>
    (DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch / 86400000)
        .round() +
    2440588;

int isoWeek(DateTime t) {
  final thursday = DateTime.utc(t.year, t.month, t.day + 4 - t.weekday);
  return (thursday.difference(DateTime.utc(thursday.year)).inDays) ~/ 7 + 1;
}

int dayOfYear(DateTime t) =>
    DateTime.utc(t.year, t.month, t.day).difference(DateTime.utc(t.year)).inDays + 1;

bool isLeapYear(int y) => y % 4 == 0 && y % 100 != 0 || y % 400 == 0;

int daysInMonthOf(DateTime t) => DateTime.utc(t.year, t.month + 1, 0).day;

/// Day-count conventions as numbered by spreadsheets: 0 US 30/360,
/// 1 actual/actual, 2 actual/360, 3 actual/365, 4 European 30/360.
int dayCount(DateTime a, DateTime b, int basis) {
  if (basis >= 1 && basis <= 3) return _daysFromEpoch(b) - _daysFromEpoch(a);
  var d1 = a.day, d2 = b.day;
  if (basis == 0) {
    final lastFeb = a.month == 2 && a.day == daysInMonthOf(a);
    if (lastFeb && b.month == 2 && b.day == daysInMonthOf(b)) d2 = 30;
    if (lastFeb) d1 = 30;
    if (d2 == 31 && d1 >= 30) d2 = 30;
    if (d1 == 31) d1 = 30;
  } else if (basis == 4) {
    if (d1 == 31) d1 = 30;
    if (d2 == 31) d2 = 30;
  } else {
    throw const CalcError('the day count basis is 0, 1, 2, 3 or 4');
  }
  return (b.year - a.year) * 360 + (b.month - a.month) * 30 + d2 - d1;
}

double yearFraction(DateTime a, DateTime b, int basis) {
  if (b.isBefore(a)) (a, b) = (b, a);
  final days = dayCount(a, b, basis);
  switch (basis) {
    case 1:
      final anniversary = DateTime.utc(a.year + 1, a.month, a.day);
      if (!b.isAfter(anniversary)) {
        // Within a year: 366 when a 29 February lies in the span.
        var leap = false;
        for (var y = a.year; y <= b.year; y++) {
          if (!isLeapYear(y)) continue;
          final feb = DateTime.utc(y, 2, 29);
          if (!feb.isBefore(a) && !feb.isAfter(b)) leap = true;
        }
        if (a.year == b.year && isLeapYear(a.year)) leap = true;
        return days / (leap ? 366 : 365);
      }
      var total = 0;
      for (var y = a.year; y <= b.year; y++) {
        total += isLeapYear(y) ? 366 : 365;
      }
      return days / (total / (b.year - a.year + 1));
    case 3:
      return days / 365;
    default:
      return days / 360;
  }
}

/// Fraction of the synodic month at [t] (0 new, 0.25 first quarter, 0.5
/// full), from the leading terms of Meeus' lunar and solar longitudes.
double lunarPhase(DateTime t) {
  final jd = t.millisecondsSinceEpoch / 86400000 + 2440587.5;
  // Terrestrial time runs about 69 s ahead.
  final c = (jd + 69 / 86400 - 2451545) / 36525;
  double rad(double d) => d % 360 * math.pi / 180;
  final d = rad(297.8501921 + 445267.1114034 * c - 0.0018819 * c * c);
  final m = rad(357.5291092 + 35999.0502909 * c - 0.0001536 * c * c);
  final mp = rad(134.9633964 + 477198.8675055 * c + 0.0087414 * c * c);
  final f = rad(93.272095 + 483202.0175233 * c - 0.0036539 * c * c);
  const terms = [
    (6.288774, 0, 0, 1, 0), (1.274027, 2, 0, -1, 0), (0.658314, 2, 0, 0, 0), //
    (0.213618, 0, 0, 2, 0), (-0.185116, 0, 1, 0, 0), (-0.114332, 0, 0, 0, 2), //
    (0.058793, 2, 0, -2, 0), (0.057066, 2, -1, -1, 0), (0.053322, 2, 0, 1, 0), //
    (0.045758, 2, -1, 0, 0), (-0.040923, 0, 1, -1, 0), (-0.03472, 1, 0, 0, 0), //
    (-0.030383, 0, 1, 1, 0), (0.015327, 2, 0, 0, -2), (-0.012528, 0, 0, 1, 2), //
    (0.01098, 0, 0, 1, -2), (0.010675, 4, 0, -1, 0), (0.010034, 0, 0, 3, 0),
  ];
  var moon = 0.0;
  for (final (k, a, b, e, g) in terms) {
    moon += k * math.sin(a * d + b * m + e * mp + g * f);
  }
  final sun = (1.914602 - 0.004817 * c) * math.sin(m) +
      0.019993 * math.sin(2 * m) +
      0.000289 * math.sin(3 * m);
  final mean = 297.8501921 + 445267.1114034 * c - 0.0018819 * c * c;
  // Aberration of the sun is 0.0057°.
  return ((mean + moon - sun + 0.0057) / 360) % 1;
}

/// First instant after [from] at which the phase reaches [phase].
DateTime nextLunarPhase(DateTime from, double phase) {
  var ahead = (phase - lunarPhase(from)) % 1;
  if (ahead < 1e-6) ahead += 1;
  var t = from.add(Duration(seconds: (ahead * 29.530588 * 86400).round()));
  for (var i = 0; i < 8; i++) {
    var off = (phase - lunarPhase(t)) % 1;
    if (off > 0.5) off -= 1;
    t = t.add(Duration(seconds: (off * 29.530588 * 86400).round()));
  }
  return t;
}

const _islamicMonths = [
  'Muharram', 'Safar', "Rabi' al-Awwal", "Rabi' al-Thani", //
  'Jumada al-Awwal', 'Jumada al-Thani', 'Rajab', "Sha'ban", 'Ramadan', //
  'Shawwal', "Dhu al-Qi'dah", 'Dhu al-Hijjah',
];
const _hebrewMonths = [
  'Nisan', 'Iyar', 'Sivan', 'Tammuz', 'Av', 'Elul', 'Tishrei', //
  'Cheshvan', 'Kislev', 'Tevet', 'Shevat', 'Adar', 'Adar II',
];
const _copticMonths = [
  'Thout', 'Paopi', 'Hathor', 'Koiak', 'Tobi', 'Meshir', 'Paremhat', //
  'Parmouti', 'Pashons', 'Paoni', 'Epip', 'Mesori', 'Pi Kogi Enavot',
];
const _ethiopianMonths = [
  'Mäskäräm', 'Ṭəqəmt', 'Ḫədar', 'Taḫśaś', 'Ṭərr', 'Yäkatit', 'Mägabit', //
  'Miyazya', 'Gənbot', 'Säne', 'Ḥamle', 'Nähase', 'Ṗagume',
];
const _indianMonths = [
  'Chaitra', 'Vaishakha', 'Jyaishtha', 'Ashadha', 'Shravana', 'Bhadra', //
  'Ashvin', 'Kartika', 'Agrahayana', 'Pausha', 'Magha', 'Phalguna',
];

bool isCalendarName(String name) => const {
      'gregorian', 'julian', 'islamic', 'hebrew', 'coptic', 'ethiopian', //
      'indian',
    }.contains(name);

/// [t] written in another calendar, or null for an unknown calendar name.
String? formatInCalendar(DateTime t, String name) {
  String two(int v) => v.toString().padLeft(2, '0');
  final (int, int, int) parts;
  List<String>? months;
  final day = julianDayNumber(t);
  switch (name) {
    case 'gregorian' || 'date' || 'iso':
      return '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}';
    case 'julian':
      parts = _julian(day);
      return '${parts.$1}-${two(parts.$2)}-${two(parts.$3)} (Julian)';
    case 'islamic':
      parts = _islamic(day);
      months = _islamicMonths;
    case 'hebrew':
      parts = _hebrew(day);
      months = _hebrewMonths;
      if (parts.$2 == 12 && _hebrewLeap(parts.$1)) {
        return '${parts.$3} Adar I ${parts.$1}';
      }
    case 'coptic':
      parts = _alexandrian(day, 1825030);
      months = _copticMonths;
    case 'ethiopian':
      parts = _alexandrian(day, 1724221);
      months = _ethiopianMonths;
    case 'indian':
      parts = _indian(t);
      months = _indianMonths;
    default:
      return null;
  }
  return '${parts.$3} ${months[parts.$2 - 1]} ${parts.$1}';
}

(int, int, int) _julian(int jd) {
  final c = jd + 32082;
  final d = (4 * c + 3) ~/ 1461;
  final e = c - 1461 * d ~/ 4;
  final m = (5 * e + 2) ~/ 153;
  return (d - 4800 + m ~/ 10, m + 3 - 12 * (m ~/ 10), e - (153 * m + 2) ~/ 5 + 1);
}

/// Tabular (civil) Islamic calendar; observed dates may differ by a day.
(int, int, int) _islamic(int jd) {
  final year = (30 * (jd - 1948440) + 10646) ~/ 10631;
  int start(int y, int m) =>
      (29.5 * (m - 1)).ceil() + (y - 1) * 354 + (3 + 11 * y) ~/ 30 + 1948440;
  final month = math.min(12, ((jd - 29 - start(year, 1)) / 29.5).ceil() + 1);
  return (year, math.max(1, month), jd - start(year, math.max(1, month)) + 1);
}

/// Twelve 30-day months and five or six extra days (Coptic, Ethiopian).
(int, int, int) _alexandrian(int jd, int epoch) {
  final n = jd - epoch;
  final year = (4 * n + 1463) ~/ 1461;
  final start = 365 * (year - 1) + year ~/ 4;
  final day = n - start;
  return (year, day ~/ 30 + 1, day % 30 + 1);
}

/// Indian national (Saka) calendar.
(int, int, int) _indian(DateTime t) {
  final newYear = isLeapYear(t.year) ? 21 : 22;
  var year = t.year - 78;
  var start = DateTime.utc(t.year, 3, newYear);
  var leap = isLeapYear(t.year);
  if (DateTime.utc(t.year, t.month, t.day).isBefore(start)) {
    year--;
    leap = isLeapYear(t.year - 1);
    start = DateTime.utc(t.year - 1, 3, leap ? 21 : 22);
  }
  var day = DateTime.utc(t.year, t.month, t.day).difference(start).inDays;
  final lengths = [leap ? 31 : 30, 31, 31, 31, 31, 31, 30, 30, 30, 30, 30, 30];
  var month = 0;
  while (day >= lengths[month]) {
    day -= lengths[month++];
  }
  return (year, month + 1, day + 1);
}

bool _hebrewLeap(int y) => (7 * y + 1) % 19 < 7;

int _hebrewNewYear(int y) {
  final months = (235 * y - 234) ~/ 19;
  final parts = 12084 + 13753 * months;
  var day = months * 29 + parts ~/ 25920;
  if (3 * (day + 1) % 7 < 3) day++;
  return day;
}

int _hebrewDelay(int y) {
  final last = _hebrewNewYear(y - 1), here = _hebrewNewYear(y), next = _hebrewNewYear(y + 1);
  if (next - here == 356) return 2;
  return here - last == 382 ? 1 : 0;
}

int _hebrewStart(int y) => 347996 + _hebrewNewYear(y) + _hebrewDelay(y) + 2;

(int, int, int) _hebrew(int jd) {
  var year = ((jd - 347996) * 98496 / 35975351).floor();
  while (_hebrewStart(year + 1) <= jd) {
    year++;
  }
  while (_hebrewStart(year) > jd) {
    year--;
  }
  final length = _hebrewStart(year + 1) - _hebrewStart(year);
  final leap = _hebrewLeap(year);
  final order = [7, 8, 9, 10, 11, 12, if (leap) 13, 1, 2, 3, 4, 5, 6];
  int days(int m) => switch (m) {
        8 => length % 10 == 5 ? 30 : 29,
        9 => length % 10 == 3 ? 29 : 30,
        12 => leap ? 30 : 29,
        2 || 4 || 6 || 10 || 13 => 29,
        _ => 30,
      };
  var day = jd - _hebrewStart(year);
  for (final m in order) {
    if (day < days(m)) return (year, m, day + 1);
    day -= days(m);
  }
  throw StateError('unreachable');
}
