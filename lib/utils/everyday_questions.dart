// lib/utils/everyday_questions.dart
//
// Questions about dates, percentages, loans, numbers and the world as people
// ask them, in the four languages of the app: `days until 24 december`,
// `80 is what percent of 200`, `prime factors of 360`. Each becomes a formula
// of the calculator language, so the history shows how it was understood.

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
  if (source.length > 200 || !_word.hasMatch(source)) return null;
  if (known.isNotEmpty &&
      _word.allMatches(source).any((m) => known.contains(m[0]))) {
    return null;
  }
  final now = today ?? DateTime.now();
  final s = source
      .trim()
      .replaceFirst(RegExp(r'\s*[?？]+$'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll('’', "'");
  final read = _clock(s) ??
      _dates(s, now) ??
      _percentages(s) ??
      _money(s) ??
      _digits(s) ??
      _numbers(s) ??
      _random(s) ??
      _units(s) ??
      _call(s);
  if (read != null) return read;
  final named = _constants(s);
  return named == s ? null : named;
}

final _word = RegExp("[$_l]{2,}|\\d['′]\\s*\\d");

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
              '(?:are\\s+)?(?:between|from|zwischen|von|entre|de)\\s+)?'
              '($_at)\\s*(to|until|till|and|bis|und|et|à|y|a|-|–)\\s*($_at)\$')
      .firstMatch(s);
  if (between != null) {
    final a = _time(between[1]!), b = _time(between[10]!);
    final minus = between[9] == '-' || between[9] == '–';
    // `17:00 - 9:00` is a sum as it stands.
    if (a != null && b != null && (a.spoken || b.spoken || !minus)) {
      int minutes(String t) {
        final p = t.split(':');
        return int.parse(p[0]) * 60 + int.parse(p[1]);
      }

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
    (r"valentine'?s(?:\s+day)?|valentinstag", 2, 14),
  ]) {
    s = s.replaceAllMapped(_re('(?<![$_l])(?:$words)(?![$_l])(?:\\s+(\\d{4}))?'),
        (m) => date(m, m[1], month, day));
  }
  for (final (words, name) in const [
    ("heute|aujourd'hui|hoy", 'today'),
    ('morgen|demain|mañana', 'tomorrow'),
    ('gestern|hier|ayer', 'yesterday'),
  ]) {
    s = s.replaceAll(_re('(?<![$_l])(?:$words)(?![$_l])'), name);
  }
  return s;
}

String? _dates(String s, DateTime now) {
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
              '\\s*$the\\s*$_day\$')
      .firstMatch(w);
  if (until != null) {
    final unit = _unit(until[1]!);
    return _re('^(?:since|seit|depuis|desde)').hasMatch(until[2]!)
        ? '(today - ${until[3]}) to $unit'
        : '(${until[3]} - today) to $unit';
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
  final ago = _re('^$_spanOfDays\\s+ago\$').firstMatch(w) ??
      _re("^(?:vor|il\\s+y\\s+a|hace)\\s+$_spanOfDays\$").firstMatch(w);
  if (ago != null) return 'today - ${_count(ago[1]!)} ${_unit(ago[2]!)}';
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
    if (_re('^$_day\$').hasMatch(w)) return w;
  }
  return null;
}

// === Percentages ===========================================================

const _amount = r'([$€£¥]?\s?-?\d+(?:[.,]\d+)*(?:\s?[$€£¥])?)';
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
      _re('^(?:from\\s+)?$_amount\\s+to\\s+$_amount\\s+$_pct\\s+(?:change|increase|decrease)\$')
          .firstMatch(s);
  if (change != null) {
    return '(${change[2]} - ${change[1]})/${change[1]} to %';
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
  final tip = _re('^(\\d+(?:[.,]\\d+)?)\\s*$_pct\\s+(?:tip|trinkgeld|vat|tax|'
              'pourboire|propina)\\s+(?:on|of|auf|sur|sobre)\\s+$_amount\$')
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
  final savings = _re('^(?:invest\\s+)?$_amount\\s+(?:at|zu|mit|bei|à|al)\\s+$rate'
              '(?:\\s+(?:interest|zinsen|zins|p\\.?\\s?a\\.?|per\\s+year))?\\s+'
              '(?:for|over|über|für|sur|pendant|por|durante)\\s+$years\$')
      .firstMatch(s);
  return savings == null
      ? null
      : '${savings[1]} * (1 + ${savings[2]}/100)^(${term(savings, 3, 4)}) to 2 decimals';
}

// === Digits ================================================================

String? _digits(String s) {
  const n = '(\\d{1,4})\\s*(?:-\\s*)?';
  final to = _re("^(?:round\\s+|runde\\s+|arrondir\\s+|redondear\\s+)?(\\S.*?),?\\s+"
              "(?:rounded\\s+|gerundet\\s+|arrondi\\s+)?(?:to|auf|à|with|mit|avec|con|a)\\s+$n"
              "(decimals?(?:\\s+(?:places?|digits?))?|dp|(?:nachkomma)?stellen|"
              "décimales?|decimales|digits?|significant\\s+(?:figures|digits)|"
              "sig\\s*figs?|sf|ziffern|chiffres|dígitos|cifras)\$")
      .firstMatch(s);
  if (to == null) return null;
  final fixed = _re('^(?:dec|déc|dp|nach|stel)').hasMatch(to[3]!);
  return '${to[1]} to ${to[2]} ${fixed ? 'decimals' : 'digits'}';
}

// === Numbers ===============================================================

final _known = <(RegExp, String)>[
  for (final (words, form) in const [
    ("prime\\s+factors?\\s+of|prime\\s+factori[sz]ation\\s+of|primfaktoren\\s+von|"
        "primfaktorzerlegung\\s+von|facteurs\\s+premiers\\s+de|factores\\s+primos\\s+de",
        '# to factors'),
    ('(?:divisors|factors)\\s+of|teiler\\s+von|diviseurs\\s+de|divisores\\s+de',
        'divisors(#)'),
    ('factorial\\s+of|fakultät\\s+von|factorielle\\s+de|factorial\\s+de', '#!'),
    ('next\\s+prime\\s+(?:after|of)|nächste\\s+primzahl\\s+nach', 'nextprime(#)'),
  ])
    (_re('^(?:the\\s+)?(?:$words)\\s+(\\d+)\$'), form),
  (_re('^is\\s+(\\d+)\\s+(?:a\\s+)?prime(?:\\s+number)?\$'), 'isprime(#)'),
  (_re('^ist\\s+(\\d+)\\s+(?:eine\\s+)?primzahl\$'), 'isprime(#)'),
  (_re('^(\\d+)\\s+est(?:-il|\\s+un\\s+nombre)?\\s+premier\$'), 'isprime(#)'),
  (_re('^es\\s+(\\d+)\\s+(?:un\\s+número\\s+)?primo\$'), 'isprime(#)'),
  (_re('^(?:sum|summe|somme|suma)\\s+(?:of\\s+)?(?:from\\s+|von\\s+|de\\s+)?1\\s+'
      '(?:to|bis|à|a)\\s+(\\d+)\$'), 'sum(k, k, 1, #)'),
  (_re('^([01]+)\\s*(?:b|bin|binary|binär|binaire|binario)(?:\\s+(?:to|in|as|en)\\s+'
      '(?:decimal|dezimal|décimal))?\$'), '0b# to decimal'),
  (_re('^(?:hex\\s*)?((?=[\\da-f]*\\d)[\\da-f]+)\\s*(?:hex|hexadecimal|h)\\s+'
      '(?:to|in|as|en)\\s+(?:decimal|dezimal|décimal)\$'), '0x# to decimal'),
];

String? _numbers(String s) {
  for (final (pattern, form) in _known) {
    final m = pattern.firstMatch(s);
    if (m != null) return form.replaceAll('#', m[1]!);
  }
  final pair = _re('^(?:the\\s+)?(?:(gcd|gcf|hcf|greatest\\s+common\\s+(?:divisor|factor)|'
              'highest\\s+common\\s+factor|ggt|größter\\s+gemeinsamer\\s+teiler|pgcd|mcd)|'
              'lcm|least\\s+common\\s+multiple|kgv|kleinstes\\s+gemeinsames\\s+vielfaches|'
              'ppcm|mcm)\\s+(?:of|von|de)\\s+(\\d+)\\s*(?:,|and|und|et|y)\\s*(\\d+)\$')
      .firstMatch(s);
  if (pair != null) {
    return '${pair[1] != null ? 'gcd' : 'lcm'}(${pair[2]}, ${pair[3]})';
  }
  return null;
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
  final dice = _re('^(?:roll\\s+|throw\\s+)?(?:(an?|\\d{1,2})\\s*)?(?:dice|die|d6)\$')
          .firstMatch(s) ??
      _re('^(?:(\\d{1,2})\\s*)?(?:würfeln?|dés?|dados?)\$').firstMatch(s);
  if (dice != null) {
    final n = int.tryParse(dice[1] ?? '') ?? 1;
    return n == 1 ? 'randint(1, 6)' : 'randbetween(1, 6, $n)';
  }
  if (_re('^(?:flip\\s+|toss\\s+)?(?:a\\s+)?coin(?:\\s+(?:flip|toss))?\$').hasMatch(s)) {
    return 'if(rand() < 0.5, "heads", "tails")';
  }
  return null;
}

// === Units and the world ===================================================

String? _units(String s) {
  // `5'11"`
  final feet = RegExp(r'''^(\d+)\s*['′]\s*(\d+(?:\.\d+)?)\s*(?:["″]|'')?(\s.*)?$''')
      .firstMatch(s);
  if (feet != null) return '${feet[1]} ft ${feet[2]} in${feet[3] ?? ''}';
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
  // `20 kg to lbs and oz`
  final parts = _re('^(\\d.*\\s(?:to|in)\\s+)([$_l]+)\\s+(?:and|und|et|y)\\s+([$_l]+)\$')
      .firstMatch(s);
  if (parts != null) return '${parts[1]}${parts[2]} + ${parts[3]}';
  return null;
}

/// `gcd 12 18`, `mean of 1, 2 and 3`, `bmi 70 kg 1.75 m`: the name of a
/// function and its values, without brackets.
String? _call(String s) {
  final m = _re(r'^([a-z]\w{2,})\s+(?:of\s+|von\s+|de\s+)?((?:[-−]?\d|\.\d).*)$')
      .firstMatch(s);
  final name = m?[1]!.toLowerCase();
  if (name == null ||
      CalcUnits.byName(m![1]!) != null ||
      !(calcFunctions.containsKey(name) || kKnownFunctions.containsKey(name))) {
    return null;
  }
  final item = RegExp('\\s*([-−]?(?:\\d+(?:\\.\\d+)?|\\.\\d+))\\s*([$_l°%]*)'
      '\\s*(?:[,;]|\\b(?:and|und|et|y)\\b)?');
  final values = <String>[];
  var end = 0;
  final text = m[2]!;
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
  return values.length < 2
      ? null
      : '${name == 'average' ? 'mean' : name}(${values.join(', ')})';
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
final _ofPlanet = _re('(?<![$_l])(?:the\\s+)?(mass|radius|gravity|density|'
    'masse|gravitation|schwerkraft|dichte|gravité|densité|masa|radio|gravedad|densidad)'
    "\\s+(?:of|on|der|des|von|vom|auf\\s+der|auf|de|du|en)\\s+(?:the\\s+|der\\s+|la\\s+|l')?"
    '(${_planet.keys.join('|')})(?![$_l])');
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
  }).replaceAllMapped(_ofElement, (m) {
    final what = m[1]!.toLowerCase();
    return 'atom(${m[2]!.toLowerCase()}, ${what.startsWith('d') ? 'density' : what.contains('number') || what.startsWith('ord') ? 'number' : 'weight'})';
  });
  if (out == s && !s.contains(' ') && !_re('^(?:licht|gravitationsk)').hasMatch(s)) {
    return s;
  }
  for (final (name, symbol) in _constantNames) {
    out = out.replaceAll(name, symbol);
  }
  return out;
}
