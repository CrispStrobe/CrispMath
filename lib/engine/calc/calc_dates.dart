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

const _persianMonths = [
  'Farvardin', 'Ordibehesht', 'Khordad', 'Tir', 'Mordad', 'Shahrivar', //
  'Mehr', 'Aban', 'Azar', 'Dey', 'Bahman', 'Esfand',
];
const _egyptianMonths = [
  'Thoth', 'Phaophi', 'Athyr', 'Choiak', 'Tybi', 'Mechir', 'Phamenoth', //
  'Pharmuthi', 'Pachon', 'Payni', 'Epiphi', 'Mesore', 'Epagomenae',
];
const _animals = [
  'Rat', 'Ox', 'Tiger', 'Rabbit', 'Dragon', 'Snake', 'Horse', 'Goat', //
  'Monkey', 'Rooster', 'Dog', 'Pig',
];

/// The Chinese years from 1901: the leap month in the lowest four bits (0 for
/// none), then one bit per month, set for 30 days instead of 29. Written by
/// tool/calc_references/calendars.py.
const _chineseYears = [
  0x7520, 0xea50, 0x164a5, 0x64b0, 0xa9b0, 0x15564, 0x56a0, 0xb590, 0x17522, //
  0x7520, 0x1b256, 0xb250, 0xa4b0, 0x14ab5, 0x2ad0, 0x56b0, 0xb692, 0xda90, //
  0x1d927, 0xe920, 0xd250, 0x1a4d5, 0xa560, 0x2b60, 0x15b54, 0x6d40, 0xea90, //
  0x1e922, 0xe920, 0xd266, 0x52b0, 0xa570, 0x12b65, 0xb5a0, 0x6d40, 0xec93, //
  0x7490, 0x16937, 0xa930, 0x52b0, 0xa5b6, 0xaad0, 0x56a0, 0x1b554, 0xba40, //
  0xb490, 0x1a932, 0xa950, 0x152d7, 0x5360, 0xaad0, 0x15aa5, 0x5b20, 0xda50, //
  0x1d4a3, 0xd4a0, 0xa958, 0xa970, 0x5560, 0xab56, 0xad50, 0x6d20, 0xea54, //
  0xea50, 0x64a0, 0xc973, 0xa9b0, 0x155a7, 0x56a0, 0xb690, 0x17525, 0xb520, //
  0xb250, 0x164b4, 0xa4b0, 0x14ab8, 0x2ad0, 0x56d0, 0xb696, 0xda90, 0xd920, //
  0x1d254, 0xd250, 0x1a4da, 0xa560, 0x2b60, 0x5b56, 0x6d50, 0xea90, 0x1e925, //
  0xe920, 0xd260, 0xa563, 0xa570, 0x14d68, 0x35a0, 0x6d50, 0x16c95, 0x7490, //
  0x6930, 0x152b4, 0x52b0, 0xa5b0, 0x155a2, 0x56a0, 0x1b557, 0xba40, 0xb490, //
  0x1a935, 0xa950, 0x52d0, 0xaad4, 0xab50, 0x15aa9, 0x5d20, 0xda50, 0x1d4a6, //
  0xd4a0, 0xc950, 0x152e4, 0x5560, 0xab50, 0x15b22, 0x6d20, 0xea56, 0x7250, //
  0x64b0, 0xc975, 0xcab0, 0x55a0, 0xad63, 0xb690, 0x1752b, 0xb520, 0xb250, //
  0x1a4b6, 0xa4b0, 0x4ab0, 0x55b5, 0x5ad0, 0xb6a0, 0x1b522, 0xd920, 0x1d257, //
  0xd250, 0xa550, 0x14ad5, 0x4b60, 0x5b50, 0xdaa3, 0xec90, 0x1e928, 0xe920, //
  0xd260, 0xa566, 0xa570, 0x5560, 0x6d54, 0x7550, 0x7490, 0xe933, 0x6930, //
  0x152b7, 0x52b0, 0xa5b0, 0x155a5, 0x56a0, 0xb650, 0x174a4, 0xb4a0, 0x1a958, //
  0xa950, 0x52d0, 0xaad6, 0xab50, 0x5aa0, 0xba54, 0xda50, 0xd4a0, 0x1c953, //
  0xc960, 0x194e7, 0x5560, 0xab50, 0x15b25, 0x6d20, 0xea50, 0xe4a4, 0x68b0, //
  0xc978, 0x4ab0, 0x55b0, 0xad66, 0xb6a0, 0x7520, 0x17254, 0xb450, 0xa8b0, //
  0x149b2, //
];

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
    case 'persian':
      parts = _persian(day);
      months = _persianMonths;
    case 'egyptian':
      // Years of 365 days from the first one of Nabonassar.
      final n = day - 1448638;
      parts = (n ~/ 365 + 1, n % 365 ~/ 30 + 1, n % 365 % 30 + 1);
      if (n < 0) throw const CalcError('the Egyptian years begin in 747 BC');
      months = _egyptianMonths;
    case 'chinese':
      return _chinese(day);
    case 'milankovic' || 'milanković':
      parts = _milankovic(day);
      return '${parts.$1}-${two(parts.$2)}-${two(parts.$3)} (Milanković)';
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

String _chinese(int jd) {
  var day = jd - 2415435; // 1901-02-19
  for (var i = 0; day >= 0 && i < _chineseYears.length; i++) {
    final leap = _chineseYears[i] & 15;
    for (var m = 0; m < (leap == 0 ? 12 : 13); m++) {
      final length = 29 + (_chineseYears[i] >> (4 + m) & 1);
      if (day >= length) {
        day -= length;
        continue;
      }
      final isLeap = leap != 0 && m == leap;
      final month = leap != 0 && m >= leap ? m : m + 1;
      final year = 1901 + i;
      return '${isLeap ? 'leap month' : 'month'} $month, day ${day + 1}, '
          '$year (${_animals[(year - 4) % 12]})';
    }
  }
  throw const CalcError('the Chinese calendar is known here from 1901 to 2099');
}

/// Milanković's calendar: century years are leap years if they leave 200 or
/// 600 modulo 900, so it parts from the Gregorian one in 2800.
(int, int, int) _milankovic(int jd) {
  // Years are counted from 1 March.
  int start(int y) {
    final c = y ~/ 100;
    return 1721120 + 365 * y + y ~/ 4 - c + (2 * c + 6) ~/ 9;
  }

  var year = (jd - 1721120) ~/ 365;
  while (start(year) > jd) {
    year--;
  }
  final n = jd - start(year);
  final m = (5 * n + 2) ~/ 153;
  return (year + m ~/ 10, (m + 2) % 12 + 1, n - (153 * m + 2) ~/ 5 + 1);
}

/// Persian (solar Hijri) calendar with Borkowski's rule, which gives the day
/// of the equinox in Tehran.
(int, int, int) _persian(int jd) {
  final g = DateTime.fromMillisecondsSinceEpoch((jd - 2440588) * 86400000,
      isUtc: true);
  var year = g.year - 621;
  if (year < 1 || year > 3176) {
    throw const CalcError('the Persian calendar is known here from 622 to 3797');
  }
  if (jd < _nowruz(year)) year--;
  final n = jd - _nowruz(year);
  final month = n < 186 ? n ~/ 31 : 6 + (n - 186) ~/ 30;
  return (year, month + 1, n - (month < 6 ? month * 31 : 6 + month * 30) + 1);
}

int _nowruz(int year) {
  const breaks = [
    -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181, 1210, 1635, 2060, 2097, //
    2192, 2262, 2324, 2394, 2456, 3178,
  ];
  final g = year + 621;
  var leaps = -14, i = 0, jump = 0;
  while (true) {
    jump = breaks[i + 1] - breaks[i];
    if (year < breaks[i + 1]) break;
    leaps += jump ~/ 33 * 8 + jump % 33 ~/ 4;
    i++;
  }
  final n = year - breaks[i];
  leaps += n ~/ 33 * 8 + (n % 33 + 3) ~/ 4;
  if (jump % 33 == 4 && jump - n == 4) leaps++;
  final gregorian = g ~/ 4 - (g ~/ 100 + 1) * 3 ~/ 4 - 150;
  return julianDayNumber(DateTime.utc(g, 3, 20 + leaps - gregorian));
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
