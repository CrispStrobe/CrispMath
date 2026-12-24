// lib/utils/step_latex.dart
//
// Draws the notation of the step engine: `d/dx[x^2]`, `∫ x dx`, `ln|x|`,
// `x = {2, 3}`, `y''`. The rest of an expression is drawn by [formulaLatex].

import 'formula_latex.dart';

/// LaTeX for [source], or null if it is a sentence or cannot be read.
String? stepLatex(String source) {
  final drawn = <String>[];
  // One letter that no formula contains stands for a part already drawn.
  String part(String latex) {
    drawn.add(latex);
    return ' ${String.fromCharCode(0x4e00 + drawn.length - 1)} ';
  }

  var text =
      source.trim().replaceFirst(RegExp(r'^\+\s*'), '').replaceAll('÷', '/');
  if (text.isEmpty) return null;

  // Both roots: `x = {2, 3}` and `x = 2  or  x = 3`.
  text = text
      .replaceAllMapped(
          RegExp(r'^(\w+) = \{([^{}]*)\}$'),
          (m) => _split(m[2]!).map((v) => '${m[1]} = $v').join(',  '))
      .replaceAll(RegExp(r'\s+or\s+'), ',  ');

  while (true) {
    final at = RegExp(r'd/d([A-Za-z]\w*)\[|∫').firstMatch(text);
    if (at == null) break;
    if (at[1] != null) {
      final end = _closing(text, at.end - 1);
      if (end < 0) return null;
      final inner = stepLatex(text.substring(at.end, end));
      if (inner == null) return null;
      text = text.replaceRange(at.start, end + 1,
          part('\\frac{d}{d${at[1]}}\\left[$inner\\right]'));
    } else {
      final end = _differential(text, at.end);
      if (end == null) return null;
      final inside = text.substring(at.end, end.start).trim();
      var inner = inside.isEmpty ? '' : stepLatex(inside);
      if (inner == null) return null;
      if (_isSum(inside)) inner = '\\left($inner\\right)';
      text = text.replaceRange(
          at.start, end.end, part('\\int $inner\\,d${end[1]}'));
    }
  }

  text = text
      .replaceAllMapped(
          RegExp(r"([A-Za-z])('+)"), (m) => part('${m[1]}${m[2]}'))
      .replaceAllMapped(RegExp(r'\|([^|]+)\|'), (m) => '(abs(${m[1]}))')
      .replaceAllMapped(RegExp(r'\bC(\d)\b'), (m) => 'C_${m[1]}');
  // Three words in a row are no formula.
  if (RegExp(r'[A-Za-z]{2,} [A-Za-z]{2,} [A-Za-z]{2,}').hasMatch(text)) {
    return null;
  }
  final latex = formulaLatex(_tidy(text));
  return latex
      // `2x` is easier to read than `2 · x`.
      ?.replaceAll(RegExp(r'(?<=\d) ?\\cdot (?=[a-z]|\\(?!frac)[a-z])'), r'\,')
      .replaceAllMapped(RegExp('[\u4e00-\u9fff]'),
          (m) => drawn[m[0]!.codeUnitAt(0) - 0x4e00]);
}

/// Without the brackets that a program needs and a reader does not:
/// `(x)^(3)` is `x^3`, `2·x + (-4)` is `2·x - 4`.
String _tidy(String text) {
  // Not the brackets of a function call.
  const start = r'(?<![\w)\]])';
  final rules = <(RegExp, String Function(Match))>[
    (RegExp('$start\\(\\s*([\\w.\u4e00-\u9fff]+)\\s*\\)(?!\\s*[\\w(])'),
      (m) => m[1]!),
    (RegExp(r'\(\(([^()]*(?:\([^()]*\)[^()]*)*)\)\)'), (m) => '(${m[1]})'),
    (RegExp('$start\\((\\w+\\([^()]*\\))\\)(?!\\^)'), (m) => m[1]!),
    (RegExp(r'\+\s*\(-([\w.]+(?:\([^()]*\))?)\)(?!\s*\^)'), (m) => '- ${m[1]}'),
    (
      RegExp(r'(?<=[\w)\u4e00-\u9fff]\s*)-\s*\(-([\w.]+(?:\([^()]*\))?)\)(?!\s*\^)'),
      (m) => '+ ${m[1]}'
    ),
  ];
  for (var before = ''; before != text;) {
    before = text;
    for (final (pattern, replace) in rules) {
      text = text.replaceAllMapped(pattern, replace);
    }
  }
  return text.replaceFirst(RegExp(r'^\s*\+\s*'), '');
}

/// The bracket that closes the one at [open], or -1.
int _closing(String text, int open) {
  var depth = 0;
  for (var i = open; i < text.length; i++) {
    if ('(['.contains(text[i])) depth++;
    if (')]'.contains(text[i]) && --depth == 0) return i;
  }
  return -1;
}

/// The ` dx` that ends the integral whose integrand begins at [from].
Match? _differential(String text, int from) {
  final pattern = RegExp(r'\s*d([a-z])\b(?!/)');
  var depth = 0;
  for (var i = from; i < text.length; i++) {
    if ('(['.contains(text[i])) depth++;
    if (')]'.contains(text[i])) depth--;
    if (depth == 0 && (text[i] == ' ' || i == from)) {
      final match = pattern.matchAsPrefix(text, i);
      if (match != null) return match;
    }
  }
  return null;
}

bool _isSum(String text) {
  var depth = 0;
  for (var i = 0; i < text.length; i++) {
    if ('(['.contains(text[i])) depth++;
    if (')]'.contains(text[i])) depth--;
    if (depth == 0 && i > 0 && '+-'.contains(text[i])) return true;
  }
  return false;
}

/// [list] at its commas outside brackets.
List<String> _split(String list) {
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
