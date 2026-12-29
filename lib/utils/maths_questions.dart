// lib/utils/maths_questions.dart
//
// Maths as it is said or written by hand where the words are not the name of
// a function: `mean of 1 2 3`, `C(5, 2)`, `sum of first 10 primes`,
// `conjugate of 2+3i`, `circumference radius 5`, `2000 W 3 h`.

import '../engine/calc/calc_convert.dart' show hasMeaning;

final _patterns = <String, RegExp>{};
RegExp _re(String pattern) =>
    _patterns[pattern] ??= RegExp(pattern, caseSensitive: false);

const _n = r'(\d+(?:[.,]\d+)?)';
const _of = '(?:of|von|vom|de|du|del|der|des)';

/// `C(5, 2)` and `P(5, 2)`, where no letter stands before them
final _chosen = RegExp(r'(?<![\w.)])([CP])\((\s*\d+\s*),(\s*\d+\s*)\)');
final _named = _re(r'^\s*(?:the\s+)?(?:matrix|matrice|matriz)\s+(?=\[\[.*\]\]\s*$)');
final _spaced = _re('^\\s*(?:the\\s+)?(mean|average|avg|median|mode|sum|total|product|max|maximum|min|minimum|range|variance|'
    'stdev|standard\\s+deviation|mittelwert|durchschnitt|summe|moyenne|médiane|somme|media|promedio|mediana|suma)\\s+$_of\\s+'
    r'(-?\d+(?:\.\d+)?(?:\s+-?\d+(?:\.\d+)?)+)\s*$');
final _part = _re('^\\s*(?:the\\s+)?(?:(conjugate|konjugierte|conjugué|conjugado)|(real\\s+part|realteil|partie\\s+réelle|parte\\s+real)|'
    '(imaginary\\s+part|imaginärteil|partie\\s+imaginaire|parte\\s+imaginaria)|(modulus|betrag|module|módulo)|(argument|argumento))\\s+$_of\\s+(?=.*(?:\\d|i))([-+*\\d.()\\s]*(?:i[-+*\\d.()\\s]*)*)\$');
final _primeSum = _re('^\\s*(?:the\\s+)?(sum|product|summe|produkt|somme|produit|suma|producto)\\s+$_of\\s+(?:the\\s+|les\\s+|los\\s+)?'
    r'(?:first\s+(\d{1,3})\s+primes?(?:\s+numbers)?|ersten\s+(\d{1,3})\s+primzahlen|(\d{1,3})\s+(?:premiers\s+nombres\s+premiers|primeros\s+números\s+primos))\s*$');
final _primesTo = _re(r"^\s*(?:(how\s+many|number\s+of|wie\s?viele|anzahl(?:\s+der)?|combien\s+de|cuántos)\s+)?(?:all\s+(?:the\s+)?|the\s+)?"
    r"(?:primes|prime\s+numbers|primzahlen|nombres\s+premiers|números\s+primos)\s+(?:are\s+there\s+)?"
    r"(?:up\s+to|below|under|less\s+than|smaller\s+than|until|till|bis|unter|jusqu'à|inférieurs\s+à|hasta|menores\s+que)\s+(\d{1,6})\s*\??$");
final _below = _re(r'\s(?:below|under|less\s+than|smaller\s+than|unter|inférieurs|menores)\s');
final _divisors = _re('^\\s*(?:the\\s+)?(?:number\\s+of|how\\s+many|count|anzahl(?:\\s+der)?|wie\\s?viele|nombre\\s+de|combien\\s+de|número\\s+de|cuántos)\\s+'
    r'(?:divisors|factors|teiler|diviseurs|divisores)\s+(?:does\s+|of\s+|von\s+|hat\s+|de\s+|a\s+|tiene\s+)?(\d{1,15})(?:\s+(?:have|has))?\s*\??$');
final _round = _re('^\\s*(?:the\\s+)?(?:circumference|kreisumfang|circonférence|circunferencia)\\s+(?:$_of\\s+)?(?:(radius|rayon|radio|r)|(?:diameter|durchmesser|diamètre|diámetro|d))\\s*=?\\s*$_n\\s*([a-z]{1,2})?\\s*\$');
final _energy = _re('^\\s*(?:(electricity|energy|power|strom|energie|stromverbrauch|électricité|énergie|electricidad|energía)\\s+(?:$_of\\s+)?)?$_n\\s*(k?W|Watts?)\\s+(?:for\\s+|für\\s+|pendant\\s+|durante\\s+)?$_n\\s*(?:h|hours?|stunden?|heures?|horas?)\\s*\$');
final _fuel = _re('^\\s*(?:fuel|gas|petrol|diesel|sprit|benzin|carburant|essence|combustible|gasolina)(?:\\s+costs?|kosten)?\\s+(?:for\\s+|für\\s+|pour\\s+|para\\s+)?$_n\\s*km\\s+(?:at|with|bei|mit|à|avec|a|con)\\s+$_n\\s*l\\s*/\\s*100\\s*km(?:\\s*,?\\s+(?:at|and|bei|und|mit|zu|à|et|a|y)\\s+(.*?)\\s*(?:/|per\\s+|pro\\s+|par\\s+|por\\s+)\\s*(?:l|liter|litre|litro))?\\s*\$');
final _way = _re('^\\s*(?:(?:the\\s+)?(?:distance|strecke|entfernung|distancia)\\s+(?:$_of\\s+|at\\s+|bei\\s+|mit\\s+|à\\s+|a\\s+)?)$_n\\s*(km/h|kmh|mph|m/s)\\s+(?:for\\s+|für\\s+|in\\s+|pendant\\s+|durante\\s+)?(\\d.*?)\\s*\$');

const _day = r'(0?[1-9]|[12]\d|3[01])\.\s?(0?[1-9]|1[0-2])\.\s?(\d{4})';
final _dayMinusDay = RegExp('^\\s*$_day\\s*[-–−]\\s*$_day\\s*\$');
final _blank = RegExp(r'(?<![\w?_□])(?:\?|_+|□)(?![\w?_□])');
final _bits = _re(r'(?<=\d\s?|\b(?:in|to|as)\s)([kmg])bits?(?=\b)');
final _bytes = _re(r'(?<=\d\s?|\b(?:in|to|as)\s)([kmgt])b(?![\w.])');
final _pressure = _re(r'\b(?:[kmh]?pa|m?bar|atm|mmhg|psi|torr)\b');
final _later = _re(r'^\s*(?:now|jetzt|maintenant|ahora)\s*([+−-])\s*(\d+(?:\.\d+)?)\s*(h|min|s)(?:\s*(\d+)\s*(?:min|m)?)?\s*$');
final _dotted = _re('^\\s*(sum|product|summe|produkt|somme|produit|suma|producto)\\s+(?:$_of\\s+)?(\\d+)\\s*(?:\\.{2,3}|…)\\s*(\\d+)\\s*\$');
final _pace = _re(r'^\s*(?:pace|tempo|allure|ritmo)\s+(\d[\d.]*\s*(?:km|mi|miles?))\s+(\d{1,2}(?::\d\d){1,2})\s*$');
final _inches = RegExp(r'''^\s*(?=.*\d\s*["″].*[+\-*/]|.*[+\-*/].*\d\s*["″]|.*['′].*[+\-*/])[\d\s.+\-*/()'"′″]+(?:\s+(?:to|in|as)\s+\w+)?\s*$''');
final _sorted = _re(r'^\s*(?:sort|sortiere|trier|ordenar)\s*(?:\(|\s)\s*'
    r'(-?\d+(?:\.\d+)?(?:(?:\s*[,;]\s*|\s+)-?\d+(?:\.\d+)?)+)\s*\)?\s*$');
final _over = _re(r'^\s*(-?\d+(?:\.\d+)?)\s+over\s+(\d+(?:\.\d+)?)\s*$');
// `5 über 2` counts choices; a fraction is `5 durch 2`.
final _choice = _re(r'(?<![\w.])(\d+)\s+über\s+(\d+)(?![\w.])');
final _radixTwice = _re(r'^\s*([0-9a-f]+)\s+in\s+(binary|bin|hex|hexadecimal|octal|oct)\s+(?:to|in|as)\s+(.+?)\s*$');
final _seaMile = _re(r'(?<=\d\s?|\b(?:in|to|as)\s)(?:nautical|sea)\s+miles?\b');
final _statement = RegExp(r'^[\s\d.+\-*/^()%]*\d[\s)%]*=\s*[-(]*\d[\s\d.+\-*/^()%]*$');
final _quotient = RegExp(r'^\s*[\d.()\s]+\s:\s[\d.()\s]+$');
final _amount = RegExp(r'^([€$£¥])?\s?\d+(?:\.\d+)?\s?([€$£¥]|EUR|USD|GBP|JPY|CHF)?$');

/// `20 € + 30 €` for `20 € + 30`: who adds a number to money means money.
/// Only for numbers that stand there; a name may be a rate.
String? _allMoney(String source) {
  if (!source.contains(RegExp('[€\$£¥]|EUR|USD|GBP|JPY|CHF'))) return null;
  final sign = RegExp(r'\s*([+−-])\s*');
  final terms = source.trim().split(sign);
  final signs = [for (final m in sign.allMatches(source.trim())) m[1]!];
  if (terms.length < 2) return null;
  String? money;
  var plain = false;
  for (final term in terms) {
    final m = _amount.firstMatch(term);
    if (m == null || m[1] != null && m[2] != null) return null;
    final own = m[1] ?? m[2];
    if (own == null) {
      plain = true;
    } else if ((money ??= own) != own) {
      return null;
    }
  }
  if (money == null || !plain) return null;
  final out = StringBuffer();
  for (final (i, term) in terms.indexed) {
    if (i > 0) out.write(' ${signs[i - 1]} ');
    out.write(_amount.firstMatch(term)![1] != null || term.endsWith(money)
        ? term
        : '$term $money');
  }
  return '$out';
}

/// [source] as input of the calculator, or the same text. [known] are names
/// that have a value or stand for a function of the person.
String readMathsQuestion(String source, {Set<String> known = const {}}) {
  // `24.12.2026 - 1.1.2027`: two days and no numbers
  if (_dayMinusDay.firstMatch(source) case final m?) {
    String day(int at) => '${m[at + 2]}-${m[at + 1]!.padLeft(2, '0')}-${m[at]!.padLeft(2, '0')}';
    return '${day(1)} - ${day(4)}';
  }
  source = source.replaceAll(_seaMile, 'nmi').replaceAllMapped(_bits,
      (m) => '${const {'k': 'k', 'm': 'M', 'g': 'G'}[m[1]!.toLowerCase()]}bit');
  // `500 mb + 1 gb`; beside a pressure `mb` is a millibar.
  source = source.replaceAllMapped(_bytes, (m) {
    final kilo = m[1]!.toLowerCase();
    if (known.contains(m[0])) return m[0]!;
    // `100 Mb/s` with a small b are bits.
    if (RegExp('^[KMGT]b\$').hasMatch(m[0]!)) {
      return '${kilo == 'k' ? 'k' : kilo.toUpperCase()}bit';
    }
    if (_pressure.hasMatch(source)) return kilo == 'm' ? 'mbar' : m[0]!;
    return '${kilo == 'k' ? 'k' : kilo.toUpperCase()}B';
  });
  if (_later.firstMatch(source) case final m?) {
    final sign = m[1] == '+' ? '+' : '-';
    return 'now $sign ${m[2]} ${m[3]!.toLowerCase()}'
        '${m[4] == null ? '' : ' $sign ${m[4]} min'}';
  }
  if (_dotted.firstMatch(source) case final m?) {
    return '${m[1]} from ${m[2]} to ${m[3]}';
  }
  if (_pace.firstMatch(source) case final m?) return '${m[1]} in ${m[2]}';
  // `6'2" + 3"`
  if (_inches.hasMatch(source)) {
    // The answer is in feet and inches as well.
    final both = source.contains(RegExp("['′]")) && !source.contains(RegExp('[a-z*/]'));
    return '$source${both ? ' to ft + in' : ''}'
        .replaceAllMapped(RegExp(r'''(\d+)\s*['′]\s*(\d+(?:\.\d+)?)\s*["″]'''),
            (m) => '(${m[1]} ft + ${m[2]} in)')
        .replaceAllMapped(RegExp(r'''(\d)\s*['′]'''), (m) => '${m[1]} ft')
        .replaceAllMapped(RegExp(r'(\d)\s*["″]'), (m) => '${m[1]} in');
  }
  if (_sorted.firstMatch(source) case final m? when !known.contains('sort')) {
    return 'sort([${m[1]!.trim().split(RegExp(r'\s*[,;]\s*|\s+')).join(', ')}])';
  }
  if (_allMoney(source) case final sum?) return sum;
  // `0.1 + 0.2 = 0.3` asks whether it is so.
  if (_statement.hasMatch(source)) return source.replaceFirst('=', '==');
  source = source.replaceAllMapped(_choice, (m) => 'nCr(${m[1]}, ${m[2]})');
  // `1101 in binary to decimal`
  if (_radixTwice.firstMatch(source) case final m?) {
    final (prefix, digits) = switch (m[2]![0].toLowerCase()) {
      'b' => ('0b', RegExp(r'^[01]+$')),
      'o' => ('0o', RegExp(r'^[0-7]+$')),
      _ => ('0x', RegExp('')),
    };
    if (digits.hasMatch(m[1]!)) {
      final to = m[3]!.toLowerCase();
      return const {'decimal', 'dec'}.contains(to) ? '$prefix${m[1]}' : '$prefix${m[1]} to $to';
    }
  }
  if (_over.firstMatch(source) case final m?) return '${m[1]} / ${m[2]}';
  // `12 : 4`, as it is written at school; `16:30` is a clock.
  if (_quotient.hasMatch(source)) return source.replaceAll(' : ', ' / ');
  // `? + 3 = 10`
  if (source.contains('=') &&
      !source.contains(RegExp(r'[A-Za-z]')) &&
      _blank.allMatches(source).length == 1 &&
      !RegExp(r'=\s*[?_□]+\s*$|^\s*[?_□]+\s*=').hasMatch(source)) {
    final name = const ['x', 'y', 'z', 'n'].firstWhere((n) => !known.contains(n), orElse: () => 'x');
    return source.replaceFirst(_blank, name);
  }
  if (_primeSum.firstMatch(source) case final m?) {
    final word = m[1]!.toLowerCase();
    return '${word.startsWith('p') ? 'product' : 'sum'}([${_firstPrimes(int.parse(m[2] ?? m[3] ?? m[4]!)).join(', ')}])';
  }
  if (_primesTo.firstMatch(source) case final m?) {
    final last = int.parse(m[2]!) - (_below.hasMatch(source) ? 1 : 0);
    return m[1] == null ? 'primes($last)' : 'count(primes($last))';
  }
  if (_divisors.firstMatch(source) case final m?) return 'count(divisors(${m[1]}))';
  if (_spaced.firstMatch(source) case final m?) {
    return '${m[1]} of ${m[2]!.trim().split(RegExp(r'\s+')).join(', ')}';
  }
  if (_part.firstMatch(source) case final m?) {
    final name = m[1] != null ? 'conj' : m[2] != null ? 're' : m[3] != null ? 'im' : m[4] != null ? 'abs' : 'arg';
    return '$name(${m[6]!.trim()})';
  }
  if (_round.firstMatch(source) case final m? when m[3] == null || hasMeaning(m[3]!)) {
    return '${m[1] != null ? '2*' : ''}pi*${m[2]}${m[3] == null ? '' : ' ${m[3]}'}';
  }
  if (_energy.firstMatch(source) case final m?) {
    return '${m[2]} ${m[3]!.toLowerCase().startsWith('k') ? 'kW' : 'W'} * ${m[4]} h${m[1] == null ? '' : ' to kWh'}';
  }
  if (_fuel.firstMatch(source) case final m?) {
    return '${m[1]} km * ${m[2]} L/(100 km)${m[3] == null ? ' to L' : ' * ${m[3]}/L'}';
  }
  if (_way.firstMatch(source) case final m?) {
    final unit = m[2]!.toLowerCase();
    return '${m[1]} ${unit == 'kmh' ? 'km/h' : unit} * (${_time(m[3]!)}) to ${unit == 'mph' ? 'mi' : unit == 'm/s' ? 'm' : 'km'}';
  }
  source = source.replaceFirst(_named, '');
  return source.replaceAllMapped(
      _chosen,
      (m) => known.contains(m[1])
          ? m[0]!
          : 'n${m[1]}r(${m[2]!.trim()}, ${m[3]!.trim()})');
}

/// `1 h + 15 min` for `1h 15min`
String _time(String text) => text.replaceAllMapped(
    _re(r'(\d)\s*(?:h|hours?|stunden?|heures?|horas?)\s*(?:and\s+|und\s+|et\s+|y\s+)?(?=\d)'),
    (m) => '${m[1]} h + ');

List<int> _firstPrimes(int count) {
  final out = <int>[];
  for (var n = 2; out.length < count; n++) {
    if (out.every((p) => p * p > n || n % p != 0)) out.add(n);
  }
  return out;
}

/// Printed signs, `3 × 4` and `12 ÷ 4`, as they come with a pasted text. The
/// cross between two vectors stays.
String readPrintedSigns(String source) {
  if (!source.contains(RegExp('[×÷]'))) return source;
  return source
      .replaceAll('÷', '/')
      .replaceAllMapped(RegExp(r'(\S)(\s*)×(\s*)(?=(\S))'), (m) {
    final vectors = ')]'.contains(m[1]!) && '(['.contains(m[4]!) && source.contains(',') && !source.contains('[[');
    return vectors ? m[0]! : '${m[1]}${m[2]}*${m[3]}';
  });
}

final _definition = RegExp(r'^\s*[A-Za-z]\w*\s*(?:\(\s*[A-Za-z]\w*(?:\s*,\s*[A-Za-z]\w*)*\s*\))?\s*:?=(?!=)\s*[^=<>\s][^=<>]*$');

/// `x = 5; x^2`: the definitions and, last, what is asked. Null for anything
/// else, such as `a = 5; b = 6` or two equations.
List<String>? definitionsThenQuestion(String source) {
  final parts = _steps(source);
  if (parts == null || parts.last.contains(RegExp('[=<>]'))) return null;
  return parts.take(parts.length - 1).every(_definition.hasMatch) ? parts : null;
}

/// `a = 5; b = 6`, where nothing is asked. Null for two equations.
List<String>? definitionsOnly(String source) {
  final parts = _steps(source);
  return parts != null && parts.every(_definition.hasMatch) ? parts : null;
}

/// What stands between the semicolons outside of brackets
List<String>? _steps(String source) {
  if (!source.contains(';') || !source.contains('=') || source.contains('"')) return null;
  final parts = <String>[];
  var depth = 0, start = 0;
  for (var i = 0; i < source.length; i++) {
    final c = source[i];
    if ('([{'.contains(c)) depth++;
    if (')]}'.contains(c)) depth--;
    if (c == ';' && depth == 0) {
      parts.add(source.substring(start, i).trim());
      start = i + 1;
    }
  }
  parts.add(source.substring(start).trim());
  return parts.length < 2 || parts.last.isEmpty ? null : parts;
}

final _function = RegExp(r'^\s*([A-Za-z]\w*)\s*\(([^()]*)\)\s*:?=\s*(.+)$');

/// The [steps] of [definitionsThenQuestion] as one expression: functions are
/// written out where they are used, values follow in `where`.
String asOneExpression(List<String> steps) {
  final parts = [...steps], values = <String>[];
  for (var i = 0; i < parts.length - 1; i++) {
    final m = _function.firstMatch(parts[i]);
    if (m == null) {
      values.add(parts[i]);
      continue;
    }
    final names = [for (final n in m[2]!.split(',')) n.trim()];
    for (var j = i + 1; j < parts.length; j++) {
      parts[j] = _writtenOut(parts[j], m[1]!, names, m[3]!.trim());
    }
  }
  return values.isEmpty ? parts.last : '${parts.last} where ${values.join('; ')}';
}

String _writtenOut(String text, String name, List<String> names, String body) {
  final call = RegExp('(?<![\\w.])$name\\s*\\(');
  var from = 0;
  while (true) {
    final m = call.allMatches(text, from).firstOrNull;
    if (m == null) return text;
    final arguments = <String>[];
    var depth = 1, start = m.end, end = m.end;
    for (; end < text.length && depth > 0; end++) {
      final c = text[end];
      if ('([{'.contains(c)) depth++;
      if (')]}'.contains(c)) depth--;
      if (depth == 0 || depth == 1 && c == ',') {
        arguments.add(text.substring(start, end).trim());
        start = end + 1;
      }
    }
    from = m.end;
    if (depth > 0 || arguments.length != names.length) continue;
    // Arguments may themselves call it: `f(f(2))`.
    final values = {
      for (final (i, n) in names.indexed) n: '(${_writtenOut(arguments[i], name, names, body)})'
    };
    final inside = '(${body.replaceAllMapped(RegExp(r'(?<![A-Za-z_])[A-Za-z]\w*'), (w) => values[w[0]] ?? w[0]!)})';
    text = text.replaceRange(m.start, end, inside);
    from = m.start + inside.length;
  }
}
