// lib/utils/world_time.dart
//
// Clock times in other cities: `time in tokyo`, `3pm london in berlin`,
// `time difference between new york and paris`.
//
// The offsets and the rules for summer time are those of 2026. A place whose
// rules are unsettled or irregular is left out rather than guessed.

enum _Summer { none, europe, america, australia, newZealand }

typedef _Zone = ({int minutes, _Summer summer});

const List<(double, _Summer, String)> _places = [
  (0, _Summer.none, 'utc|gmt|reykjavik|iceland|island|accra|dakar'),
  (0, _Summer.europe, 'london|londres|edinburgh|dublin|lisbon|lissabon|'
      'lisbonne|lisboa|uk|england|ireland|irland|portugal'),
  (1, _Summer.europe, 'berlin|paris|madrid|rome|rom|roma|vienna|wien|vienne|'
      'viena|zurich|zürich|bern|geneva|genf|genève|ginebra|amsterdam|brussels|'
      'brüssel|bruxelles|bruselas|copenhagen|kopenhagen|copenhague|stockholm|'
      'oslo|prague|prag|praga|budapest|warsaw|warschau|varsovie|varsovia|'
      'munich|münchen|hamburg|frankfurt|cologne|köln|milan|mailand|milano|'
      'barcelona|barcelone|lyon|marseille|zagreb|belgrade|belgrad|bratislava|'
      'ljubljana|luxembourg|luxemburg|malta|germany|deutschland|allemagne|'
      'alemania|france|frankreich|francia|spain|spanien|españa|italy|italien|'
      'italia|austria|österreich|switzerland|schweiz|suisse|netherlands|'
      'belgium|belgien|sweden|schweden|norway|norwegen|denmark|dänemark|poland|'
      'polen'),
  (2, _Summer.europe, 'athens|athen|athènes|atenas|helsinki|bucharest|'
      'bukarest|sofia|riga|vilnius|tallinn|greece|griechenland|finland|finnland'),
  (2, _Summer.none, 'johannesburg|cape town|kapstadt|pretoria|south africa'),
  (1, _Summer.none, 'cet|mez|bst|lagos|tunis|algiers'),
  (3, _Summer.none, 'istanbul|moscow|moskau|moscou|moscú|nairobi|riyadh|doha|'
      'kuwait|baghdad|turkey|türkei|msk|eest'),
  (3.5, _Summer.none, 'tehran|teheran'),
  (4, _Summer.none, 'dubai|dubaï|abu dhabi|baku'),
  (5, _Summer.none, 'karachi|lahore|islamabad|tashkent|pakistan'),
  (5.5, _Summer.none, 'delhi|new delhi|neu-delhi|mumbai|bangalore|bengaluru|'
      'kolkata|chennai|hyderabad|india|indien|colombo'),
  (5.75, _Summer.none, 'kathmandu|nepal'),
  (6, _Summer.none, 'dhaka|bangladesh'),
  (7, _Summer.none, 'bangkok|jakarta|hanoi|saigon|ho chi minh city|thailand|'
      'vietnam'),
  (8, _Summer.none, 'singapore|singapur|singapour|hong kong|hongkong|beijing|'
      'peking|pékin|pekín|shanghai|shenzhen|taipei|taiwan|manila|perth|'
      'kuala lumpur|china|chine|sgt|hkt'),
  (9, _Summer.none, 'tokyo|tokio|osaka|kyoto|seoul|japan|japon|japón|'
      'south korea|korea|jst|kst'),
  (9.5, _Summer.none, 'darwin'),
  (9.5, _Summer.australia, 'adelaide'),
  (10, _Summer.none, 'brisbane|aest'),
  (10, _Summer.australia, 'sydney|melbourne|canberra|hobart'),
  (11, _Summer.none, 'aedt'),
  (12, _Summer.newZealand, 'auckland|wellington|christchurch|new zealand|'
      'neuseeland'),
  (-3, _Summer.none, 'sao paulo|são paulo|rio de janeiro|brasilia|'
      'buenos aires|argentina|montevideo'),
  (-4, _Summer.none, 'edt|caracas|la paz|puerto rico|san juan'),
  (-4, _Summer.america, 'halifax'),
  (-5, _Summer.none, 'est|cdt|bogota|bogotá|lima|panama'),
  (-5, _Summer.america, 'et|new york|new york city|nyc|nueva york|boston|'
      'washington|washington dc|miami|atlanta|philadelphia|detroit|toronto|'
      'montreal|ottawa|eastern'),
  (-6, _Summer.none, 'cst|mdt|mexico city|ciudad de méxico|mexiko-stadt|'
      'mexico|costa rica|guatemala'),
  (-6, _Summer.america, 'ct|chicago|houston|dallas|austin|minneapolis|'
      'winnipeg|new orleans|central'),
  (-7, _Summer.none, 'mst|pdt|phoenix|arizona'),
  (-7, _Summer.america, 'mt|denver|salt lake city'),
  (-8, _Summer.none, 'pst'),
  (-8, _Summer.america, 'pt|los angeles|la|san francisco|seattle|san diego|'
      'las vegas|portland|california|kalifornien|pacific'),
  (-9, _Summer.america, 'anchorage|alaska'),
  (-10, _Summer.none, 'honolulu|hawaii'),
];
const _alsoTwo = 'cest|mesz|eet|sast'; // UTC+2 the whole year, as they say

final Map<String, _Zone> _zones = {
  for (final (hours, summer, names) in _places)
    for (final name in names.split('|'))
      name: (minutes: (hours * 60).round(), summer: summer),
  for (final name in _alsoTwo.split('|'))
    name: (minutes: 120, summer: _Summer.none),
  'ist': (minutes: 330, summer: _Summer.none),
};

_Zone? _zone(String place) {
  final name = place
      .trim()
      .toLowerCase()
      .replaceFirst(RegExp(r"^(?:the|der|die|den|l'|la(?=\s\w{3}))\s*"), '')
      .replaceFirst(RegExp(r'\s+(?:time|zeit)$'), '');
  final shift =
      RegExp(r'^(?:utc|gmt)\s*([+−-])\s*(\d{1,2})(?::?(\d{2}))?$').firstMatch(name);
  if (shift != null) {
    final minutes = int.parse(shift[2]!) * 60 + int.parse(shift[3] ?? '0');
    if (minutes > 14 * 60) return null;
    return (minutes: shift[1] == '+' ? minutes : -minutes, summer: _Summer.none);
  }
  return _zones[place.trim().toLowerCase()] ?? _zones[name];
}

/// The [nth] Sunday of [month], or the last one for 0.
DateTime _sunday(int year, int month, int nth) {
  if (nth == 0) {
    final last = DateTime.utc(year, month + 1, 0);
    return last.subtract(Duration(days: last.weekday % 7));
  }
  final first = DateTime.utc(year, month, 1);
  return first.add(Duration(days: (7 - first.weekday % 7) % 7 + 7 * (nth - 1)));
}

/// Minutes from UTC in [zone] at the moment [utc].
int _offset(_Zone zone, DateTime utc) {
  // Clocks change at a time of day of the place, in its standard time; in
  // Europe at 1:00 UTC everywhere.
  final standard = utc.add(Duration(minutes: zone.minutes));
  final y = standard.year;
  bool between(DateTime at, DateTime from, DateTime to) =>
      !at.isBefore(from) && at.isBefore(to);
  const hour = Duration(hours: 1);
  final summer = switch (zone.summer) {
    _Summer.none => false,
    _Summer.europe => between(utc, _sunday(utc.year, 3, 0).add(hour),
        _sunday(utc.year, 10, 0).add(hour)),
    _Summer.america => between(standard, _sunday(y, 3, 2).add(hour * 2),
        _sunday(y, 11, 1).add(hour)),
    _Summer.australia => !between(standard, _sunday(y, 4, 1).add(hour * 2),
        _sunday(y, 10, 1).add(hour * 2)),
    _Summer.newZealand => !between(standard, _sunday(y, 4, 1).add(hour * 2),
        _sunday(y, 9, 0).add(hour * 2)),
  };
  return zone.minutes + (summer ? 60 : 0);
}

RegExp _re(String source) => RegExp(source, caseSensitive: false, unicode: true);

const _place = r"([\p{L}][\p{L} .'’+−:\d-]*?)";
const _to = r'\s+(?:in|to|as|nach|en|à|a|=)\s+|\s*(?:->|→)\s*';
final _asked = _re(r'^(?:(?:what(?:’s|' "'s" r'|\s+is)?\s+)?(?:the\s+)?(?:current\s+)?(?:local\s+)?'
    r'(?:time|uhrzeit|heure|hora)(?:\s+is\s+it|\s+is)?(?:\s+now)?|'
    r'now|jetzt|wie\s+(?:spät|viel\s+uhr)\s+ist\s+es|wieviel\s+uhr\s+ist\s+es|'
    r'quelle\s+heure(?:\s+est[- ]il)?|qué\s+hora(?:\s+es)?)'
    r'\s+(?:in|à|a|en|at)\s+'
    '$_place\$');
final _placeFirst = _re('^$_place\\s+time(?:\\s+now)?\$');
final _moment = _re(r'^(\d{1,2})(?:[:.h](\d{2}))?\s*(a\.?m\.?|p\.?m\.?|uhr|h)?'
    '(?:\\s+(?:in\\s+|at\\s+|à\\s+|en\\s+)?$_place)?(?:$_to)$_place\$');
final _difference = _re(r'^(?:time\s+difference|zeitunterschied|zeitverschiebung|'
    r'décalage(?:\s+horaire)?|diferencia\s+horaria)\s+'
    r'(?:between\s+|from\s+|zwischen\s+|von\s+|entre\s+|de\s+)?'
    '$_place'
    r'\s+(?:and|to|und|nach|et|y|a)\s+'
    '$_place\$');
final _worthALook = _re(r'time|zeit|uhr|spät|heure|hora|now|jetzt|\d\s*[ap]\.?m|\d[:.h]\d\d');

String _clock(DateTime at, DateTime from) {
  final time = '${at.hour}:${'${at.minute}'.padLeft(2, '0')}';
  if (at.day == from.day) return time;
  String two(int n) => '$n'.padLeft(2, '0');
  return '"$time (${at.year}-${two(at.month)}-${two(at.day)})"';
}

/// [question] about clocks elsewhere as a formula, or null if it is none.
String? readWorldTime(String question, DateTime now) {
  if (!_worthALook.hasMatch(question)) return null;
  final utc = DateTime.fromMicrosecondsSinceEpoch(now.microsecondsSinceEpoch,
      isUtc: true);
  DateTime wall(_Zone zone, DateTime moment) =>
      moment.add(Duration(minutes: _offset(zone, moment)));

  final apart = _difference.firstMatch(question);
  if (apart != null) {
    final a = _zone(apart[1]!), b = _zone(apart[2]!);
    if (a == null || b == null) return null;
    final minutes = (_offset(b, utc) - _offset(a, utc)).abs();
    return minutes % 60 == 0
        ? '${minutes ~/ 60} h'
        : '${minutes ~/ 60} h ${minutes % 60} min';
  }

  final asked = _asked.firstMatch(question) ?? _placeFirst.firstMatch(question);
  if (asked != null) {
    final zone = _zone(asked[1]!);
    if (zone == null) return null;
    return _clock(wall(zone, utc), now);
  }

  final m = _moment.firstMatch(question);
  if (m == null || m[2] == null && m[3] == null) return null;
  final target = _zone(m[5]!);
  final source = m[4] == null ? null : _zone(m[4]!);
  if (target == null || m[4] != null && source == null) return null;
  var hour = int.parse(m[1]!);
  final minute = int.parse(m[2] ?? '0');
  final half = m[3]?.toLowerCase().replaceAll('.', '');
  if (half == 'am' || half == 'pm') {
    if (hour < 1 || hour > 12) return null;
    hour = hour % 12 + (half == 'pm' ? 12 : 0);
  }
  if (hour > 23 || minute > 59) return null;
  // Today, as the calendar shows it at the place that is asked about.
  final day = source == null ? now : wall(source, utc);
  final there = DateTime.utc(day.year, day.month, day.day, hour, minute);
  final DateTime moment;
  if (source == null) {
    moment = there.subtract(now.timeZoneOffset);
  } else {
    final guess = there.subtract(Duration(minutes: source.minutes));
    moment = there.subtract(Duration(minutes: _offset(source, guess)));
  }
  return _clock(wall(target, moment), there);
}
