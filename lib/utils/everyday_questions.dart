// lib/utils/everyday_questions.dart
//
// Questions about dates, percentages, loans, numbers and the world as people
// ask them, in the four languages of the app: `days until 24 december`,
// `80 is what percent of 200`, `prime factors of 360`. Each becomes a formula
// of the calculator language, so the history shows how it was understood.

import '../engine/triangle_solver.dart';
import 'number_separators.dart' show readBareList;
import 'small_questions.dart';
import 'worded_questions.dart';
import 'world_time.dart';
import 'written_dates.dart';
import '../engine/calc/calc_constants.dart';
import '../engine/calc/calc_functions.dart';
import '../engine/calc/calc_units.dart';
import '../engine/symbolic_expr.dart' show kKnownFunctions;
import '../engine/calc/calc_datasets.dart';

const _l = 'A-Za-zÀ-ÖØ-öø-ÿ';

final _patterns = <String, RegExp>{};
RegExp _re(String pattern) => _patterns[pattern] ??=
    RegExp(pattern, caseSensitive: false);

/// [source] as a formula, or null if it is none of these questions.
///
/// [today] is the day that `until` and `ago` count from. [known] are names
/// with a value, which are never taken for words.
String? readQuestion(String source,
    {DateTime? today, Set<String> known = const {}}) {
  final dated = readWrittenDates(source);
  if (dated == source) return _readQuestion(source, today: today, known: known);
  // With points, which say that they were written as a date
  final pointed = dated.replaceAllMapped(RegExp(r'(\d{4})-(\d\d)-(\d\d)'),
      (m) => source.contains(m[0]!) ? m[0]! : '${m[3]}.${m[2]}.${m[1]}');
  return _readQuestion(pointed, today: today, known: known) ??
      _readQuestion(dated, today: today, known: known) ??
      // On its own it could be two subtractions.
      (RegExp(r'^\s*\d{4}-\d\d-\d\d\s*$').hasMatch(dated)
          ? '${dated.trim()} + 0 days'
          : dated);
}

String? _readQuestion(String source,
    {DateTime? today, Set<String> known = const {}}) {
  final list = readBareList(source);
  if (list != null) return list;
  if (source.length > 200 ||
      !_word.hasMatch(source) && !_worthARead.hasMatch(source)) {
    return null;
  }
  if (known.isNotEmpty &&
      _word.allMatches(source).any((m) => known.contains(m[0]))) {
    return _storedDates(source.trim(), known);
  }
  final now = today ?? DateTime.now();
  final asked = source.trim();
  // `Date` is the head of a column in the notepad.
  if (RegExp(r'^(?:Date|Time|Datum|Uhrzeit)$').hasMatch(asked)) return null;
  if (_whatTime.hasMatch(asked)) {
    return '${now.hour}:${'${now.minute}'.padLeft(2, '0')}';
  }
  if (_whatDate.hasMatch(asked)) return 'today + 0 days';
  final s = source
      .trim()
      .replaceFirst(RegExp(r'\s*[?？]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll('’', "'");
  // `is 5 less than 12` asks, `5 less than 12` is a sum.
  final than = _re(r'^(?:is|ist|est-ce que|es) (\S+(?: [a-zµ/]+)?) (?:(less|smaller|fewer|lower|kleiner|weniger|inférieur|menor)|more|greater|larger|bigger|higher|größer|mehr|supérieur|mayor) (?:than|als|à|que) (\S+(?: [a-zµ/]+)?)$')
      .firstMatch(s);
  if (than != null && RegExp(r'^[\d.(√-]').hasMatch(than[1]!)) {
    return '${than[1]} ${than[2] == null ? '>' : '<'} ${than[3]}';
  }
  final read = readSmallQuestion(s, now) ??
      readWorldTime(s, now) ??
      _clock(s) ??
      _dates(s, now) ??
      _percentages(s) ??
      _money(s) ??
      _bill(s) ??
      _triangle(s) ??
      _shapes(s) ??
      _digits(s) ??
      _numbers(s) ??
      _chance(s) ??
      _random(s) ??
      _units(s) ??
      readWordedQuestion(s) ??
      _call(s);
  if (read != null) return read;
  final named = _constants(s);
  return named == s ? null : named;
}

/// No word, and still something to read: `1+2+...+9`, `1h 30m`.
final _worthARead = RegExp(r'\d,\s*(?:\.{2,3}|…)\s*$|\d\)\s*(?:x|×|·)\s*\(-?[\d.]+,|^-?\d[\d.]*\s*°?[cfCF] °?[cfCF]$|^\d*[.,]\d+(?:\.{3}|…)$|^P\s*\(|\d[CP]\d|°[CF]|\d:\d|[-+*×·]\s*(?:\.{2,3}|…)|\d\s*[hm]\s*\d|:\s*\d{3}|\d[kM]?\s*(?:\|\||∥)\s*\d');
final _word = RegExp("[$_l]{2,}|\\d['′]\\s*\\d");

final _whatTime = _re("^(?:(?:the\\s+)?(?:current\\s+)?time(?:\\s+now)?|now|jetzt|uhrzeit|"
    "what(?:'s|\\s+is)?\\s+(?:the\\s+)?time(?:\\s+is\\s+it)?|wie\\s+spät(?:\\s+ist\\s+es)?|maintenant|ahora|"
    "quelle\\s+heure(?:\\s+est[- ]il)?|qué\\s+hora(?:\\s+es)?)(?:\\s+now)?\\s*\\??\$");
final _whatDate = _re("^(?:today(?:'s\\s+date)?|heute|aujourd'hui|hoy|(?:the\\s+)?(?:current\\s+)?date|datum|"
    "what(?:'s|\\s+is)\\s+(?:the\\s+|today's\\s+)?date(?:\\s+today)?|welches\\s+datum(?:\\s+(?:ist|haben\\s+wir)\\s+heute)?)"
    "\\s*\\??\$");

// === Times of day ==========================================================

const _span =
    r'((?:\d+(?:[.,]\d+)?\s*(?:hours?|hrs?|h|minutes?|mins?|min|stunden?|std|'
    r'minuten?|heures?|horas?|minutos?)\s*(?:and\s+|und\s+|et\s+|y\s+)?)+)';
const _at = r'(\d{1,2})(?::(\d\d))?\s*(a\.?m\.?|p\.?m\.?|uhr)(?:\s*(\d\d))?|'
    r'(noon|midnight|mittag|mitternacht|midi|minuit|mediod[ií]a|medianoche)|'
    r'(\d{1,2}):(\d\d)';

/// A time as `15:00`, and whether it was given with am or pm.
({String text, bool half, bool spoken})? _time(String s) {
  final m = _re('^(?:$_at)\$').firstMatch(s.trim());
  if (m == null) return null;
  if (m[5] != null) {
    final noon = _re('^(?:noon|mittag|midi|mediod)').hasMatch(m[5]!);
    return (text: noon ? '12:00' : '0:00', half: false, spoken: true);
  }
  if (m[6] != null) return (text: '${m[6]}:${m[7]}', half: false, spoken: false);
  final mark = m[3]!.toLowerCase().replaceAll('.', '');
  var hour = int.parse(m[1]!);
  if (mark == 'uhr') {
    return hour > 24
        ? null
        : (text: '$hour:${m[2] ?? m[4] ?? '00'}', half: false, spoken: true);
  }
  if (hour < 1 || hour > 12) return null;
  hour = hour % 12 + (mark == 'pm' ? 12 : 0);
  return (text: '$hour:${m[2] ?? '00'}', half: true, spoken: true);
}

String _span24(String s) => s
    .replaceAll(_re(r'\b(?:and|und|et|y)\b'), ' ')
    .replaceAllMapped(_re('([\\d.,]+)\\s*([$_l]+)'),
        (m) => '${m[1]} ${m[2]!.toLowerCase().startsWith('m') ? 'min' : 'h'} ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String? _clock(String s) {
  // `9 am to 5:30 pm`, `hours between 9:00 and 17:30`
  final between = _re('^(?:(?:how many\\s+)?(?:hours|time|stunden|heures|horas)\\s+'
              '(?:are\\s+)?(?:between|from|zwischen|von|entre|de)\\s+|(?:from|von|de|between|zwischen|entre)\\s+)?'
              '($_at)\\s*(to|until|till|and|bis|und|et|à|y|a|-|–)\\s*($_at)\$')
      .firstMatch(s);
  if (between != null) {
    final a = _time(between[1]!), b = _time(between[10]!);
    final minus = between[9] == '-' || between[9] == '–';
    int minutes(String t) {
      final p = t.split(':');
      return int.parse(p[0]) * 60 + int.parse(p[1]);
    }

    // `9:00-17:30` in one piece is a time sheet, not a negative time.
    if (a != null && b != null && minus && !s.contains(' ') &&
        minutes(a.text) < minutes(b.text)) {
      return '${b.text} - ${a.text}';
    }
    // `17:00 - 9:00` is a sum as it stands.
    if (a != null && b != null && (a.spoken || b.spoken || !minus)) {
      if (minutes(b.text) >= minutes(a.text)) return '${b.text} - ${a.text}';
      // `5 pm - 9 am` subtracts, `10 pm to 6 am` is a night.
      return minus
          ? '${a.text} - ${b.text}'
          : '24:00 - ${a.text} + ${b.text}';
    }
  }
  final plus = _re('^($_at)\\s*(\\+|-|plus|minus|moins|menos|más)\\s*$_span\$')
      .firstMatch(s);
  if (plus != null) {
    final t = _time(plus[1]!);
    if (t != null && t.spoken) {
      final sign = '-minus|moins|menos'.contains(plus[9]!.toLowerCase()) ? '-' : '+';
      return 'timeofday(${t.text} $sign (${_span24(plus[10]!)})'
          '${t.half ? ', 12' : ''})';
    }
  }
  final after = _re('^$_span\\s*(after|before|nach|vor|après|avant)\\s+($_at)\$')
      .firstMatch(s);
  if (after != null) {
    final t = _time(after[3]!);
    if (t != null) {
      final sign = _re('^(?:before|vor|avant)\$').hasMatch(after[2]!) ? '-' : '+';
      return 'timeofday(${t.text} $sign (${_span24(after[1]!)})'
          '${t.half ? ', 12' : ''})';
    }
  }
  return null;
}

// === Dates =================================================================

const _months = [
  'january|jan|januar|jänner|janvier|janv|enero|ene',
  'february|feb|februar|février|fevrier|févr|febrero',
  'march|mar|märz|maerz|mrz|mars|marzo',
  'april|apr|avril|avr|abril|abr',
  'may|mai|mayo',
  'june|jun|juni|juin|junio',
  'july|jul|juli|juillet|juil|julio',
  'august|aug|août|aout|agosto|ago',
  'september|sept|sep|septembre|septiembre',
  'october|oct|oktober|okt|octobre|octubre',
  'november|nov|novembre|noviembre',
  'december|dec|dezember|dez|décembre|decembre|déc|diciembre|dic',
];
const _nths = [
  'first|erste|ersten|erster|premier|primer', 'second|zweite|zweiten|zweiter|deuxième|segundo', //
  'third|dritte|dritten|dritter|troisième|tercer', 'fourth|vierte|vierten|vierter|quatrième|cuarto',
  'fifth|fünfte|fünften|fünfter|cinquième|quinto', 'last|letzte|letzten|letzter|dernier|último',
];
final _yearEnd = _re('(?<![$_l])(?:(?:the\\s+)?end\\s+of\\s+(?:the\\s+|this\\s+)?year|jahresende|ende\\s+des\\s+jahres|(?:la\\s+)?fin\\s+(?:de\\s+l.)?(?:d.)?année|fin\\s+de(?:l)?\\s+año)(?![$_l])');
final _monthEnd = _re('(?<![$_l])(?:(?:the\\s+)?(?:last\\s+day|end)\\s+(?:of|in)|(?:der\\s+)?letzte[rn]?\\s+tag\\s+(?:im|des|in)|ende(?=\\s+[a-zä]+)|(?:le\\s+)?dernier\\s+jour\\s+(?:de|du)|fin(?:\\s+de|\\s+du)?|(?:el\\s+)?último\\s+día\\s+(?:de|del))\\s+'
    '(?:(?:the\\s+|this\\s+|des\\s+)?(?:month|monats?|mois|mes)(?![$_l])|$_anyMonth(?:\\s+(?:de\\s+)?(\\d{4}))?)');
final _nthDay = _re('(?<![$_l\\d])(?:(?:the|der|den|am|le|el)\\s+)?(?:([1-5])(?:st|nd|rd|th|\\.|e|ème|er|º)|'
    '(${_nths.join('|')}))\\s+(${_weekdays.join('|')})\\s+(?:of|in|im|des|de|du|del?)\\s+(?:the\\s+)?'
    '$_anyMonth(?:\\s+(?:de\\s+|del\\s+)?(\\d{4}))?(?!\\d)');
final _anyMonth = '(${_months.join('|')})\\.?(?![$_l])';

int _month(String name) => _months
    .indexWhere((m) => m.split('|').contains(name.toLowerCase())) + 1;

const _day = r'(today|tomorrow|yesterday|now|\d{4}-\d{2}-\d{2})';
const _spanOfDays =
    r'(\d+(?:[.,]\d+)?|an?|one|eine?[mnr]?|une?|una?)\s*(days?|weeks?|months?|'
    r'years?|tage?n?|wochen?|monate?n?|jahre?n?|jours?|semaines?|mois|ans?|'
    r'années?|d[ií]as?|semanas?|mes(?:es)?|años?)';

String _unit(String word) {
  final w = word.toLowerCase();
  if (_re('^(?:day|tag|jour|d[ií]a)').hasMatch(w)) return 'days';
  if (_re('^(?:w|sem)').hasMatch(w)) return 'weeks';
  if (_re('^(?:mo|mes)').hasMatch(w)) return 'months';
  return 'years';
}

String _count(String n) => RegExp(r'^\d').hasMatch(n) ? n : '1';

String _iso(DateTime t) => '${'${t.year}'.padLeft(4, '0')}-'
    '${'${t.month}'.padLeft(2, '0')}-${'${t.day}'.padLeft(2, '0')}';

const _weekdays = [
  'monday|montag|lundi|lunes', 'tuesday|dienstag|mardi|martes', //
  'wednesday|mittwoch|mercredi|miércoles', 'thursday|donnerstag|jeudi|jueves',
  'friday|freitag|vendredi|viernes', 'saturday|samstag|sonnabend|samedi|sábado',
  'sunday|sonntag|dimanche|domingo',
];

/// Easter Sunday of the Gregorian calendar (Meeus, Jones and Butcher).
DateTime _easter(int year) {
  final a = year % 19, b = year ~/ 100, c = year % 100;
  final h = (19 * a + b - b ~/ 4 - (b - (b + 8) ~/ 25 + 1) ~/ 3 + 15) % 30;
  final l = (32 + 2 * (b % 4) + 2 * (c ~/ 4) - h - c % 4) % 7;
  final n = h + l - 7 * ((a + 11 * h + 22 * l) ~/ 451) + 114;
  return DateTime.utc(year, n ~/ 31, n % 31 + 1);
}

/// Dates in words as `2027-12-24`. [past] picks the year of one without.
String _written(String s, DateTime now, {bool? past}) {
  final today = DateTime.utc(now.year, now.month, now.day);
  String date(Match m, String? year, int month, int day) {
    if (month == 0 || day < 1 || day > 31) return m[0]!;
    var y = year == null ? now.year : int.parse(year);
    DateTime at() => DateTime.utc(y, month, day);
    if (year == null && past == false && at().isBefore(today)) y++;
    if (year == null && past == true && at().isAfter(today)) y--;
    final t = at();
    return t.month == month ? _iso(t) : m[0]!;
  }

  // `last day of february 2028`, `Ende März 2027`, `end of month`
  s = s
      .replaceFirst(_yearEnd, '${now.year}-12-31')
      .replaceFirst(_re('(?<![$_l])monatsende(?![$_l])'), _iso(DateTime.utc(now.year, now.month + 1, 0)));
  s = s.replaceFirstMapped(_monthEnd, (m) {
    final named = m[1] != null;
    final month = named ? _month(m[1]!) : today.month;
    if (month == 0) return m[0]!;
    DateTime end(int year) => DateTime.utc(year, month + 1, 0);
    var t = end(m[2] == null ? now.year : int.parse(m[2]!));
    if (named && m[2] == null && past != true && t.isBefore(today)) t = end(now.year + 1);
    if (named && m[2] == null && past == true && t.isAfter(today)) t = end(now.year - 1);
    return _iso(t);
  });
  // `3rd friday of january 2027`, `letzter Freitag im Mai`
  s = s.replaceAllMapped(_re('(?<![$_l])thanksgiving(?![$_l])'), (_) => '4th thursday of november')
      .replaceAllMapped(_nthDay, (m) {
    final word = (m[1] ?? m[2]!).toLowerCase();
    final n = int.tryParse(word) ??
        1 + _nths.indexWhere((w) => w.split('|').contains(word));
    final day = 1 + _weekdays.indexWhere((w) => w.split('|').contains(m[3]!.toLowerCase()));
    final month = _month(m[4]!);
    DateTime? at(int year) {
      final first = DateTime.utc(year, month);
      var t = first.add(Duration(days: (day - first.weekday) % 7 + 7 * (n - 1)));
      // The last one is the fifth or the fourth.
      if (n == 6) {
        t = first.add(Duration(days: (day - first.weekday) % 7 + 28));
        if (t.month != month) t = t.subtract(const Duration(days: 7));
      }
      return t.month == month ? t : null;
    }

    var t = at(m[5] == null ? now.year : int.parse(m[5]!));
    if (m[5] == null && past != true && t != null && t.isBefore(today)) t = at(now.year + 1);
    if (m[5] == null && past == true && t != null && t.isAfter(today)) t = at(now.year - 1);
    return t == null ? m[0]! : _iso(t);
  });
  s = s
      .replaceAllMapped(
          _re('(?<![\\d.])(\\d{1,2})(?:st|nd|rd|th|er|\\.)?\\s*(?:of\\s+|de\\s+)?'
              '$_anyMonth(?:,?\\s*(?:de\\s+|del\\s+)?(\\d{4})(?!\\d))?'),
          (m) => date(m, m[3], _month(m[2]!), int.parse(m[1]!)))
      .replaceAllMapped(
          _re('(?<![$_l])$_anyMonth\\s*(\\d{1,2})(?:st|nd|rd|th)?(?!\\d)'
              '(?:,?\\s*(\\d{4})(?!\\d))?'),
          (m) => date(m, m[3], _month(m[1]!), int.parse(m[2]!)))
      .replaceAllMapped(
          RegExp(r'(?<![\d.])(\d{1,2})\.(\d{1,2})\.(\d{4})(?![\d.])'),
          (m) => date(m, m[3], int.parse(m[2]!) > 12 ? 0 : int.parse(m[2]!),
              int.parse(m[1]!)));
  for (final (words, month, day) in const [
    (r'christmas\s+eve|heilig\s?abend|heiligabend|nochebuena', 12, 24),
    (r'christmas(?:\s+day)?|xmas|weihnachten|noël|noel|navidad', 12, 25),
    (r"new\s+year'?s\s+eve|silvester|nochevieja", 12, 31),
    (r"new\s+year(?:'?s)?(?:\s+day)?|neujahr|nouvel\s+an|año\s+nuevo", 1, 1),
    (r'halloween', 10, 31),
    (r'easter(?:\s+sunday)?|ostern|ostersonntag|pâques|pascua', 0, 0),
    (r"valentine'?s(?:\s+day)?|valentinstag", 2, 14),
  ]) {
    s = s.replaceAllMapped(_re('(?<![$_l])(?:$words)(?![$_l])(?:\\s+(\\d{4}))?'),
        (m) {
      if (month > 0) return date(m, m[1], month, day);
      var at = _easter(int.parse(m[1] ?? '${now.year}'));
      if (m[1] == null && past != true && at.isBefore(today)) at = _easter(now.year + 1);
      if (m[1] == null && past == true && at.isAfter(today)) at = _easter(now.year - 1);
      return _iso(at);
    });
  }
  // The next Friday, or the last one.
  s = s.replaceAllMapped(
      _re('(?<![$_l])(?:(next|this|coming|nächste[rn]?|kommende[rn]?|diese[rn]?|last|letzte[rn]?)\\s+)?'
          '(${_weekdays.join('|')})(?:\\s+(prochain|próximo|dernier|pasado))?(?![$_l])'), (m) {
    final day = 1 + _weekdays.indexWhere((w) => w.split('|').contains(m[2]!.toLowerCase()));
    final back = _re('^(?:last|letzte|dernier|pasado)').hasMatch(m[1] ?? m[3] ?? '') ||
        m[1] == null && m[3] == null && past == true;
    final ahead = (day - today.weekday - 1) % 7 + 1;
    return _iso(today.add(Duration(days: back ? (ahead == 7 ? -7 : ahead - 7) : ahead)));
  });
  for (final (words, name) in const [
    ("heute|aujourd'hui|hoy", 'today'),
    ('morgen|demain|mañana', 'tomorrow'),
    ('gestern|hier|ayer', 'yesterday'),
  ]) {
    s = s.replaceAll(_re('(?<![$_l])(?:$words)(?![$_l])'), name);
  }
  return s;
}

final _storedDay = _re("^(?:how\\s+many\\s+|wie\\s?viele\\s+)?(days?|weeks?|months?|years?|tage|wochen|monate|jahre|jours|"
    'semaines|mois|ans|d[ií]as|semanas|meses|años)\\s+(?:(until|till|to|before|bis|jusqu.?(?:à|au)?|hasta)|'
    '(since|seit|depuis|desde)|(?:between|from|zwischen|von|entre|de|du|desde)\\s+($_name)\\s+'
    '(?:and|to|until|und|bis|et|au|à|y|a|al|hasta))\\s+($_name)\\s*\\??\$');
const _name = r'[A-Za-z_]\w*|\d{4}-\d{2}-\d{2}';

/// `10 July 2027` or `24.12.2027` as `2027-07-10`, null for anything else
String? readWrittenDay(String s, {DateTime? today}) {
  if (s.length > 40 || !RegExp(r'\d').hasMatch(s) || !RegExp(r'[A-Za-z]{3}|\d\.\d+\.\d{4}').hasMatch(s)) {
    return null;
  }
  final read = _written(s.trim(), today ?? DateTime.now(), past: false);
  return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(read) ? read : null;
}

/// `days until start` on a page that may have a line `start = …`
String? readPageDates(String s) =>
    _storedDay.hasMatch(s) && readQuestion(s) == null ? _storedDates(s, null) : null;

/// `days until start`, which has been stored
String? _storedDates(String s, Set<String>? known) {
  final m = _storedDay.firstMatch(s);
  bool isDay(String? d) =>
      d == null || known == null || known.contains(d) || RegExp('^$_day\$').hasMatch(d);
  if (m == null || !isDay(m[4]) || !isDay(m[5])) return null;
  final unit = _unit(m[1]!);
  if (m[3] != null) return '(today - ${m[5]}) to $unit';
  return '(${m[5]} - ${m[4] ?? 'today'}) to $unit';
}

String? _dates(String s, DateTime now) {
  // `days in february 2028`
  final month = _re('^(?:(?:how\\s+many|wie\\s?viele|combien\\s+de|cu[áa]ntos)\\s+)?'
              '(?:days|tage|jours|d[ií]as)\\s+(?:(?:are|hat|hay|tiene)\\s+)?(?:in|im|en|der|de)?\\s*'
              '$_anyMonth(?:\\s+(?:de\\s+)?(\\d{4}))?\$')
      .firstMatch(s);
  if (month != null) {
    final year = int.parse(month[2] ?? '${now.year}'), m = _month(month[1]!);
    return '${_iso(DateTime.utc(year, m + 1))} - ${_iso(DateTime.utc(year, m))}';
  }
  final inYear = _re('^(?:(?:how\\s+many|wie\\s?viele)\\s+)?(seconds|minutes|hours|days|sekunden|minuten|stunden|tage)\\s+(?:in|hat|has|does)\\s+(?:an?\\s+|ein(?:em)?\\s+)?(?:leap\\s*year|schaltjahr)(?:\\s+ha(?:ve|t))?\$').firstMatch(s);
  if (inYear != null) {
    return '366 days to ${const {'sekunden': 'seconds', 'minuten': 'minutes', 'stunden': 'hours', 'tage': 'days'}[inYear[1]!.toLowerCase()] ?? inYear[1]!.toLowerCase()}';
  }
  final leap = _re('^(?:(?:is\\s+)?(\\d{4})\\s+(?:is\\s+)?(?:an?\\s+)?leap\\s*year|leap\\s*year\\s+(\\d{4})|'
              '(?:ist\\s+)?(\\d{4})\\s+(?:ein\\s+)?schaltjahr|schaltjahr\\s+(\\d{4}))\$')
      .firstMatch(s);
  if (leap != null) {
    final year = int.parse(leap[1] ?? leap[2] ?? leap[3] ?? leap[4]!);
    return '${_iso(DateTime.utc(year + 1))} - ${_iso(DateTime.utc(year))} == 366 days';
  }
  final past = _re('(?<![$_l])(?:since|seit|depuis|desde|was|war)(?![$_l])')
      .hasMatch(s);
  final ahead = _re("(?<![$_l])(?:until|till|to|bis|jusqu'?[àa]u?|hasta|is|ist)(?![$_l])")
      .hasMatch(s);
  final w = _written(s, now, past: past ? true : ahead ? false : null);
  const the = "(?:the|zum|zur|den|dem|au|à|le|la|l'|el|al)?";

  final until = _re("^(?:(?:how\\s+many|wie\\s?viele|combien\\s+de|cu[áa]nt[oa]s)\\s+)?"
              '(days?|weeks?|months?|years?|tage|wochen|monate|jahre|jours|semaines|'
              'mois|ans|d[ií]as|semanas|meses|años)\\s+'
              "(?:are\\s+(?:there\\s+)?|sind\\s+es\\s+|noch\\s+|hay\\s+|faltan\\s+|left\\s+)*"
              "(until|till|to|before|since|bis|seit|jusqu'?(?:à|au)?|depuis|hasta|desde)"
              '\\s*$the\\s*\\(?$_day\\)?\$')
      .firstMatch(w);
  if (until != null) {
    final day = until[3];
    final unit = _unit(until[1]!);
    return _re('^(?:since|seit|depuis|desde)').hasMatch(until[2]!)
        ? '(today - $day) to $unit'
        : '($day - today) to $unit';
  }
  final between = _re("^(?:(?:how\\s+many|wie\\s?viele|combien\\s+de|cu[áa]nt[oa]s)\\s+)?"
              '(days?|weeks?|months?|years?|tage|wochen|monate|jahre|jours|semaines|'
              'mois|ans|d[ií]as|semanas|meses|años)\\s+(?:are\\s+(?:there\\s+)?|liegen\\s+|hay\\s+)?'
              '(?:between|from|zwischen|von|entre|de|du|desde)\\s+$the\\s*$_day\\s+'
              '(?:and|to|until|und|bis|et|au|à|y|a|al|hasta)\\s+$the\\s*$_day\$')
      .firstMatch(w);
  if (between != null) {
    return '(${between[3]} - ${between[2]}) to ${_unit(between[1]!)}';
  }
  // Monday to Friday with both days, as spreadsheets count; no holidays.
  final work = _re("^(?:(?:how\\s+many|wie\\s?viele|combien\\s+de|cu[áa]nt[oa]s)\\s+)?"
              '(?:work(?:ing)?\\s*days|business\\s+days|weekdays|arbeitstage|werktage|jours\\s+ouvrés|'
              'días\\s+(?:laborables|hábiles))\\s+(?:are\\s+(?:there\\s+)?)?'
              '(?:(?:between|from|zwischen|von|vom|entre|du|desde)\\s+$the\\s*$_day\\s+'
              "(?:and|to|until|und|bis|et|au|y|a|al|hasta)|(?:until|till|to|bis|jusqu'?(?:à|au)?|hasta))"
              '\\s+$the\\s*$_day\$')
      .firstMatch(w);
  if (work != null) {
    DateTime? day(String? d) => switch (d) {
          null || 'today' || 'now' => DateTime.utc(now.year, now.month, now.day),
          'tomorrow' => DateTime.utc(now.year, now.month, now.day + 1),
          'yesterday' => DateTime.utc(now.year, now.month, now.day - 1),
          _ => DateTime.tryParse('${d}T00:00:00Z'),
        };
    final from = day(work[1]?.toLowerCase()), to = day(work[2]!.toLowerCase());
    if (from == null || to == null || to.isBefore(from)) return null;
    final all = to.difference(from).inDays + 1;
    var n = all ~/ 7 * 5;
    for (var i = 0; i < all % 7; i++) {
      if ((from.weekday - 1 + i) % 7 < 5) n++;
    }
    return '$n days';
  }
  if (_re(r'^(?:(?:current\s+)?unix\s*(?:time(?:stamp)?)?|(?:current\s+)?(?:epoch(?:\s+time)?|timestamp))$').hasMatch(s)) {
    return '${now.millisecondsSinceEpoch ~/ 1000}';
  }
  // Without the day it is one of two.
  final year = _re(r'^(?:how old (?:is|are|am|would|will)?(?: (?:i|you|he|she|they|someone|somebody|a person|be|if))* ?,?(?:who (?:is|was) |was |were )?|age (?:of |if )?(?:someone )?)?born in (?:the year )?(\d{4})$')
          .firstMatch(s) ??
      _re(r'^wie alt (?:ist|bin|wäre)(?: (?:ich|man|jemand|wer))?,? ?(?:der |wer )?(?:(?:im jahr|in) )?(\d{4}) geboren(?: (?:ist|wurde|bin))?$')
          .firstMatch(s);
  if (year != null) {
    final n = now.year - int.parse(year[1]!);
    if (n > 0 && n < 150) return '"${n - 1}–$n"';
  }
  final age = _re('^(?:age|alter|âge|edad|wie\\s+alt(?:\\s+(?:ist|bin\\s+ich))?|how\\s+old(?:\\s+(?:is|am\\s+i))?|born|geboren|né|née|nacido)\\s*'
              "(?:,?\\s*(?:of|from|if|born|geboren|von|de|née?|nacid[oa]|when|on|am|le|el|i|was|someone|vom)\\s+)*$_day\$")
      .firstMatch(_written(s, now, past: true));
  if (age != null) return '(today - ${age[1]}) to years';
  final week = _re('^(?:(?:what\\s+|which\\s+|current\\s+)?week\\s*number|(?:die\\s+)?(?:aktuelle\\s+)?kalenderwoche|kw(?=\\s+(?:today|(?:vom\\s+)?\\d{4}-))|current\\s+week|numéro\\s+de\\s+semaine|'
              'número\\s+de\\s+semana)(?:\\s+(?:(?:of|on|for|am|vom|von|du|del?)\\s+)?$_day)?\$')
      .firstMatch(_written(s, now));
  if (week != null) return 'week(${week[1] ?? 'today'})';
  final ago = _re('^$_spanOfDays\\s+ago\$').firstMatch(w) ??
      _re("^(?:vor|il\\s+y\\s+a|hace)\\s+$_spanOfDays\$").firstMatch(w);
  if (ago != null) return 'today - ${_count(ago[1]!)} ${_unit(ago[2]!)}';
  // `2 hours from now`, `in 45 min`, `vor 3 Stunden`
  const hours = r'(\d+(?:[.,]\d+)?|an?|one|eine?[mnr]?|une?|una?)\s*(h|hours?|min|minutes?|stunden?|minuten?|heures?|horas?|minutos?)';
  final soon = _re('^$hours\\s+(?:from\\s+now|later)\$').firstMatch(w) ??
      _re('^(?:in|dans|en|dentro\\s+de)\\s+$hours\$').firstMatch(w);
  final gone = _re('^$hours\\s+ago\$').firstMatch(w) ??
      _re("^(?:vor|il\\s+y\\s+a|hace)\\s+$hours\$").firstMatch(w);
  if (soon ?? gone case final m?) {
    final unit = m[2]!.toLowerCase().startsWith('m') ? 'min' : 'h';
    return 'now ${soon != null ? '+' : '-'} ${_count(m[1]!)} $unit';
  }
  final later = _re('^$_spanOfDays\\s+(?:from\\s+(?:now|today)|later)\$').firstMatch(w) ??
      _re('^(?:in|dans|en|dentro\\s+de|today\\s+in|today\\s+dans|today\\s+en)\\s+'
              '$_spanOfDays\$')
          .firstMatch(w);
  if (later != null) return 'today + ${_count(later[1]!)} ${_unit(later[2]!)}';
  final from = _re('^$_spanOfDays\\s+(after|from|before|nach|vor|après|avant|'
              'después\\s+de|antes\\s+de)\\s+$the\\s*$_day\$')
      .firstMatch(w);
  if (from != null) {
    final sign = _re('^(?:before|vor|avant|antes)').hasMatch(from[3]!) ? '-' : '+';
    return '${from[4]} $sign ${_count(from[1]!)} ${_unit(from[2]!)}';
  }
  for (final (ask, name) in [
    ('(?:what|which)\\s+(?:day|weekday)(?:\\s+of\\s+the\\s+week)?\\s+(?:is|was|will)|'
        '(?:day\\s+of\\s+the\\s+week|weekday)(?:\\s+(?:of|on|for))?', 'weekday'),
    ('(?:was\\s+für\\s+ein|welcher)\\s+(?:wochentag|tag)\\s+(?:ist|war)|wochentag(?:\\s+(?:am|von))?',
        'wochentag'),
    ('quel\\s+jour\\s+(?:est|était|sera)|jour\\s+de\\s+la\\s+semaine(?:\\s+du)?', 'jour'),
    ('qué\\s+día\\s+(?:es|fue|será)|día\\s+de\\s+la\\s+semana(?:\\s+del)?', 'día'),
  ]) {
    final day = _re('^(?:$ask)\\s+$the\\s*$_day(?:\\s+be)?\$').firstMatch(w);
    if (day != null) return '${day[1]} to $name';
    // `2026-12-26 is what day`
    final asked = _re('^$_day\\s+(?:is\\s+(?:a\\s+)?)?(?:$ask|(?:what|which)\\s+(?:week)?day)\\s*\$')
        .firstMatch(w);
    if (asked != null) return '${asked[1]} to $name';
  }
  // `24 december 2027 - today`, `3 march + 2 weeks`
  if (w != s &&
      RegExp(r'\d{4}-\d{2}-\d{2}|today|tomorrow|yesterday').hasMatch(w)) {
    final sum = _re('^$_day\\s*([-+])\\s*(?:$_day|$_spanOfDays)\$').firstMatch(w);
    if (sum != null) {
      return sum[3] != null
          ? '${sum[1]} ${sum[2]} ${sum[3]}${sum[2] == '-' ? ' to days' : ''}'
          : '${sum[1]} ${sum[2]} ${_count(sum[4]!)} ${_unit(sum[5]!)}';
    }
    // A date alone would be read as two subtractions.
    if (_re('^$_day\$').hasMatch(w)) return '$w + 0 days';
  }
  return null;
}

// === Percentages ===========================================================

const _amount = r'([$€£¥]?\s?-?\d+(?:[.,]\d+)*(?:\s?[$€£¥]|\s(?:EUR|USD|GBP|CHF|JPY)\b)?)';
const _pct = r'(?:%|per\s?cent|percent(?:age)?|prozent|pour\s?cent(?:age)?|'
    r'por\s?ciento|porcentaje)';
const _what = '(?:what|which|wie\\s?viel|welche[rs]?|combien\\s+de|quel|qu[ée]|cu[áa]nto)';
const _is = '(?:is|are|sind|ist|est|sont|es|son)';
const _of = '(?:of|from|out\\s+of|von|de|del|du)';

String? _percentages(String s) {
  String share(String a, String b) => '$a/$b to %';
  final m = _re('^$_amount\\s+$_is\\s+$_what\\s+$_pct\\s+$_of\\s+$_amount\$').firstMatch(s) ??
      _re('^$_amount\\s+(?:as|in|als)\\s+(?:a\\s+)?$_pct\\s+$_of\\s+$_amount\$').firstMatch(s) ??
      _re('^$_what\\s+$_pct\\s+$_is\\s+$_amount\\s+$_of\\s+$_amount\$').firstMatch(s);
  if (m != null) return share(m[1]!, m[2]!);
  // `45 of 60 in %`, `45 out of 60`
  final part = _re('^$_amount\\s+$_of\\s+$_amount\\s+(?:in|as|als|en|to)\\s+(?:an?\\s+)?$_pct\$')
          .firstMatch(s) ??
      _re('^$_amount\\s+out\\s+of\\s+$_amount\$').firstMatch(s) ??
      // `45 of 60`: points, no part of an amount
      _re(r'^(\d+(?:\.\d+)?)\s+of\s+(\d+(?:\.\d+)?)$').firstMatch(s);
  if (part != null) return share(part[1]!, part[2]!);
  // `80 + 19% VAT`
  final named = _re('^(.*\\d.*[-+]\\s*\\d+(?:[.,]\\d+)?\\s*%)\\s+(?:vat|tax|sales\\s+tax|gst|tip|discount|off|'
              'mwst\\.?|ust\\.?|mehrwertsteuer|trinkgeld|rabatt|tva|taxe|pourboire|remise|iva|propina|descuento)\$')
      .firstMatch(s);
  if (named != null) return named[1];
  final whole =
      _re('^$_what\\s+$_pct\\s+$_of\\s+$_amount\\s+$_is\\s+$_amount\$').firstMatch(s);
  if (whole != null) return share(whole[2]!, whole[1]!);
  final ofWhat = _re('^$_amount\\s+$_is\\s+(\\d+(?:[.,]\\d+)?)\\s*$_pct\\s+$_of\\s+'
              '(?:what|which|was|quoi|qu[ée])(?:\\s+number)?\$')
          .firstMatch(s) ??
      _re('^(?<p>\\d+(?:[.,]\\d+)?)\\s*$_pct\\s+$_of\\s+what(?:\\s+number)?\\s+$_is\\s+(?<a>[\\d.,]+)\$')
          .firstMatch(s);
  if (ofWhat != null) {
    final names = ofWhat.groupNames.toSet();
    return names.contains('p')
        ? '${ofWhat.namedGroup('a')}/(${ofWhat.namedGroup('p')}/100)'
        : '${ofWhat[1]}/(${ofWhat[2]}/100)';
  }
  final change = _re('^(?:$_pct\\s+)?(?:change|increase|decrease|difference|growth|'
              'veränderung|änderung|variation|cambio)\\s+(?:in\\s+$_pct\\s+)?'
              '(?:from|von|de)\\s+$_amount\\s+(?:to|auf|zu|à|a)\\s+$_amount'
              '(?:\\s+(?:in|en)\\s+$_pct)?\$')
          .firstMatch(s) ??
      _re('^(?:from\\s+|von\\s+|de\\s+)?$_amount\\s+(?:to|auf|à|a)\\s+$_amount\\s+(?:in|as|en)\\s+$_pct\$')
          .firstMatch(s) ??
      _re('^$_pct\\s+(?:change|increase|decrease|difference|growth)\\s+(?:between\\s+|from\\s+)?$_amount\\s+(?:to|and)\\s+$_amount\$')
          .firstMatch(s) ??
      _re('^(?:from\\s+)?$_amount\\s+to\\s+$_amount\\s+$_pct\\s+(?:change|increase|decrease)\$')
          .firstMatch(s);
  if (change != null) {
    return '(${change[2]} - ${change[1]})/${change[1]} to %';
  }
  // `100 increased by 10% three times`
  final again = _re('^$_amount\\s+(?:(increased|raised|erhöht)|decreased|reduced|gesenkt)\\s+(?:by|um)\\s+(\\d+(?:[.,]\\d+)?)\\s*$_pct\\s+'
          '(twice|zweimal|(?:(\\d+)|three|four|five|drei|vier|fünf)\\s*(?:times|mal|years|jahre))\$')
      .firstMatch(s);
  if (again != null) {
    final word = again[4]!.toLowerCase();
    final n = again[5] ?? '${word.startsWith('tw') || word.startsWith('zw') ? 2 : word.startsWith('th') || word.startsWith('dr') ? 3 : word.startsWith('fo') || word.startsWith('v') ? 4 : 5}';
    return '${again[1]} * (1 ${again[2] != null ? '+' : '-'} ${again[3]}%)^$n';
  }
  final by = _re('^(?:increase\\s+)?$_amount\\s+(?:increased\\s+)?(?:plus\\s+|by\\s+)+'
              '(\\d+(?:[.,]\\d+)?)\\s*$_pct\$')
      .firstMatch(s);
  if (by != null && !_re('decrease').hasMatch(s)) return '${by[1]} + ${by[2]}%';
  final less = _re('^(?:(?:decrease|reduce)\\s+)?$_amount\\s+(?:decreased\\s+|reduced\\s+)?by\\s+'
              '(\\d+(?:[.,]\\d+)?)\\s*$_pct\$')
      .firstMatch(s);
  if (less != null && _re('decrease|reduce').hasMatch(s)) {
    return '${less[1]} - ${less[2]}%';
  }
  final tip = _re('^(\\d+(?:[.,]\\d+)?)\\s*$_pct\\s+(?:tip|trinkgeld|vat|(?:sales\\s+)?tax|gst|'
              'mwst\\.?|ust\\.?|mehrwertsteuer|tva|iva|pourboire|propina)\\s+(?:on|of|auf|sur|sobre)\\s+$_amount\$')
      .firstMatch(s);
  return tip == null ? null : '${tip[1]}% of ${tip[2]}';
}

// === Loans and savings =====================================================

String? _money(String s) {
  const years = '(\\d+(?:[.,]\\d+)?)\\s*(years?|yrs?|months?|jahre?n?|monate?n?|'
      'ans|années|mois|años|meses)';
  const rate = '(\\d+(?:[.,]\\d+)?)\\s*$_pct';
  String term(Match m, int n, int unit) =>
      _unit(m[unit]!) == 'months' ? '${m[n]}/12' : m[n]!;
  final loan = _re("^(?:(?:monthly\\s+)?payments?\\s+(?:on|for)\\s+(?:an?\\s+)?)?"
              "(?:mortgage|loan|kredit|darlehen|hypothek|baufinanzierung|prêt|emprunt|"
              "crédit|préstamo|hipoteca|crédito)\\s+(?:of\\s+|über\\s+|von\\s+|de\\s+|for\\s+)?"
              '$_amount,?\\s+(?:at\\s+|with\\s+|zu\\s+|mit\\s+|bei\\s+|à\\s+|al\\s+)?$rate'
              '(?:\\s+(?:interest|zinsen|zins))?,?\\s+'
              '(?:for\\s+|over\\s+|über\\s+|auf\\s+|für\\s+|in\\s+|sur\\s+|pendant\\s+|a\\s+|por\\s+|en\\s+)?$years\$')
      .firstMatch(s);
  if (loan != null) return 'loan(${loan[1]}, ${loan[2]}%, ${term(loan, 3, 4)})';
  // `100 per month at 5% for 10 years`
  final monthly = _re('^(?:savings?\\s+|save\\s+|sparen\\s+)?(?:of\\s+)?$_amount\\s+(?:per|a|pro|par|im|al|/)\\s*(?:month|monat|mois|mes)\\s+'
              '(?:(?:at|zu|mit|bei|à|al)\\s+)?$rate\\s+(?:(?:for|over|über|für|sur|pendant|por|durante)\\s+)?$years\$')
      .firstMatch(s);
  if (monthly != null) {
    final n = '(${term(monthly, 3, 4)}*12)', by = '(${monthly[2]}/1200)';
    return '${monthly[1]} * ((1 + $by)^$n - 1)/$by to 2 decimals';
  }
  final savings = _re('^(?:invest\\s+)?$_amount\\s+(?:at|zu|mit|bei|à|al)\\s+$rate'
              '(?:\\s+(?:interest|zinsen|zins|p\\.?\\s?a\\.?|per\\s+year))?\\s+'
              '(?:for|over|über|für|sur|pendant|por|durante)\\s+$years\$')
      .firstMatch(s);
  return savings == null
      ? null
      : '${savings[1]} * (1 + ${savings[2]}/100)^(${term(savings, 3, 4)}) to 2 decimals';
}

/// Bills and taxes: `split 86.40 by 4 with 15% tip`, `119 incl 19% VAT`.
String? _bill(String s) {
  // `2 dozen eggs at 0.30 €`, `2 dozen eggs at 3 € a dozen`
  final dozens = _re('^(\\d+|an?|half\\s+a|ein|une?|una)\\s+(?:dozens?|dutzend|douzaines?|docenas?)\\s+(?:(?:of|de|d\')\\s*)?(?:(?!at\\b)[$_l]{3,}\\s+)*'
          '(?:at|à|@|zu|je|a|\\*|x|×)\\s+$_amount(?:\\s+(each|apiece|a\\s+piece|je\\s+stück)|\\s*(?:to|a|per|the|/|das|pro|la)\\s*(dozen|dutzend|douzaine|docena))?\$')
      .firstMatch(s);
  if (dozens != null) {
    final n = dozens[1]!.toLowerCase().startsWith('half') ? '0.5' : int.tryParse(dozens[1]!) == null ? '1' : dozens[1]!;
    return dozens[4] != null ? '$n * ${dozens[2]}' : '$n * 12 * ${dozens[2]}';
  }
  // `3 pizzas à 9 €`, `2 coffees at 3.50 each`
  final each = _re('^(\\d+)\\s+(?:[$_l]{3,}\\s+)+(?:(?:à|@|at|je|zu\\s+je|a)\\s+$_amount(?:\\s+(?:each|apiece|a\\s+piece))?|'
              '$_amount\\s+(?:each|apiece|a\\s+piece|pro\\s+stück|chacune?|cada\\s+un[oa]))\$')
      .firstMatch(s);
  if (each != null) return '${each[1]} * ${each[2] ?? each[3]}';
  // `80 € per person * 3`, `80 € per person for 3 people`, `60 € for 4 people`
  const person = '(?:people|persons?|friends|guests|kids|personen|person|leute|personnes?|personas?)';
  final head = _re('^$_amount\\s*(?:each|(?:per|pro|a|par|por|/)\\s*$person)\\s*(?:(?:[*x×]|for|für|pour|para|mal|times)\\s*(\\d+)(?:\\s+$person)?)?\$')
      .firstMatch(s);
  if (head != null) return head[2] == null ? head[1] : '${head[1]} * ${head[2]}';
  final among = _re('^$_amount\\s+(?:for|among|between|für|pour|entre|para)\\s+(\\d+)\\s+$person\$').firstMatch(s);
  if (among != null) return '${among[1]} / ${among[2]}';
  const rate = '(\\d+(?:[.,]\\d+)?)\\s*$_pct';
  const extra = '(?:tip|trinkgeld|pourboire|propina)';
  const tax = '(?:vat|tax|sales\\s+tax|gst|mwst\\.?|ust\\.?|mehrwertsteuer|umsatzsteuer|'
      'tva|iva)';
  const people = '(?:\\s+(?:people|persons|ways|friends|personen|leute|personnes|personas))?';
  // `100 USD in EUR + 19%`
  final exchanged = _re('^($_amount(?:\\s*[a-z]{3})?)\\s+(?:in|to|en)\\s+([A-Z]{3}|[\$€£¥])\\s*([-+])\\s*$rate\$')
      .firstMatch(s);
  if (exchanged != null) {
    return '${exchanged[1]} ${exchanged[4]} ${exchanged[5]}% to ${exchanged[3]}';
  }
  // `100 net 19% vat`, `100 brutto 19% MwSt`, `tax 19% on 100`
  final without = _re('^$_amount,?\\s+(?:incl(?:uding|\\.)?|inkl(?:usive|\\.)?|with|mit|avec|con|gross|brutto)\\s+$rate(?:\\s+$tax)?,?\\s+(?:to\\s+|in\\s+)?(?:net|netto|ht|neto)\$').firstMatch(s);
  if (without != null) return '${without[1]} / (1 + ${without[2]}%)';
  final before = _re('^$_amount\\s+(net|netto|gross|brutto),?\\s+(?:(?:at|with|mit|\\+)\\s*)?$rate(?:\\s+$tax)?\$').firstMatch(s);
  if (before != null) {
    return before[2]!.toLowerCase().startsWith('n')
        ? '${before[1]} + ${before[3]}%'
        : '${before[1]} / (1 + ${before[3]}%)';
  }
  final taxed = _re('^$tax\\s+(?:of\\s+|von\\s+|de\\s+)?$rate\\s+(?:on|for|of|auf|für|sur|sobre)\\s+$_amount\$').firstMatch(s);
  if (taxed != null) return '${taxed[1]}% of ${taxed[2]}';
  // `87.50 € + 15% tip split 3 ways`
  final dinner = _re('^$_amount\\s*(?:\\+|plus|with|and|mit|und|avec|con)\\s*$rate(?:\\s+$extra)?,?\\s+'
              '(?:(?:split|divided|shared|geteilt|partagé|dividido)\\s+)(?:(?:by|between|among|durch|unter|par|entre)\\s+)?(\\d+)$people\$')
      .firstMatch(s);
  if (dinner != null) return '(${dinner[1]} + ${dinner[2]}%) / ${dinner[3]}';
  final turned = _re('^$_amount\\s+split\\s+(\\d+)\\s+ways?(\\s.*)?\$').firstMatch(s);
  if (turned != null) return _bill('split ${turned[1]} by ${turned[2]} ways${turned[3] ?? ''}');
  final split = _re('^(?:split|divide|teile|partager|dividir)\\s+$_amount\\s+'
              '(?:by|between|among|into|durch|unter|zwischen|par|entre|en)\\s+(\\d+)$people'
              '(?:,?\\s+(?:with|plus|incl(?:uding|\\.)?|mit|avec|con)?\\s*$rate(?:\\s+$extra)?)?\$')
      .firstMatch(s);
  if (split != null) {
    return split[3] == null
        ? '${split[1]} / ${split[2]}'
        : '(${split[1]} + ${split[3]}%) / ${split[2]}';
  }
  // `45 € split between 4 people`, `3 people split 90 €`
  final parts = _re('^$_amount\\s+(?:split|divided|shared|geteilt|aufgeteilt|partagé|dividido)\\s+'
              '(?:(?:by|between|among|into|durch|unter|zwischen|auf|par|entre|en)\\s+)(\\d+)$people\$')
      .firstMatch(s);
  if (parts != null) return '${parts[1]} / ${parts[2]}';
  final sharing = _re('^(\\d+)\\s+$person\\s+(?:split|share|teilen(?:\\s+sich)?|se\\s+partagent|(?:se\\s+)?reparten)\\s+$_amount\$')
      .firstMatch(s);
  if (sharing != null) return '${sharing[2]} / ${sharing[1]}';
  // `discount 20% on 80 €`
  final reduced = _re('^(?:discount|rabatt|remise|descuento)\\s+(?:of\\s+|von\\s+|de\\s+)?$rate\\s+(?:on|of|from|for|auf|von|für|sur|en|sobre)\\s+$_amount\$')
      .firstMatch(s);
  if (reduced != null) return '${reduced[2]} - ${reduced[1]}%';
  // `20% off 80 plus 19% tax`
  final off = _re('^$rate\\s+(?:off|discount\\s+on|rabatt\\s+auf|de\\s+(?:remise|descuento)\\s+(?:sur|en|sobre))\\s+$_amount,?\\s+(?:\\+|plus|and|with|then|und|mit|zuzüglich|avec|et|más|con|y)\\s+$rate\\s+$tax\$')
      .firstMatch(s);
  if (off != null) return '${off[2]} * (1 - ${off[1]}%) * (1 + ${off[3]}%)';
  // `tip 18% on 64.50 split 3`
  final party = _re('^$extra\\s+$rate\\s+(?:on|for|of|auf|für|sur|sobre|de)\\s+$_amount,?\\s+(?:split|divided|shared|geteilt)\\s+(?:(?:by|between|among|durch|unter)\\s+)?(\\d+)$people\$')
      .firstMatch(s);
  if (party != null) return '(${party[2]} + ${party[1]}%) / ${party[3]}';
  final tip = _re('^(?:tip|trinkgeld|pourboire|propina)\\s+(?:of\\s+|von\\s+|de\\s+)?$rate\\s+'
              '(?:on|for|of|auf|für|sur|sobre|de)\\s+$_amount\$')
          .firstMatch(s);
  if (tip != null) return '${tip[1]}% of ${tip[2]}';
  final shared = _re('^$rate\\s+$extra\\s+(?:on|for|auf|für|sur|sobre)\\s+$_amount,?\\s+'
              '(?:split|divided|shared|geteilt|aufgeteilt|partagé|dividido)\\s+'
              '(?:(?:by|between|among|durch|unter|auf|par|entre)\\s+)?(\\d+)$people\$')
      .firstMatch(s);
  if (shared != null) return '(${shared[2]} + ${shared[1]}%) / ${shared[3]}';
  // `price without vat 119 at 19%`
  final bare = _re('^(?:price\\s+|preis\\s+|prix\\s+|precio\\s+)?(?:without|before|excluding|excl\\.?|ohne|sans|hors|sin)\\s+$tax\\s+'
              '(?:of\\s+|from\\s+|von\\s+|bei\\s+|de\\s+)?$_amount,?\\s+(?:at|with|mit|bei|zu|à|con|al)?\\s*$rate(?:\\s+$tax)?\$')
      .firstMatch(s);
  if (bare != null) return '${bare[1]} / (1 + ${bare[2]}/100) to 2 decimals';
  // `markup 25% on 80`, `profit margin cost 60 price 100`
  final markup = _re('^(?:mark-?up|aufschlag|marge|recargo)\\s+(?:of\\s+|von\\s+|de\\s+)?$rate\\s+(?:on|for|to|auf|für|sur|sobre)\\s+$_amount\$').firstMatch(s) ??
      _re('^$rate\\s+(?:mark-?up|aufschlag)\\s+(?:on|for|auf|für)\\s+$_amount\$').firstMatch(s);
  if (markup != null) return '${markup[2]} + ${markup[1]}%';
  final margin = _re('^(?:profit\\s+|gross\\s+|gewinn)?(margin|marge|mark-?up|aufschlag),?\\s+(?:with\\s+|for\\s+|bei\\s+)?'
          '(?:costs?|kosten|einkauf)\\s*(?:=|of|von)?\\s*$_amount,?\\s+(?:(?:and|und)\\s+)?(?:sell(?:ing)?\\s+)?(?:price|preis|revenue|sales?|sold(?:\\s+(?:for|at))?|verkauf)\\s*(?:=|of|von)?\\s*$_amount\$')
      .firstMatch(s);
  if (margin != null) {
    final over = margin[1]!.toLowerCase().startsWith('marg') ? margin[3] : margin[2];
    return '(${margin[3]} - ${margin[2]})/$over to %';
  }
  // The price holds the tax already.
  final net = _re('^(?:net(?:\\s+price)?|netto(?:preis)?|hors\\s+taxe|neto|remove\\s+$tax\\s+from)'
              '\\s+(?:of\\s+|from\\s+|von\\s+|aus\\s+|de\\s+)?$_amount,?\\s+'
              '(?:with|at|incl(?:uding|\\.)?|mit|bei|inkl\\.?|avec|à|con|al)?\\s*$rate(?:\\s+$tax)?\$')
          .firstMatch(s) ??
      _re('^$_amount\\s+(?:without|excluding|excl\\.?|less|minus|before|ohne|abzüglich|sans|sin|incl(?:uding|usive|\\.)?(?:\\s+of)?|inkl\\.?|inklusive)'
              '\\s+$rate\\s+$tax\$')
          .firstMatch(s);
  if (net != null) return '${net[1]} / (1 + ${net[2]}/100) to 2 decimals';
  final gross = _re('^(?:gross(?:\\s+price)?|brutto(?:preis)?)\\s+(?:of\\s+|von\\s+)?$_amount,?\\s+'
              '(?:with|at|mit|bei)?\\s*$rate(?:\\s+$tax)?\$')
          .firstMatch(s) ??
      _re('^$_amount\\s+(?:plus|with|mit|zuzüglich|zzgl\\.?|avec|con|más)\\s+$rate\\s+$tax\$')
          .firstMatch(s);
  return gross == null ? null : '${gross[1]} + ${gross[2]}%';
}

// === Shapes ================================================================

const _sizes = {
  'r': 'radius|radii|rayon|radio',
  'd': 'diameter|durchmesser|diamètre|diámetro',
  'h': 'height|höhe|hauteur|altura|tall|high|hoch',
  'a': 'side|sides|edge|seite|seitenlänge|kante|kantenlänge|côté|arête|lado|arista|base|'
      'grundseite|width|breite|largeur|ancho|length|länge|longueur|largo|wide|long',
};
final _shape = _re('^(?:the\\s+)?(area|surface(?:\\s+area)?|volume|circumference|perimeter|'
    'diagonal|fläche|flächeninhalt|oberfläche|volumen|umfang|aire|périmètre|circonférence|'
    'diagonale|área|superficie|perímetro|circunferencia)\\s+'
    "(?:(?:of|von|vom|eines?r?|des|de|du|del|d)(?:\\s+|')|d')*(?:(?:an?|einem|einer|the|une?|una?|la|le|l|el)\\s+)?"
    '(circle|sphere|ball|square|rectangle|triangle|cube|box|cuboid|cylinder|cone|'
    'kreis(?:es)?|kugel|quadrats?|rechtecks?|dreiecks?|würfels?|quaders?|zylinders?|kegels?|'
    'cercle|sphère|carré|triangle|pavé|cylindre|cône|'
    'círculo|esfera|cuadrado|rectángulo|triángulo|cubo|caja|cilindro|cono)'
    '\\s*,?\\s*(.*\\d.*)\$');
const _shapeOf = {
  'circle': 'circle|kreis|kreises|cercle|círculo',
  'sphere': 'sphere|ball|kugel|sphère|esfera',
  'square': 'square|quadrat|quadrats|carré|cuadrado',
  'rectangle': 'rectangle|rechteck|rechtecks|rectángulo',
  'triangle': 'triangle|dreieck|dreiecks|triángulo',
  'cube': 'cube|würfel|würfels|cubo',
  'box': 'box|cuboid|quader|quaders|pavé|caja',
  'cylinder': 'cylinder|zylinder|zylinders|cylindre|cilindro',
  'cone': 'cone|kegel|kegels|cône|cono',
};

/// The lengths in `radius 3 cm and height 5 cm` or `3 x 4 m` with what they
/// are. Null if anything else stands there.
List<(String, String)>? _lengths(String s) {
  final out = <(String, String)>[];
  final names = [
    for (final e in _sizes.entries) for (final w in e.value.split('|')) (w, e.key)
  ];
  final word = names.map((n) => n.$1).join('|');
  const value = '(\\d+(?:[.,]\\d+)?|\\d+/\\d+)(?:\\s*(km|cm|mm|dm|m|in|ft|yd|mi|inch(?:es)?|feet|foot))?'
      '(?![$_l\\d])';
  // `radius 3`, or `3 wide`
  final item = _re('\\s*(?:,|and|und|et|y|x|×|by|mal|par|por|with|mit|avec|con|of|von|de|a|an|'
      'the|sides)?\\s*(?:(r|d|h|[abcsl](?=\\s*=)|$word)\\s*(?:=|of|von|de|is)?\\s*$value|'
      '$value(?:\\s+($word)(?![$_l]))?)');
  var end = 0;
  while (end < s.length) {
    final m = item.matchAsPrefix(s, end);
    if (m == null || m.end == end) return null;
    end = m.end;
    final name = (m[1] ?? m[6] ?? '').toLowerCase();
    final n = m[2] ?? m[4], unit = m[3] ?? m[5];
    final role = name.length == 1
        ? name
        : names.where((n) => n.$1 == name).firstOrNull?.$2 ?? '';
    out.add((role, unit == null ? n! : '($n $unit)'));
  }
  // `3 x 4 m` gives the unit once.
  final unit = RegExp(r' [a-z]+\)$').stringMatch(out.last.$2);
  return [
    for (final (role, v) in out)
      (role, unit != null && !v.startsWith('(') ? '($v$unit' : v)
  ];
}

/// `triangle 3 4 5`, `solve triangle a=7, b=5, C=60°`, `right triangle 3 4`
String? _triangle(String s) {
  final m = _re('^(?:solve |löse |résou(?:s|dre) |resolver |resuelve )?(?:the |a |an |ein |das |le |un |el )?'
          '(?:(right(?:[- ]angled)? |rechtwinkliges )?(triangle|dreieck|triángulo)( rectangle| rectángulo)?|'
          '(law of (?:co)?sines|(?:ko)?sinussatz)) '
          '(?:(?:with|mit|avec|con|of|sides?|seiten?|côtés?|lados?|legs?|sss|sas|asa|aas|ssa),? )*(.+)\$')
      .firstMatch(s);
  if (m == null) return null;
  final right = m[1] != null || m[3] != null;
  final rest = m[5]!
      .replaceAll(RegExp(r'\s*=\s*'), '=')
      .replaceAll(_re('alpha|α'), 'A')
      .replaceAll(_re('beta|β'), 'B')
      .replaceAll(_re('gamma|γ'), 'C');
  final parts = rest
      .split(RegExp(r'\s*[,;]\s+|\s*;\s*|\s+(?:and|und|et|y)\s+|\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  const names = {'a', 'b', 'c', 'A', 'B', 'C'};
  final given = <String, double>{};
  final law = m[4] != null;
  for (final (i, part) in parts.indexed) {
    final v = RegExp(r'^(?:([a-cA-C])=)?(\d+(?:[.,]\d+)?|\d+/\d+)(?:°|deg)?$').firstMatch(part);
    if (v == null || i > 2) return null;
    final numbers = v[2]!.replaceFirst(',', '.').split('/').map(double.parse).toList();
    final name = v[1] ?? (law ? const ['a', 'b', 'C'][i] : const ['a', 'b', 'c'][i]);
    if (!names.contains(name) || given.containsKey(name)) return null;
    given[name] = numbers.length == 1 ? numbers[0] : numbers[0] / numbers[1];
  }
  // `right triangle c = 5, a = 3` has its right angle across from c.
  if (right && given.length == 2) given['C'] = 90;
  if (given.length != 3) return null;
  final (:found, :problem) = solveTriangle(given);
  if (problem == TriangleProblem.tooFew) return null;
  if (problem != null) return '"Error: there is no such triangle"';
  String number(double v) => (v - v.roundToDouble()).abs() < 1e-9
      ? '${v.round()}'
      : v.toStringAsPrecision(6).replaceFirst(RegExp(r'\.?0+$'), '');
  final area = switch (m[2]?.toLowerCase()) {
    'dreieck' => 'Fläche',
    'triángulo' => 'área',
    _ => 'area',
  };
  return '"${found.map((t) => [
        for (final n in triangleNames)
          if (!given.containsKey(n))
            '$n = ${number(t[n])}${n.compareTo('a') < 0 ? '°' : ''}',
        '$area = ${number(t.area)}',
      ].join(', ')).join(' ∨ ')}"';
}

String? _shapes(String s) {
  final long = _re('^(?:the\\s+|satz\\s+des\\s+|théorème\\s+de\\s+|teorema\\s+de\\s+)?(?:hypotenuse|hypoténuse|hipotenusa|pythagoras|pythagore|pitágoras)\\s+(?:(?:of|von|de|with|mit|avec|con)\\s+)?'
          '(?:(?:an?\\s+)?(?:right\\s+)?triangle\\s+(?:with\\s+)?)?(.*\\d.*)\$')
      .firstMatch(s);
  if (long != null) {
    final v = _lengths(long[1]!);
    return v == null || v.length != 2 ? null : 'sqrt(${v[0].$2}^2 + ${v[1].$2}^2)';
  }
  // `circle area 3`
  final last = _re('^(circle|sphere|square|rectangle|triangle|cube|cylinder|cone)\\s+(?:with\\s+)?(.*\\d.*?)\\s+'
          '(area|surface(?:\\s+area)?|volume|circumference|perimeter|diagonal)\$')
      .firstMatch(s);
  final turned = last != null ? '${last[3]} ${last[1]} ${last[2]}' : s.replaceFirstMapped(
      _re('^(circle|sphere|square|rectangle|triangle|cube|cylinder|cone)\\s+'
          '(area|surface(?:\\s+area)?|volume|circumference|perimeter|diagonal)(?=\\s)'),
      (m) => '${m[2]} ${m[1]}');
  final m = _shape.firstMatch(turned);
  if (m == null) return null;
  final v = _lengths(m[3]!);
  if (v == null) return null;
  final what = m[1]!.toLowerCase();
  final shape = _shapeOf.entries
      .firstWhere((e) => e.value.split('|').contains(m[2]!.toLowerCase()))
      .key;
  final volume = what.startsWith('vol');
  final around = _re('^(?:circ|peri|péri|perí|umf)').hasMatch(what);
  final diagonal = what.startsWith('diag');
  final area = !volume && !around && !diagonal;
  String? named(String role) => v.where((e) => e.$1 == role).firstOrNull?.$2;
  final all = [for (final e in v) e.$2];
  final a = all[0], b = all.length > 1 ? all[1] : null;
  final round = named('r') ??
      (named('d') != null ? '(${named('d')}/2)' : v[0].$1.isEmpty ? a : null);
  final tall = named('h') ?? (v.length > 1 && v[1].$1.isEmpty ? b : null);
  return switch ((shape, all.length)) {
    ('circle', 1) when round != null && area => 'pi*$round^2',
    ('circle', 1) when round != null && around => '2*pi*$round',
    ('sphere', 1) when round != null && volume => '4/3*pi*$round^3',
    ('sphere', 1) when round != null && area => '4*pi*$round^2',
    ('square', 1) when area => '$a^2',
    ('square', 1) when around => '4*$a',
    ('square', 1) when diagonal => 'sqrt(2)*$a',
    ('rectangle', 2) when area => '$a*$b',
    ('rectangle', 2) when around => '2*($a + $b)',
    ('rectangle', 2) when diagonal => 'sqrt($a^2 + $b^2)',
    ('triangle', 2) when area => '1/2*$a*$b',
    ('triangle', 3) when around => '$a + $b + ${all[2]}',
    // Heron
    ('triangle', 3) when area =>
      'sqrt(($a+$b+${all[2]})*(-$a+$b+${all[2]})*($a-$b+${all[2]})*($a+$b-${all[2]}))/4',
    ('cube', 1) when volume => '$a^3',
    ('cube', 1) when area => '6*$a^2',
    ('cube', 1) when diagonal => 'sqrt(3)*$a',
    ('box', 3) when volume => '$a*$b*${all[2]}',
    ('box', 3) when area => '2*($a*$b + $a*${all[2]} + $b*${all[2]})',
    ('box', 3) when diagonal => 'sqrt($a^2 + $b^2 + ${all[2]}^2)',
    ('cylinder', 2) when round != null && tall != null && volume =>
      'pi*$round^2*$tall',
    ('cylinder', 2) when round != null && tall != null && area =>
      '2*pi*$round*($round + $tall)',
    ('cone', 2) when round != null && tall != null && volume =>
      'pi*$round^2*$tall/3',
    ('cone', 2) when round != null && tall != null && area =>
      'pi*$round*($round + sqrt($round^2 + $tall^2))',
    _ => null,
  };
}

// === Sums with dots ========================================================

/// `1 + 1/2 + 1/3 + ... + 1/10`, `1 + 2 + 4 + ... + 1024`, `1 - 1/2 + 1/3 - … - 1/8`,
/// `1 * 2 * 3 * ... * 10`: the terms go on as they began and have to end at
/// the last one.
String? _dots(String s) {
  const term = r'\d{1,9}(?:/\d{1,9})?';
  final m = RegExp('^(-?$term(?:\\s*[-+]\\s*$term)+)\\s*[-+]\\s*(?:\\.{2,3}|…)\\s*([-+])\\s*($term)\$')
      .firstMatch(s);
  if (m == null) {
    final times = RegExp(r'^((?:\d{1,6}\s*[*x×·]\s*){2,})(?:\.{2,3}|…)\s*[*x×·]\s*(\d{1,6})$').firstMatch(s);
    if (times == null) return null;
    final at = [for (final n in RegExp(r'\d+').allMatches(times[1]!)) int.parse(n[0]!)];
    final step = at[1] - at[0], z = int.parse(times[2]!);
    if (step <= 0 || z <= at.last || (z - at[0]) % step != 0) return null;
    for (var i = 1; i < at.length; i++) {
      if (at[i] - at[i - 1] != step) return null;
    }
    return 'product($step*k + ${at[0]}, k, 0, ${(z - at[0]) ~/ step})';
  }
  final signs = <int>[], tops = <int>[], bottoms = <int>[];
  void take(String sign, String text) {
    final parts = text.split('/');
    signs.add(sign == '-' ? -1 : 1);
    tops.add(int.parse(parts[0]));
    bottoms.add(parts.length == 1 ? 1 : int.parse(parts[1]));
  }

  for (final t in RegExp('([-+]?)\\s*($term)').allMatches(m[1]!)) {
    take(t[1]!, t[2]!);
  }
  take(m[2]!, m[3]!);
  if (bottoms.contains(0)) return null;
  final n = signs.length - 1;
  final turning = signs[1] != signs[0];
  // How far it is to the last term, and the terms as a formula of k
  (int, String)? row(List<int> a) {
    final step = a[1] - a[0], z = a[n];
    final first = [for (var i = 0; i < n; i++) a[i]];
    bool goes(int Function(int) at) =>
        [for (var i = 0; i < n; i++) at(i) == first[i]].every((v) => v);
    (int, String)? until(int Function(int) at, String formula) {
      for (var k = n; k < 20000; k++) {
        final v = at(k);
        if (v == z) return (k, formula);
        if ((v - a[0]).abs() > (z - a[0]).abs()) return null;
      }
      return null;
    }

    if (goes((k) => a[0] + step * k)) {
      if (step == 0) return null;
      return until((k) => a[0] + step * k, '($step*k + ${a[0]})');
    }
    if (n < 3) return null;
    if (a[0] != 0 && a[1] % a[0] == 0) {
      final r = a[1] ~/ a[0];
      int at(int k) {
        var v = a[0];
        for (var i = 0; i < k && v.abs() <= z.abs(); i++) {
          v *= r;
        }
        return v;
      }

      if (r > 1 && goes(at)) return until(at, '(${a[0]}*$r^k)');
    }
    // `1 + 4 + 9 + ... + 100`
    final bend = a[2] - 2 * a[1] + a[0];
    int at(int k) => a[0] + step * k + bend * (k * (k - 1) ~/ 2);
    return goes(at) ? until(at, '(${a[0]} + $step*k + $bend*k*(k-1)/2)') : null;
  }

  final bool same = tops.every((t) => t == tops[0]);
  final whole = bottoms.every((b) => b == 1);
  final found = whole ? row(tops) : same ? row(bottoms) : null;
  if (found == null) return null;
  final (last, formula) = found;
  for (var i = 0; i < n; i++) {
    if (signs[i] != (turning && i.isOdd ? -signs[0] : signs[0])) return null;
  }
  if (signs[n] != (turning && last.isOdd ? -signs[0] : signs[0])) return null;
  final sign = '${signs[0] < 0 ? '-' : ''}${turning ? '(-1)^k*' : ''}';
  return 'sum($sign${whole ? formula : '${tops[0]}/$formula'}, k, 0, $last)';
}

// === Digits ================================================================

String? _digits(String s) {
  const n = '(\\d{1,4})\\s*(?:-\\s*)?';
  final to = _re("^(?:round\\s+|runde\\s+|arrondir\\s+|redondear\\s+)?(\\S.*?),?\\s+"
              "(?:rounded\\s+|gerundet\\s+|arrondi\\s+)?(?:to|auf|à|with|mit|avec|con|a)\\s+$n"
              "(decimals?(?:\\s+(?:places?|digits?))?|places|dp|(?:nachkomma)?stellen|"
              "décimales?|decimales|digits?|significant\\s+(?:figures|digits)|"
              "sig\\s*figs?|sf|ziffern|chiffres|dígitos|cifras)\$")
      .firstMatch(s);
  final of = _re('^$n(?:significant\\s+(?:figures|digits)|sig\\s*figs?|sf)\\s+(?:of|for)\\s+(\\S*\\d\\S*)\$').firstMatch(s);
  if (of != null) return '${of[2]} to ${of[1]} digits';
  if (to == null) {
    // `round 3.14159 to 2`
    final short = _re('^(?:round|runde|arrondir|redondear)\\s+(\\S.*?)\\s+(?:to|auf|à|a)\\s+(\\d{1,2})\$')
        .firstMatch(s);
    return short == null ? null : '${short[1]} to ${short[2]} decimals';
  }
  final fixed = _re('^(?:dec|déc|dp|nach|stel|plac)').hasMatch(to[3]!);
  return '${to[1]} to ${to[2]} ${fixed ? 'decimals' : 'digits'}';
}

// === Numbers ===============================================================

final _known = <(RegExp, String)>[
  for (final (words, form) in const [
    ("prime\\s+factors?(?:\\s+of)?|prime\\s+factori[sz]ation(?:\\s+of)?|primfaktoren(?:\\s+von)?|"
        "primfaktorzerlegung(?:\\s+von)?|facteurs\\s+premiers\\s+de|factores\\s+primos\\s+de",
        '# to factors'),
    ('(?:divisors|factors)\\s+of|teiler\\s+von|diviseurs\\s+de|divisores\\s+de',
        'divisors(#)'),
    ('factorial\\s+of|fakultät\\s+von|factorielle\\s+de|factorial\\s+de', '#!'),
    ('next\\s+prime\\s+(?:after|of)|nächste\\s+primzahl\\s+nach', 'nextprime(#)'),
  ])
    (_re('^(?:the\\s+)?(?:$words)\\s+(\\d+)\$'), form),
  (_re('^is\\s+(\\d+)\\s+(?:a\\s+)?prime(?:\\s+number)?\$'), 'isprime(#)'),
  (_re('^prime\\s+(\\d+)\$'), 'isprime(#)'),
  (_re('^(?:the\\s+)?(\\d+)(?:st|nd|rd|th|\\.|e|er|ème)?\\s*(?:prime(?:\\s+number)?|primzahl|nombre\\s+premier|'
      'número\\s+primo)\$'), 'nthprime(#)'),
  (_re('^(?:the\\s+)?(\\d+)(?:st|nd|rd|th|\\.|e|er|ème)?\\s*(?:fibonacci(?:\\s*-?\\s*(?:number|zahl))?|'
      'nombre\\s+de\\s+fibonacci|número\\s+de\\s+fibonacci)\$'), 'fib(#)'),
  (_re('^(?:binary|binär|bin)\\s+(?:(?:of|von|de)\\s+)?(\\d+)\$'), '# to bin'),
  (_re('^(?:hex|hexadecimal|hexadezimal)\\s+(?:(?:of|von|de)\\s+)?(\\d+)\$'), '# to hex'),
  (_re('^roman\\s+(\\d+)\$'), '# to roman'),
  (_re('^ist\\s+(\\d+)\\s+(?:eine\\s+)?primzahl\$'), 'isprime(#)'),
  (_re('^(\\d+)\\s+est(?:-il|\\s+un\\s+nombre)?\\s+premier\$'), 'isprime(#)'),
  (_re('^es\\s+(\\d+)\\s+(?:un\\s+número\\s+)?primo\$'), 'isprime(#)'),
  (_re('^(?:sum|summe|somme|suma)\\s+(?:of\\s+)?(?:from\\s+|von\\s+|de\\s+)?1\\s+'
      '(?:to|bis|à|a)\\s+(\\d+)\$'), 'sum(k, k, 1, #)'),
  (_re('^([01]+)\\s*(?:b|bin|binary|binär|binaire|binario)(?:\\s+(?:to|in|as|en)\\s+'
      '(?:decimal|dec|dezimal|décimal))?\$'), '0b# to decimal'),
  (_re('^(?:hex\\s*)?((?=[\\da-f]*\\d)[\\da-f]+)\\s*(?:hex|hexadecimal|h)\\s+'
      '(?:to|in|as|en)\\s+(?:decimal|dec|dezimal|décimal)\$'), '0x# to decimal'),
  (_re('^([a-f]{2,8})\\s+(?:hex|hexadecimal)\\s+(?:to|in|as|en)\\s+(?:decimal|dec|dezimal|décimal)\$'), '0x# to decimal'),
];

String? _numbers(String s) {
  for (final (pattern, form) in _known) {
    final m = pattern.firstMatch(s);
    if (m != null) return form.replaceAll('#', m[1]!);
  }
  // `MMXXVI in decimal`
  final roman = _re(r'^(?:roman\s+)?(?=[mdclxvi]{2,}\s)(m{0,3}(?:cm|cd|d?c{0,3})(?:xc|xl|l?x{0,3})(?:ix|iv|v?i{0,3}))\s+'
              r'(?:to|in|as|en)\s+(?:a\s+)?(?:decimal|dezimal|décimal|number|arabic)$')
      .firstMatch(s);
  if (roman != null) return 'roman("${roman[1]!.toUpperCase()}")';
  // `255 in hex`, `asin 0.5 in deg`, `2026 in roman numerals`: a form and no unit
  // inch.
  final form = _re('^(?:convert\\s+)?(.*[\\d)a-z°])\\s+(?:in|as|en|to|als|comme|como|into)\\s+(?:'
              '(hex(?:adecimal|adezimal|adécimal)?)|(bin(?:ary|är|aire|ario)?)|(oct(?:al)?|oktal)|(roman(?:\\s+numerals?)?|römisch|'
              'römischen?\\s+zahlen|chiffres\\s+romains|números\\s+romanos)|'
              '((?:scientific|sci)(?:\\s+notation)?|wissenschaftlich)|(deg(?:rees?)?|grad)|(rad(?:ians?)?|bogenmaß)|'
              '(decimal|dezimal|décimal)|($_pct))\$')
      .firstMatch(s);
  // `180 deg in rad` has two units already, also where `deg` has a value.
  if (form != null && !_re(r'^[\d.,\s]+(?:deg(?:rees?)?|°|rad(?:ians?)?|grad)$').hasMatch(form[1]!)) {
    const names = ['hex', 'bin', 'oct', 'roman', 'scientific', 'deg', 'rad', 'decimal', '%'];
    for (var i = 0; i < names.length; i++) {
      if (form[i + 2] == null) continue;
      final read = '${readQuestion(form[1]!) ?? form[1]} to ${names[i]}';
      return read == s ? null : read;
    }
  }
  // `255 in base 7`, `255 zur Basis 7`
  final based = _re(r'^(.*[\d)])\s+(?:in|to|as|zur|en)\s+(?:base|basis)\s+(\d{1,2})$').firstMatch(s);
  if (based != null && s != '${based[1]} to base ${based[2]}') return '${based[1]} to base ${based[2]}';
  // `-3 dB as ratio`: of voltages; of powers it is the square
  final gain = _re(r'^([-−]?\d+(?:\.\d+)?)\s*db\s+(?:to|in|as|als|en)\s+(?:an?\s+)?(?:(voltage|amplitude|power)\s+)?'
          r'(?:ratio|factor|gain|faktor|verhältnis|rapport|facteur)$')
      .firstMatch(s);
  if (gain != null) return '10^(${gain[1]!.replaceFirst('−', '-')}/${gain[2]?.toLowerCase() == 'power' ? 10 : 20})';
  // `unix time 1700000000`
  final stamp = _re(r'^(?:unix(?:\s*(?:time(?:stamp)?|zeit))?|epoch|timestamp)\s+(\d{6,11})$').firstMatch(s);
  if (stamp != null) return '${stamp[1]} to date';
  // `1/3 of 90`
  final parts = s.replaceAllMapped(
      _re('(?<![\\w.,/^])(\\d+)\\s*/\\s*(\\d+)\\s+(?:of|von|de|des|du)\\s+(?=[\\d(\$€£])'),
      (m) => '${m[1]}/${m[2]} * ');
  if (parts != s) return parts;
  // `0.1666...`
  final endless = RegExp(r'^(\d*)[.,](\d*?)(\d{1,6}?)\3+(?:\.{3}|…)$').firstMatch(s);
  if (endless != null) {
    final fixed = '${endless[1]}${endless[2]}', period = endless[3]!;
    if (fixed.length + period.length < 15) {
      return '${int.parse('$fixed$period') - (int.tryParse(fixed) ?? 0)}'
          '/${'9' * period.length}${'0' * endless[2]!.length}';
    }
  }
  // `10C3 * 0.5^10`
  final chosen = s.replaceAllMapped(
      RegExp(r'(?<![\w.])(\d{1,4})([CP])(\d{1,4})(?![\w.])'),
      (m) => 'n${m[2]}r(${m[1]}, ${m[3]})');
  if (chosen != s) return chosen;
  final powers = _re(r'^sum\s+of\s+(?:the\s+)?(squares|cubes)\s+(?:from\s+|of\s+)?(\d{1,6})\s+to\s+(\d{1,6})$')
      .firstMatch(s);
  if (powers != null) {
    return 'sum(k^${powers[1]!.toLowerCase() == 'cubes' ? 3 : 2}, k, ${powers[2]}, ${powers[3]})';
  }
  // `sum of squares 3 4 5`
  final squares = _re(r'^(?:the\s+)?sum\s+of\s+(?:the\s+)?(squares|cubes)\s+(?:of\s+)?(-?\d+(?:\.\d+)?(?:(?:\s*[,;]\s*(?:and\s+)?|\s+(?:and\s+)?)-?\d+(?:\.\d+)?)+)$')
      .firstMatch(s);
  if (squares != null) {
    final power = squares[1]!.toLowerCase() == 'cubes' ? 3 : 2;
    return RegExp(r'-?\d+(?:\.\d+)?').allMatches(squares[2]!).map((m) => '(${m[0]})^$power').join(' + ');
  }
  final half = _re(r'^half\s+an?\s+(million|billion|trillion|dozen)(?=$|\s*[-+*/])').firstMatch(s);
  if (half != null) return '(0.5 ${half[1]})${s.substring(half.end)}';
  // `resize 4000x3000 to width 800`: the other side
  final smaller = _re(r'^(?:(?:resize|scale|skaliere|redimensionner)\s+)?(\d+)\s*[x×]\s*(\d+)\s+(?:to|at|auf|à|a)\s+(width|height|breite|höhe|largeur|hauteur|ancho|alto)\s+(\d+)(?:\s*px)?$')
      .firstMatch(s);
  if (smaller != null) {
    final wide = const {'width', 'breite', 'largeur', 'ancho'}.contains(smaller[3]!.toLowerCase());
    return wide
        ? '${smaller[4]} * ${smaller[2]} / ${smaller[1]}'
        : '${smaller[4]} * ${smaller[1]} / ${smaller[2]}';
  }
  // `27 inch 2560x1440 ppi`
  final dense = _re(r'''^(?:(?:ppi|screen|monitor|display|bildschirm)\s+)*(\d+(?:\.\d+)?)\s*(?:inch(?:es)?|in|zoll|pouces|pulgadas|["″])\s+(\d+)\s*[x×]\s*(\d+)(\s+(?:ppi|dpi))?$''')
      .firstMatch(s);
  if (dense != null && (dense[4] != null || s.toLowerCase().startsWith('ppi'))) {
    return 'sqrt(${dense[2]}^2 + ${dense[3]}^2) / ${dense[1]} to 1 decimals';
  }
  // `16:9 at 1920`: the width, unless a height is named
  final screen = _re(r'^(?:(?:aspect\s+)?ratio\s+)?([1-9]\d?):([1-9]\d?)\s+(?:at|for|bei|für)\s+'
              r'(?:(width|height|breite|höhe)\s+)?(\d{2,5})(?:\s*px)?(?:\s+(wide|high|breit|hoch))?$')
      .firstMatch(s);
  if (screen != null) {
    final high = _re('^h').hasMatch(screen[3] ?? screen[5] ?? 'w');
    return '${screen[4]} * ${high ? screen[1] : screen[2]}/${high ? screen[2] : screen[1]}';
  }
  // `1 + 2 + ... + 100`, `2+4+…+20`
  final row = RegExp(r'^(\d{1,6})\s*\+\s*(\d{1,6})\s*\+(?:\s*(\d{1,6})\s*\+)?\s*(?:\.{2,3}|…)\s*\+\s*(\d{1,9})$')
      .firstMatch(s);
  if (row != null) {
    final a = int.parse(row[1]!), step = int.parse(row[2]!) - a, z = int.parse(row[4]!);
    final third = row[3] == null ? null : int.parse(row[3]!);
    if (step > 0 && z > a && (z - a) % step == 0 && (third == null || third == a + 2 * step)) {
      return 'sum(${step == 1 ? '' : '$step*'}k${a - step == 0 ? '' : ' + ${a - step}'}, k, 1, ${(z - a) ~/ step + 1})';
    }
  }
  final dots = _dots(s);
  if (dots != null) return dots;
  // `1 + 2 + 3 + ... + n`
  final open = RegExp(r'^1\s*\+\s*2\s*\+(?:\s*3\s*\+)?\s*(?:\.{2,3}|…)\s*\+\s*([a-z])$').firstMatch(s);
  if (open != null) return 'sum(k, k, 1, ${open[1]})';
  // `1 + 1/2 + 1/4 + ...` goes on as it began.
  final falling = RegExp(r'^((?:\d+(?:/\d+)?\s*\+\s*){3,})(?:\.{2,3}|…)$').firstMatch(s);
  if (falling != null) {
    final terms = [
      for (final t in falling[1]!.split('+'))
        if (t.trim().isNotEmpty)
          (int.parse(t.split('/').first), int.parse(t.contains('/') ? t.split('/').last : '1'))
    ];
    final (a, b) = terms[0];
    final (c, d) = terms[1];
    // Each term is the one before times (c*b)/(d*a).
    if (a > 0 && c > 0 && b > 0 && d > 0 && c * b < d * a &&
        [
          for (var i = 1; i < terms.length; i++)
            terms[i].$1 * terms[i - 1].$2 * d * a == terms[i].$2 * terms[i - 1].$1 * c * b
        ].every((v) => v)) {
      return '$a/$b/(1 - ${c * b}/${d * a})';
    }
  }
  final rest = _re('^(?:(?:the\\s+)?(?:remainder|rest)\\s+(?:of|when|von)\\s+)?(-?\\d+)\\s*'
              '(?:/|÷|divided\\s+by|geteilt\\s+durch|divisé\\s+par|dividido\\s+(?:por|entre))\\s*(\\d+)'
              '(\\s+(?:(?:with|mit|avec|con)\\s+)?(?:remainder|rest|reste|resto))?\$')
      .firstMatch(s);
  if (rest != null && (rest[3] != null || _re('^(?:the\\s+)?(?:remainder|rest)').hasMatch(s))) {
    final x = BigInt.parse(rest[1]!), y = BigInt.parse(rest[2]!);
    // `17 / 5 with remainder` is 3 R 2, as it is written at school.
    if (_re('with|mit|avec|con').hasMatch(rest[3] ?? '') && y > BigInt.zero && !x.isNegative) {
      return '"${x ~/ y} R ${x % y}"';
    }
    return 'mod($x, $y)';
  }
  final spread = _re('^(?:the\\s+)?(?:(standard\\s+deviation|std\\.?\\s*(?:dev(?:iation)?)?\\.?|stdev|stddev|'
              'standardabweichung|écart[- ]type|desviación\\s+(?:estándar|típica))|'
              'variance|varianz|varianza)\\s+(?:(?:of|von|de)\\s+)?([-\\d].*)\$')
      .firstMatch(s);
  if (spread != null) {
    final items = spread[2]!.split(_re(r'\s*[,;]\s*(?:(?:and|und|et|y)\s+)?|\s+(?:(?:and|und|et|y)\s+)?'));
    if (items.length > 1 && items.every((i) => RegExp(r'^-?\d+(?:\.\d+)?$').hasMatch(i))) {
      return '${spread[1] != null ? 'stdev' : 'var'}(${items.join(', ')})';
    }
  }
  final pair = _re('^(?:the\\s+)?(?:(gcd|gcf|hcf|greatest\\s+common\\s+(?:divisor|factor)|'
              'highest\\s+common\\s+factor|ggt|größter\\s+gemeinsamer\\s+teiler|pgcd|mcd)|'
              'lcm|least\\s+common\\s+multiple|kgv|kleinstes\\s+gemeinsames\\s+vielfaches|'
              'ppcm|mcm)\\s+(?:of|von|de)\\s+(\\d+(?:\\s*(?:,\\s*(?:(?:and|und|et|y)\\s)?|and|und|et|y)\\s*\\d+)+)\$')
      .firstMatch(s);
  if (pair != null) {
    return '${pair[1] != null ? 'gcd' : 'lcm'}(${RegExp(r'\d+').allMatches(pair[2]!).map((n) => n[0]).join(', ')})';
  }
  return null;
}

/// `P(Z > 1.96)`, `P(85 < X < 115), mean 100, sd 15` are normally distributed,
/// and as in the tables if nothing else is said. `P(X >= 3), n = 10, p = 0.5`
/// counts successes.
String? _chance(String s) {
  const number = r'(-?\d+(?:[.,]\d+)?)', sign = '(<=|<|≤|>=|>|≥)';
  final asked = RegExp('^P\\s*\\(\\s*(?:$number\\s*$sign\\s*)?[XZ]'
          '\\s*(?:(<=|<|≤|>=|>|≥|=)\\s*$number\\s*)?\\)(.*)\$')
      .firstMatch(s.replaceAll('−', '-'));
  if (asked == null || asked[1] == null && asked[4] == null) return null;
  String plain(String? text) => text!.replaceFirst(',', '.');

  // `1 < X` is a lower limit, and so is `X > 1`.
  ({String value, bool open})? low, high;
  final exactly = asked[3] == '=';
  if (exactly && asked[1] != null) return null;
  for (final (value, relation, before) in [
    (asked[1], asked[2], true),
    (asked[4], asked[3], false),
  ]) {
    if (value == null || exactly) continue;
    final limit = (value: plain(value), open: '<>'.contains(relation!));
    if (relation.startsWith(RegExp('[<≤]')) == before) {
      if (low != null) return null;
      low = limit;
    } else {
      if (high != null) return null;
      high = limit;
    }
  }

  final said = asked[5]!.trim();
  const about = r'^,?\s*(?:(?:for|with|where|mit|für|bei|avec|pour|con|para)\s+)?';
  const and = r'\s*(?:,|and|und|et|y)?\s*';
  final tries = RegExp('${about}n\\s*=?\\s*(\\d+)${and}p\\s*=?\\s*(\\d*[.,]?\\d+)\\s*(%?)\$')
      .firstMatch(said);
  if (tries != null) {
    final n = tries[1]!, p = '${plain(tries[2])}${tries[3]}';
    if (exactly) return 'binompmf(${plain(asked[4])}, $n, $p)';
    int? whole(({String value, bool open})? limit) =>
        int.tryParse(limit?.value ?? '0');
    final from = whole(low), to = whole(high);
    if (from == null || to == null) return null;
    final most = high == null ? null : to - (high.open ? 1 : 0);
    final below = low == null ? null : from - (low.open ? 0 : 1);
    if (most != null && below != null && most < below) return null;
    final upTo = most == null ? '1' : 'binomcdf($most, $n, $p)';
    return below == null ? upTo : '$upTo - binomcdf($below, $n, $p)';
  }
  if (exactly) return null;
  var parameters = '';
  if (said.isNotEmpty) {
    final given = _re('$about(?:mean|average|μ|mu|mittelwert|erwartungswert|moyenne|media)'
            '\\s*(?:=|of)?\\s*$number$and'
            '(?:sd|stdev|std|stddev|standard deviation|σ|sigma|standardabweichung|'
            'écart[- ]type|desviación(?: estándar| típica)?)'
            '\\s*(?:=|of)?\\s*$number\\s*\$')
        .firstMatch(said);
    if (given == null) return null;
    parameters = ', ${plain(given[1])}, ${plain(given[2])}';
  }
  return 'normalcdf(${low?.value ?? '-infinity'}, '
      '${high?.value ?? 'infinity'}$parameters)';
}

String? _random(String s) {
  if (_re('^random\\s*\\(\\s*\\)\$').hasMatch(s)) return 'rand()';
  final call = _re(r'^random\s*\(\s*(-?\d+)\s*[,;]\s*(-?\d+)\s*\)$').firstMatch(s) ??
      _re('^(?:an?\\s+)?(?:random(?:\\s+(?:number|integer))?|zufallszahl|'
              'nombre\\s+aléatoire|número\\s+aleatorio)\\s+'
              '(?:(?:between|from|zwischen|von|entre|de)\\s+)?(-?\\d+)\\s*(?:and|to|-|–|und|bis|et|à|y|a)\\s*(\\d+)\$')
          .firstMatch(s);
  if (call != null) return 'randint(${call[1]}, ${call[2]})';
  if (_re('^(?:an?\\s+)?(?:random(?:\\s+number)?|zufallszahl|nombre\\s+aléatoire|'
          'número\\s+aleatorio)\$')
      .hasMatch(s)) {
    return 'rand()';
  }
  // `1920:1080` is no time of day.
  final ratio = RegExp(r'^(\d{1,6})\s*:\s*(\d{1,6})$').firstMatch(s);
  if (ratio != null) {
    final a = int.parse(ratio[1]!), b = int.parse(ratio[2]!), g = a.gcd(b);
    if (b > 59) return '"${a ~/ g}:${b ~/ g}"';
  }
  final dice = _re('^(?:roll\\s+|throw\\s+)?(?:(an?|\\d{1,2})\\s*)?(?:dice|die|d6)\$')
          .firstMatch(s) ??
      _re('^(?:(\\d{1,2})\\s*)?(?:würfeln?|dés?|dados?)\$').firstMatch(s);
  if (dice != null) {
    final n = int.tryParse(dice[1] ?? '') ?? 1;
    return n == 1 ? 'randint(1, 6)' : 'randbetween(1, 6, $n)';
  }
  if (_re('^(?:(?:flip\\s+|toss\\s+)?(?:a\\s+)?coin(?:\\s+(?:flip|toss))?|münzwurf|münze(?:\\s+werfen)?|pile\\s+ou\\s+face|cara\\s+o\\s+cruz)\$').hasMatch(s)) {
    return 'if(rand() < 0.5, "heads", "tails")';
  }
  return null;
}

// === Units and the world ===================================================

String? _units(String s) {
  // `1h 30m + 45m`: beside hours and seconds `m` is a minute and no metre.
  if (_spans.hasMatch(s) && RegExp(r'\dh|\d\s*h\s*\d+\s*m|\d\s*m\s*\d+\s*s').hasMatch(s) &&
      RegExp(r'\d\s*m(?![a-z])').hasMatch(s)) {
    return s
        .replaceAllMapped(RegExp(r'(\d)\s*m(?![a-z])'), (m) => '${m[1]} min')
        .replaceAllMapped(RegExp(r'(\d)\s*([hs])(?![a-z])'), (m) => '${m[1]} ${m[2]}')
        .replaceAllMapped(RegExp(r'(h|min|s)(?=\d)'), (m) => '${m[1]} ')
        .replaceAllMapped(RegExp(r'((?:\d[\d.]* (?:h|min|s)\s*){2,})'),
            (m) => '(${m[1]!.trim()}) ')
        .trim();
  }
  // `5'11"`
  final feet = RegExp(r'''^(\d+)\s*['′]\s*(\d+(?:\.\d+)?)\s*(?:["″]|'')?(\s[^"'″′]*)?$''')
      .firstMatch(s);
  if (feet != null) return '${feet[1]} ft ${feet[2]} in${feet[3] ?? ''}';
  // `-5 °C in °F`: the sign belongs to the number.
  final cold = _re(r'^[-−]\s*(\d+(?:\.\d+)?)\s*(?:°\s*|deg(?:rees?)?\s*)?(c|f|celsius|fahrenheit)\s+'
              r'(?:to|in|as|en|nach)\s+(?:°\s*|deg(?:rees?)?\s*)?(c|f|k|celsius|fahrenheit|kelvin)$')
      .firstMatch(s);
  if (cold != null) {
    String unit(String name) => switch (name[0].toLowerCase()) {
          'k' => 'K', final t => '°${t.toUpperCase()}' };
    return '(-${cold[1]}) ${unit(cold[2]!)} to ${unit(cold[3]!)}';
  }
  // `5 ft 3`, `11 stone 4 in kg`
  final rest = _re(r'^(\d+)\s*(ft|feet|foot|stones?|st)\s+(\d+(?:\.\d+)?)(?:\s+(?:to|in)\s+(cm|mm|m|kg|lbs?))?$')
      .firstMatch(s);
  if (rest != null) {
    final feet = rest[2]!.toLowerCase().startsWith('f');
    return '${rest[1]} ${feet ? 'ft' : 'st'} ${rest[3]} ${feet ? 'in' : 'lb'}'
        '${rest[4] == null ? '' : ' to ${rest[4]}'}';
  }
  const time = r'\d[\d.]*\s*(?:h|hrs?|hours?|min|mins|minutes?|minuten?|s|sec|seconds?|sekunden?|stunden?|heures?|horas?|days?|tage?)';
  // `100 W for 3 h`
  final lasting = _re('^(\\d[\\d.]*\\s*(?:[km]?W|m?A|watts?))\\s+(?:for|für|pendant|durante)\\s+($time)\$')
      .firstMatch(s);
  if (lasting != null) {
    return '${lasting[1]} * ${lasting[2]}${lasting[1]!.trim().endsWith('A') ? ' to Ah' : ''}';
  }
  // `10 km in 45 min`
  final pace = _re('^(\\d[\\d.]*)\\s*(km|miles?|mi|m)\\s+in\\s+($time)\$').firstMatch(s);
  if (pace != null) {
    final to = switch (pace[2]!.toLowerCase()) { 'km' => 'km/h', 'm' => 'm/s', _ => 'mph' };
    return '${pace[1]} ${to == 'mph' ? 'mi' : pace[2]} / (${pace[3]}) to $to';
  }
  // `5 min/km in km/h`, `5:30 min/km in km/h`, `12 km/h in min/km`
  final turned = _re(r'^(\d+)(?::(\d\d)|(\.\d+))?\s*(min/(?:km|mi)|km/h|mph)\s+(?:to|in|as)\s+(min/(?:km|mi)|km/h|mph)$')
      .firstMatch(s);
  if (turned != null && turned[4]!.startsWith('min') != turned[5]!.startsWith('min')) {
    final n = turned[2] == null
        ? '${turned[1]}${turned[3] ?? ''}'
        : '(${turned[1]} + ${turned[2]}/60)';
    return '1 / ($n ${turned[4]}) to ${turned[5]}';
  }
  // `5 GB at 50 mbit/s`
  final load = _re(r'^(\d[\d.]*)\s*([kmgt])b\s+(?:at|with|bei|mit|à|a)\s+(\d[\d.]*)\s*([kmg])(?:bit/s|bps)$')
      .firstMatch(s);
  if (load != null) {
    String prefix(String p) => p.toLowerCase() == 'k' ? 'k' : p.toUpperCase();
    return '${load[1]} ${prefix(load[2]!)}B / (${load[3]} ${prefix(load[4]!)}bit/s)';
  }
  // `6 ft 2 in cm` lacks a second `in`.
  final tall = _re(r'^(\d+)\s*(?:ft|feet|foot)\s+(\d+(?:\.\d+)?)\s*in\s+(cm|mm|m)$')
      .firstMatch(s);
  if (tall != null) return '${tall[1]} ft ${tall[2]} in to ${tall[3]}';
  // `100 km at 80 km/h`, `how long does it take for 300 km at 120 km/h`
  final trip = _re(r'^(?:how\s+long\s+(?:(?:does|will|would)\s+it\s+take\s+|is\s+)?|wie\s+lange\s+(?:dauern\s+|brauche\s+ich\s+)?)?'
          r'(?:for\s+|to\s+(?:go|drive|travel|run|walk|cycle)\s+|für\s+)?'
          r'(\d[\d.]*\s*(?:km|kilomet(?:er|re)s?|kilometer|mi|miles?|meilen?|m|met(?:er|re)s?))\s+'
          r'(?:at|bei|mit|à|a)\s+(\d[\d.]*)\s*(km/h|kmh|kph|mph|m/s|knots|kn)$')
      .firstMatch(s);
  if (trip != null) {
    final unit = switch (trip[3]!.toLowerCase()) { 'kmh' || 'kph' => 'km/h', final u => u };
    final time = '${trip[1]} / (${trip[2]} $unit)';
    return unit == 'm/s' ? time : '$time to h';
  }
  final many = _re('^(?:how\\s+many|wie\\s?viele|combien\\s+de|cu[áa]nt[oa]s)\\s+(\\S+)\\s+'
              "(?:are\\s+(?:there\\s+)?in|are|is|in|sind|sind\\s+in|dans|en|hay\\s+en)\\s+"
              '(an?\\s+|one\\s+|einer?\\s+|einem\\s+|une?\\s+|una?\\s+|\\d[\\d.,]*\\s*)([$_l°/²³]+)\$')
      .firstMatch(s);
  if (many != null) {
    final n = many[2]!.trim();
    return '${RegExp(r'^\d').hasMatch(n) ? n : 1} ${many[3]} to ${many[1]}';
  }
  final convert = _re('^convert\\s+(.+\\s(?:to|into|in)\\s.+)\$').firstMatch(s);
  if (convert != null) return convert[1]!.replaceFirst(_re(r'\sinto\s'), ' to ');
  // `1 light year in km`, `1 gib to mb`, `60 bpm to hz`
  final spaced = s
      .replaceAllMapped(_re('(?<![$_l])(light|licht)[ -]?(years?|minutes?|seconds?|hours?|jahre?|minuten?|'
              'sekunden?|stunden?)(?![$_l])'),
          (m) => 'light_${switch (m[2]!.toLowerCase()[0]) { 'y' || 'j' => 'year', 'h' => 'hour', 'm' => 'minute', _ => m[2]!.toLowerCase().startsWith('st') ? 'hour' : 'second' }}')
      .replaceAllMapped(_re('(?<![$_l])ann[ée]es?[ -]lumière|años?\\s+luz(?![$_l])'),
          (_) => 'light_year')
      .replaceAllMapped(RegExp(r'(?<=\d\s?|\b(?:to|in|as|en|nach|à|a)\s)([kmgtp])i(b)(?![\w])', caseSensitive: false),
          (m) => '${m[1]!.toUpperCase()}iB')
      .replaceAllMapped(RegExp(r'^(\d[\d.]*\s*)([kmgtp]i?b)(\s+(?:to|in|as|en|nach|à|a)\s+)([kmgtp]i?b)$', caseSensitive: false),
          (m) => '${m[1]}${_bytes(m[2]!)}${m[3]}${_bytes(m[4]!)}')
      .replaceAllMapped(RegExp(r'(?<=\d\s?)bpm(?!\w)', caseSensitive: false), (_) => '/min')
      .replaceAllMapped(RegExp(r'(?<=\b(?:to|in|as)\s)bpm(?!\w)', caseSensitive: false), (_) => '1/min')
      .replaceAllMapped(RegExp(r'(?<=\d\s?|\b(?:to|in|as)\s)([kmg]?)hz(?!\w)', caseSensitive: false),
          (m) => '${m[1]!.isEmpty ? '' : m[1]!.toLowerCase() == 'k' ? 'k' : m[1]!.toUpperCase()}Hz');
  if (spaced != s) return spaced;
  // `20 kg to lbs and oz`
  final parts = _re('^(\\d.*\\s(?:to|in)\\s+)([$_l]+)\\s+(?:and|und|et|y)\\s+([$_l]+)\$')
      .firstMatch(s);
  if (parts != null) return '${parts[1]}${parts[2]} + ${parts[3]}';
  return null;
}

/// `mb` as `MB`. Capitals and small letters stay as they are otherwise, since
/// `Mb` is a megabit.
String _bytes(String s) => s != s.toLowerCase()
    ? s
    : '${s == 'kb' ? 'k' : s[0].toUpperCase()}${s.length == 3 ? 'i' : ''}B';

final _spans = RegExp(
    r'^\d[\d.]*\s*(?:h|m|min|s)(?:\s*[-+]?\s*\d[\d.]*\s*(?:h|m|min|s))*(?:\s*[*/×÷]\s*\d[\d.]*|\s+(?:to|in|as)\s+[a-z]+)?$');

/// `gcd 12 18`, `mean 1, 2 and 3`, `bmi 70 kg 1.75 m`: the name of a
/// function and its values, without brackets.
String? _call(String s) {
  final m = _re(r'^([a-z]\w{2,})\s+((?:[-−]?\d|\.\d).*)$')
      .firstMatch(s);
  final name = m?[1]!.toLowerCase();
  if (name == null ||
      name != 'min' && CalcUnits.byName(m![1]!) != null ||
      !(calcFunctions.containsKey(name) || kKnownFunctions.containsKey(name))) {
    return null;
  }
  final item = RegExp('\\s*([-−]?(?:\\d+(?:\\.\\d+)?|\\.\\d+))\\s*([$_l°%]*)'
      '\\s*(?:[,;]|\\b(?:and|und|et|y)\\b)?');
  final values = <String>[];
  var end = 0;
  final text = m![2]!;
  while (end < text.length) {
    final next = item.matchAsPrefix(text, end);
    if (next == null || next.end == end) return null;
    var unit = next[2]!;
    end = next.end;
    // The word between the last two values looks like a unit.
    if (const {'and', 'und', 'et', 'y'}.contains(unit.toLowerCase())) unit = '';
    if (unit.isNotEmpty && unit != '%' && CalcUnits.byName(unit) == null) {
      return null;
    }
    final value = '${next[1]}${unit.isEmpty || unit == '%' ? unit : ' $unit'}';
    // `5 ft 4 in` is one length.
    if (unit == 'in' && values.isNotEmpty && values.last.endsWith(' ft')) {
      values.last += ' $value';
    } else {
      values.add(value);
    }
  }
  // One value is a call as well: `floor 3.7`, `fib 10`.
  if (values.length == 1 && (name == 'min' || _prefix.hasMatch(name))) return null;
  return values.isEmpty ? null : '$name(${values.join(', ')})';
}

/// The calculator reads these with a number behind them itself.
final _prefix = RegExp(
    r'^(?:(?:a|arc)?(?:sin|cos|tan|cot|sec|csc)h?|ln|log|lg|sqrt|cbrt|exp|abs)$');

/// `median 3 5 8 100` as a call. Its `8 100` could be a number with a gap, so
/// this is only asked where the numbers alone cannot be read.
String? readNumberList(String source) {
  final m = RegExp(r'^\s*([A-Za-z]\w{2,})\s+(-?\d+(?:\.\d+)?(?:\s+-?\d+(?:\.\d+)?)+)\s*$')
      .firstMatch(source);
  return m == null ? null : _call('${m[1]!} ${m[2]!.split(RegExp(r'\s+')).join(', ')}');
}

const _planetNames = {
  'merkur': 'Mercury', 'mercure': 'Mercury', 'mercurio': 'Mercury', //
  'vénus': 'Venus', 'erde': 'Earth', 'terre': 'Earth', 'tierra': 'Earth',
  'marte': 'Mars', 'júpiter': 'Jupiter', 'saturne': 'Saturn',
  'saturno': 'Saturn', 'neptun': 'Neptune', 'neptuno': 'Neptune',
};
final _planet = {
  for (final p in planets) p.name.toLowerCase(): p.name,
  ..._planetNames,
};
final _farAway = _re("(?<![$_l])(?:the )?(?:(?:average )?distance (?:(?:between |from )?(?:the )?earth )?(?:to |and |- ?)?(?:the )?|"
    'how far (?:away )?is (?:the )?|entfernung (?:zu[mr]? |der |des )?|distance (?:de )?la terre à (?:la |le )?|'
    'distancia a (?:la |l)?)(moon|sun|mond(?:es)?|sonne|lune|soleil|luna|sol)(?![$_l])');
final _ofPlanet = _re('(?<![$_l])(?:the\\s+)?(mass|radius|gravity|density|'
    'masse|gravitation|schwerkraft|dichte|gravité|densité|masa|radio|gravedad|densidad)'
    "\\s+(?:of|on|der|des|von|vom|auf\\s+der|auf|de|du|en)\\s+(?:the\\s+|der\\s+|la\\s+|l')?"
    '(${_planet.keys.join('|')})(?![$_l])');
/// The two that are no planets
final _ofMoon = _re('(?<![$_l])(?:the\\s+)?(mass|radius|gravity|masse|schwerkraft|gravité|masa|radio|gravedad)'
    "\\s+(?:of|on|der|des|von|vom|auf\\s+dem|de|du|en|del)\\s+(?:the\\s+|la\\s+|l')?"
    '(moon|sun|mond(?:es)?|sonne|lune|soleil|luna|sol)(?![$_l])');

/// `mass of the electron`, `mass of a proton`
final _ofParticle = _re('(?<![$_l])(?:the\\s+)?(?:rest\\s+)?(?:mass|masse|masa)\\s+(?:of|von|vom|de|del|du|des|der|eines)\\s+'
    "(?:the\\s+|an?\\s+|der\\s+|la\\s+|une?\\s+|l'\\s*|l\\s+)?(ele[ck]?trone?s?|électron|electrón|protone?s?|protón|"
    'neutrone?s?|neutrón)(?![$_l])');
final _ofElement = _re('(?<![$_l])(density|atomic\\s+(?:mass|weight|number)|dichte|'
    'atommasse|ordnungszahl|densité|densidad)\\s+(?:of|von|de)\\s+'
    '(${[for (final e in elements) e.$2].join('|')})(?![$_l])');

/// `speed of light` → `speed_of_light`, the longest names first.
final List<(RegExp, String)> _constantNames = () {
  final names = <String, String>{};
  for (final c in physicalConstants) {
    final symbols = c.$1.split('|');
    for (final name in [c.$2, ...symbols.map((s) => s.replaceAll('_', ' '))]) {
      if (RegExp('^[$_l]{3,}[ -][$_l -]+\$').hasMatch(name)) {
        names[name.toLowerCase()] = symbols.first;
      }
    }
  }
  names.addAll(const {
    'lichtgeschwindigkeit': 'speed_of_light',
    'vitesse de la lumière': 'speed_of_light',
    'velocidad de la luz': 'speed_of_light',
    'gravitational constant': 'G_newton',
    'gravitationskonstante': 'G_newton',
    'boltzmann constant': 'boltzmann',
    'avogadro constant': 'avogadro',
    "avogadro's number": 'avogadro',
    'golden ratio': '(1 + sqrt(5))/2',
    'goldener schnitt': '(1 + sqrt(5))/2',
  });
  final sorted = names.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  return [
    for (final n in sorted)
      (
        _re('(?<![$_l\\d_])(?:the\\s+)?${RegExp.escape(n).replaceAll(' ', r'\s+')}'
            '(?![$_l\\d_])'),
        names[n]!
      )
  ];
}();

String _constants(String s) {
  if (!_re('[$_l]{4}').hasMatch(s)) return s;
  s = s
      // In dry air at 20 °C
      .replaceAll(_re("(?<![$_l])(?:the )?(?:speed of sound|schallgeschwindigkeit|vitesse du son|velocidad del sonido)(?![$_l])"), '343.2 m/s')
      .replaceAllMapped(_farAway, (m) =>
          _re('^(?:moon|mond|lun)').hasMatch(m[1]!) ? '(384400 km)' : '(149597870.7 km)');
  s = s.replaceAllMapped(_ofMoon, (m) {
    final moon = _re('^(?:moon|mond|lun)').hasMatch(m[2]!);
    final what = m[1]!.toLowerCase();
    return what.startsWith('mas')
        ? (moon ? '(7.342e22 kg)' : '(1.98847e30 kg)')
        : what.startsWith('rad')
            ? (moon ? '(1737.4 km)' : '(695700 km)')
            : (moon ? '(1.62 m/s^2)' : '(274 m/s^2)');
  });
  var out = s.replaceAllMapped(_ofPlanet, (m) {
    final what = m[1]!.toLowerCase();
    final property = what.startsWith('mas')
        ? 'mass'
        : what.startsWith('rad')
            ? 'radius'
            : what.startsWith('d')
                ? 'density'
                : 'gravity';
    return 'planet(${_planet[m[2]!.toLowerCase()]}, $property)';
  }).replaceAllMapped(_ofParticle, (m) {
    final what = m[1]!.toLowerCase();
    return what.startsWith('p') ? 'm_p' : what.startsWith('n') ? 'm_n' : 'm_e';
  }).replaceAllMapped(_ofElement, (m) {
    final what = m[1]!.toLowerCase();
    return 'atom(${m[2]!.toLowerCase()}, ${what.startsWith('d') ? 'density' : what.contains('number') || what.startsWith('ord') ? 'number' : 'weight'})';
  });
  if (_re('^(?:standard\\s+)?(?:gravity|earth\\s+gravity|erdbeschleunigung|fallbeschleunigung)\$').hasMatch(s)) {
    return '1 g0 to m/s^2';
  }
  if (out == s && !s.contains(' ') && !_re('^(?:licht|gravitationsk)').hasMatch(s)) {
    return s;
  }
  for (final (name, symbol) in _constantNames) {
    out = out.replaceAll(name, symbol);
  }
  return out;
}
