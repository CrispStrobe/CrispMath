// Which mistakes are shown while typing, and when the angle unit matters.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/calc_hint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String problem(String text, [int? cursor]) => problemWhileTyping(
      text, cursor ?? text.length, ExtendedCalculator.tryEvaluate(text)?.text ?? '',
      ours: true);

  test('a finished input with a mistake says what is wrong', () {
    expect(problem('5 km + 3 s'), 'Error: cannot add km and s');
    expect(problem('5 km to s'), 'Error: cannot convert km to s');
    expect(problem('5 km to qqq'), startsWith('Error: unknown unit'));
    expect(problem('normdist(1, 0, 1, 1, 5, 6)'), startsWith('Error: usage:'));
  });

  test('correct and unfinished input stays quiet', () {
    for (final text in [
      '5 km + 3 m', '5 km +', '5 km + (3 s', '5 km to ', '5 km ->', //
      'normdist()', 'normdist(1, )', r'5 km + \frac{3}{}', '"abc', //
      '5 km + 3 s where', '',
    ]) {
      expect(problem(text), '', reason: text);
    }
    // On its way to `mile`.
    expect(problem('5 km to mil'), '');
  });

  test('missing arguments are no mistake before the bracket is left', () {
    const call = 'binomdist(1)';
    expect(problem(call), startsWith('Error: usage:'));
    expect(problem(call, call.length - 1), '');
  });

  test('general engine: only messages that name the mistake', () {
    String general(String error) =>
        problemWhileTyping('1/0', 3, error, ours: false);
    expect(general('Error: division by zero'), isNotEmpty);
    expect(general('Error: unknown function foo'), isNotEmpty);
    expect(general('Error: parse failed'), '');
    expect(general('Error: gamma requires native library'), '');
    expect(general('0.5'), '');
  });

  test('the shorter time limit of the preview is no mistake', () {
    expect(
        problemWhileTyping('sum(k, k, 1, 9)', 15,
            'Error: calculation is too long', ours: true),
        '');
  });

  test('the angle unit matters', () {
    for (final text in [
      'sin(30)', r'\sin(30)', r'2+\cos(\pi)', 'asin(0.5)', r'\arctan(1)', //
      'sin(', 'sin(30°) + cos(20)', 'arg(1+i)', 'tan(2*(3+4))',
    ]) {
      expect(usesAngleUnit(text), isTrue, reason: text);
    }
    expect(
        usesAngleUnit('sin(x)',
            scope: const CalcScope(variables: {'x': '30'})),
        isTrue);
  });

  test('the angle unit does not matter', () {
    for (final text in [
      '2+2', 'sinh(1)', 'sin(30°)', 'sin(30 deg)', 'asin(0.5) to deg', //
      'sin(x)', 'diff(sin(2), x)', 'abs(-3)', 'atanh(0.5)', 'max(1, 2)',
    ]) {
      expect(usesAngleUnit(text), isFalse, reason: text);
    }
  });
}
