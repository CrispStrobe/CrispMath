// lib/engine/calc/calc_hint.dart
//
// What to tell the user about an expression that is still being typed: a
// mistake that further typing will not repair, and whether the angle unit
// decides the result.

import 'calc_completion.dart';
import 'calc_evaluator.dart';
import 'calc_functions.dart';

final RegExp _openEnd = RegExp(
    r'(?:[-+*/^,;:=<>&|~(\[{∠±×÷·−]|->|→|'
    r'\\(?:cdot|times|div|pm|to|rightarrow|frac|sqrt|operatorname)|'
    r'(?:^|[\s\d)])(?:to|as|in|and|or|xor|not|mod|per|where))\s*$');
final RegExp _gap = RegExp(r'\(\s*[,)]|,\s*[,)\]]|\{\s*\}|\[\s*\]');

/// Whether [text] visibly waits for more: `2*`, `sqrt(`, `f(1, )`.
bool isUnfinished(String text) {
  if (text.trim().isEmpty || _openEnd.hasMatch(text) || _gap.hasMatch(text)) {
    return true;
  }
  if ('"'.allMatches(text).length.isOdd) return true;
  for (final (open, close) in const [('(', ')'), ('[', ']'), ('{', '}')]) {
    if (open.allMatches(text).length > close.allMatches(text).length) {
      return true;
    }
  }
  return false;
}

/// Messages of the general engine that name the actual mistake. Others are
/// about the platform or only say that parsing failed.
final RegExp _specific = RegExp(
    r'division by zero|unknown function|wrong number of arguments|'
    r'unbalanced parenthesis',
    caseSensitive: false);

/// [error] if it is worth showing before the input is submitted, else empty.
/// [ours] marks an error of the extended language.
String problemWhileTyping(String text, int cursor, String error,
    {required bool ours}) {
  if (!error.startsWith('Error') || isUnfinished(text)) return '';
  if (!ours) return _specific.hasMatch(error) ? error : '';
  final message = error.replaceFirst(RegExp(r'^Error:\s*'), '');
  // The preview gets a smaller budget than the submitted calculation.
  if (message == 'calculation is too long') return '';
  if (message.startsWith('expected ')) return '';
  // Arguments may still follow while the cursor is between the brackets.
  if (message.startsWith('usage: ') &&
      '('.allMatches(text.substring(0, cursor.clamp(0, text.length))).length >
          ')'
              .allMatches(text.substring(0, cursor.clamp(0, text.length)))
              .length) {
    return '';
  }
  // `5 km to mil` is on its way to `mile`.
  if (message.startsWith('unknown ') && completeCalc(text, cursor) != null) {
    return '';
  }
  return error;
}

final RegExp _call = RegExp(r'([A-Za-z]\w*)\s*\(');
final RegExp _angleWord = RegExp(
    r'°|(?<![A-Za-z])(?:deg|degrees?|rad|radians?|grad|gradians?|gon|turns?|'
    r'arcmin|arcsec)(?![A-Za-z])');
final RegExp _algebra = RegExp(
    r'(?<![A-Za-z])(?:diff|integrate|limit|lim|solve|factor|expand|simplify|'
    r'subst|series|taylor)\s*\(');
final RegExp _letter = RegExp(r'(?<![A-Za-z_\d])([A-Za-z])(?![\w(])');

final _bareAngle = RegExp(
    r'(?<![A-Za-z_])(sin|cos|tan|cot|sec|csc)\s+([-−]?\d+(?:\.\d+)?)(?=\s*(?:$|[-+−)]))');

/// `sin(30)` for `sin 30`
String withBrackets(String input) =>
    input.replaceAllMapped(_bareAngle, (m) => '${m[1]}(${m[2]})');

/// Whether the angle unit setting decides the result: `sin(30)` and
/// `asin(0.5)`, but not `sin(30°)`, `asin(0.5) to deg` or algebra with `x`.
bool usesAngleUnit(String input, {CalcScope scope = const CalcScope()}) {
  final text = withBrackets(input.replaceAll(r'\pi', 'π').replaceAll(r'\', ''));
  if (_algebra.hasMatch(text)) return false;
  final converted = RegExp(r'\s(?:to|as)\s|->|→').hasMatch(text);
  for (final call in _call.allMatches(text)) {
    final name = call[1]!;
    if (!(calcFunctions[name]?.trig ?? false)) continue;
    var depth = 1, end = call.end;
    while (end < text.length && depth > 0) {
      if (text[end] == '(') depth++;
      if (text[end] == ')') depth--;
      end++;
    }
    final argument = text.substring(call.end, end);
    if (_angleWord.hasMatch(argument)) continue;
    final gives = name.startsWith('a') || name == 'phase' || name == 'radtodef';
    if (gives && converted) continue;
    final symbolic = _letter.allMatches(argument).any((m) =>
        !const {'e', 'E', 'i', 'I'}.contains(m[1]) &&
        !scope.variables.containsKey(m[1]));
    if (!symbolic) return true;
  }
  return false;
}
