// lib/utils/result_latex.dart
//
// Draws a symbolic result as a formula: `x = {-sqrt(2), sqrt(2)}` with two
// indexed solutions, `x^3*ln(x)/3 - x^3/9 + C` with fractions. Numbers,
// quantities, dates and everything it is not sure of stay text.

import 'formula_latex.dart';
import '../engine/numeric_fallback.dart';
import 'result_style.dart';

const _functions = {
  'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'asin', 'acos', 'atan', 'sinh', //
  'cosh', 'tanh', 'asinh', 'acosh', 'atanh', 'ln', 'log', 'exp', 'sqrt',
  'cbrt', 'abs', 'sign', 'pi', 'oo', 'gamma', 'factorial', 'erf',
};

final RegExp _solution = RegExp('^([A-Za-z]|${_greek.join('|')}) (=|≈) (.+)\$');

const _greek = {'theta', 'alpha', 'beta', 'phi', 'omega', 'lambda'};

/// [list] at its commas, not at those of `max(x, y)`
List<String> _items(String list) {
  final out = <String>[];
  var depth = 0, from = 0;
  for (var i = 0; i < list.length; i++) {
    if (list[i] == '(') depth++;
    if (list[i] == ')') depth--;
    if (list[i] == ',' && depth == 0) {
      out.add(list.substring(from, i).trim());
      from = i + 1;
    }
  }
  return out..add(list.substring(from).trim());
}

/// LaTeX for [result], or null if plain text says it better.
String? resultLatex(String result, {String Function(String)? show}) {
  final text = result
      .trim()
      .replaceAll('²', '^2')
      .replaceAll('³', '^3')
      .replaceAll('∞', 'oo')
      // As it is typed.
      .replaceAll('log10(', 'log(');
  // Prime factors
  if (RegExp(r'^\d+(?:\^\d+)?(?:\*\d+(?:\^\d+)?)+$').hasMatch(text)) {
    return formulaLatex(text);
  }
  if (text.length > 600) return null;
  // `λ_1 = 3, v_1 = [1, 1]; …`
  if (text.startsWith('λ_1 = ')) {
    final pairs = <String>[];
    for (final pair in text.split('; ')) {
      final m = RegExp(r'^λ_(\d+) = (\S+), v_\d+ = \[(.+)\]$').firstMatch(pair);
      if (m == null) return null;
      String number(String s) => (show?.call(s) ?? s).replaceAll(',', '{,}');
      pairs.add('\\lambda_{${m[1]}}=${number(m[2]!)},\\;\\;v_{${m[1]}}='
          '\\begin{pmatrix}${m[3]!.split(', ').map(number).join(r' \\ ')}'
          '\\end{pmatrix}');
    }
    return pairs.join(r'\quad ');
  }
  // `dy/dx = -x/y`, `[2*x*y, x^2]`
  if (text.startsWith('dy/dx = ')) {
    final slope = formulaLatex(text.substring(8), textbook: true);
    return slope == null ? null : '\\frac{dy}{dx} = $slope';
  }
  if (RegExp(r'^\[[^\[\]]*\]$').hasMatch(text) &&
      RegExp(r'(?<![A-Za-z])[A-Za-df-hj-z](?![A-Za-z])').hasMatch(text)) {
    final items = [
      for (final item in _items(text.substring(1, text.length - 1)))
        formulaLatex(item, textbook: true)
    ];
    return items.contains(null) ? null : '\\left[${items.join(r',\;')}\\right]';
  }
  final places = _places(text);
  if (places == null && !_isSymbolic(text)) return null;

  String? draw(String part) {
    final latex = formulaLatex(
        part.replaceAllMapped(RegExp(r'\bC(\d)\b'), (m) => 'C_${m[1]}'),
        textbook: true);
    // Decimals look as they do in every other result.
    return latex
        // `y ≤ -1/4` with its sign before the fraction
        ?.replaceAllMapped(
            RegExp(r'(^|[=<>({,]|\\[lg]eq? ?|\\neq? ?)\\frac\{-(\d+)\}'),
            (m) => '${m[1]}-\\frac{${m[2]}}')
        .replaceAllMapped(
        RegExp(r'\d+\.\d+'),
        (m) => (show?.call(m[0]!) ?? m[0]!)
            .replaceAll(',', '{,}')
            .replaceAll(RegExp(r'\s'), r'\,'));
  }

  if (places != null) {
    final drawn = <String>[];
    for (final (kind, x, y) in places) {
      final (a, b) = (draw(x), draw(y));
      if (a == null || b == null) return null;
      drawn.add('${kind.isEmpty ? '' : '\\text{$kind }'}\\left($a,\\,$b\\right)');
    }
    return drawn.join(r',\quad ') + (text.endsWith('…') ? r',\;\ldots' : '');
  }

  // `x < -2 ∨ x > 2`
  if (RegExp('[∨∧∈]').hasMatch(text)) {
    final parts = <String>[];
    for (final part in text.split(RegExp(' ?[∨∧] ?'))) {
      final set = RegExp(r'^(\w+) ∈ ([ℝ∅])$').firstMatch(part);
      final latex = set == null
          ? draw(part)
          : '${set[1]}\\in ${set[2] == 'ℝ' ? r'\mathbb{R}' : r'\varnothing '}';
      if (latex == null) return null;
      parts.add(latex);
    }
    return parts.join(text.contains('∧') ? r'\;\land\;' : r'\;\lor\;') +
        _whole(text.split(RegExp(' ?[∨∧] ?')).last, 'x');
  }

  // `(x, y) = {(3, 4), (4, 3)}`
  final points = RegExp(r'^\((\w+(?:, \w+)*)\) (=|≈) \{(.+)\}$').firstMatch(text);
  if (points != null) {
    final names = points[1]!.split(', ');
    final drawn = <String>[];
    final all = splitList(points[3]!);
    for (final (i, point) in all.indexed) {
      final values = [
        for (final v in splitList(point.substring(1, point.length - 1))) draw(v)
      ];
      if (values.contains(null)) return null;
      drawn.add('\\left(${names.map((n) => '${n}_{${i + 1}}').join(',')}\\right)'
          '${points[2] == '=' ? '=' : r'\approx '}'
          '\\left(${values.join(r',\,')}\\right)');
    }
    return drawn.join(r',\quad ');
  }

  final solution = _solution.firstMatch(text);
  if (solution == null) {
    final drawn = draw(text);
    return drawn == null || !text.contains('≠') ? drawn : '$drawn${_whole(text, 'x')}';
  }
  final list = solution[3]!;
  final name = _greek.contains(solution[1]) ? formulaLatex(solution[1]!)! : solution[1]!;
  final sign = solution[2] == '=' ? '=' : r'\approx ';
  if (!list.startsWith('{') || !list.endsWith('}')) {
    if (list.contains(',')) return draw(text);
    final drawn = draw(list);
    return drawn == null ? null : '$name$sign$drawn${_whole(list, name)}';
  }
  var values = splitList(list.substring(1, list.length - 1));
  // Twelve digits each would fill the screen; the copied text has them.
  if (sign != '=' && values.length > 2) {
    values = [
      for (final v in values)
        v.replaceAllMapped(RegExp(r'\d+\.\d+(?![\de])'), (m) {
          final short = double.parse(m[0]!).toStringAsPrecision(8);
          return short.contains('e') ? m[0]! : '${num.parse(short)}';
        })
    ];
  }
  final drawn = [for (final v in values) v == '…' ? r'\ldots' : draw(v)];
  if (drawn.contains(null)) return null;
  final endless = values.contains('…') || _whole(list, name).isNotEmpty;
  return [
        for (final (i, v) in drawn.indexed)
          v == r'\ldots' ? v : '$name${endless ? '' : '_{${i + 1}}'}$sign$v'
      ].join(r',\quad ') +
      _whole(list, name);
}

/// `max (-1, 2), min (1, -2)` and `(0, 0), (2, 4)`; null if [text] is no such
/// list of points.
List<(String, String, String)>? _places(String text) {
  if (!RegExp(r'^(?:max |min )?\(').hasMatch(text)) return null;
  final out = <(String, String, String)>[];
  for (final part in splitList(text)) {
    if (part == '…') continue;
    final m = RegExp(r'^(max|min)? ?\((.+)\)$').firstMatch(part);
    final values = m == null ? const <String>[] : splitList(m[2]!);
    if (values.length != 2) return null;
    out.add((m![1] ?? '', values[0], values[1]));
  }
  return out;
}

/// Whether [result] says of itself what it is: `x = 2`, `min (2, -3)`. An
/// equals sign before it would only repeat one.
bool speaksForItself(String result) =>
    RegExp(r'^f\(-\w\) |^[A-Za-zλ]\w* [=≈<>≤≥≠∈] |^\S+ [<≤] [A-Za-z] [<≤] |^\(\w+(?:, \w+)+\) [=≈] ')
        .hasMatch(result) ||
    _places(result) != null;

/// Whether [result] is words, a time or lengths in several units, and no
/// formula: `forty-five`, `5:41 min/km`, `5 ft + 8.9 in`.
bool isPlainText(String result) {
  final text = result.trim();
  return RegExp(r'^[\p{L}]{2,}(?:[ -][\p{L}]{2,})+$', unicode: true).hasMatch(text) ||
      RegExp(r'^[\p{L}]{4,}$', unicode: true).hasMatch(text) && !_greek.contains(text) ||
      RegExp(r'^\d+:\d\d [a-z]').hasMatch(text) ||
      RegExp(r'^-?[\d.]+ [A-Za-zµ]+(?: \+ [\d.]+ [A-Za-zµ]+)+$').hasMatch(text);
}

/// `n ∈ ℤ` for the solutions of a periodic equation.
String _whole(String list, String unknown) {
  final n = RegExp(r'(?:\*|\b(?:30|45|60|72|90|120|180|360|720))([nkm])(?=$|[,}])').firstMatch(list)?[1];
  return n == null || n == unknown ? '' : '\\quad ($n\\in\\mathbb{Z})';
}

/// [list] at its commas outside brackets.
List<String> splitList(String list) {
  final parts = <String>[];
  var depth = 0, from = 0;
  for (var i = 0; i < list.length; i++) {
    if ('(['.contains(list[i])) depth++;
    if (')]'.contains(list[i])) depth--;
    if (list[i] == ',' && depth == 0) {
      parts.add(list.substring(from, i).trim());
      from = i + 1;
    }
  }
  return [...parts, list.substring(from).trim()];
}

/// Not a quantity (`5 km`, `9.81 m/s^2`), a date, a name or a sentence.
bool _isSymbolic(String text) {
  if (!RegExp('[A-Za-z]').hasMatch(text)) return false;
  if (double.tryParse(text) != null) return false;
  if (RegExp('["\'°µ€\$%:;\\[\\]]|\\d\\s+[A-Za-zµ]|\\b0[xbo]').hasMatch(text)) {
    return false;
  }
  if (!RegExp(r'[-+*/^=≈<>≤≥≠∈(]').hasMatch(text)) return false;
  return RegExp(r'[A-Za-z_][A-Za-z_0-9]*').allMatches(text).every((m) =>
      m[0]!.length == 1 ||
      _functions.contains(m[0]) ||
      _greek.contains(m[0]) ||
      RegExp(r'^[A-Za-z]_?\d$').hasMatch(m[0]!) ||
      // `1.5e` of `1.5e-7`
      m.start > 0 && RegExp(r'\d').hasMatch(text[m.start - 1]) &&
          RegExp(r'^[eE]\d*$').hasMatch(m[0]!));
}

/// `≈ -1.4142136, 1.4142136` below exact solutions or an exact constant.
/// Null if [result] has no roots, logarithms or π, or depends on a letter.
String? approximateLine(String result, ResultStyle style) {
  final match = RegExp(r'^[A-Za-z]\w* = (.+)$').firstMatch(result.trim());
  final text = match?[1] ?? result.trim();
  // `3/20` has an end as a decimal, `7/12` has none.
  final fraction = RegExp(r'^-?(\d+)/(\d+)$').firstMatch(text);
  if (fraction != null && text.length < 40) {
    final value = NumericFallbackEvaluator.evalNumeric(text);
    if (value == null || !value.isFinite) return null;
    var under = BigInt.parse(fraction[2]!);
    for (final p in [BigInt.two, BigInt.from(5)]) {
      while (under % p == BigInt.zero && under > BigInt.zero) {
        under ~/= p;
      }
    }
    final shown = style.format('$value');
    final ends = under == BigInt.one &&
        style.digits >= 12 &&
        style.decimalPlaces < 0 &&
        '$value'.length <= 13;
    return '${ends ? '=' : '≈'} ${style.show(shown)}';
  }
  if (text.length > 600 ||
      !RegExp(r'\b(?:sqrt|cbrt|ln|exp|asin|acos|atan|sinh?|cosh?|tanh?|a?sinh|a?cosh|atanh|pi)\b')
          .hasMatch(text)) {
    return null;
  }
  final list = text.startsWith('{') && text.endsWith('}');
  final short = ResultStyle(
      digits: style.digits < 8 ? style.digits : 8,
      grouping: style.grouping,
      decimalComma: style.decimalComma);
  final values = <String>[];
  var needed = false;
  for (final part
      in list ? splitList(text.substring(1, text.length - 1)) : [text]) {
    // Complex solutions have no single number.
    if (list && RegExp(r'\bi\b|\di\b').hasMatch(part)) continue;
    if (RegExp(r'[a-z]{2}').hasMatch(part)) needed = true;
    final value = NumericFallbackEvaluator.evalNumeric(
        part.replaceAll('²', '^2').replaceAll('³', '^3'));
    if (value == null || !value.isFinite) return null;
    values.add(short.show(short.format('$value')));
  }
  return !needed
      ? null
      : '≈ ${values.join(style.decimalComma ? '; ' : ', ')}';
}

/// How many letters wide [latex] is, roughly.
int latexWidth(String latex) => latex
    // As wide as the widest row
    .replaceAllMapped(
        RegExp(r'\\begin\{pmatrix\}(.*?)\\end\{pmatrix\}'),
        (m) => m[1]!.split(r'\\').fold(
            '', (widest, row) => row.length > widest.length ? row : widest))
    .replaceAllMapped(RegExp(r'\\frac\{([^{}]*)\}\{([^{}]*)\}'),
        (m) => m[1]!.length > m[2]!.length ? m[1]! : m[2]!)
    .replaceAll(
        RegExp(r'\\(?:left|right|frac|mathbb|sqrt|pi|lor|land|in|[,;])|[{}^_\\]'),
        'i')
    .replaceAll(RegExp('i{2,}'), 'i')
    .length;

/// [latex] in lines of at most [letters] letters where that is possible: a new
/// one begins before a sign, or after the comma between two solutions.
List<String> latexLines(String latex, int letters) {
  // `x ≈ -0.5 + 0.7i` stays in one piece if a line can hold it.
  final solutions = latex.split(r'\quad ');
  if (solutions.length > 1) {
    final lines = <String>[];
    for (final one in solutions) {
      if (lines.isNotEmpty &&
          latexWidth('${lines.last} $one') + 2 <= letters) {
        lines.last = '${lines.last}\\quad $one';
        // A little too wide only means a little smaller.
      } else if (latexWidth(one) <= letters * 1.15) {
        lines.add(one);
      } else {
        lines.addAll(latexLines(one, letters));
      }
    }
    return lines;
  }
  // The rows of a vector belong together.
  if (latex.contains(r'\begin')) return [latex];
  final pieces = <String>[];
  var depth = 0, from = 0;
  for (var i = 0; i < latex.length; i++) {
    final rest = latex.substring(i);
    if (rest.startsWith(r'\left')) {
      depth++;
      i += 5;
    } else if (rest.startsWith(r'\right')) {
      depth--;
      i += 6;
    } else if ('{(['.contains(latex[i])) {
      depth++;
    } else if ('})]'.contains(latex[i])) {
      depth--;
    } else if (depth == 0 && i > from) {
      if ('+-'.contains(latex[i]) &&
          !RegExp(r'(?:[=<>+\-,]|\\(?:approx|le|ge|ne|quad|in|;) ?)$')
              .hasMatch(latex.substring(0, i))) {
        pieces.add(latex.substring(from, i));
        from = i;
      }
    }
  }
  pieces.add(latex.substring(from));

  final lines = <String>[pieces.first];
  for (final piece in pieces.skip(1)) {
    final sum = piece.startsWith(RegExp('[+-]'));
    final joined = '${lines.last}$piece';
    if (latexWidth(joined) <= letters) {
      lines.last = joined;
    } else {
      // The empty group keeps the space after a leading sign.
      lines.add(sum ? '{}$piece' : piece);
    }
  }
  return lines;
}
