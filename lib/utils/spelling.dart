// lib/utils/spelling.dart
//
// `sqt(9)`, `5 kilomters to miles`: what was probably meant. It is offered,
// never calculated without a word.

import '../engine/calc/calc_hint.dart' show withBrackets;
import '../engine/calc/calc_completion.dart';
import '../engine/calc/calc_units.dart';
import '../engine/symbolic_expr.dart';
import 'number_separators.dart' show commaIsDecimal;

/// Names from school and other languages that no typing mistake explains.
const _otherNames = {
  'cosine': 'cos', 'cosinus': 'cos', 'coseno': 'cos', //
  'sine': 'sin', 'sinus': 'sin', 'seno': 'sin',
  'tangent': 'tan', 'tangens': 'tan', 'tangente': 'tan',
  'squareroot': 'sqrt', 'root': 'sqrt', 'wurzel': 'sqrt', 'sqroot': 'sqrt',
  'racine': 'sqrt', 'raiz': 'sqrt', 'cuberoot': 'cbrt', 'power': 'pow',
  'logarithm': 'log', 'logarithmus': 'log', 'absolute': 'abs', 'betrag': 'abs',
  'fakultät': 'factorial', 'derivate': 'diff', 'derivative': 'diff',
  'derive': 'diff', 'ableitung': 'diff', 'integral': 'integrate',
};

/// The usual ones first: the first of the nearest wins.
final List<String> _functions = {
  'sqrt', 'sin', 'cos', 'tan', 'log', 'ln', 'abs', 'exp', 'round', 'max', //
  'min', 'mean', 'median', 'average', 'factorial', 'diff', 'integrate',
  'solve', 'limit', 'factor', 'expand', 'simplify', 'gcd', 'lcm', 'floor',
  'ceil', 'mod',
  ...kKnownFunctions.keys,
  ...functionNames,
}.where((name) => name != 'for' && name != 'if').toList();

const _words = [
  'average', 'median', 'derivative', 'integral', 'factorial', 'percent', //
  'percentage', 'square', 'squared', 'cubed', 'root', 'half', 'third',
  'quarter', 'twice', 'dollars', 'euros', 'pounds', 'today', 'tomorrow',
  'yesterday', 'until', 'between', 'divided', 'times', 'minus', 'plus',
  'fraction', 'binary', 'decimal', 'solve', 'simplify', 'factor', 'expand',
  'integrate', 'limit', 'radius', 'circle', 'sphere', 'triangle', 'volume',
  'weeks', 'months', 'convert',
];

final List<String> _units = [
  for (final long in const [
    'meters', 'meter', 'metres', 'metre', 'grams', 'gram', 'liters', 'liter', //
    'litres', 'litre', 'watts', 'watt', 'bytes', 'joules',
  ])
    for (final prefix in const ['', 'kilo', 'centi', 'milli', 'mega', 'giga'])
      '$prefix$long',
  for (final name in CalcUnits.longNames) name,
];

/// Changes from [a] to [b]: a letter too many, missing, wrong, or two swapped;
/// [limit] + 1 if there are more.
int _changes(String a, String b, int limit) {
  if ((a.length - b.length).abs() > limit) return limit + 1;
  var before = <int>[], row = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      final same = a[i - 1] == b[j - 1];
      var cost = row[j - 1] + (same ? 0 : 1);
      if (row[j] + 1 < cost) cost = row[j] + 1;
      if (next[j - 1] + 1 < cost) cost = next[j - 1] + 1;
      if (i > 1 &&
          j > 1 &&
          a[i - 1] == b[j - 2] &&
          a[i - 2] == b[j - 1] &&
          before[j - 2] + 1 < cost) {
        cost = before[j - 2] + 1;
      }
      next.add(cost);
    }
    before = row;
    row = next;
  }
  return row.last;
}

String? _nearest(String word, Iterable<String> names) {
  final typed = word.toLowerCase();
  if (typed.length < 3) return null;
  final limit = typed.length < 6 ? 1 : 2;
  String? best;
  var least = limit + 1;
  for (final name in names) {
    if (name.length < 2 || name[0].toLowerCase() != typed[0]) continue;
    final n = _changes(typed, name.toLowerCase(), limit);
    if (n < least && n > 0) {
      best = name;
      least = n;
    }
  }
  return best;
}

/// [expression] with the name that [error] complains about put right, or null
/// if nothing is close enough. [own] are functions that the person defined.
String? correctedInput(String expression, String error,
    {Iterable<String> own = const [], bool decimalComma = false}) {
  // `1,000 + 5`: who writes 0.5 with a point means a thousand.
  final unclear =
      RegExp(r'^Error: (\d{1,3},\d{3}) is ambiguous: write (\S+) or (\S+)$')
          .firstMatch(error);
  if (unclear != null) {
    return expression.replaceAllMapped(
        RegExp(r'(?<![\w.,])\d{1,3},\d{3}(?![\w.,])'),
        (m) => m[0]!.replaceAll(',', decimalComma ? '.' : ''));
  }
  final function = RegExp(r'^Error: unknown function (\S+)$').firstMatch(error)?[1];
  final words = function != null
      ? [function]
      : RegExp(r'^Error: unknown words: (.+)$').firstMatch(error)?[1]!.split(', ') ??
          [
            if (RegExp(r'^Error: unknown unit or format "(\w+)"$')
                    .firstMatch(error)?[1]
                case final word?)
              word
          ];
  if (words.isEmpty || words.length > 2) return null;
  var out = expression;
  for (final word in words) {
    final right = function != null
        ? _otherNames[word.toLowerCase()] ?? _nearest(word, [...own, ..._functions])
        : _nearest(word, [..._words, ..._units, ..._functions]);
    if (right == null) return null;
    final fixed = out.replaceAll(
        RegExp('(?<![\\p{L}\\d_])${RegExp.escape(word)}(?![\\p{L}\\d_])',
            unicode: true),
        right);
    if (fixed == out) return null;
    out = fixed;
  }
  return out;
}

/// `rent * 12` for `rnet * 12` where rent is one of the [own] names that have a
/// value and [unknown] has none. Null if nothing is close enough.
String? ownNameMeant(
    String expression, Iterable<String> unknown, Iterable<String> own) {
  final names = [
    for (final name in own)
      if (name.length > 2) name
  ];
  if (names.isEmpty) return null;
  var out = expression;
  for (final word in unknown) {
    // `x12` beside `x11` is one of a row and no slip.
    if (names.contains(word) || word.contains(RegExp(r'\d'))) continue;
    final right = _nearest(word, names);
    if (right == null) continue;
    out = out.replaceAll(
        RegExp('(?<![\\p{L}\\d_])${RegExp.escape(word)}(?![\\p{L}\\d_])',
            unicode: true),
        right);
  }
  return out == expression ? null : out;
}

final _pointed = RegExp(r'(?<![\w.,])[1-9]\d{0,2}\.\d{3}(?![\w.,])');

/// `1000 + 2500` for `1.000 + 2.500` where the comma is the decimal separator.
/// Nobody ends a decimal number with a zero, and no result does, so that one
/// such number is needed. Null if there is none.
String? pointedThousandsMeant(String expression) => commaIsDecimal &&
        _pointed.allMatches(expression).any((m) => m[0]!.endsWith('0'))
    ? expression.replaceAllMapped(_pointed, (m) => m[0]!.replaceAll('.', ''))
    : null;

/// `10000 * 3` for `10k * 3`, where [result] shows that k was read as an
/// unknown. Null if nothing looks like thousands or millions.
String? thousandsMeant(String expression, String result) {
  if (!RegExp(r'(?<![A-Za-z])[kKM](?![A-Za-z(])').hasMatch(result)) return null;
  final amounts = RegExp(r'(?<![\w.])(\d+(?:\.\d+)?)([kKM])(?![\w(^])');
  var found = false;
  final text = expression.replaceAllMapped(amounts, (m) {
    // `2k + 1` is algebra.
    found |= m[1]!.contains('.') || m[1]!.length > 1;
    final digits = m[1]!.split('.');
    final zeros = m[2] == 'M' ? 6 : 3;
    final decimals = digits.length == 1 ? '' : digits[1];
    if (decimals.length > zeros) return m[0]!;
    return '${digits[0]}$decimals${'0' * (zeros - decimals.length)}'
        .replaceFirst(RegExp(r'^0+(?=\d)'), '');
  });
  return found && !RegExp(r'[A-Za-z=]').hasMatch(text) ? text : null;
}

/// `cbrt(-8)` for `(-8)^(1/3)`, which has a [result] with an imaginary part.
String? realRootMeant(String expression, String result) {
  if (!RegExp(r'(?<![A-Za-z])[iI]\b').hasMatch(result)) return null;
  final m = RegExp(r'^\s*\(\s*[-−](\d+(?:\.\d+)?)\s*\)\s*\^\s*\(\s*1\s*/\s*(\d{1,2})\s*\)\s*$')
      .firstMatch(expression);
  if (m == null || int.parse(m[2]!).isEven) return null;
  return m[2] == '3' ? 'cbrt(-${m[1]})' : 'root(-${m[1]}, ${m[2]})';
}

/// `sin(30°)` for `sin(30)`, which was calculated in radians: whole tens and
/// the like are hardly ever meant that way. Null if nothing looks like it.
String? degreesMeant(String expression) {
  var found = false, other = false;
  final text = withBrackets(expression).replaceAllMapped(
      RegExp(r'(?<![A-Za-z])(sin|cos|tan|cot|sec|csc)\(([^()]*)\)'), (m) {
    final angle = int.tryParse(m[2]!.trim());
    if (angle != null && angle.abs() >= 15 && angle % 5 == 0) {
      found = true;
      return '${m[1]}(${m[2]!.trim()}°)';
    }
    other = true;
    return m[0]!;
  });
  return found && !other ? text : null;
}
