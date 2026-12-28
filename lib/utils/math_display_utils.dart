// lib/utils/math_display_utils.dart
// Shared utilities for mathematical expression formatting and display

import 'formula_latex.dart';
import 'latex_conversion_utils.dart';

class MathDisplayUtils {
  /// Converts mathematical expressions to LaTeX format for better rendering
  static String toLatexFormat(String expression) {
    String latex = expression;

    // Don't double-convert if already has LaTeX commands
    if (latex.contains(r'\')) {
      return latex;
    }
    final formula = formulaLatex(expression);
    if (formula != null) return formula;

    // The rest is for what the parser does not read, such as half an
    // expression. Convert mathematical constants first.
    latex = latex.replaceAllMapped(
        RegExp(r'(?<![A-Za-z_])(EulerGamma|pi|infinity|oo)(?![A-Za-z_])'),
        (m) => switch (m[1]) {
              'EulerGamma' => r'\gamma',
              'pi' => r'\pi',
              _ => r'\infty',
            });

    // Convert sqrt functions to LaTeX
    latex = latex.replaceAllMapped(RegExp(r'sqrt\(([^)]+)\)'), (match) {
      return r'\sqrt{' + match.group(1)! + r'}';
    });

    // Convert fractions (simple case a/b where a,b are simple expressions)
    latex = latex.replaceAllMapped(RegExp(r'\(([^)]+)\)/\(([^)]+)\)'), (match) {
      return r'\frac{' + match.group(1)! + r'}{' + match.group(2)! + r'}';
    });

    // Convert simple fractions like 1/2, x/3
    latex = latex.replaceAllMapped(
        RegExp(r'(?<![\w.^)}])([a-zA-Z0-9]+)/([a-zA-Z0-9]+)(?![\w.(^{])'),
        (match) {
      return r'\frac{' + match.group(1)! + r'}{' + match.group(2)! + r'}';
    });

    // Convert powers - handle both simple and complex
    latex = latex.replaceAllMapped(RegExp(r'([a-zA-Z0-9)]+)\^([a-zA-Z0-9]+)'),
        (match) {
      return match.group(1)! + r'^{' + match.group(2)! + r'}';
    });

    // Handle more complex powers with parentheses
    latex = latex.replaceAllMapped(RegExp(r'([a-zA-Z0-9)]+)\^\(([^)]+)\)'),
        (match) {
      return match.group(1)! + r'^{' + match.group(2)! + r'}';
    });

    // Convert common functions to upright text
    latex = latex.replaceAllMapped(
        RegExp(r'\b(sin|cos|tan|ln|log|exp|abs|gamma|lim|det)\b'), (match) {
      return r'\' + match.group(1)!;
    });

    // Convert multiplication symbols
    latex = latex.replaceAll('*', r'\cdot ');

    // Handle modulo
    latex = latex.replaceAll(' mod ', r' \bmod ');

    // Convert integrals
    latex = latex.replaceAllMapped(
        RegExp(r'integrate\(([^,]+),\s*([a-zA-Z])\)'), (match) {
      return r'\int ' + match.group(1)! + r' \, d' + match.group(2)!;
    });

    // Convert definite integrals
    latex = latex.replaceAllMapped(
        RegExp(r'integrate\(([^,]+),\s*\(([a-zA-Z]),\s*([^,]+),\s*([^)]+)\)\)'),
        (match) {
      return r'\int_{' +
          match.group(3)! +
          r'}^{' +
          match.group(4)! +
          r'} ' +
          match.group(1)! +
          r' \, d' +
          match.group(2)!;
    });

    // Convert limits
    latex = latex.replaceAllMapped(
        RegExp(r'limit\(([^,]+),\s*([a-zA-Z]),\s*([^)]+)\)'), (match) {
      return r'\lim_{' +
          match.group(2)! +
          r' \to ' +
          match.group(3)! +
          r'} ' +
          match.group(1)!;
    });

    return latex;
  }

  static final _drawn = RegExp(r'[\^/{\\√]|sqrt');
  static final _drawnWords = RegExp(
      r'^(?:Ans|pi|exp|ln|log|abs|integrate|(?:sq|cb)rt|a?(?:sin|cos|tan)h?)$');

  /// Whether [expression] has roots, powers or fractions, and no words, which
  /// would stand among them like products of letters.
  static bool isDrawnInput(String expression) {
    if (!_drawn.hasMatch(expression)) return false;
    final text = asText(expression);
    return RegExp(r'[A-Za-z]{2,}')
            .allMatches(text)
            .every((m) => _drawnWords.hasMatch(m[0]!)) &&
        formulaLatex(text) != null;
  }

  /// `x^{2}` and `\sqrt{2}` of the drawn input as they are typed elsewhere.
  static String asText(String expression) =>
      expression.contains(RegExp(r'\\|\^\{'))
          ? LatexConversionUtils.fromLatex(expression)
          : expression;

  /// Unified method for displaying expressions in history with proper LaTeX
  static String toHistoryDisplayLatex(String expression) {
    if (expression.isEmpty) return expression;

    String latex = expression;

    // If already contains LaTeX commands, just clean up
    if (latex.contains(r'\')) {
      // Clean up any malformed LaTeX
      latex = latex.replaceAll(r'\|', ''); // Remove cursor artifacts
    } else {
      // Apply full LaTeX conversion for plain text
      latex = toLatexFormat(latex);
    }
    // A bare `%` starts a comment and would hide the rest.
    return _uprightWords(latex.replaceAll(RegExp(r'(?<!\\)%'), r'\%'));
  }

  /// `nCr(10, 3)` in italics would be n times C times r. So are the names of
  /// functions upright, and units and words, which stand between spaces.
  static String _uprightWords(String latex) => latex
      // `Größe`, whose accents would be drawn over an italic letter
      .replaceAllMapped(
          RegExp(r'(?<![\\A-Za-zÀ-ÖØ-öø-ÿ]|\\mathrm\{|\\text\{[^{}]*)'
              r'(?=[A-Za-z]*[À-ÖØ-öø-ÿ])[A-Za-zÀ-ÖØ-öø-ÿ]{2,}'),
          (m) => '\\text{${m[0]}}')
      .replaceAllMapped(
          RegExp(r'(?<![\\A-Za-zÀ-ÖØ-öø-ÿ]|\\mathrm\{|\\text\{)(?:'
              r'[A-Za-z]{3,}\d*(?=\()|(?:ln|lg|lb|re|im)(?=\()|'
              r'Ans(?![A-Za-z])|(?<=~)[A-Za-z]{2,}(?![A-Za-z(])|'
              r'[A-Za-z]{2,}(?=~)|(?<=\d~)[mshgLlVWKNJ](?![A-Za-z(]))'),
          (m) => '\\mathrm{${m[0]}}')
      // `to m/s`, and the hour of `km/h`.
      .replaceAllMapped(RegExp(r'(\\mathrm\{to\}~\\frac\{)([A-Za-z]+)(?=\})'),
          (m) => '${m[1]}\\mathrm{${m[2]}}')
      .replaceAllMapped(RegExp(r'(\\mathrm\{\w+\}\}\{)([A-Za-z]+)(?=[}^])'),
          (m) => '${m[1]}\\mathrm{${m[2]}}');

  /// Whether [latex] shows something its text does not: a fraction, a power.
  static bool showsMore(String latex) => RegExp(r'\\[A-Za-z]|\^')
      .hasMatch(latex.replaceAll(RegExp(r'\\mathrm\{\w+\}'), ''));

  /// Formats mathematical results for display with LaTeX when appropriate
  static String formatMathResult(String result) {
    if (result.isEmpty || result == 'Error') return result;

    String formatted = result;

    // Check if it contains mathematical expressions that would benefit from LaTeX
    if (formatted.contains('sqrt') ||
        formatted.contains('^') ||
        formatted.contains('pi') ||
        formatted.contains('/') ||
        formatted.contains('*')) {
      return toLatexFormat(formatted);
    }

    return formatted;
  }

  /// Creates a displayable string with both raw and LaTeX versions
  static Map<String, String> createDisplayFormats(String expression) {
    return {
      'raw': expression,
      'latex': toLatexFormat(expression),
    };
  }
}

/// `[[1, 2], [3, 4]]` for `Matrix([[1, 2], [3, 4]])`, on a single line
String matrixInLine(String s) => s.replaceAllMapped(
    RegExp(r'Matrix\((\[\[[^()]*\]\])\)'), (m) => m[1]!);

/// The cells of a result such as `Matrix([[1, 2], [3, 4]])`, or null.
List<List<String>>? matrixResultCells(String result) {
  var text = result.trim();
  // As the calculator language writes it
  if (text.startsWith('[[') && text.endsWith(']]')) text = 'Matrix($text)';
  if (!text.startsWith('Matrix([') || !text.endsWith('])')) return null;
  final rows = <List<String>>[];
  var depth = 0, from = 0;
  for (var i = 'Matrix'.length; i < text.length; i++) {
    final c = text[i];
    if (c == '(' || c == '[') {
      depth++;
      // Bracket, list of rows, row.
      if (depth == 3) {
        rows.add([]);
        from = i + 1;
      }
    } else if (c == ')' || c == ']' || (c == ',' && depth == 3)) {
      if (depth == 3) {
        rows.last.add(text.substring(from, i).trim());
        from = i + 1;
      }
      if (c != ',') depth--;
      if (depth == 0 && i != text.length - 1) return null;
    }
  }
  return depth != 0 ||
          rows.isEmpty ||
          rows.any((r) =>
              r.length != rows.first.length || r.any((c) => c.isEmpty))
      ? null
      : rows;
}

/// [cells] as a drawn matrix. [show] is how a cell looks.
String matrixLatex(List<List<String>> cells, {String Function(String)? show}) {
  String drawn(String cell) {
    final text = show?.call(cell) ?? cell;
    // As written: `1,5` is one number here.
    if (RegExp(r"^-?\d[\d.,\s'’]*$").hasMatch(text)) {
      return text
          .replaceAll(',', '{,}')
          .replaceAll(RegExp(r'\s'), r'\,')
          .replaceAll(RegExp("['’]"), "\\text{'}");
    }
    // `-1/2` with its sign before the fraction
    return formulaLatex(text)?.replaceFirstMapped(
            RegExp(r'^\\frac\{-(\d+)\}'), (m) => '-\\frac{${m[1]}}') ??
        '\\text{${text.replaceAll(RegExp(r'[{}\\$%&#_^~]'), ' ')}}';
  }

  final rows = [for (final row in cells) row.map(drawn).join(' & ')];
  // Fractions need room, or they touch those of the next row.
  final gap = rows.any((r) => r.contains(r'\frac')) ? r' \\[0.7em] ' : r' \\ ';
  return '\\begin{bmatrix}${rows.join(gap)}\\end{bmatrix}';
}
