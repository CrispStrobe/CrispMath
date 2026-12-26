// lib/utils/expression_editing.dart
//
// Brackets while typing an expression as text: a closing bracket is added
// behind the cursor, typed over when it is already there, and supplied at the
// end of an expression that is submitted without it.

import 'package:flutter/services.dart';

import 'latex_conversion_utils.dart';
import 'input_notation.dart';
import 'math_display_utils.dart';

export 'line_note.dart';

const Map<String, String> _closing = {'(': ')', '[': ']'};

/// The brackets [text] leaves open, innermost first, as the closing ones to
/// add. Null if a closing bracket fits none that is open: `[0, 1)`.
String? missingBrackets(String text) {
  final open = <String>[];
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (_closing.containsKey(c)) {
      open.add(_closing[c]!);
    } else if (c == ')' || c == ']') {
      if (open.isEmpty || open.removeLast() != c) return null;
    }
  }
  return open.reversed.join();
}

/// `(2+3` as `(2+3)`. Anything else that is wrong with the brackets stays.
String closeBrackets(String text) {
  final missing = missingBrackets(text);
  if (missing == null || missing.isEmpty) return text;
  // An open brace or quotation mark ends somewhere else than at the end.
  if ('{'.allMatches(text).length != '}'.allMatches(text).length ||
      text.contains('"')) {
    return text;
  }
  return '${text.trimRight()}$missing';
}

/// Closes brackets while typing.
class BracketFormatter extends TextInputFormatter {
  const BracketFormatter({this.wraps = true});

  /// Whether a bracket goes around what is selected, or takes its place.
  final bool wraps;

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final old = oldValue.selection, now = newValue.selection;
    if (!old.isValid ||
        !now.isValid ||
        !now.isCollapsed ||
        (newValue.composing.isValid && !newValue.composing.isCollapsed)) {
      return newValue;
    }
    final before = oldValue.text.substring(0, old.start);
    final after = oldValue.text.substring(old.end);

    // Backspace between an empty pair removes both brackets.
    if (old.isCollapsed &&
        before.isNotEmpty &&
        after.isNotEmpty &&
        _closing[before[before.length - 1]] == after[0] &&
        now.start == old.start - 1 &&
        newValue.text == before.substring(0, before.length - 1) + after &&
        missingBrackets(oldValue.text) == '') {
      return TextEditingValue(
          text: before.substring(0, before.length - 1) + after.substring(1),
          selection: now);
    }

    if (now.start != old.start + 1 ||
        newValue.text.length != before.length + 1 + after.length) {
      return newValue;
    }
    final typed = newValue.text[old.start];
    if (newValue.text != '$before$typed$after') return newValue;

    if (_closing[typed] case final String close) {
      final selected = oldValue.text.substring(old.start, old.end);
      if (selected.isNotEmpty && wraps) {
        return TextEditingValue(
            text: '$before$typed$selected$close$after',
            selection: TextSelection.collapsed(
                offset: old.start + selected.length + 2));
      }
      if (!RegExp(r'^\s*(?:$|[)\],;])').hasMatch(after) ||
          missingBrackets(newValue.text) == null ||
          missingBrackets(newValue.text) == '') {
        return newValue;
      }
      return TextEditingValue(
          text: '$before$typed$close$after', selection: now);
    }
    if ((typed == ')' || typed == ']') &&
        old.isCollapsed &&
        after.startsWith(typed) &&
        missingBrackets(oldValue.text) == '') {
      return TextEditingValue(text: oldValue.text, selection: now);
    }
    return newValue;
  }
}

/// What a key or dialog inserts into the math field, for the text editor:
/// `\sin()` as `sin()`. A cursor [offset] into [latex] moves along.
({String text, int offset}) plainInsertion(String latex, int offset) {
  const templates = {
    r'\frac{}{}': '(|)/()',
    r'\frac{d}{dx}\bigg(\bigg)': 'd/dx(|)',
    r'\sqrt{}': 'sqrt(|)',
    '^{}': '^|',
    '_{}': '_|',
    r' \bmod ': ' mod |',
    r'\cdot ': '*|',
  };
  if (templates[latex] case final String plain) {
    return (text: plain.replaceFirst('|', ''), offset: plain.indexOf('|'));
  }
  if (!latex.contains(r'\') ||
      latex.contains(r'\begin') ||
      latex.contains(r'\text')) {
    return (text: latex, offset: offset);
  }
  final text = LatexConversionUtils.fromLatex(latex);
  final fromEnd = latex.length - offset;
  return (text: text, offset: (text.length - fromEnd).clamp(0, text.length));
}

final _calculus = RegExp(
    r'^(?:∫|∑|∏|d\s*/\s*d|(?:int|integral|integrate|lim|limit|sum|product|derivative|diff)(?![A-Za-z(]))',
    caseSensitive: false);

/// [text] typeset, or null if that would show nothing the text does not.
String? drawnFormula(String text) {
  var source = closeBrackets(text.trim());
  if (source.isEmpty || source.length > 400) return null;
  // `int x^2 dx`, `sum k from 1 to 10` and the like say how they were read.
  if (_calculus.hasMatch(source)) {
    final read = readNotation(source);
    if (read != source &&
        RegExp(r'^(?:integrate|diff|limit|sum|product)\(').hasMatch(read)) {
      source = read;
    }
  }
  // Spaces mean nothing in LaTeX: `5 km to mi`.
  final spaced = source.contains(r'\')
      ? source
      : source.replaceAll(RegExp(r'(?<=[\w)%]) (?!mod\b)(?=[A-Za-z])'), '~');
  final latex = MathDisplayUtils.toHistoryDisplayLatex(spaced);
  return MathDisplayUtils.showsMore(latex) ? latex : null;
}

final RegExp _atom = RegExp(
    r'^(?:(?:\d+(?:\.\d+)?|\.\d+)(?:[eE][+-]?\d+)?|[\p{L}][\p{L}\p{N}_]*)$',
    unicode: true);

/// Puts a past calculation or result at the cursor of [value], replacing what
/// is selected, so that it keeps its value: `2+3` after `4*` becomes `(2+3)`,
/// and `7` after `4` is multiplied rather than read as `47`.
TextEditingValue insertOperand(TextEditingValue value, String operand) {
  final length = value.text.length;
  final selection = value.selection;
  final valid = selection.isValid && selection.end <= length;
  final before = value.text.substring(0, valid ? selection.start : length);
  final after = value.text.substring(valid ? selection.end : length);

  final alone = RegExp(r'(?:^|[(\[{,;=])\s*$').hasMatch(before) &&
      RegExp(r'^\s*(?:$|[)\]},;])').hasMatch(after);
  var text = operand;
  // A definition cannot be part of another expression.
  final definition = RegExp(r'(?<![<>=!])=(?!=)').hasMatch(operand);
  if (!alone && !definition) {
    if (!_atom.hasMatch(operand)) text = '($operand)';
    if (RegExp(r'(?:[\p{L}\p{N}_°%!)\]}]|[\p{N})\]]\s+)$', unicode: true)
        .hasMatch(before)) {
      text = '*$text';
    }
    if (RegExp(r'^(?:[\p{L}\p{N}_\\(]|\s+[\p{N}(])', unicode: true)
        .hasMatch(after)) {
      text = '$text*';
    }
  }
  return TextEditingValue(
      text: '$before$text$after',
      selection: TextSelection.collapsed(offset: before.length + text.length));
}
