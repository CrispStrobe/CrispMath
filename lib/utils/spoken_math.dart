// lib/utils/spoken_math.dart
//
// Sums as people say them, in the four languages of the app: `15% off 80`,
// `half of 30`, `square root of 2`, `die Wurzel aus 2`, `3 fois 4`. They become
// ordinary input; everything else stays as it is.

import '../engine/calc/calc_convert.dart' show hasMeaning;
import '../engine/calc/calc_units.dart';
import '../engine/currency_evaluator.dart';
import 'everyday_questions.dart';
import 'local_words.dart';

const _l = 'A-Za-zÀ-ÖØ-öø-ÿ';
RegExp _word(String words) =>
    RegExp('(?<![$_l\\d_])(?:$words)(?![$_l\\d_(])', caseSensitive: false);

/// Words that make a text worth reading. Most input has none.
final _worth = _word(
    'plus|más|minus|moins|menos|times|multiplied|mal|fois|por|divided|geteilt|'
    'divisé|dividido|entre|power|hoch|puissance|elevado|squared|cubed|quadrat|'
    'carré|cuadrado|cube|cubo|root|quadratwurzel|wurzel|racine|raíz|raiz|half|hälfte|moitié|mitad|'
    r'double|triple|dreifache|twice|doppelte|percent|prozent|pourcent|cent|ciento|off|on|auf|'
    'rabatt|von|de|average|mean|median|sum|durchschnitt|mittelwert|summe|'
    'moyenne|somme|promedio|media|suma|what|how|calculate|compute|wie|was|combien|'
    'cuánto|cuanto|third|quarter|drittel|viertel|tiers|quart|tercio|cuarto');
final _money = RegExp(
    r'^(.*[\d.)]\s*)([A-Za-z]{3})(\s+(?:to|in|as|nach|en|à|a)\s+|\s*(?:->|→)\s*)([A-Za-z]{3})$');
final _warmth = RegExp(
    r'^\s*([-−+]?\d+(?:[.,]\d+)?)\s*°?\s*([FCKfck])(\s+(?:to|in|as|nach|en|à|a)\s+|\s*(?:->|→)\s*)°?\s*([FCKfck])(\s+to\s+\d{1,2}\s+(?:decimals?|digits?))?\s*$');

/// [source] with values in place of the names that have one, for a sentence
/// such as `2 weeks after start` or `price with 19% tax`.
String withValues(String source, Map<String, String> values) =>
    values.isEmpty
        ? source
        : plainValues(source.replaceAllMapped(
            RegExp(r'(?<![\w.\\])[A-Za-z_]\w*(?![\w(])'),
            (m) => values[m[0]] == null ? m[0]! : '(${values[m[0]]})'));

final _addedName = RegExp(r'([-+−])(\s*)([A-Za-z_]\w*)(?=\s*(?:$|[-+−)]))');

/// `price + 8%` for `price + tax`, where [percents] has `tax` as `8%`.
String withPercentages(String source, Map<String, String> percents,
        [void Function(String name)? onUse]) =>
    source.replaceAllMapped(_addedName, (m) {
      final percent = percents[m[3]];
      final left = source.substring(0, m.start);
      if (percent == null ||
          left.trim().isEmpty ||
          // `tax + fee`: both are rates.
          RegExp(r'^[\s(]*\d+(?:\.\d+)?\s*%').hasMatch(left) ||
          percents.containsKey(
              RegExp(r'^[\s(]*([A-Za-z_]\w*)').firstMatch(left)?[1])) {
        return m[0]!;
      }
      onUse?.call(m[3]!);
      return '${m[1]}${m[2]}$percent';
    });

/// `(80 EUR)` as `80 EUR`: brackets around a single value
String plainValues(String source) => source.replaceAllMapped(
    RegExp(r'(?<![\w)])\((\d{4}-\d\d-\d\d|[\d.]+(?: ?[A-Za-zµ°€$£][\w°²³/^]*)?)\)(?!\s*[\^²³!(\w])'
        r'|(?<![\w)])\((\d{4}-\d\d-\d\d|[\d.]+(?: ?[A-Za-zµ°€$£][\w°²³/^]*)?)\)(?=\s+[a-z]{2})'),
    (m) => m[1] ?? m[2]!);

/// `gas 45 L * 1.75 €/L` without the words before the amount, or null if there
/// are none. Only before an amount with a unit or a currency: `sqt 9` is a
/// misspelling. [isKnown] tells words that mean something.
String? withoutAmountLabel(String source, bool Function(String) isKnown) {
  // `exam 1: 78`, `Mon: 3.5 h`
  final named = RegExp('^\\s*[$_l][$_l\\d .]{1,30}:\\s+([\$€£¥]?\\s?\\d(?:[^:=]*|\\d?:\\d\\d))\$').firstMatch(source);
  if (named != null &&
      // `prime factors: 60` asks for something.
      !_word('sqrt|sin|cos|tan|log|ln|gcd|lcm|hex|bin|binary|octal|roman|factor|factors|prime|'
              'factorial|ratio|round|abs|solve|convert|primfaktoren|binär|römisch|verhältnis')
          .hasMatch(source)) {
    return named[1];
  }
  final m = RegExp('^\\s*((?:[$_l]{2,}\\s+)+)([\$€£¥]?\\s?\\d.*)\$').firstMatch(source);
  if (m == null || !RegExp('\\d\\s?[$_l\$€£¥°]|[\$€£¥]').hasMatch(m[2]!)) return null;
  return m[1]!.trim().split(RegExp(r'\s+')).any((w) => isKnown(w) || _worth.hasMatch(w))
      ? null
      : m[2];
}

final _labelledTerm = RegExp(
    '^((?:[$_l]{2,}\\s+)*)'
    '([\$€£¥]?\\s?\\d+(?:\\.\\d+)?(?:\\s?(?:%|[\$€£¥]|EUR|USD|GBP|CHF|kg|g|km|m|h|min|l|L|kcal|kWh))?)\$');

/// `850 + 60` for `rent 850 + electricity 60`, or null. At least two of the
/// terms have a name, and no name means anything to [isKnown].
String? withoutTermLabels(String source, bool Function(String) isKnown) {
  final terms = source.trim().split(RegExp(r'\s*[+−-]\s+|\s+[+−-]\s*'));
  final signs = RegExp(r'\s*([+−-])\s+|\s+([+−-])\s*').allMatches(source.trim()).toList();
  if (terms.length < 2) return null;
  var named = 0;
  final out = StringBuffer();
  for (final (i, term) in terms.indexed) {
    final m = _labelledTerm.firstMatch(term);
    if (m == null) return null;
    final words = m[1]!.trim();
    if (words.isNotEmpty) {
      if (words.split(RegExp(r'\s+')).any((w) => isKnown(w) || _worth.hasMatch(w))) return null;
      named++;
    }
    if (i > 0) out.write(' ${signs[i - 1][1] ?? signs[i - 1][2]} ');
    out.write(m[2]);
  }
  return named < 2 ? null : '$out';
}

/// `180 € / 4 nights`: what is counted, in a product or quotient, is left out.
/// [isKnown] tells names and units.
String withoutCounted(String source, bool Function(String) isKnown) =>
    RegExp(r'[*/×÷]').hasMatch(source)
        ? source.replaceAllMapped(
            RegExp(r'(?<=(?<![A-Za-z_\d.])\d+(?:\.\d+)?)\s+([^\W\d_][A-Za-zÀ-ÿ]{2,})(?=\s*(?:[*/×÷]|$))'),
            (m) => isKnown(m[1]!) || isUnitWord(m[1]!) ? m[0]! : '')
        : source;

/// `7 h + 2 h` for `7 h + 2 h break`: a word after an amount says what it is
/// for. [isKnown] tells names and units.
String withoutRemarks(String source, bool Function(String) isKnown) =>
  source.replaceAllMapped(
      RegExp('((?<![A-Za-z_\\d.])\\d+(?:\\.\\d+)?\\s?(?:([$_l]{1,4})|[\$€£¥])|[\$€£¥]\\d+(?:\\.\\d+)?)'
          '\\s+([$_l]{3,})(?=\\s*(?:[-+*/×÷)]|\$))'),
      (m) => m[2] != null && !isKnown(m[2]!) ||
              // `0.75 as fraction`, `3/8 in decimal`: no attosecond, no inch
              const {'as', 'in', 'to', 'at', 'a', 'of', 'en', 'im', 'by', 'mal'}.contains(m[2]) ||
              isKnown(m[3]!) ||
              isUnitWord(m[3]!) ||
              const {'per', 'pro', 'each', 'off', 'left', 'later', 'ago'}.contains(m[3]!.toLowerCase())
          ? m[0]!
          : m[1]!);

const _operand = r'(\d+(?:[.,]\d+)*%?|[A-Za-z]\w*|\([^()]*\))';
const _of = r'(?:of|von|vom|aus|der|de|del|du|des)';

String _to(String word) => word.trim() == 'in' ? 'in' : 'to';

/// `half a cup`, `an hour and a half`, `eine halbe Stunde`, `une demi-heure`,
/// `medio litro` with their numbers: as units know them.
String _halves(String source, Set<String> known) {
  if (!_half.hasMatch(source) || _half.allMatches(source).any((m) => known.contains(m[0]))) {
    return source;
  }
  RegExp re(String s) => RegExp('(?<![$_l\\d_.])$s', caseSensitive: false);
  // `three quarters of 80`, `drei Viertel von 80`, `trois quarts d'heure`
  source = source.replaceAllMapped(_severalParts, (m) {
    int at(List<String> names, String s) =>
        names.indexWhere((n) => n.split('|').contains(s.toLowerCase()));
    final whole = (m[3] ?? '').trim().isEmpty;
    // `5 quarts in L` are no quarters.
    if (int.tryParse(m[1]!) != null && whole) return m[0]!;
    final n = int.tryParse(m[1]!) ?? at(_partCounts, m[1]!) + 2;
    final fraction = '$n/${at(_parts, m[2]!) + 3}';
    return m[4] != null ? '$fraction ' : whole ? fraction : '$fraction * ';
  });
  const small = ['one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten'];
  String number(String s) {
    final at = small.indexOf(s.toLowerCase());
    return at >= 0 ? '${at + 1}' : int.tryParse(s) == null ? '1' : s;
  }

  return source
      // `2 and a half hours`, `an hour and a half`, `2 heures et demie`
      .replaceAllMapped(re('(\\d+|an?|${small.join('|')})\\s+and\\s+a\\s+(half|quarter)(?:\\s+(?=[$_l]{2})|\\s*\$)'),
          (m) => '${number(m[1]!)}.${m[2]!.toLowerCase() == 'half' ? '5' : '25'} ')
      .replaceAllMapped(
          re('(\\d+|an?|une?|${small.join('|')})\\s+([$_l]{3,})\\s+(?:and\\s+a\\s+(half|quarter)|et\\s+demie?|y\\s+medi[ao])(?![$_l])'),
          (m) => '${number(m[1]!)}.${m[3]?.toLowerCase() == 'quarter' ? '25' : '5'} ${m[2]}')
      .replaceAllMapped(re('(half|(?:a\\s+)?quarter)\\s+(?:of\\s+)?an?\\s+(?!(?:million|billion|trillion|dozen)(?![$_l]))(?=[$_l]{2})'),
          (m) => m[1]!.toLowerCase() == 'half' ? '0.5 ' : '0.25 ')
      .replaceAll(re('(?:anderthalb|eineinhalb)\\s+(?=[$_l]{3})'), '1.5 ')
      .replaceAll(
          re('(?:(?:eine[rs]?|ein|une?)\\s+)?(?:halbe[rsn]?\\s+|demie?[- ]|medi[ao]\\s+(?=litro|hora|kilo|metro))(?=[$_l]{3})'),
          '0.5 ');
}

const _partCounts = [
  'two|zwei|deux|dos', 'three|drei|trois|tres', 'four|vier|quatre|cuatro', //
  'five|fünf|cinq|cinco', 'six|sechs|seis', 'seven|sieben|sept|siete',
];
const _parts = [
  'thirds|drittel|tiers|tercios', 'quarters|fourths|viertel|quarts|cuartos', //
  'fifths|fünftel|cinquièmes|quintos', 'sixths|sechstel|sixièmes|sextos',
  'sevenths|siebtel|septièmes|séptimos', 'eighths|achtel|huitièmes|octavos',
];
final _severalParts = RegExp(
    '(?<![$_l\\d_.])(${_partCounts.join('|')}|\\d(?=\\s))[\\s-]?(${_parts.join('|')})(?![$_l])'
    "(?:(\\s+(?:of|von|der|des|de)\\s+(?=[\\d(\$€£])|\\s*\$)|((?:\\s+of)?\\s+(?:an?\\s+|de\\s+|d['’])?(?=[$_l]{2})))",
    caseSensitive: false);

final _sharedBy = RegExp(
    '((?<![\\d.])\\d[\\d.]*(?:\\s?[$_l€\$]+)?\\s*[/÷]\\s*)(?:(?:an?\\s+|one\\s+)?(half|third|quarter)|(${_partCounts.join('|')})[\\s-](${_parts.join('|')}))'
    r'(?:\s+(?:of\s+)?(?:an?\s+)?(\d+(?:\.\d+)?|million|billion|dozen))?(?=\s*(?:$|[-+*/)=]))',
    caseSensitive: false);

final _half = RegExp('half|${_parts.join('|')}|quarter|halbe[rsn]?|anderthalb|eineinhalb|demie?|medi[ao]', caseSensitive: false);

/// [source] with phrases as formulas. [known] are names with a value, which
/// are never taken for words.
String readPhrases(String source, {Set<String> known = const {}}) {
  if (source.length > 300) return source;
  // `2h15`, as a duration is written in French and on tickets
  if (!known.contains('h')) {
    source = source.replaceAllMapped(
        RegExp(r'(?<![\w.,])(\d{1,3})\s?h\s?([0-5]\d)(?:\s?(?:min|mn|m))?(?![\w.,])'),
        (m) => '${m[1]} h ${int.parse(m[2]!)} min');
  }
  // `1_000`, `x := 7`, `5 + 3 =`, `=5+3`
  // `y =` is a definition that is not finished.
  source = source
      .replaceFirst(
          RegExp(r'(?<!^\s*[A-Za-z]\w*(?:\([^()]*\))?)(?<=[\w)%!²³°])\s*=\s*$'), '')
      .replaceFirst(RegExp(r'^\s*=(?=\s*[\w(.√-])'), '')
      .replaceAll(RegExp(r'(?<=\d)_(?=\d{3}(?!\d))'), '')
      // `1'000'000`, as written in Switzerland
      .replaceAll(RegExp(r'''(?<=(?<![\d.])\d{1,3}(?:['’]\d{3})*)['’](?=\d{3}(?!\d|\s*["″]))'''), '')
      .replaceFirst(RegExp(r'(?<=^\s*[A-Za-z]\w*(?:\([^()]*\))?\s*):='), '=');
  // `0.(3)`: the digits in brackets repeat.
  source = source.replaceAllMapped(RegExp(r'(?<![\w.])(\d+)\.\((\d{1,12})\)(?![\w.(])'), (m) {
    final nines = '9' * m[2]!.length;
    return '(${BigInt.parse(m[1]!) * BigInt.parse(nines) + BigInt.parse(m[2]!)}/$nines)';
  });
  // `1/half a million`: what comes after the sign is one number.
  source = source.replaceAllMapped(_sharedBy, (m) {
    if (known.any((k) => k.length > 3 && m[0]!.contains(k))) return m[0]!;
    int at(List<String> names, String s) =>
        names.indexWhere((n) => n.split('|').contains(s.toLowerCase()));
    final one = m[2]?.toLowerCase();
    final part = one != null
        ? '1/${one == 'half' ? 2 : one == 'third' ? 3 : 4}'
        : '${at(_partCounts, m[3]!) + 2}/${at(_parts, m[4]!) + 3}';
    final of = switch (m[5]?.toLowerCase()) {
      null => '',
      'dozen' => ' * 12',
      'million' => ' * 10^6',
      'billion' => ' * 10^9',
      final number => ' * $number',
    };
    return '${m[1]}($part$of)';
  });
  source = readLocalWords(_halves(source, known), known: known);
  // Before `triple` is taken for the triple product
  source = source.replaceFirst(RegExp(r'^\s*triple\s+(?=[\d$€£][^,]*$)', caseSensitive: false), '3 * ');
  final question = readQuestion(source, known: known);
  // An answer in words is not to be read again.
  if (question != null && RegExp(r'^"[^"]*"$').hasMatch(question)) return question;
  if (question != null) source = question;
  // `3 5/8 in in mm`: the first is an inch.
  source = _mixedNumbers(source).replaceFirstMapped(
      RegExp(r'(?<=\d/\d+\)?) in(?= (?:in|to|as) )'), (_) => ' inch');
  if (_numberWord.hasMatch(source)) source = _countedWords(source, known);
  source = _smallCodes(source, known);
  // `0.125 as a fraction`
  source = source.replaceFirstMapped(
      RegExp(r'\s+(?:to|in|as|als|en|comme|como)\s+(?:an?\s+|une?\s+|einen?\s+|una?\s+)?'
          r'(?:fractions?|bruch|fracción|fraccion)\s*$', caseSensitive: false),
      (_) => ' to fraction');
  // `100 usd to eur`
  final money = _money.firstMatch(source);
  if (money != null) {
    final from = money[2]!.toUpperCase(), to = money[4]!.toUpperCase();
    final codes = CurrencyEvaluator.ratesPerUsd;
    if (codes.containsKey(from) &&
        codes.containsKey(to) &&
        !known.contains(money[2]) &&
        !known.contains(money[4])) {
      return '${money[1]}$from ${_to(money[3]!)} $to';
    }
  }
  // `72 F to C` is about the weather and not about farads and coulombs.
  final warmth = _warmth.firstMatch(source);
  if (warmth != null && !known.contains(warmth[2])) {
    String unit(String s) =>
        s.toUpperCase() == 'K' ? 'K' : '°${s.toUpperCase()}';
    return '${warmth[1]} ${unit(warmth[2]!)} ${_to(warmth[3]!)} '
        '${unit(warmth[4]!)}${warmth[5] ?? ''}';
  }
  if (!_worth.hasMatch(source)) return source;
  if (_worth.allMatches(source).any((m) => known.contains(m[0]))) return source;

  var s = source;
  void say(String words, String formula) =>
      s = s.replaceAllMapped(_word(words), (_) => formula);
  void between(String words, String sign) => s = s.replaceAllMapped(
      RegExp('(?<=[\\w)%²³!°])\\s+(?:$words)\\s+(?=[-\\w(√])',
          caseSensitive: false),
      (_) => ' $sign ');

  // `what is love` has no answer here, `what is pi` has one.
  final about = RegExp('^\\s*what(?:\\s+is|\'s|’s)\\s+([$_l]+)\\s*\\?*\\s*\$',
          caseSensitive: false)
      .firstMatch(source);
  if (about != null && !hasMeaning(about[1]!)) return source;

  // `what % of 200 is 40` has a rule of its own.
  if (RegExp(r'^\s*(?:what|wie\s?viel|quel|qu[ée])\s+(?:%|percent|prozent|'
          r'pour\s?cent|por\s*ciento)',
          caseSensitive: false)
      .hasMatch(s)) {
    return source;
  }
  s = s
      .replaceFirst(
          RegExp(
              r"^\s*(?:what(?:\s+is|'s|’s)|how\s+much\s+is|calculate|compute|"
              r'was\s+ist|wie\s?viel\s+(?:ist|sind)|berechne|'
              r'combien\s+(?:font|fait)|calcule[rz]?|cu[áa]nto\s+(?:es|son)|'
              r'calcula)\s+(?:the\s+|die\s+|der\s+|das\s+|la\s+|le\s+|el\s+)?',
              caseSensitive: false),
          '')
      .replaceFirst(RegExp(r'\s*\?+\s*$'), '')
      .replaceFirst(
          RegExp(r'^\s*(?:the|die|der|das|la|le|el)\s+(?=[' '$_l' r']{4})',
              caseSensitive: false),
          '');

  s = s.replaceAllMapped(
      RegExp(
          r'(?<=[\d)])\s*(?:percent|per\s+cent|prozent|pour\s?cent|'
          r'por\s?ciento)(?![' '$_l' '])',
          caseSensitive: false),
      (_) => '%');
  const number = r'(\(?\d+(?:[.,]\d+)?\)?)\s*%';
  // `15% off 80`, `20% Rabatt auf 80`
  s = s.replaceAllMapped(
      RegExp(
          '$number\\s+(?:off(?:\\s+(?:of|from))?|discount\\s+on|rabatt\\s+auf|'
          'de\\s+r[ée]duction\\s+sur|de\\s+descuento\\s+(?:en|sobre))\\s+$_operand',
          caseSensitive: false),
      (m) => '(${m[2]} - ${m[1]}%)');
  s = s.replaceAllMapped(
      RegExp('$number\\s+(?:von|vom|de|del|du)\\s+(?=[\\w(])',
          caseSensitive: false),
      (m) => '${m[1]}% of ');

  final list = RegExp(
          '^\\s*(average|mean|median|sum|durchschnitt|mittelwert|summe|moyenne|'
          'médiane|somme|promedio|media|mediana|suma)\\s+$_of\\s+(.+)\$',
          caseSensitive: false)
      .firstMatch(s);
  if (list != null) {
    final items = list[2]!
        .split(RegExp(r'\s*[,;]\s*(?:(?:and|und|et|y)\s+)?|\s+(?:and|und|et|y)\s+'));
    if (items.length > 1 && items.every((i) => i.trim().isNotEmpty)) {
      final name = switch (list[1]!.toLowerCase()) {
        'median' || 'médiane' || 'mediana' => 'median',
        'sum' || 'summe' || 'somme' || 'suma' => 'sum',
        _ => 'mean',
      };
      // `sum(a, b, c, d)` would be one over an index.
      return name == 'sum' ? items.join(' + ') : '$name(${items.join(', ')})';
    }
  }

  s = s
      .replaceAllMapped(
          RegExp(
              '(?:cube\\s+root|kubikwurzel|dritte\\s+wurzel|racine\\s+cubique|'
              'ra[íi]z\\s+c[úu]bica)\\s+(?:$_of\\s+$_operand|(\\d+(?:\\.\\d+)?))',
              caseSensitive: false),
          (m) => 'cbrt(${m[1] ?? m[2]})')
      .replaceAllMapped(
          RegExp(
              '(?<!\\d(?:st|nd|rd|th|te|e|\\.)\\s)(?:square\\s+root|root|quadratwurzel|wurzel|racine\\s+carrée|'
              'racine|ra[íi]z\\s+cuadrada|ra[íi]z)\\s+(?:$_of\\s+$_operand|(\\d+(?:\\.\\d+)?|(?<=[eé]\\s|\\broot\\s|l\\s)\\([^()]*\\)))',
              caseSensitive: false),
          (m) => 'sqrt(${m[1] ?? m[2]})');
  for (final (words, factor) in const [
    ('half|hälfte|moitié|mitad', '1/2'),
    ('triple|dreifache|das\\s+dreifache', '3'),
    ('double|twice|doppelte|das\\s+doppelte|doble', '2'),
    ('(?:a\\s+|one\\s+|ein\\s+|un\\s+)?(?:third|drittel|tiers|tercio)', '1/3'),
    ('(?:a\\s+|one\\s+|ein\\s+|un\\s+)?(?:quarter|viertel|quart|cuarto)', '1/4'),
  ]) {
    s = s.replaceAllMapped(
        RegExp(
            '(?<![$_l\\d_])(?:$words)\\s+(?:$_of\\s+(?=[\\w(])'
            '${factor == '2' || factor == '3' || words.startsWith('half') ? '|(?=[\\d(])' : ''})',
            caseSensitive: false),
        (_) => '$factor * ');
  }

  between(
      'to\\s+the\\s+power\\s+(?:of)?|hoch|(?:à\\s+la\\s+)?puissance|elevado\\s+a',
      '^');
  s = s.replaceAll('^ ', '^').replaceAll(' ^', '^');
  s = s
      .replaceAllMapped(
          RegExp(
              '(?<=[\\w)])\\s+(?:squared|zum\\s+quadrat|im\\s+quadrat|au\\s+carré|'
              'al\\s+cuadrado)(?![$_l])',
              caseSensitive: false),
          (_) => '^2')
      .replaceAllMapped(
          RegExp('(?<=[\\w)])\\s+(?:cubed|au\\s+cube|al\\s+cubo)(?![$_l])',
              caseSensitive: false),
          (_) => '^3');
  between(
      'divided\\s+by|geteilt\\s+durch|divisé\\s+par|dividido\\s+(?:por|entre)|entre',
      '/');
  between('times|multiplied\\s+by|mal|fois|multiplicado\\s+por|por', '*');
  between('plus|más', '+');
  between('minus|moins|menos', '-');
  s = s.replaceFirstMapped(
      RegExp(r'(?<=[\w)%])\s+(plus|más|minus|moins|menos|times|mal|fois)\s*$', caseSensitive: false),
      (m) => switch (m[1]!.toLowerCase()) {
            'plus' || 'más' => ' +',
            'times' || 'mal' || 'fois' => ' *',
            _ => ' -',
          });
  say('minus|moins|menos', '-');
  return s.replaceAll(RegExp(r'(?<=^|[(+*/-]\s?)-\s+(?=\d)'), '-');
}

final _smallCode = RegExp(
    r'(?<=\d\s?|\b(?:to|in|as|nach|en|à)\s)([a-z]{3})(?=\s*(?:[-+*/^)%,]|$|to\b|in\b))');

/// `12 eur + 19%` with the code as it is written, where a number or `in`
/// stands before it.
String _smallCodes(String s, Set<String> known) =>
    s.replaceAllMapped(_smallCode, (m) {
      final code = m[1]!.toUpperCase();
      return known.contains(m[1]) ||
              CalcUnits.byName(m[1]!) != null &&
                  CalcUnits.byName(m[1]!) != CalcUnits.byName(code) ||
              !CurrencyEvaluator.ratesPerUsd.containsKey(code)
          ? m[0]!
          : code;
    });

/// `3 1/2` is three and a half. Any other reading would be silent nonsense.
String _mixedNumbers(String s) => s.replaceAllMapped(
    RegExp(r'(?<![\w.,/^)\]])(\d+)\s+(\d+)\s*/\s*(\d+)(?![\w.,/^!]*[\d.^!/(])'),
    (m) => (int.tryParse(m[2]!) ?? 1) < (int.tryParse(m[3]!) ?? 0)
        ? '(${m[1]} + ${m[2]}/${m[3]})'
        : m[0]!);

const _countWords = [
  'zero|null|zéro|cero', 'one|eins|un|uno', 'two|zwei|deux|dos', //
  'three|drei|trois|tres', 'four|vier|quatre|cuatro', 'five|fünf|cinq|cinco',
  'six|sechs|seis', 'seven|sieben|sept|siete', 'eight|acht|huit|ocho',
  'nine|neun|neuf|nueve', 'ten|zehn|dix|diez', 'eleven|elf|onze',
  'twelve|zwölf|douze|doce',
];
const _tens = {
  'thirteen': 13, 'fourteen': 14, 'fifteen': 15, 'sixteen': 16, //
  'seventeen': 17, 'eighteen': 18, 'nineteen': 19, 'twenty': 20,
  'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60, 'seventy': 70,
  'eighty': 80, 'ninety': 90, 'zwanzig': 20, 'dreißig': 30, 'vierzig': 40,
  'fünfzig': 50, 'vingt': 20, 'trente': 30, 'veinte': 20, 'treinta': 30,
};
final _values = {
  for (final (i, words) in _countWords.indexed)
    for (final w in words.split('|')) w: i,
  ..._tens,
};
final _numberWord = _word(_values.keys.join('|'));

/// `two plus two` with digits; a word on its own, `null`, stays a name.
String _countedWords(String s, Set<String> known) {
  if (_numberWord.allMatches(s).any((m) => known.contains(m[0])) ||
      !s.trim().contains(' ')) {
    return s;
  }
  // `one third`, `ein Drittel` have a rule of their own.
  final fraction = RegExp(
      r'^\s+(?:third|quarter|half|drittel|viertel|tiers|quart|tercio|cuarto)',
      caseSensitive: false);
  final counted = s
      .replaceAllMapped(
          _numberWord,
          (m) => fraction.hasMatch(s.substring(m.end))
              ? m[0]!
              : '${_values[m[0]!.toLowerCase()]}')
      // `twenty five`, `twenty-five`
      .replaceAllMapped(
          RegExp(r'(?<!\d)([2-9]0)[ -]([1-9])(?!\d)'),
          (m) => RegExp('\\b${m[1]}[ -]${m[2]}\\b').hasMatch(s)
              ? m[0]!
              : '${int.parse(m[1]!) + int.parse(m[2]!)}');
  if (counted == s) return s;
  // `two hundred and five`, `three thousand two hundred`
  String and(String text, int unit, String word, int digits) =>
      text.replaceAllMapped(
          RegExp('(?<![\\d.])(\\d{1,4})\\s+(?:$word)(?:\\s+(?:and\\s+|und\\s+)?(\\d{1,$digits})(?![\\d.]))?(?![\\w])',
              caseSensitive: false),
          (m) => '${int.parse(m[1]!) * unit + int.parse(m[2] ?? '0')}');
  return and(and(and(counted, 100, 'hundred|hundert', 2), 1000,
      'thousand|tausend', 3), 1000000, 'million', 6);
}

/// Words that mean nothing here, `what is love`, `population of france`. A
/// product of them is no answer. Empty if there are none.
///
/// One such word next to a number or an operator may be a name, `rate * 5`.
List<String> unknownWords(String source, bool Function(String) isKnown) {
  final text = source.replaceAll(RegExp(r'"[^"]*"'), '');
  final out = <String>[];
  final words = RegExp('[$_l][$_l\\d_]*').allMatches(text).toList();
  bool unknown(Match m) =>
      m[0]!.length > 1 &&
      !isKnown(m[0]!) &&
      !(m.end < text.length && text[m.end] == '(');
  void add(Match m) {
    if (!out.contains(m[0])) out.add(m[0]!);
  }

  for (var i = 0; i + 1 < words.length; i++) {
    final a = words[i], b = words[i + 1];
    final gap = text.substring(a.end, b.start);
    if (gap.isEmpty || gap.trim().isNotEmpty) continue;
    // `amplitude sin(x)` is a product.
    final call = b.end < text.length && text[b.end] == '(';
    if (unknown(a) && (unknown(b) || a[0]!.length > 2 && !call)) add(a);
    if (unknown(b) && (unknown(a) || b[0]!.length > 2)) add(b);
  }
  // `days until 24`: the number belongs to the word.
  for (final m in words) {
    if (m[0]!.length > 2 &&
        unknown(m) &&
        RegExp(r'^ +\d').hasMatch(text.substring(m.end))) {
      add(m);
    }
  }
  // `5 for 3` is no product with a letter named for.
  // `x^2 for 0 < x < 3` has a range.
  if (out.isEmpty && !RegExp('[<>≤≥]').hasMatch(text)) {
    for (final m in RegExp(r'(?<=[\w)]\s+)(?:for|from|at|by|with)(?=\s+[\w(])').allMatches(text)) {
      add(m);
    }
  }
  return out;
}

/// `πr^2` as `pi*r^2`, for the algebra, which knows π by its name only.
String spellOutPi(String source) => source.replaceAllMapped('π', (m) {
      final before = source.substring(0, m.start);
      final after = source.substring(m.end);
      return '${RegExp(r'[\w)π]$').hasMatch(before) ? '*' : ''}pi'
          '${RegExp(r'^(?:\w|\s*\(|\s*[A-Za-z](?![A-Za-z]))').hasMatch(after) ? '*' : ''}';
    });

/// Two numbers with nothing between them, `3 4`; null if there are none.
(String, String)? numbersSideBySide(String source) {
  if (source.contains('[') || source.contains('"') || source.contains(r'\')) {
    return null;
  }
  final m = RegExp(r'(?<![\w.])(\d+(?:\.\d+)?)\s+(\d+(?:\.\d+)?)(?![\w.])')
      .firstMatch(source);
  return m == null ? null : (m[1]!, m[2]!);
}

/// What is wrong with the signs of [source] in the words of an error message:
/// `5 +* 3`, `2 +` and `1..2`. Null if nothing is.
String? operatorProblem(String source) {
  if (source.contains('"')) return null;
  final dots = RegExp(r'\d+(?:\.\d*)?\.\.+\d+').firstMatch(source);
  if (dots != null) return '${dots[0]} is not a number: check its separators';
  final s = source.replaceAll(r'\cdot', '*').replaceAll(r'\times', '*').trim();
  // `**` is a power and `//` a division; with a gap they are two signs.
  final pair = RegExp(r'([-+*/×÷^])\s*([/×÷^])|([-+/×÷^])\s*([*])|(\*)\s+(\*)').firstMatch(s);
  if (pair != null && pair[0] != '//') {
    final a = pair[1] ?? pair[3] ?? pair[5], b = pair[2] ?? pair[4] ?? pair[6];
    return 'nothing between $a and $b';
  }
  final end = RegExp(r'(?<=\S\s*)([-+*/×÷^])$').firstMatch(s);
  return end == null ? null : 'nothing after ${end[1]}';
}

/// `3 + 4i` with the `I` of the engine. An `i` with a value of its own, one
/// that is a counter, `sum(i, i, 1, 9)`, and the only unknown of an equation
/// stay letters.
String readImaginary(String source, {Set<String> known = const {}}) {
  final unit = RegExp(r'(?<![A-Za-z_.])i(?![A-Za-z_\d(])');
  if (known.contains('i') ||
      !unit.hasMatch(source) ||
      RegExp(r',\s*i\s*[,)]').hasMatch(source)) {
    return source;
  }
  if (RegExp(r'(?<![<>=!])=(?!=)').hasMatch(source) &&
      !RegExp(r'(?<![A-Za-z_])(?!(?:pi|e|i|E|I)(?![A-Za-z_]))[A-Za-z]\w*(?!\w|\()')
          .hasMatch(source)) {
    return source;
  }
  return source.replaceAll(unit, 'I');
}

final _constantBefore = RegExp(r'(?<![A-Za-z_])(?:pi|π|e|tau|phi)\s+$');

/// The sign that is missing before a value put in at [at]: `pi r` is `pi*(3)`,
/// while `pi (3)` would be pi to three digits.
String factorBefore(String text, int at) =>
    _constantBefore.hasMatch(text.substring(0, at)) ? '*' : '';
