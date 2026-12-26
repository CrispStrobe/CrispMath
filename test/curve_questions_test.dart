import 'package:crisp_math/engine/analysis_engine.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/curve_questions.dart';
import 'package:crisp_math/engine/date_time_evaluator.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/utils/expression_preprocessing_utils.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/spoken_math.dart';
import 'package:flutter_test/flutter_test.dart';

String read(String s, {Set<String> functions = const {}}) =>
    readNotation(s, functions: functions).trim();

/// What the calculator does with a question about a curve.
String ask(String s) {
  final call =
      readCurveCall(read(s), ExpressionPreprocessingUtils.detectVariable);
  if (call == null) return 'not read: ${read(s)}';
  return curveAnswer(CalculatorEngine(), call.function, call.what,
      call.variable, call.at);
}

void main() {
  test('questions about a curve in words', () {
    const answers = {
      'minimum of x^2 - 4x + 1': 'x = 2, y = -3',
      'what is the minimum of x^2 - 4x': 'x = 2, y = -4',
      'max of -x^2 + 4x': 'x = 2, y = 4',
      'Hochpunkt von -x^2 + 4x': 'x = 2, y = 4',
      'minimum of 2x^2 - 8x + 3': 'x = 2, y = -5',
      'vertex of x^2 - 4x + 1': 'min (2, -3)',
      'extrema of x^3 - 3x': 'max (-1, 2), min (1, -2)',
      'turning points of f(x) = x^3 - 3x': 'max (-1, 2), min (1, -2)',
      'extrema of t^2 - 2t': 'min (1, -1)',
      'inflection points of x^3 - 3x^2': 'x = 1, y = -2',
      'domain of sqrt(x-2)': 'x ≥ 2',
      'domain of 1/(x^2-4)': 'x ≠ -2 ∧ x ≠ 2',
      'domain of sqrt(x) + ln(4-x)': '0 ≤ x < 4',
      'domain of x^2': 'x ∈ ℝ',
      'domain of sqrt(-1-x^2)': 'x ∈ ∅',
      'find the domain of the function ln(x)': 'x > 0',
      'tangent line to x^2 at 3': 'y = 6*x - 9',
      'tangent to sin(x) at 0': 'y = x',
      'tangent to 3x+1 at 2': 'y = 3*x + 1',
      'Tangente an x^2 bei 2': 'y = 4*x - 4',
      'inverse of 2x+1': 'y = x/2 - 1/2',
      'complete the square x^2 + 6x + 2': '(x + 3)^2 - 7',
      'complete the square 2x^2 - 8x + 3': '2*(x - 2)^2 - 5',
      'vertex form of -x^2 + 3x': '-(x - 3/2)^2 + 9/4',
      'intersection of x^2 and 2x': '(0, 0), (2, 4)',
      'intersection of y = x^2 and y = 2x + 3': '(-1, 1), (3, 9)',
      'average of x^2 from 0 to 3': '3',
    };
    answers.forEach((question, answer) =>
        expect(ask(question), answer, reason: question));
  });

  test('what does not exist is not made up', () {
    for (final question in const [
      'minimum of -x^2',
      'minimum of e^x',
      'max of x',
      'intersection of x^2 and -1',
    ]) {
      expect(ask(question), 'Error: there is no such point', reason: question);
    }
    expect(ask('complete the square x^3'), 'Error: could not be determined');
    expect(ask('domain of tan(x) + sqrt(x)'), 'Error: could not be determined');
  });

  test('the tangent touches the curve and has its slope', () {
    for (final (f, at) in const [
      ('sqrt(x)', 2.0),
      ('x^3 - x', -1.5),
      ('ln(x)', 3.0),
    ]) {
      final line = curveAnswer(CalculatorEngine(), f, 'tangent', 'x', '$at');
      double y(String g, double x) =>
          NumericFallbackEvaluator.evalNumeric(g, {'x': x})!;
      final right = line.substring(4);
      expect(y(right, at), closeTo(y(f, at), 1e-6), reason: line);
      final slope = (y(f, at + 1e-5) - y(f, at - 1e-5)) / 2e-5;
      expect(y(right, at + 1) - y(right, at), closeTo(slope, 1e-6));
    }
  });

  test('a curve has a height where another one meets it', () {
    final met = AnalysisEngine(CalculatorEngine()).analyze('x^2 - 2*x').roots;
    expect([
      for (final p in met.points)
        AnalysisEngine(CalculatorEngine()).valueAt('x^2 + 1', p)
    ], ['1', '5']);
  });

  test('others are calculations', () {
    const forms = {
      'roots of x^2 - 2': 'solve(x^2 - 2 = 0, x)',
      'Nullstellen von x^2 - 9': 'solve(x^2 - 9 = 0, x)',
      'roots of x^2 = 9': 'x^2 = 9',
      'where is x^2 = 9': 'x^2 = 9',
      'where does x^2 - 4 cross the x-axis': 'solve(x^2 - 4 = 0, x)',
      'find x if 2x + 3 = 7': 'solve(2x + 3 = 7, x)',
      '2x + y = 7 for y': 'solve(2x + y = 7, y)',
      'area under x^2 from 0 to 3': 'integrate(x^2, x, 0, 3)',
      'minimum of 3, 5, 8': 'min(3, 5, 8)',
      'max of 3 and 5': 'max(3, 5)',
      'x^2 + 1 for x = 3': '(3)^2 + 1',
      'f(x)=2x at x=-3': '2(-3)',
      'F = m a for m = 2 kg, a = 3 m/s^2': 'F = (2 kg) (3 m/s^2)',
      'degree of x^3 + x': 'degree(x^3 + x)',
    };
    forms.forEach(
        (from, to) => expect(read(from), to, reason: from));
    // The function that the person defined, and not a new one
    expect(read('roots of f', functions: {'f'}), 'solve(f(x) = 0, x)');
  });

  test('what is no question stays', () {
    for (final s in const [
      'x = 3 for now',
      'sum(k, k, 1, 5)',
      '100 km at 50 km/h',
      'max(1, 2)',
      'minimum',
      'rent for may',
    ]) {
      expect(readCurveCall(read(s), (_) => 'x'), isNull, reason: s);
      expect(read(s), isNot(contains('solve')), reason: s);
    }
    expect(unknownWords('5 for 3', (_) => true), ['for']);
    expect(unknownWords('5 * 3', (_) => true), isEmpty);
  });

  test('a date shown in words is a date to calculate with', () {
    final shown = DateTimeEvaluator.tryEvaluate('2026-12-26')!;
    expect(shown, 'Saturday, 26 December 2026');
    expect(DateTimeEvaluator.reusable(shown), '2026-12-26');
    expect(DateTimeEvaluator.reusable('25 days'), '25 days');
    expect(DateTimeEvaluator.tryEvaluate('(2026-12-26) - 2026-12-01'), '25 days');
  });
}
