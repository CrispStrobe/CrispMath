import 'dart:math' as math;

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/closed_form.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? form(String source, double value,
          [CalcAngleMode mode = CalcAngleMode.radians]) =>
      closedForm(source, value, mode: mode)?.text;

  test('roots and π as in a schoolbook', () {
    final r2 = math.sqrt(2), r3 = math.sqrt(3), r5 = math.sqrt(5);
    const pi = math.pi;
    for (final (source, value, expected) in [
      ('sqrt(50)', 5 * r2, '5√2'),
      ('√50', 5 * r2, '5√2'),
      (r'\sqrt{50}', 5 * r2, '5√2'),
      ('sqrt(8)+sqrt(2)', 3 * r2, '3√2'),
      ('1/sqrt(2)', r2 / 2, '√2/2'),
      ('2/3*sqrt(12)', 4 * r3 / 3, '4√3/3'),
      ('sqrt(3/4)', r3 / 2, '√3/2'),
      ('12^(1/2)', 2 * r3, '2√3'),
      ('12^(-1/2)', r3 / 6, '√3/6'),
      ('1/(1+sqrt(2))', r2 - 1, '√2 - 1'),
      ('(1+sqrt(5))^2/4', (3 + r5) / 2, '(3 + √5)/2'),
      ('sqrt(3+2*sqrt(2))', 1 + r2, '1 + √2'),
      ('sqrt(3-2*sqrt(2))', r2 - 1, '√2 - 1'),
      ('pi/4+pi/3', 7 * pi / 12, '7π/12'),
      ('pi*5^2', 25 * pi, '25π'),
      ('4/3 π 3^3', 36 * pi, '36π'),
      ('5π²/10', pi * pi / 2, 'π²/2'),
      ('6/(4pi)', 3 / (2 * pi), '3/(2π)'),
      ('2pi sqrt(8)', 4 * pi * r2, '4π√2'),
      ('sin(60 deg)', r3 / 2, '√3/2'),
      ('sin(60°)', r3 / 2, '√3/2'),
      ('cos(5pi/6)', -r3 / 2, '-√3/2'),
      ('sin(-7pi/4)', r2 / 2, '√2/2'),
      ('tan(pi/12)', 2 - r3, '2 - √3'),
      ('cos(pi/5)', (1 + r5) / 4, '(1 + √5)/4'),
      ('asin(1/2)', pi / 6, 'π/6'),
      ('acos(-1/2)', 2 * pi / 3, '2π/3'),
      ('atan(-1)', -pi / 4, '-π/4'),
      ('arctan(sqrt(3))', pi / 3, 'π/3'),
    ]) {
      expect(form(source, value), expected, reason: source);
      final input = closedForm(source, value)!.input;
      expect(NumericFallbackEvaluator.evalNumeric(input),
          closeTo(value, 1e-12), reason: input);
      expect(double.parse(ExtendedCalculator.evaluate('($input) + 0.0').text),
          closeTo(value, 1e-9), reason: input);
    }
    expect(form('sin(60)', r3 / 2, CalcAngleMode.degrees), '√3/2');
    expect(form('tan(330)', -r3 / 3, CalcAngleMode.degrees), '-√3/3');
    expect(form('cos(50)', r2 / 2, CalcAngleMode.gradians), '√2/2');
  });

  test('nothing is shown that is wrong, typed already or no help', () {
    for (final (source, value) in [
      // As typed.
      ('sqrt(2)', math.sqrt2),
      ('2*pi', 2 * math.pi),
      ('pi*2', 2 * math.pi),
      ('(1+sqrt(5))/2', (1 + math.sqrt(5)) / 2),
      // Rational, or measured.
      ('sqrt(16)+1/3', 4 + 1 / 3),
      ('2^10', 1024.0),
      ('sqrt(2.5)*2', 2 * math.sqrt(2.5)),
      // No short form.
      ('sin(1)', math.sin(1)),
      ('sin(pi/7)', math.sin(math.pi / 7)),
      ('sqrt(1+sqrt(2))', math.sqrt(1 + math.sqrt2)),
      ('sqrt(2)+sqrt(3)+sqrt(5)+sqrt(7)', 8.02),
      ('pi/12345*2', math.pi / 12345 * 2),
      ('sqrt(1000003)*2', 2 * math.sqrt(1000003)),
      ('exp(1)*sqrt(8)', math.e * math.sqrt(8)),
      ('x*sqrt(8)', 2.8),
      ('tan(pi/2)*pi', 1e16),
      ('1/(pi-pi)', 0.0),
      ('sqrt(-8)', 2.8),
      ('sqrt(8', 2.8),
      ('sqrt(50) km', 7.0710678118654755),
      ('', 0.0),
      // The calculation gave something else.
      ('sqrt(50)', 7.0),
      ('sin(60)', math.sin(60)),
    ]) {
      expect(form(source, value), isNull, reason: source);
    }
  });
}
