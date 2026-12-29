// lib/utils/input_notation.dart
//
// Notation from books, school and other programs, rewritten as the calls this
// app calculates with: `d/dx x^2`, `∫x^2 dx`, `lim(x->0, f)`, `solve x^2 = 4`,
// `x + y = 3, x - y = 1`, `10 choose 3`.

import 'maths_questions.dart';
import 'number_words.dart';
import 'local_questions.dart';
import 'everyday_questions.dart';
import '../engine/calc/calc_convert.dart' show hasMeaning;
import '../engine/ode_question.dart';
import 'given_values.dart';
import 'postfix_notation.dart';
import 'spoken_math.dart';
import 'typed_units.dart';

const _listWords = {
  'mean': 'mean', 'average': 'mean', 'avg': 'mean', 'mittelwert': 'mean', //
  'durchschnitt': 'mean', 'moyenne': 'mean', 'media': 'mean',
  'median': 'median', 'médiane': 'median', 'mediana': 'median',
  'mode': 'mode', 'modus': 'mode', 'moda': 'mode',
  'stdev': 'stdev', 'standard deviation': 'stdev', 'standardabweichung': 'stdev',
  'écart-type': 'stdev', 'desviación estándar': 'stdev',
  'variance': 'var', 'varianz': 'var', 'varianza': 'var',
  'min': 'min', 'minimum': 'min', 'mínimo': 'min', 'smallest': 'min',
  'max': 'max', 'maximum': 'max', 'máximo': 'max', 'largest': 'max',
  'sum': 'sum', 'total': 'sum', 'summe': 'sum', 'somme': 'sum', 'suma': 'sum',
  'count': 'count', 'length': 'count', 'number': 'count', 'anzahl': 'count',
  'product': 'product', 'sort': 'sort', 'range': 'range', //
};
final _ofName = RegExp(
    '^\\s*(?:the\\s+|der\\s+|die\\s+)?(${_listWords.keys.map((w) => w.replaceAll(' ', r'\s+')).join('|')})'
    r'\s+(of\s+|von\s+|de\s+)?(?:the\s+)?([A-Za-z_]\w*)\s*$',
    caseSensitive: false);

final _defines = RegExp(r'^(\s*[A-Za-z_]\w*\s*:?=\s*)([^=]+)$');

/// [source] in the notation of the app; the same text if nothing applies.
///
/// [known] are the names that have a value, [functions] those the person has
/// defined, which are never taken for something else. With [anyFunction]
/// `f'(2)` is a derivative without knowing whether there is an f.
const _amountUnit = r'(?:[$€£¥]|[A-Za-zµ]+(?:\^?[23²³])?(?:/[A-Za-zµ]+)?)';
final _timesQuantity = RegExp('(?<![\\w.])((?:\\d[\\d.,]*) ?$_amountUnit) x (?=[\$€£¥]?\\d)');
final _perNoun = RegExp(
    r'(?<=\d) ?(€|\$|£|¥|[A-Za-z]{1,9}|) ?(?:(?:per|pro|je|par|por) |/ ?)([A-Za-zÀ-ÿ]{3,})(?![\w(^²³])');

String _plain(double value) =>
    value.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');

/// `120 € per night` is 120 € for what is counted, `1.5 kg x 2.99 €/kg` a
/// product.
String _perHead(String source, Set<String> known) => source
    // `sales / budget - 1 in %` has no inch
    .replaceFirst(RegExp(r'(?<=[\w)]) in %\s*$'), ' to %')
    // `1000 € * 3% p.a.`
    .replaceAll(RegExp(r'(?<=\d ?%) (?:p\. ?a\.|p\.a\b)(?!\w)'), '')
    // `interest = 2% per year` is a rate and no frequency.
    .replaceFirst(
        RegExp(r'(?<=^\s*(?:[A-Za-zÀ-ÿ][\wÀ-ÿ ]*=\s*)?\d+(?:\.\d+)?\s*%)(?: (?:per|a|pro|im|par|por) (?:year|month|jahr|monat|an|mois|año|mes)| p\.? ?a\.?| annually)\s*$',
            caseSensitive: false),
        '')
    // `5:30 min/km` as `5.5 min/km`
    .replaceAllMapped(
        RegExp(r'(?<![\d:.]|(?:marathon|\dk) (?:at|bei|mit|à) )(\d{1,2}):([0-5]\d) ?(?:min(?:utes)?)? ?(?:/|per ) ?(km|mi|mile)(?![\w²³^"]| (?:in|to) )'),
        (m) => '${_plain(int.parse(m[1]!) + int.parse(m[2]!) / 60)} min/${m[3]}')
    // `10 km at 5.5 min/km`
    .replaceFirstMapped(
        RegExp(r'^(\s*(?:run )?)(\d+(?:\.\d+)? ?(?:km|mi|miles)) (?:at|bei|mit|à|a|x) (?=[\d.]+ min/(?:km|mi))'),
        (m) => '${m[2]} * ')
    // Litres, `0.1 l/m^2`
    .replaceAllMapped(RegExp(r'(?<=\d ?)l(?=/m(?:\^?2|²)(?!\w))'), (_) => 'L')
    .replaceAllMapped(_timesQuantity, (m) => '${m[1]} * ')
    .replaceAllMapped(_perNoun, (m) {
      // `0.35 €/kwh`
      if (unitWithCapitals(m[2]!) != null) return m[0]!;
      final noun = m[2]!.toLowerCase(), unit = m[1]!;
      final money = unit.isNotEmpty && !RegExp('[A-Za-z]').hasMatch(unit) ||
          const {'EUR', 'USD', 'GBP', 'CHF'}.contains(unit) ||
          RegExp(r'[$€£¥]\s?[\d.,]+$').hasMatch(source.substring(0, m.start));
      if (!money && !(unit.isNotEmpty && hasMeaning(unit)) ||
          known.contains(m[2]) ||
          hasMeaning(m[2]!) ||
          hasMeaning(noun) ||
          hasMeaning(noun.replaceFirst(RegExp(r's$'), '')) ||
          const {'cent', 'annum', 'capita', 'unit', 'jahr', 'monat', 'woche', 'tag', 'stunde', 'heure',
            'jour', 'mois', 'semaine', 'hora', 'año', 'mes', 'semana'}.contains(noun)) {
        return m[0]!;
      }
      return m[0]!.startsWith(' ') && unit.isNotEmpty ? ' $unit' : unit;
    });

const _digitWords = [
  'zero|oh|null|zéro|cero', 'one|eins|un|uno', 'two|zwei|deux|dos', //
  'three|drei|trois|tres', 'four|vier|quatre|cuatro', 'five|fünf|cinq|cinco',
  'six|sechs|seis', 'seven|sieben|sept|siete', 'eight|acht|huit|ocho',
  'nine|neun|neuf|nueve',
];
final _digitWord = '(?:\\d|${_digitWords.join('|')})';
final _spokenPoint = RegExp(
    '(?<![\\w.])(\\d+|${_digitWords.join('|')}|ten|zehn|dix|diez|eleven|elf|twelve|zwölf) '
    '(?:point|dot|komma|virgule|coma) ((?:$_digitWord )*$_digitWord|\\d+)(?!\\w)',
    caseSensitive: false);

String _pointed(Match m) {
  String digits(String word) {
    if (RegExp(r'^\d+$').hasMatch(word)) return word;
    final at = _digitWords.indexWhere((w) => w.split('|').contains(word.toLowerCase()));
    return at >= 0
        ? '$at'
        : const {'ten': '10', 'zehn': '10', 'dix': '10', 'diez': '10', 'eleven': '11', 'elf': '11'}[word.toLowerCase()] ?? '12';
  }

  return '${digits(m[1]!)}.${m[2]!.split(' ').map(digits).join()}';
}

String readNotation(String source,
    {Set<String> known = const {},
    Set<String> functions = const {},
    bool anyFunction = false}) {
  if (source.trim().isEmpty || source.length > 2000) return source;
  if (definitionsThenQuestion(source) case final steps?) {
    source = asOneExpression(steps);
  }
  source = readNumberWords(source, known: known)
      // `drei Komma fünf`, `one point five`
      .replaceAllMapped(_spokenPoint, _pointed);
  source = readMathsQuestion(source, known: {...known, ...functions});
  source = readPrintedSigns(readLocalQuestions(source, known: known));
  if (_differential(source.trim()) case final equation?) return equation;
  if (readPostfix(source, names: known) case final infix?) return infix;
  if (readGivenValues(source) case final asked?) return asked;
  // `solve for r: A = pi r^2`, `löse nach x auf: 2x = 4`
  // `solve for x, y: x + y = 3, x - y = 1`
  source = source.replaceFirst(_solvesSystem, '');
  if (_solvesFor.firstMatch(source) case final m?) {
    source = 'solve ${m[2]!.trim()} for ${m[1]}';
  }
  if (trigInDegrees(source) case final equation?) source = equation;
  if (_greekUnknown(source, known) case final asked?) return asked;
  // `sin(30°) = x`: a calculation
  if (RegExp(r'^\s*([^=<>]*\d[^=<>]*)=\s*([a-z]|\?)?\s*$').firstMatch(source) case final m?
      when !known.contains(m[2]) &&
          RegExp(r'^(?:[\d\s.+\-*/^()°√π%]|sqrt|a?(?:sin|cos|tan)|ln|log|pi)+$').hasMatch(m[1]!)) {
    source = m[1]!.trim();
  }
  // `start = 10 July 2027`
  if (_defines.firstMatch(source) case final m?) {
    if (readWrittenDay(m[2]!) case final day?) return '${m[1]}$day';
  }
  if (anyFunction) {
    if (readPageDates(source.trim()) case final asked?) return asked;
  }
  // `f'(x)` and `f''(2)` of a function that the person has defined
  if (functions.isNotEmpty || anyFunction && !source.contains('=')) {
    source = source.replaceAllMapped(
        RegExp(r"(?<!\w)([A-Za-z]\w*)(['′’]{1,3})\(([^()]*)\)"), (m) {
      final at = m[3]!.trim();
      if (!anyFunction && !functions.contains(m[1]) || at.isEmpty || at.contains(',')) return m[0]!;
      final n = m[2]!.length > 1 ? ', ${m[2]!.length}' : '';
      return RegExp(r'^[A-Za-z]$').hasMatch(at) && !known.contains(at)
          ? 'diff(${m[1]}($at), $at$n)'
          : 'subst(diff(${m[1]}(x), x$n), x, $at)';
    });
  }
  // `12.30 Uhr`, `7.45 pm`
  source = source.replaceAllMapped(
      RegExp(r'(?<![\d.,:])([01]?\d|2[0-4])\.([0-5]\d)(?=\s?(?:Uhr|[ap]\.?m\b))'),
      (m) => '${m[1]}:${m[2]}');
  // `5:30 h`
  source = source.replaceAll(
      RegExp(r'(?<=(?<![\d:])\d{1,2}:\d\d)\s*(?:hrs?|hours?|h|Uhr|Stunden)(?![\w²³^/*])'), '');
  // `$2.5M`, `10k €`: beside money a letter is a number.
  source = source
      .replaceAllMapped(
          RegExp(r'([$€£])\s?(\d[\d.,]*)\s?(k|K|M|bn|B|[Mm]io|[Mm]rd)\b(?!\s?\d)'),
          (m) => '${m[1]}${m[2]} ${_shortNumbers[m[3]!.toLowerCase()]}')
      .replaceAllMapped(
          RegExp(r'(?<![\w.,$€£])(\d[\d.,]*)\s?(k|K|M|bn|B|[Mm]io|[Mm]rd)\.?\s?([$€£]|(?:EUR|USD|GBP|CHF)\b)'),
          (m) => '(${m[1]} ${_shortNumbers[m[2]!.toLowerCase()]}) ${m[3]}');
  source = _perHead(source, known);
  // `€ 45`
  source = source.replaceAll(RegExp(r'(?<=[€£¥$])[ \u00a0]+(?=\d)(?<!\d\s?[€£¥$][ \u00a0]+)'), '');
  if (!known.contains('avg') && !functions.contains('avg')) {
    source = source.replaceAll(
        RegExp(r'(?<![\w.])avg(?=\s*[\d(\[]|\s+of\s)', caseSensitive: false), 'average');
  }
  // `f(3) if f(x) = x^2 + 1`
  final given = RegExp(r'^\s*([A-Za-z])\(([^()=]+)\)\s*,?\s+(?:if|when|for|where|with|wenn|für|mit|si|avec|con)\s+\1\(([a-z])\)\s*=\s*([^=]+)$')
      .firstMatch(source);
  if (given != null) {
    final body = given[4]!.trim().replaceAll(
        RegExp('(?<![A-Za-z_])${given[3]}(?![A-Za-z_\\d(])'), '(${given[2]!.trim()})');
    // `2(3)` is a product as `2x` is one.
    source = body.replaceAll(RegExp(r'(?<=[\d)])(?=\()(?<![A-Za-z_]\d*)'), '*');
  }
  source = _withValues(source, functions);
  // Before `square 2` in `complete the square 2x^2` becomes a power, and
  // before `y = x^2 at x = 3` is a definition
  if (_equationWithin.firstMatch(source) case final asked?) {
    source = _Reader(known, functions)._within(asked) ?? source;
  }
  if (_asksAboutCurve.hasMatch(source)) {
    source = _Reader(known, functions)._curve(source.trim()) ?? source;
  }
  // `let d = 8`
  source = source.replaceFirst(
      RegExp(r'^\s*(?:let|set|sei|soit|sea)\s+(?=[A-Za-z_]\w*(?:\([^()]*\))?\s*:?=)', caseSensitive: false), '');
  // `net as % of gross`, `net as fraction of gross`
  source = source.replaceFirstMapped(
      RegExp(r'^\s*([A-Za-z_]\w*)\s+(?:as|in|als|en)\s+(?:an?\s+)?(?:(%|percent(?:age)?|prozent|pourcentage|porcentaje)|fraction|bruch)'
          r'\s+(?:of|von|de)\s+([A-Za-z_]\w*|\d+(?:\.\d+)?)\s*$', caseSensitive: false),
      (m) => '${m[1]}/${m[3]} to ${m[2] == null ? 'fraction' : '%'}');
  // `stdev of data`, `max data`
  if (_ofName.firstMatch(source) case final asked?
      when known.contains(asked[3]) || anyFunction && asked[2] != null) {
    source = '${_listWords[asked[1]!.toLowerCase().replaceAll(RegExp(r'\s+'), ' ')]}(${asked[3]})';
  }
  final said = readPhrases(source, known: {...known, ...functions});
  if (said != source) source = said;
  // `3 x 4` and `3x4` are products as on paper; nobody means 3·x·4.
  if (!known.contains('x')) {
    source = source.replaceAll(
        // On a page `2x1` may have an x1 further up, which it knows itself.
        RegExp(r'(?<=\d)(?<!(?<![\w.])0)(?:\s+[xX]\s+|[xX]'
            '${anyFunction ? r'(?!\d(?![\w.]))' : ''}'
            r')(?=\d)(?!\d+\s*[a-fA-F(])'),
        ' * ');
    // `2 x (3 + 4)`, but not `2 x (x + 1)`
    if (RegExp('[xX]').allMatches(source).length == 1) {
      source = source.replaceAll(RegExp(r'(?<=[\d)])\s+[xX]\s+(?=\()'), ' * ');
    }
  }
  // `x > 2 und x < 5`
  if (RegExp('[<>≤≥]').hasMatch(source)) {
    source = source.replaceAllMapped(
        RegExp(r'(?<=[<>≤≥][^<>≤≥]*)\s(und|et|y|oder|ou|o)\s(?=[^<>≤≥]*[<>≤≥])'),
        (m) => const {'und', 'et', 'y'}.contains(m[1]) ? ' and ' : ' or ');
  }
  // `3:4 = x:12`
  final ratio = RegExp(r'^\s*(\w+(?:\.\d+)?)\s*:\s*(\w+(?:\.\d+)?)\s*=\s*(\w+(?:\.\d+)?)\s*:\s*(\w+(?:\.\d+)?)\s*$')
      .firstMatch(source);
  if (ratio != null) {
    final parts = [for (var i = 1; i < 5; i++) ratio[i]!];
    final numbers = parts.where((p) => RegExp(r'^\d+(?:\.\d+)?$').hasMatch(p)).length;
    if (numbers == 3 && parts.any((p) => RegExp(r'^[A-Za-z]$').hasMatch(p))) {
      return '${parts[0]}/${parts[1]} = ${parts[2]}/${parts[3]}';
    }
  }
  // `{1,2,3} * 2`, a list as other calculators write it
  if (source.contains('{') &&
      RegExp(r'\}\s*[-+*/^·.×]|[-+*/·×]\s*\{|^\s*(?:[A-Za-z]{3,}\s*\(?\s*)?\{[^{}]*\}\s*\)?\s*$')
          .hasMatch(source)) {
    source = source.replaceAllMapped(_numbersInBraces, (m) => '[${m[1]}]');
  }
  if (source.contains('[')) source = _matrices(source, functions);
  source = _bareCalls(source, {...known, ...functions});
  final text = source.trim();
  // Most input has none of it, and this runs with every key.
  if (!_worthReading.hasMatch(text) && !_asksAboutCurve.hasMatch(text)) {
    return source;
  }
  // Definitions keep their left side.
  final definition =
      RegExp(r'^([A-Za-z]\w*(?:\([A-Za-z]\w*(?:\s*,\s*[A-Za-z]\w*)*\))?\s*=(?!=)\s*)(.+)$')
          .firstMatch(text);
  final reader = _Reader(known, functions);
  final read = reader.system(text) ??
      (definition == null
          ? reader.whole(text)
          : '${definition[1]}${reader.whole(definition[2]!)}');
  return read == text ? source : read;
}

final _anyBare = RegExp(r'(?:sin|cos|tan|cot|sec|csc|ln|log|lg|sqrt|cbrt|exp|abs)');
const _bareNames = 'arcsin|arccos|arctan|asin|acos|atan|sinh|cosh|tanh|sin|cos|tan|'
    'cot|sec|csc|ln|log|lg|sqrt|cbrt|exp|abs';
const _factor = r'(?:\d+(?:\.\d+)?|[A-Za-zπθα](?![A-Za-z(])|pi(?![A-Za-z(]))';

/// `x^2 + y with x = 3, y = 2` as `x^2 + y where x = 3 and y = 2`. Only behind
/// a formula: `P(X=3) for n = 10` and `sum k^2 for k = 1 to 10` are their own.
String _withValues(String source, Set<String> functions) {
  final m = _valuesBehind.firstMatch(source);
  if (m == null) return source;
  final formula = m[1]!;
  // `x^2 + 1 for x = 3` is read with the questions about curves.
  if (RegExp(r'\s(?:for|für|pour|para)\s+x\s*=[^=]*$', caseSensitive: false).hasMatch(source)) return source;
  final letters = {for (final n in RegExp(r'[A-Za-z]+').allMatches(formula)) n[0]!};
  if (RegExp('[=<>≤≥,]').hasMatch(formula) ||
      letters.any((n) => n.length > 2 && !functions.contains(n) &&
          !RegExp('(?:^|[^A-Za-z])$n\\s*\\(').hasMatch(formula) && !_anyBare.hasMatch(n))) {
    return source;
  }
  final values = m[2]!.split(RegExp(r'\s*,\s*(?:and\s+)?|\s+(?:and|und|et|y)\s+'));
  // Every name is in the formula, `2 pi r` or `2ab`.
  final all = formula.replaceAll('pi', ' ');
  if (!values.every((v) => all.contains(v.split('=').first.trim()))) return source;
  return '$formula where ${values.map((v) => v.trim()).join(' and ')}';
}

final _valuesBehind = RegExp(
    r'^\s*(\S.*?)\s*(?:,\s*)?\s(?:with|for|when|if|using|mit|für|wenn|avec|pour|si|con|para)\s+'
    r'([A-Za-z]\s*=\s*[-−]?[\w./]+(?:(?:\s*,\s*(?:and\s+)?|\s+(?:and|und|et|y)\s+)[A-Za-z]\s*=\s*[-−]?[\w./]+)*)\s*$',
    caseSensitive: false);

/// `sin 2x`, a factor or several without a gap, with its power.
final _bare = RegExp('(?<![A-Za-z_\\\\\\d])($_bareNames)(?: +|(?=x(?![\\w(])))'
    '((?:$_factor)+(?:(?:\\^(?:-?\\d+|\\{-?\\d+\\})|[²³]))?)'
    r'(?![\w(.])');
final _baseOf = RegExp(
    r'(?<![A-Za-z_\\\d])log_?\s*(?:to\s+)?(?:the\s+)?base\s+(\d+|e|[a-z](?![a-z]))\s+(?:of\s+)?'
    r'(\([^()]*\)|\d+(?:[.,]\d+)?|[A-Za-z]\w*)|'
    r'(?<![A-Za-z_\\\d])log\s*(\([^()]*\)|\d+(?:\.\d+)?|[A-Za-z](?!\w))\s+(?:to\s+)?(?:the\s+)?base\s+(\d+|e|[a-z](?!\w))|'
    r'(?<![A-Za-z_\\\d])log(?:_\{?(\d+|[a-z])\}?|([₀-₉]+))\s*(\([^()]*\)|\d+(?:\.\d+)?|[A-Za-z](?!\w))',
    caseSensitive: false);

/// `[1 2; 3 4]` with commas, and `det [[1, 2], [3, 4]]` as a call.
/// `(i*sin(pi/3) + cos(pi/3))*8^(1/3)`, which is easier to read as a number.
bool isPolarForm(String result) =>
    RegExp(r'\b[iI]\b').hasMatch(result) &&
    RegExp(r'\b(?:sin|cos)\(').hasMatch(result);

/// `1 + 1.732i`
bool isPlainComplex(String result) =>
    RegExp(r'^[-+\d.\si]+$').hasMatch(result);

const _shortNumbers = {
  'k': 'thousand', 'm': 'million', 'mio': 'million', //
  'b': 'billion', 'bn': 'billion', 'mrd': 'billion',
};

const _entries = r'\s*-?\d+(?:\.\d+)?(?:\s*,\s*-?\d+(?:\.\d+)?)*\s*';
// Not the limits of `∫_{1}^{2}` or the parts of `\frac{1}{2}`
final _numbersInBraces = RegExp('(?<![\\w^}\\]])\\{(?=[^{}]*,)($_entries)\\}');
final _vectorProduct = RegExp(
    '^\\s*(\\[$_entries\\])\\s*(\\.|·|•|dot|x|×|cross)\\s*(\\[$_entries\\])\\s*\$');

String _matrices(String s, Set<String> functions) {
  // `[1,2,3] . [4,5,6]`, `[1,0,0] x [0,1,0]`
  final product = _vectorProduct.firstMatch(s);
  if (product != null) {
    final name = const {'x', '×', 'cross'}.contains(product[2]) ? 'cross' : 'dot';
    return '$name(${product[1]}, ${product[3]})';
  }
  s = s.replaceAllMapped(RegExp(r'\[([^\[\],]*;[^\[\],]*)\]'), (m) {
    final rows = [for (final r in m[1]!.split(';')) r.trim().split(RegExp(r'\s+'))];
    return rows.every((r) => r.length == rows.first.length && r.first.isNotEmpty)
        ? '[${rows.map((r) => r.join(', ')).join('; ')}]'
        : m[0]!;
  });
  final m = RegExp(r'^\s*([A-Za-z]\w{2,})\s+(?:(?:of|von|de)\s+)?(\[.*\])\s*$').firstMatch(s);
  if (m == null || functions.contains(m[1])) return s;
  final word = m[1]!.toLowerCase();
  final name = switch (word) {
    'determinant' || 'determinante' || 'déterminant' => 'det',
    'inverse' || 'invert' || 'inversa' => 'inv',
    _ => word,
  };
  const calls = {
    'det', 'inv', 'transpose', 'trace', 'rank', 'rref', 'norm', 'mean', //
    'median', 'sum', 'min', 'max', 'sort', 'stdev', 'var', 'eigenvalues',
    'eigenvectors', 'length', 'mode', 'total',
  };
  return calls.contains(name) ? '$name(${m[2]})' : s;
}

/// Functions by the names they have elsewhere.
const _ours = {
  'arcsin': 'asin', 'arccos': 'acos', 'arctan': 'atan', 'arccot': 'acot', //
  'arsinh': 'asinh', 'arcosh': 'acosh', 'artanh': 'atanh',
  'arcsinh': 'asinh', 'arccosh': 'acosh', 'arctanh': 'atanh',
  'sen': 'sin', 'tg': 'tan', 'ctg': 'cot', 'arctg': 'atan', 'arcsen': 'asin',
  'ggT': 'gcd', 'ggt': 'gcd', 'gcf': 'gcd', 'hcf': 'gcd', 'pgcd': 'gcd', 'mcd': 'gcd',
  'kgV': 'lcm', 'kgv': 'lcm', 'ppcm': 'lcm', 'mcm': 'lcm',
  'wurzel': 'sqrt', 'Wurzel': 'sqrt', 'racine': 'sqrt', 'raíz': 'sqrt', 'raiz': 'sqrt',
  'betrag': 'abs', 'Betrag': 'abs',
};
final _otherNames = RegExp('(?<![A-Za-z_\\\\])(?:${_ours.keys.join('|')})(?=\\s*\\(|\\s+[\\dA-Za-z])');

/// `sin x`, `cos 2x` and `ln x` with the brackets that books leave out, and
/// `log_3 81` or `log base 3 of 81` with the base as an argument. Without
/// this the name would be read as a letter times x.
String _bareCalls(String s, Set<String> taken) {
  s = s.replaceAllMapped(
      _otherNames, (m) => taken.contains(m[0]) ? m[0]! : _ours[m[0]!]!);
  // `abs -5`; `abs - 5` says nothing.
  s = s.replaceAllMapped(
      RegExp(r'(?<![A-Za-z_\\\d])(abs|floor|ceil|round|trunc|sign|exp|cbrt|sin|cos|tan|asin|atan|sinh|cosh|tanh)'
          r'\s+([-−]\d+(?:\.\d+)?(?:°|\s*deg(?![a-z]))?)(?![\w.^°²³])'),
      (m) => taken.contains(m[1]) ? m[0]! : '${m[1]}(${m[2]})');
  if (!_anyBare.hasMatch(s)) return s;
  if (s.contains('log') && !taken.contains('log')) {
    s = s.replaceAllMapped(_baseOf, (m) {
      final base = m[1] ??
          m[4] ??
          m[5] ??
          String.fromCharCodes(m[6]!.codeUnits.map((c) => c - 0x2080 + 0x30));
      return 'log(${_Reader._unwrapped(m[2] ?? m[3] ?? m[7]!)}, $base)';
    });
  }
  return s.replaceAllMapped(_bare, (m) {
    final operand = m[2]!;
    // Plain numbers have units and more after them; the calculator reads them.
    if (taken.contains(m[1]) ||
        taken.contains('${m[1]}$operand') ||
        !RegExp('[A-Za-zθα]').hasMatch(operand)) {
      return m[0]!;
    }
    return '${m[1]}($operand)';
  });
}

/// `y'' = -y` and `dy/dt = 2y, y(0) = 3` without `dsolve(…)`
/// `sin(x) = 1/2 in degrees`, `cos(2x°) = 0.5`: with the angle in radians,
/// so that the solutions are the degrees. [always] is for a calculator that
/// is set to degrees.
String? trigInDegrees(String text, {bool always = false}) {
  final asked = RegExp(r'^(.*[^<>=!]=[^=].*?),?\s+(?:in|to|als|en|as)\s+(?:degrees?|deg|grad|degrés|grados|°)\s*$',
          caseSensitive: false)
      .firstMatch(text);
  final marked = RegExp(r'(?<![A-Za-z])(sin|cos|tan)\s*\(([^()]*[a-zα-ω][^()]*?)\s*°\s*\)');
  final equation = asked?[1] ?? (text.contains(RegExp(r'[^<>=!]=[^=]')) ? text : null);
  if (equation == null ||
      RegExp(r'^\s*(?!sin\b|cos\b|tan\b)[A-Za-z]\w*(\([a-z]\w*\))?\s*=').hasMatch(equation)) {
    return null;
  }
  final plain = RegExp(r'(?<![A-Za-z])(sin|cos|tan)\s*(?:\(([^()°]*[a-zα-ω][^()°]*)\)|([a-zα-ω])(?![\w(]))');
  String turned(Match m) => '${m[1]}((${m[2] ?? m[3]})*pi/180)';
  final found = asked == null && !always
      ? equation.replaceAllMapped(marked, (m) => '${m[1]}((${m[2]})*pi/180)')
      : equation.replaceAllMapped(marked, (m) => '${m[1]}(${m[2]})').replaceAllMapped(plain, turned);
  return found == equation ? null : found;
}

/// `solve for r: A = pi r^2`, where the colon ends no label
bool asksToSolve(String source) =>
    _solvesFor.hasMatch(source) || _solvesSystem.hasMatch(source);
final _solvesSystem = RegExp(
    r'^\s*(?:solve\s+for|löse\s+nach|résoudre\s+pour|resolver\s+para)\s+[a-z](?:\s*(?:,|and|und|et|y)\s*[a-z])+\s*(?:auf\b)?\s*[:,]\s*(?=.*=.*=)',
    caseSensitive: false);

/// `sin(θ) = 0.5`, `2 theta + 1 = 5`
String? _greekUnknown(String source, Set<String> known) {
  final sides = source.split('=');
  if (sides.length != 2 || source.contains(RegExp(r'[<>≤≥:;,]|^\s*\w+\s*='))) return null;
  final found = {
    for (final m in RegExp(r'(?<![A-Za-z])(?:theta|alpha|beta|phi|omega|lambda)(?![A-Za-z])|[θαβφϕωλ]')
        .allMatches(source))
      const {'θ': 'theta', 'α': 'alpha', 'β': 'beta', 'φ': 'phi', 'ϕ': 'phi', //
          'ω': 'omega', 'λ': 'lambda'}[m[0]] ?? m[0]!
  };
  if (found.length != 1 || known.contains(found.single)) return null;
  final name = found.single;
  final text = source
      .replaceAll(RegExp('[θαβφϕωλ]'), name)
      .replaceAllMapped(RegExp('(sin|cos|tan)\\s*\\(?\\s*(\\d*)\\s*$name(?:\\s*(°))?(?:\\s*\\))?'),
          (m) => '${m[1]}(${m[2]!.isEmpty ? '' : '${m[2]}*'}$name${m[3] ?? ''})')
      .replaceAllMapped(RegExp('(\\d)\\s*(?=$name)'), (m) => '${m[1]}*');
  if (text.replaceAll(name, '').contains(RegExp('(?<!s|c|t)(?:[a-z](?![a-z(])|[A-Z])')) &&
      !text.contains('pi')) {
    return null;
  }
  return 'solve(${trigInDegrees(text) ?? text}, $name)';
}

final _solvesFor = RegExp(
    r'^\s*(?:solve\s+for|löse\s+nach|résoudre\s+pour|resolver\s+para)\s+([A-Za-zα-ω]\w*)\s*(?:auf\b)?\s*[:,]?\s+(?:in\s+)?([^,;:]+=[^=][^:]*)$',
    unicode: true, caseSensitive: false);

String? _differential(String text) {
  if (!text.contains('=') || !_tick.hasMatch(text) || text.startsWith('dsolve')) {
    return null;
  }
  final asked = RegExp(
          r'^(?:solve|löse|résous|résoudre|resuelve|resolver)(?:\s+(\S.*)|\s*\((.*)\))$',
          caseSensitive: false)
      .firstMatch(text);
  final equation = (asked?[1] ?? asked?[2] ?? text).trim();
  // `dy/dx x^2 + y^2 = 25`, `dy/dx if x^2 + y^2 = 25`
  final slope = RegExp(r'^d\s*y\s*/\s*d\s*x\s+(?:(?:of|for|if|when|from|von|für|de)\s+)?(?![-+*/=^])([^=]+=[^=]+)$')
      .firstMatch(equation)?[1];
  if (slope != null &&
      RegExp(r'(?<![A-Za-z])x').hasMatch(slope) &&
      RegExp(r'y(?![A-Za-z])').hasMatch(slope)) {
    return 'implicitdiff($slope)';
  }
  return OdeQuestion.looksLikeOne(equation) ? 'dsolve($equation)' : null;
}

final _tick = RegExp('(?<![A-Za-z])(?:[A-Za-z][\'’′″"]'
    r'|d\s*(?:(?:\^\s*2|²)\s*)?[A-Za-z]\s*/\s*d\s*[A-Za-z])');

final _worthReading = RegExp(
    r'∫|∑|∏|Σ|[a-z]\s*(?:\^\s*[({]?\s*-?\s*\d+\s*[)}]?|[⁻¹²³⁴]+)\s*\(|(?:sin|cos|tan|cot|sec|csc|sinh|cosh|tanh|log|ln)\s*(?:\^|[⁻¹²³⁴])|[d∂]\S*\s*/\s*[d∂]|=.*(?:[,;]|\band\b|&&).*=|\[\[|'
    r'\b(?:nCr|nPr|choose|lim|limit|sum|summe|somme|suma|product|produkt|int|integr|antideriv|diff|deriv|solve|'
    r'factor|primefactors|partial|taylor|maclaurin|series|s[ée]rie|slope|gradient|ableitung|steigung|dérivée|derivada|fracciones|d[ée]composition|descomposici|expand|simpl|inverse|invert|det|eig)',
    caseSensitive: false);

const _renamed = {
  'derivative': 'diff', 'differentiate': 'diff', 'derive': 'diff', //
  'integral': 'integrate', 'antiderivative': 'integrate',
  'lim': 'limit',
  'determinant': 'det', 'inverse': 'inv', 'invert': 'inv',
  'eigenvals': 'eigenvalues', 'eigvals': 'eigenvalues',
  'eigenvalue': 'eigenvalues', 'eigenvects': 'eigenvectors',
  'eigenvecs': 'eigenvectors', 'eigvecs': 'eigenvectors',
  'eigenvector': 'eigenvectors',
  'partialfractions': 'apart', 'parfrac': 'apart', 'partfrac': 'apart',
  'primefactors': 'factor', 'factorise': 'factor', 'factorize': 'factor',
  'simplfy': 'simplify',
};

const _ofMatrix = {
  'det', 'inv', 'transpose', 'trace', 'rref', 'eigenvalues', 'eigenvectors' //
};

class _Reader {
  final Set<String> known;
  final Set<String> functions;
  const _Reader(this.known, this.functions);

  /// The variable of [f]: one without a value, `x` before others.
  String _variable(String f) {
    final free = _names(f).where((n) => !known.contains(n)).toList();
    for (final name in [...'xyztn'.split(''), ...free]) {
      if (free.contains(name)) return name;
    }
    return 'x';
  }

  // === The whole input =====================================================

  String whole(String text) {
    text = _powers(text);
    final done = _slope(text) ??
        _derivative(text) ??
        _integral(text) ??
        _limit(text) ??
        _sum(text) ??
        _series(text) ??
        _curve(text) ??
        _command(text) ??
        text;
    final read = _calls(_between(done));
    // The rules of algebra know `x^2` and not `x²`.
    return RegExp(r'^(?:integrate|diff|limit|solve|factor|expand|simplify|taylor|apart|subst)\(')
            .hasMatch(read)
        ? read.replaceAllMapped(
            RegExp('[⁻⁰¹²³⁴-⁹]+'),
            (m) => '^${_superscript(m[0]!)}')
        : read;
  }

  static String _superscript(String s) {
    final n = s.split('').map((c) => '⁰¹²³⁴⁵⁶⁷⁸⁹⁻'.indexOf(c)).map((i) => i == 10 ? '-' : '$i').join();
    return n.startsWith('-') ? '($n)' : n;
  }

  static const _angular =
      'sinh|cosh|tanh|coth|sin|cos|tan|cot|sec|csc|ln|log|lg';
  static const _raised = {'¹': '1', '²': '2', '³': '3', '⁴': '4', '⁻': '-'};

  /// `sin^2(x)`, `cos²x` and `sin^-1(x)` as in books: the square of the sine
  /// and the arcsine.
  String _powers(String text) {
    final head = RegExp('(?<![A-Za-z_\\d.])\\\\?($_angular)\\s*'
        r'(?:\^\s*(?:\{\s*(-?\s*\d+)\s*\}|\(\s*(-?\s*\d+)\s*\)|(-?\s*\d+))|([⁻¹²³⁴]+))'
        r'\s*(?=[(A-Za-z\d])');
    for (var i = 0; i < 20; i++) {
      final m = head.firstMatch(text);
      if (m == null || functions.contains(m[1])) return text;
      final n = (m[2] ??
              m[3] ??
              m[4] ??
              m[5]!.split('').map((c) => _raised[c]).join())
          .replaceAll(' ', '');
      final int end;
      final String argument;
      if (text[m.end] == '(') {
        final close = _closing(text, m.end);
        if (close < 0) return text;
        (end, argument) = (close + 1, text.substring(m.end + 1, close));
      } else {
        final operand = RegExp(r'\d*(?:\.\d+)?\s*[A-Za-z]?\w*°?')
            .matchAsPrefix(text, m.end);
        if (operand == null || operand[0]!.trim().isEmpty) return text;
        (end, argument) = (operand.end, operand[0]!.trim());
      }
      final call = n == '-1' && !const {'ln', 'log', 'lg'}.contains(m[1])
          ? 'a${m[1]}($argument)'
          : '${m[1]}($argument)^${n.startsWith('-') ? '($n)' : n}';
      text = '${text.substring(0, m.start)}$call${text.substring(end)}';
    }
    return text;
  }

  /// `d/dx x^2`, `d^2/dx^2 (x^4)`
  String? _derivative(String text) {
    final m = RegExp(r'^[d∂]\s*(?:(\^\s*\d+|[²³]))?\s*/\s*[d∂]\s*([A-Za-z])'
            r'\s*(?:\^\s*\d+|[²³])?\s*(?=[\s(\[]|$)(.*)$')
        .firstMatch(text);
    if (m == null || known.contains('d')) return null;
    final body = _unwrapped(m[3]!.trim());
    // `d/dx(f, y)` is a call that names its variable.
    if (body.isEmpty || body.startsWith('=') || _split(body, ',').length > 1) {
      return null;
    }
    final order = switch (m[1]) {
      null => 1,
      '²' => 2,
      '³' => 3,
      final power => int.parse(power.replaceAll(RegExp(r'[^\d]'), '')),
    };
    return order == 1 ? 'diff($body, ${m[2]})' : 'diff($body, ${m[2]}, $order)';
  }

  /// `derivative of ln(x) at 2`, `diff x^2 at x = 3`
  String? _slope(String text) {
    // `partial derivative of x^2 y with respect to x`
    final partial = RegExp(
            r'^(?:partial\s+)?(?:derivative|ableitung|dérivée(?:\s+partielle)?|derivada(?:\s+parcial)?)\s+(?:of|von|de)\s+(\S.*?)\s+'
            r'(?:with\s+respect\s+to|wrt|nach|par\s+rapport\s+à|respecto\s+(?:a|de))\s+([A-Za-z])$',
            caseSensitive: false)
        .firstMatch(text);
    if (partial != null) return 'diff(${_unwrapped(partial[1]!)}, ${partial[2]})';
    // `slope at x = 3 of x^2`
    text = text.replaceFirstMapped(
        RegExp(r'^(derivative|slope|gradient|steigung|ableitung|pente|pendiente)\s+'
            r'((?:at|bei|en)\s+(?:[A-Za-z]\s*=\s*)?[-−]?[\w./]+)\s+(?:of|von|de)\s+(\S.*)$',
            caseSensitive: false),
        (m) => '${m[1]} of ${m[3]} ${m[2]}');
    final m = RegExp(
            r'^(?:(?:derivative|slope|gradient|diff|differentiate|ableitung|steigung|'
            r'dérivée|derivada)\s+(?:(?:of|von|de)\s+)?(\S.*?)|([d∂]\s*/\s*[d∂]\s*[A-Za-z][\s(].*?))'
            r'\s+(?:at|bei|en|an der stelle)\s+(?:([A-Za-z])\s*=\s*)?([-−]?[\w.()/]+)$',
            caseSensitive: false)
        .firstMatch(text);
    if (m == null || known.contains('at')) return null;
    final by = m[2] == null ? null : _derivative(m[2]!);
    final body = by == null ? _unwrapped(m[1] ?? '') : null;
    if (by == null && body!.isEmpty) return null;
    final x = m[3] ??
        (by == null
            ? _variable(body!)
            : RegExp(r', ([A-Za-z])(?:, \d+)?\)$').firstMatch(by)![1]!);
    return 'subst(${by ?? 'diff($body, $x)'}, $x, ${m[4]})';
  }

  /// `taylor sin(x)`, `series of e^x at 0 to order 6`
  String? _series(String text) {
    final m = RegExp(
            r'^(?:(?:taylor|maclaurin)(?:\s*(?:series|expansion|reihe|polynomial|polynom))?|'
            r'taylorreihe|series(?:\s+expansion)?|s[ée]rie\s+de\s+taylor|serie\s+de\s+taylor)'
            r'\s+(?:(?:of|for|von|de)\s+)?(\S.*?)'
            r'(?:\s+(?:at|around|about|um|bei|en)\s+(?:[A-Za-z]\s*=\s*)?([-−]?[\w./]+))?'
            r'(?:,?\s+(?:to\s+)?(?:order|degree|grad|ordnung|ordre|orden)\s+(\d+))?$',
            caseSensitive: false)
        .firstMatch(text);
    if (m == null || RegExp(r'^[=*/^+,)]').hasMatch(m[1]!)) return null;
    final f = _unwrapped(m[1]!);
    // Up to and with x^5; the call names the first power that is left out.
    return 'taylor($f, ${_variable(f)}, ${m[2] ?? 0}, ${int.parse(m[3] ?? '5') + 1})';
  }

  /// `∫x^2 dx`, `∫_0^1 x^2 dx`, `integral of x^2 from 0 to 1`
  String? _integral(String text) {
    // `int x^2 dx`, `int_0^1 x^2 dx`
    text = text.replaceFirst(
        RegExp(r'^int(?:egral)?\s*(?=_)|^int\s+(?=.*(?:\sd[a-z]$|\sfrom\s))'), '∫');
    // `integral 0 to 1 of x^2`, `integral from 0 to pi of sin(x) dx`
    text = text.replaceFirstMapped(
        RegExp(r'^(∫|integral|integrate)\s*(?:of\s+)?(?:from\s+)?([-−]?[\w./∞]+)\s+to\s+([-−]?[\w./∞]+)\s+(?:of\s+)?(\S.*?)(\s+d[A-Za-z])?$',
            caseSensitive: false),
        (m) => '${m[1]} ${m[4]} from ${m[2]} to ${m[3]}${m[5] ?? ''}');
    final sign = RegExp(r'^∫\s*').firstMatch(text);
    final word = RegExp(
            r'^(?:integrate|integral|antiderivative)\s+(?:of\s+)?(?=\S)',
            caseSensitive: false)
        .firstMatch(text);
    if (sign == null && word == null) return null;
    if (word != null && _isCall(text)) return null;
    var body = text.substring((sign ?? word)!.end).trim();
    if (body.startsWith('=')) return null;
    String? lower, upper;
    if (sign != null) {
      const bound = r'(?:\{([^{}]*)\}|\(([^()]*)\)|(-?[\w.∞]+))';
      final bounds =
          RegExp('^_\\s*$bound\\s*\\^\\s*$bound\\s*').firstMatch(body);
      if (bounds != null) {
        lower = bounds[1] ?? bounds[2] ?? bounds[3];
        upper = bounds[4] ?? bounds[5] ?? bounds[6];
        body = body.substring(bounds.end);
      }
    }
    final from = RegExp(r'^(.*\S)\s+from\s+(.+?)\s+to\s+(.+?)(\s+d[A-Za-z])?$',
            caseSensitive: false)
        .firstMatch(body);
    if (from != null) {
      (lower, upper) = (from[2], from[3]);
      body = '${from[1]}${from[4] ?? ''}';
    }
    final by = RegExp(r'^(.*?)(?:(?<=[\s\d)²³])|^)\s*d([A-Za-z])$')
        .firstMatch(body);
    // `∫dx` is that of 1.
    final f = _unwrapped((by == null ? body : by[1]!).trim());
    final x = by?[2] ?? _variable(f);
    final bounds = lower == null ? '' : ', $lower, $upper';
    return 'integrate(${f.isEmpty ? '1' : f}, $x$bounds)';
  }

  static const _to = r'\s*(?:->|→|-->)\s*';

  /// `lim x->0 sin(x)/x`, `limit of 1/x as x -> 0`
  String? _limit(String text) {
    final word = RegExp(r'^(?:limit|lim)\s*_?\s*', caseSensitive: false)
        .firstMatch(text);
    if (word == null || _isCall(text)) return null;
    final body = text
        .substring(word.end)
        .replaceFirst(RegExp(r'^(?:of|von|de)\s+'), '')
        // `as x to 0`, `x approaches 0`, `x gegen 0`
        .replaceAllMapped(
            RegExp(r'(?<!\w)([A-Za-z])\s+(?:to|approaches|goes\s+to|tends\s+to|gegen|vers|'
                r'tend\s+vers|tiende\s+a)\s+(?:of\s+)?(?=[-−\w(∞])'),
            (m) => '${m[1]}->')
        .trim();
    final after = RegExp('^(.+?)\\s+(?:as|for)\\s+([A-Za-z]\\w*)$_to(\\S+)\$')
        .firstMatch(body);
    if (after != null) return 'limit(${after[1]}, ${after[2]}, ${after[3]})';
    final before =
        RegExp('^[{(]?\\s*([A-Za-z]\\w*)$_to([^\\s(){}]+)\\s*[})]?\\s+(.+)\$')
                .firstMatch(body) ??
            RegExp('^[{(]\\s*([A-Za-z]\\w*)$_to([^\\s(){}]+)\\s*[})]\\s*(.+)\$')
                .firstMatch(body);
    if (before != null) return 'limit(${before[3]}, ${before[1]}, ${before[2]})';
    // `limit 1/x x->0`
    final last = RegExp('^(.+?),?\\s+([A-Za-z]\\w*)$_to([^\\s(){}]+)\$').firstMatch(body);
    if (last != null) return 'limit(${last[1]}, ${last[2]}, ${last[3]})';
    // `limit of sin(x)/x at 0`
    final at = RegExp(r'^(\S.*?)\s+(?:at|near|bei|en)\s+(?:[A-Za-z]\s*=\s*)?([-−]?[\w./∞]+)$')
        .firstMatch(body);
    return at == null ? null : 'limit(${at[1]}, ${_variable(at[1]!)}, ${at[2]})';
  }

  /// `sum k^2 from k=1 to 10`, `sum k=1..10 k^2`, `∑_{k=1}^{10} k^2`
  String? _sum(String text) {
    final word = RegExp(r'^(?:(sum|summe|somme|suma|∑|Σ)|product|produkt|∏)\s*(?:(?:of|von|de)\s+)?',
            caseSensitive: false)
        .firstMatch(text);
    if (word == null || _isCall(text)) return null;
    final name = word[1] != null ? 'sum' : 'product';
    final body = text.substring(word.end).trim();
    const n = r'([-−]?\w+|∞)', to = r'(?:\s*\.{2,3}\s*|\s*…\s*|\s+(?:to|bis|à|a)\s+)';
    // `2n`, `n^2`, `n - 1`
    const last = r'([-−]?\w+|∞|\d*[A-Za-z](?:\s*[-+*/^]\s*\w+)?)';
    const range = '([A-Za-z])\\s*=\\s*$n$to$n';
    String made(String f, String k, String a, String b) =>
        '$name(${_unwrapped(f.trim())}, $k, $a, $b)';
    final signs = RegExp('^_\\s*[{(]\\s*([A-Za-z])\\s*=\\s*$n\\s*[})]\\s*\\^\\s*[{(]?\\s*$n\\s*[})]?\\s*(\\S.*)\$')
        .firstMatch(body);
    if (signs != null) return made(signs[4]!, signs[1]!, signs[2]!, signs[3]!);
    final after = RegExp('^(.+?),?\\s+(?:(?:from|for|von|für|de|pour|para)\\s+)?([A-Za-z])\\s*=\\s*$n$to$last\$').firstMatch(body);
    if (after != null) return made(after[1]!, after[2]!, after[3]!, after[4]!);
    final before = RegExp('^(?:(?:from|for|von|für|de|pour|para)\\s+)?$range(?:\\s*,|\\s+(?:of|von|de)\\s)?\\s*(\\S.*)\$')
        .firstMatch(body);
    if (before != null) return made(before[4]!, before[1]!, before[2]!, before[3]!);
    // `sum k^2 from 1 to 10`, `sum from 1 to 10 of k^2`
    final short = RegExp('^(.+?)\\s+(?:from|von|de)\\s+$n$to$last\$').firstMatch(body);
    final turned = RegExp('^(?:from|von|de)\\s+$n$to$n\\s+(?:of|von|de)\\s+(\\S.*)\$').firstMatch(body);
    final f = short?[1] ?? turned?[3];
    if (f == null) return null;
    final free = _names(f).where((k) => !known.contains(k)).toList();
    return free.length != 1
        ? null
        : made(f, free.single, short?[2] ?? turned![1]!, short?[3] ?? turned![2]!);
  }

  /// `roots of x^2 - 2`, `minimum of x^2 - 4x`, `tangent to x^2 at 3`
  String? _curve(String text) {
    // `find the roots of x^2 - 9`, `find x if 2x + 3 = 7`
    final asked = RegExp(r'^(?:find|determine|bestimme|finde|trouver?|hallar?|encuentra)\s+(?:the\s+)?(\S.*)$', caseSensitive: false)
        .firstMatch(text);
    if (asked != null) {
      final wanted = RegExp(r'^([A-Za-z])\s+(?:if|when|where|for|in|such\s+that|so\s+that|wenn|si)\s+([^=]+=[^=]+)$')
          .firstMatch(asked[1]!);
      if (wanted != null) return 'solve(${wanted[2]}, ${wanted[1]})';
      return _curve(asked[1]!) ?? asked[1];
    }
    // `is x^2 even or odd`
    final parity = RegExp(r'^is\s+(\S.*?)\s+(even|odd|symmetric)(\s+or\s+(?:even|odd))?$', caseSensitive: false)
        .firstMatch(text);
    if (parity != null) {
      final f = functions.contains(parity[1]) || RegExp(r'^[fgh]$').hasMatch(parity[1]!)
          ? '${parity[1]}(x)'
          : parity[1]!;
      if (!_names(f).contains('x')) return null;
      final one = parity[3] == null && parity[2]!.toLowerCase() != 'symmetric';
      return '${one ? 'is${parity[2]!.toLowerCase()}' : 'symmetry'}($f)';
    }
    // `where is x^2 = 9`, `where does x^2 - 4 cross the x-axis`
    final where = RegExp(
            r'^(?:when|where|for\s+(?:what|which)\s+x|wann|wo)\s+(?:is|does|do|ist|gilt)\s+(\S.*)$',
            caseSensitive: false)
        .firstMatch(text);
    if (where != null) {
      final crossing = RegExp(
              r'^(.+?)\s+(?:cross(?:es)?|equals?|hits?|touch(?:es)?|=)\s+(?:zero|0|(?:the\s+)?x-?\s?axis)$')
          .firstMatch(where[1]!);
      if (crossing != null) return _curve('roots of ${crossing[1]}');
      final equation = where[1]!.replaceFirst(RegExp(r'\s+equals?\s+'), ' = ');
      return RegExp('[=<>≤≥]').hasMatch(equation) && _names(equation).isNotEmpty
          ? equation
          : null;
    }
    // `2x + y = 7 for x`
    final target = RegExp(r'^([^=]+=[^=]+?)\s+(?:for|für|nach|pour|para)\s+([A-Za-z])$').firstMatch(text);
    if (target != null &&
        !RegExp(r'^(?:solve|löse|résous|resuelve)', caseSensitive: false).hasMatch(text) &&
        _names(target[1]!).contains(target[2]) &&
        _split(target[1]!, ',').length == 1) {
      return 'solve(${target[1]}, ${target[2]})';
    }
    // `x^2 + 1 for x = 3`, `F = m a for m = 2 kg and a = 3 m/s^2`
    const value = r'[A-Za-z]\s*=\s*[-−]?[\d.]+(?:/\d+)?(?:\s*[A-Za-zµΩ°%][\w²³/^°]*)?';
    final at = RegExp(
            r'^(?:(?:evaluate|calculate|compute|value\s+of|berechne|calcule)\s+)?(\S.*?),?\s+(?:at|for|when|if|für|bei|wenn|pour|para|en)\s+'
            '($value(?:(?:\\s*,\\s*|\\s+(?:and|und|et|y)\\s+)$value)*)\$',
            caseSensitive: false)
        .firstMatch(text);
    if (at != null) {
      var f = at[1]!.replaceFirst(RegExp(r'^(?:[A-Za-z]\([a-z]\)|y)\s*=\s*'), '');
      final name = RegExp(r'^[A-Za-z]\w*\s*=\s*').firstMatch(f)?[0] ?? '';
      f = f.substring(name.length);
      final values = {
        for (final v in at[2]!.split(RegExp(r'\s*,\s*|\s+(?:and|und|et|y)\s+')))
          v.split('=')[0].trim(): v.split('=')[1].trim()
      };
      if (values.keys.every(_names(f).contains) &&
          !RegExp(r'[=<>;∫]|[A-Za-z]{2,}\s').hasMatch(f)) {
        return name +
            f.replaceAllMapped(
                RegExp('(?<![A-Za-z_])(?:${values.keys.join('|')})(?![A-Za-z_\\d])'),
                (m) => '(${values[m[0]]})');
      }
    }
    if (_twoCurves(text) ?? _alongCurve(text) case final asked?) return asked;
    const the = r'^(?:(?:the|die|der|das|den|les?|la|los|las|el)\s+)?';
    const of = r"\s+(?:(?:of|to|von|an|de|du|à|a|para)\s+)?";
    for (final (words, form) in _curveWords) {
      final m = RegExp('$the(?:$words)$of(\\S.*)\$', caseSensitive: false).firstMatch(text);
      if (m == null) continue;
      var f = m[1]!;
      String? at, to;
      // `maximum of sin(x) between 0 and 2`
      const parts = {'minpoint', 'maxpoint', 'extrema', 'valuerange', 'roots'};
      final part = parts.contains(form) ? _onPart.firstMatch(f) : null;
      if (part != null) {
        var g = part[1]!.replaceFirst(RegExp(r'^(?:[A-Za-z]\([a-z]\)|y)\s*=\s*'), '');
        if (functions.contains(g)) g = '$g(x)';
        final free = _names(g).difference(known);
        final x = free.length == 1 ? free.single : 'x';
        final limits = _limitsOf(part[2]!.trim(), x);
        if (limits != null && !g.contains('=') && _names(g).contains(x)) {
          return form == 'roots'
              ? 'solvewithin($g = 0, $limits)'
              : '$form($g, $limits)';
        }
      }
      if (form == 'tangent') {
        final point = RegExp(r'^(.+?),?\s+(?:at|bei|in|an|en|au point|at the point)\s+(?:x\s*=\s*)?(\S+)$')
            .firstMatch(f);
        if (point == null) return null;
        (f, at) = (point[1]!, point[2]!);
      } else if (form == 'intersection') {
        final two = RegExp(r'^(?:y\s*=\s*)?(\S.*?)\s*(?:,|\s(?:and|with|und|mit|et|avec|y|con))\s+(?:y\s*=\s*)?(\S.*)$')
            .firstMatch(f);
        if (two == null || !_names(f).contains('x')) return null;
        return 'intersection(${two[1]}, ${two[2]})';
      } else if (form == 'area' || form == 'average') {
        final range = RegExp(r'^(.+?),?\s+(?:from|between|von|zwischen|de|entre)\s+(?:x\s*=\s*)?(\S+)\s+(?:to|and|bis|und|à|et|a|y)\s+(\S+)$')
            .firstMatch(f);
        if (range == null) return null;
        (f, at, to) = (range[1]!, range[2]!, range[3]!);
      }
      f = f
          .replaceFirst(
              RegExp(r'^(?:the\s+)?(?:function|curve|graph(?:\s+of)?|parabola|polynomial|equation|funktion|parabel|fonction|función)\s+', caseSensitive: false),
              '')
          .replaceFirst(RegExp(r'^(?:[A-Za-z]\(x\)|y)\s*=\s*'), '')
          .trim();
      if (form == 'roots' && RegExp(r'^[^=<>]+=[^=<>]+$').hasMatch(f)) return f;
      if (functions.contains(f) || RegExp(r'^[fgh]$').hasMatch(f) && !known.contains(f)) {
        f = '$f(x)';
      }
      final free = _names(f).where((n) => n == 'x' || n.length == 1 && !known.contains(n)).toSet();
      if (free.length != 1 && !free.contains('x') ||
          RegExp(r'[=<>;]|\s(?:from|to|on|in|and|von|bis)\s').hasMatch(f) ||
          _split(f, ',').length != 1) {
        // `minimum of 3, 5, 8`
        final items = _split(f.replaceAll(RegExp(r',?\s+(?:and|or|und|oder|et|ou|y|o)\s+'), ', '), ',');
        return items.length > 1 &&
                form.endsWith('point') &&
                items.every((i) => RegExp(r'^[-−]?[\d.$€£]').hasMatch(i))
            ? '${form.substring(0, 3)}(${items.join(', ')})'
            : null;
      }
      final x = free.contains('x') ? 'x' : free.single;
      return switch (form) {
        'roots' => 'solve($f = 0, $x)',
        '2' || '3' => 'diff($f, $x, $form)',
        'tangent' => 'tangent($f, $at)',
        'area' => 'integrate($f, $x, $at, $to)',
        'average' => 'meanvalue($f, $at, $to)',
        'degree' => 'degree($f)',
        'discriminant' => 'polydiscriminant($f)',
        _ => '$form($f)',
      };
    }
    return null;
  }

  /// A function as it is asked about: `y = x^2` as `x^2`, `f` as `f(x)`
  String? _bodyOf(String f) {
    f = f
        .replaceFirst(RegExp(r'^(?:the\s+)?(?:curves?|graphs?|functions?|kurven?|courbes?|curvas?)\s+(?:of\s+)?', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^(?:[A-Za-z]\(x\)|y)\s*=\s*'), '')
        .trim();
    if (functions.contains(f)) return '$f(x)';
    return f.isEmpty || RegExp(r'[=<>;]|(?<!\w)(?:and|und|et|from|to|von|bis)(?!\w)').hasMatch(f) ? null : f;
  }

  static const _span = r'(?:,?\s+(?:from|between|on|von|zwischen|auf|de|entre)\s+(?:x\s*=\s*)?(\S+)\s+(?:to|and|bis|und|à|et|a|y)\s+(?:x\s*=\s*)?(\S+))';

  /// `area between x^2 and x`, with a range or without
  String? _twoCurves(String text) {
    final m = RegExp(
            r'^(?:(?:the|die|der|l|la|el)\W+)?(?:area|region|fläche|flächeninhalt|aire|área)\s+(?:(?:enclosed|bounded|between|zwischen|entre|délimitée|comprendida)\s*(?:by|between|entre|par|por)?)\s+'
            '(\\S.*?)\\s*(?:,|\\s(?:and|und|et|y))\\s+(\\S.*?)$_span?\$',
            caseSensitive: false)
        .firstMatch(text);
    if (m == null) return null;
    final f = _bodyOf(m[1]!), g = _bodyOf(m[2]!);
    if (f == null || g == null || !{..._names(f), ..._names(g)}.contains('x')) return null;
    return 'areabetween($f, $g${m[3] == null ? '' : ', ${m[3]}, ${m[4]}'})';
  }

  /// `arc length of x^2 from 0 to 1`, `average rate of change of x^2 from 1 to
  /// 3`, `implicit derivative of x^2 + y^2 = 25`, `gradient of x^2 + y^2`
  String? _alongCurve(String text) {
    final implicit = RegExp(
            r"^(?:(?:implicit(?:ly)?\s+(?:derivative|differentiation|differentiate|diff)|implizite\s+ableitung|dérivée\s+implicite|derivada\s+implícita|dy\s*/\s*dx)(?:\s+(?:of|for|if|von|für|de))?)\s+([^=]+=[^=]+)$",
            caseSensitive: false)
        .firstMatch(text);
    if (implicit != null) {
      return _names(implicit[1]!).containsAll({'x', 'y'}) ? 'implicitdiff(${implicit[1]})' : null;
    }
    final steepest = RegExp(r'^(?:the\s+|der\s+|le\s+|el\s+)?(?:gradiente?|grad|∇)\s*(?:(?:of|von|de)\s+)?([^=]+)$', caseSensitive: false)
        .firstMatch(text);
    if (steepest != null && !_isCall(text)) {
      final f = _unwrapped(steepest[1]!.trim()).replaceAllMapped(
          RegExp(r'(?<![A-Za-z_])[xyz]{2,3}(?![A-Za-z_0-9(])'),
          (m) => m[0]!.split('').join('*'));
      return _names(f).length < 2 || _names(f).any((n) => n.length > 1) ? null : 'gradient($f)';
    }
    final m = RegExp(
            r"^(?:(?:the|die|der|la|le|el)\s+)?(?:(arc\s*length|length\s+of\s+(?:the\s+)?(?:curve|arc)|bogenlänge|longueur\s+(?:de\s+l|d)['’]arc|longitud\s+(?:de|del)\s+arco)|"
            r'average\s+rate\s+of\s+change|mittlere\s+änderungsrate|taux\s+de\s+variation\s+moyen|tasa\s+(?:de\s+)?(?:variación|cambio)\s+(?:media|promedio))\s+(?:(?:of|von|de)\s+)?'
            '(\\S.*?)$_span\$',
            caseSensitive: false)
        .firstMatch(text);
    if (m == null) return null;
    final f = _bodyOf(m[2]!);
    if (f == null || !_names(f).contains('x')) return null;
    if (m[1] != null) return 'arclength($f, ${m[3]}, ${m[4]})';
    String at(String x) =>
        f.replaceAll(RegExp(r'(?<![A-Za-z_])x(?![A-Za-z_\d(])'), '($x)');
    return '((${at(m[4]!)}) - (${at(m[3]!)}))/((${m[4]}) - (${m[3]}))';
  }

  /// `solve sin(x) = 1/2 between 0 and 2pi`, `x^2 = 4, x > 0`
  String? _within(RegExpMatch asked) {
    // The call itself, as the reference has it
    if (RegExp(r'^\s*solvewithin\s*\(').hasMatch(asked.input)) return null;
    final equation = _unwrapped(asked[2]!.trim()), range = asked[3]!.trim();
    final left = equation.split('=').first.trim();
    // `f(x) = x^2 for 0 < x < 3` is a function.
    if (asked[1] == null &&
        (RegExp(r'^[A-Za-z]\([A-Za-z]\)$').hasMatch(left) ||
            // `average rate of change of f(x) = x^3 between 0 and 2`
            RegExp(r'[A-Za-z]{2}\s+(?:of|von|de)\s').hasMatch(left))) {
      return null;
    }
    final names = _names(equation);
    final free = names.difference(known);
    // An x that has a value is asked for all the same.
    final told = RegExp('[<>≤≥]').hasMatch(range);
    final x = told
        ? _names(range).intersection(names).firstOrNull
        : free.length == 1
            ? free.single
            : names.contains('x')
                ? 'x'
                : null;
    if (x == null || !told && free.any((n) => n != x)) return null;
    final limits = _limitsOf(range, x);
    return limits == null ? null : 'solvewithin($equation, $limits)';
  }

  /// `0 <= x <= 2pi` for `0 and 2pi` or `[0, 2pi]`
  static String? _limitsOf(String range, String x) {
    final span = RegExp(r'^([\[(\]])\s*([^,;]+?)\s*[,;]\s*([^,;]+?)\s*([\])\[])$').firstMatch(range) ??
        RegExp(r'^()(\S.*?)\s+(?:and|und|et|y|to|bis|à|a|hasta)\s+(\S.*?)()$').firstMatch(range);
    if (span != null) {
      final closed = span[1]!.isEmpty;
      return '${span[2]} ${closed || span[1] == '[' ? '<=' : '<'} $x '
          '${closed || span[4] == ']' ? '<=' : '<'} ${span[3]}';
    }
    return RegExp('[<>≤≥]').hasMatch(range) && _names(range).contains(x)
        ? range
        : null;
  }

  /// `solve x^2 = 4 for x`, `factor x^2 - 1`, `derivative of x^3`
  String? _command(String text) {
    final fractions = RegExp(
            r'^(?:partial\s*fractions?(?:\s+(?:decomposition|expansion))?|'
            r'partialbruch(?:zerlegung|entwicklung)?|partialbrüche|'
            r'd[ée]composition\s+en\s+[ée]l[ée]ments\s+simples|'
            r'(?:descomposici[óo]n\s+en\s+)?fracciones\s+(?:parciales|simples))'
            r'\s*(?:(?:of|von|de|zu)\s+)?(\S.*)$',
            caseSensitive: false)
        .firstMatch(text);
    if (fractions != null) return 'apart(${_unwrapped(fractions[1]!)})';
    final m = RegExp(
            r'^(solve|factor|factorize|factorise|expand|simplify|diff|derive|'
            r'derivative|differentiate|inverse|determinant)\s+(?:of\s+)?(\S.*)$',
            caseSensitive: false)
        .firstMatch(text);
    if (m == null || functions.contains(m[1]) || known.contains(m[1])) {
      return null;
    }
    if (_isCall(text) || RegExp(r'^[=*/^+,)]').hasMatch(m[2]!)) return null;
    final name = m[1]!.toLowerCase();
    var body = m[2]!.trim();
    if (name == 'solve') {
      final target =
          RegExp(r'^(.+?)\s+for\s+([A-Za-z]\w*)$').firstMatch(body);
      if (target != null) body = '${target[1]}, ${target[2]}';
    }
    return '$name($body)';
  }

  /// Several equations at once, in any of the usual ways to write them.
  String? system(String text) {
    var body = text;
    List<String>? unknowns;
    final call = RegExp(r'^(?:solve|solvesys|linsolve|system)\s*\(').firstMatch(text);
    if (call != null) {
      if (_closing(text, call.end - 1) != text.length - 1) return null;
      body = text.substring(call.end, text.length - 1).trim();
    } else {
      body = text.replaceFirst(RegExp(r'^solve\s+(?=[^(\s])'), '');
      final target = RegExp(r'^(.+?)\s+for\s+([A-Za-z]\w*(?:\s*,\s*[A-Za-z]\w*)*)$')
          .firstMatch(body);
      if (target != null) {
        body = target[1]!;
        unknowns = _split(target[2]!, ',');
      }
    }
    var parts = [
      for (final p in _split(body, ',;'))
        ..._split(p.replaceAll(RegExp(r'\s+and\s+|\s*&&\s*'), ';'), ';')
    ];
    String inside(String s) => s.substring(1, s.length - 1);
    bool isList(String s) =>
        s.length > 2 &&
        '[{'.contains(s[0]) &&
        _closing(s, 0) == s.length - 1;
    if (parts.isNotEmpty && isList(parts.first)) {
      if (parts.length == 2 && isList(parts[1])) {
        unknowns = _split(inside(parts[1]), ',;');
      } else if (parts.length > 1) {
        unknowns = parts.sublist(1);
      }
      parts = _split(inside(parts.first), ',;');
    }
    // `solve(x + y = 3, x - y = 1, x, y)`
    final equations = parts.takeWhile((p) => !_isName(p)).toList();
    final rest = parts.sublist(equations.length);
    if (rest.isNotEmpty) unknowns ??= rest;
    if (equations.length < 2 || !equations.every(_isEquation)) return null;
    // `a = 2, b = 3` states values. `f(2)=3, …` is not solved here either.
    if (call == null &&
        equations.every((e) => RegExp(r'^[A-Za-z]\w*\s*=\s*[-\d./ ]+$').hasMatch(e))) {
      return null;
    }
    var names = unknowns ?? {for (final e in equations) ..._names(e)}.toList();
    if (unknowns == null) {
      if (names.length > equations.length) {
        names = names.where((n) => !known.contains(n)).toList();
      }
      names.sort();
    }
    if (names.isEmpty || !names.every(_isName)) return null;
    return 'linsolve(${equations.map(_between).join('; ')}, ${names.join(', ')})';
  }

  static bool _isName(String s) => RegExp(r'^[A-Za-z]\w*$').hasMatch(s);

  static bool _isEquation(String s) =>
      RegExp(r'(?<![<>=!≤≥])=(?!=)').allMatches(s).length == 1 &&
      !RegExp('[<>≤≥≠"\']|\\b(?:where|with|if|to)\\b').hasMatch(s);

  /// The letters and names like `x1` in [s] that are no function or constant.
  static Set<String> _names(String s) => {
        for (final m
            in RegExp(r'(?<![A-Za-z_])[A-Za-z]\d*(?![A-Za-z_\d]|\s*\()')
                .allMatches(s))
          if (!const {'e', 'i', 'E', 'I'}.contains(m[0])) m[0]!
      };

  // === Inside ==============================================================

  /// `10 choose 3`
  String _between(String text) {
    const operand = r'(\d+|[A-Za-z]\w*|\([^()]*\))';
    return text.replaceAllMapped(
        RegExp('$operand\\s+(choose|nCr|nPr)\\s+$operand'),
        (m) => '${m[2] == 'nPr' ? 'nPr' : 'nCr'}'
            '(${_unwrapped(m[1]!)}, ${_unwrapped(m[3]!)})');
  }

  /// Other names, and arguments that can be left out.
  String _calls(String text) {
    final out = StringBuffer();
    var from = 0;
    for (final m in RegExp(r'(?<![\w.\\])([A-Za-z]\w*)\s*\(').allMatches(text)) {
      if (m.start < from) continue;
      final typed = m[1]!;
      if (functions.contains(typed)) continue;
      final close = _closing(text, m.end - 1);
      if (close < 0) break;
      final name = _renamed[typed] ?? _renamed[typed.toLowerCase()] ?? typed;
      final args = _split(text.substring(m.end, close), ',');
      final call = _call(typed, name, args);
      if (call == null) continue;
      out
        ..write(text.substring(from, m.start))
        ..write(call);
      from = close + 1;
    }
    return from == 0 ? text : '$out${text.substring(from)}';
  }

  String? _call(String typed, String name, List<String> args) {
    if (args.isEmpty) return null;
    String of(String name, List<String> args) =>
        '$name(${args.map(_calls).join(', ')})';
    switch (name) {
      // `diff(1)` names nothing to derive by and stays a mistake.
      case 'diff' when args.length == 1 && _names(args[0]).isNotEmpty:
        return of(name, [args[0], _variable(args[0])]);
      case 'integrate'
          when args.length == 1 &&
              !args[0].contains(';') &&
              _names(args[0]).isNotEmpty:
        return of(name, [args[0], _variable(args[0])]);
      // `integrate(x^2, 0, 1)`
      case 'integrate'
          when args.length == 3 && !_isName(args[1]) && !args[1].startsWith('('):
        return of(name, [args[0], _variable(args[0]), args[1], args[2]]);
      case 'taylor' || 'series' when args.length == 1 && _names(args[0]).isNotEmpty:
        return of('taylor', [args[0], _variable(args[0]), '0', '5']);
      // `int(x)` cuts off the decimals.
      case 'int' when args.length > 1:
        return of('integrate', args);
      case 'limit' when args.length == 2:
        final arrow = RegExp('^([A-Za-z]\\w*)$_to(.+)\$');
        final first = arrow.firstMatch(args[0]);
        final last = arrow.firstMatch(args[1]);
        if (first != null) return of(name, [args[1], first[1]!, first[2]!]);
        if (last != null) return of(name, [args[0], last[1]!, last[2]!]);
        // `limit(1/x, 0)`
        return of(name, [args[0], _variable(args[0]), args[1]]);
      case 'factor' when typed == 'primefactors':
        return RegExp(r'^\d+$').hasMatch(args[0]) ? of(name, args) : null;
      case _ when _ofMatrix.contains(name):
        // `[[1, 2], [3, 4]]` as in other programs
        final rows = args.length == 1 &&
            args[0].startsWith('[[') &&
            _closing(args[0], 0) == args[0].length - 1;
        if (rows) return '$name(Matrix(${args[0]}))';
    }
    return name == typed ? null : of(name, args);
  }

  /// Whether [text] is one call and nothing else, `solve (x^2 = 4)`.
  static bool _isCall(String text) {
    final open = RegExp(r'^[A-Za-z]\w*\s*\(').firstMatch(text);
    return open != null && _closing(text, open.end - 1) == text.length - 1;
  }

  static String _unwrapped(String s) =>
      s.startsWith('(') && _closing(s, 0) == s.length - 1
          ? s.substring(1, s.length - 1).trim()
          : s;

  static int _closing(String s, int open) {
    var depth = 0;
    for (var i = open; i < s.length; i++) {
      if ('([{'.contains(s[i])) depth++;
      if (')]}'.contains(s[i]) && --depth == 0) return i;
    }
    return -1;
  }

  static List<String> _split(String s, String separators) {
    final out = <String>[];
    var depth = 0, from = 0;
    for (var i = 0; i < s.length; i++) {
      if ('([{'.contains(s[i])) depth++;
      if (')]}'.contains(s[i])) depth--;
      if (depth == 0 && separators.contains(s[i])) {
        out.add(s.substring(from, i).trim());
        from = i + 1;
      }
    }
    out.add(s.substring(from).trim());
    return out..removeWhere((p) => p.isEmpty);
  }
}

/// `minimum of …`, before anything is read more closely
final _equationWithin = RegExp(
    '^\\s*(solve\\s+|löse\\s+|résou(?:s|dre)\\s+|resuelve\\s+|resolver\\s+)?([^=<>≤≥]+=[^=<>≤≥]+?)\\s*'
    '$_part\\s*\$',
    caseSensitive: false);
final _onPart = RegExp('^(\\S.*?)\\s*$_part\\s*\$', caseSensitive: false);

/// `between 0 and 2pi`, `on [0, 2pi]`, `for 0 < x < 2`, `, x > 0`
const _part = r'(?:(?:,|;|\s(?:for|on|in|with|where|if|when|from|between|für|auf|im|in|mit|wenn|von|zwischen|'
    r'pour|sur|dans|avec|si|de|entre|para|en|con))\s*(?:the\s+)?(?:interval(?:l|le|o)?\s+)?)'
    r'((?:[-−\w.*/π°+]+\s*[<>≤≥]=?\s*)?[A-Za-z]\s*[<>≤≥]=?\s*[-−\w.*/π°+()]+'
    r'|[\[(\]][^\[\]=]+[\])\[]|[-−\w.*/π°+]+\s+(?:and|und|et|y|to|bis|à|a|hasta)\s+[-−\w.*/π°+]+)';
final _asksAboutCurve = RegExp(
    r'(?:^|\s)(?:roots?|zero|x-?\s?inter|nullst|racine|zéro|raíces|ceros|m[ií]n|m[aá]x|lowest|is|range|image|werte|rango|recorrido|asympt|asínt|p[ée]r[ií]od|symm|symétrie|simetr|parit|parid|intersec|schnitt|average|mean|mittel|durchschnitt|valeur|valor|degr|grad|diskrim|discrim|complet|ergänz|forme|for|find|determine|bestimme|trouve|halla|encuentra|nach|at|when|where|wann|wo|für|bei|wenn|pour|para|en|if|inver|umkehr|réciproque|fonction|función|'
    r'highest|tief|hoch|extrem|turning|stationary|vertex|scheitel|sommet|vértice|infle|'
    r"points?\s+(?:of|d)|puntos|wende|domain|domin|definitions|tangen|area\s+u|fläche\s+u|aire\s+s|área\s+b|area\s+|fläche\s+z|aire\s+e|área\s+e|arc\s*l|curve|bogenl|longueur|longitud|impli[cz]|^gradient|änderungsrate|taux|tasa|^dy|second|2nd|zweite|dérivée|segunda|third|3rd|dritte|tercera)",
    caseSensitive: false);

/// Questions about a function and the call that answers them.
const _curveWords = [
  (r'(?:complete|completing)\s+the\s+square|(?:vertex|completed\s+square)\s+form|quadratische\s+ergänzung|scheitelpunkt(?:s)?form|forme\s+canonique', 'vertexform'),
  (r'(?:real\s+)?(?:roots?|zeros|zeroes|x-?\s?intercepts?|nullstellen?|racines?|zéros|raíces|ceros)', 'roots'),
  (r'(?:second|2nd)\s+derivative|zweite\s+ableitung|dérivée\s+seconde|segunda\s+derivada', '2'),
  (r'(?:third|3rd)\s+derivative|dritte\s+ableitung|dérivée\s+troisième|tercera\s+derivada', '3'),
  (r'(?:local\s+|global\s+)?(?:minimum|minima|min|lowest\s+point)|tiefpunkte?|mínimo', 'minpoint'),
  (r'(?:local\s+|global\s+)?(?:maximum|maxima|max|highest\s+point)|hochpunkte?|máximo', 'maxpoint'),
  (r'extrema|extremums?|extremes|(?:extreme|turning|stationary)\s+points?|vertex|scheitel(?:punkt)?|extrempunkte?|extremstellen?|sommet|vértice|extremos', 'extrema'),
  (r"inflection\s+points?|points?\s+of\s+inflection|wendepunkte?|wendestellen?|points?\s+d['’]inflexion|puntos?\s+de\s+inflexión", 'inflection'),
  (r'inverse(?:\s+function)?|umkehrfunktion|(?:fonction\s+)?réciproque|(?:función\s+)?inversa', 'inversefunction'),
  (r'intersections?(?:\s+points?)?|points?\s+of\s+intersection|schnittpunkte?|intersección', 'intersection'),
  (r'(?:average|mean)(?:\s+value)?|mittelwert|durchschnitt|valeur\s+moyenne|valor\s+medio', 'average'),
  (r'degree|grad|degré|grado', 'degree'),
  (r'(?:value\s+)?range|image|wertebereich|wertemenge|ensemble\s+image|rango|recorrido', 'valuerange'),
  (r'(?:horizontal\s+|vertical\s+|oblique\s+)?asymptotes?|asymptoten?|asíntotas?', 'asymptotes'),
  (r'(?:fundamental\s+)?period|periode|période|período|periodo', 'period'),
  (r'symmetry|parity|symmetrie|symétrie|parité|simetría|paridad', 'symmetry'),
  (r'discriminant|diskriminante|discriminante', 'discriminant'),
  (r'domain|definitionsbereich|definitionsmenge|domaine(?:\s+de\s+définition)?|dominio', 'domain'),
  (r'(?:equation\s+of\s+(?:the\s+)?)?tangent(?:\s+line)?|tangente', 'tangent'),
  (r'area\s+under(?:\s+(?:the\s+)?(?:curve|graph))?|fläche\s+unter|aire\s+sous|área\s+bajo', 'area'),
];
