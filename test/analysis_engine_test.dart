import 'dart:math' as math;

import 'package:crisp_math/engine/analysis_engine.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers what the native engine answers, for the functions tested here, in
/// its own notation. The tests run without the native library.
class NativeAnswers extends CalculatorEngine {
  static const derivatives = {
    'x^3 - 3*x': '-3 + 3*x**2',
    '-3 + 3*x**2': '6*x',
    'x^4': '4*x**3',
    '4*x**3': '12*x**2',
    'x^3': '3*x**2',
    '3*x**2': '6*x',
    'sin(x)': 'cos(x)',
    'cos(x)': '-sin(x)',
    'x*exp(-x)': '-x*exp(-x) + exp(-x)',
    '-x*exp(-x) + exp(-x)': 'x*exp(-x) - 2*exp(-x)',
    '1/x': '-1/x**2',
    '-1/x**2': '2/x**3',
    'x^4 - 2*x^2': '-4*x + 4*x**3',
    '-4*x + 4*x**3': '-4 + 12*x**2',
    'abs(x-1.5)': 'Derivative(abs(1.5 - x), x)',
    'x^2 + 1': '2*x',
    '2*x': '2',
    '5 + 0*x': '0',
    '0': '0',
    'tan(x)': '1 + tan(x)**2',
    '1 + tan(x)**2': '2*tan(x)*(1 + tan(x)**2)',
  };
  static const solutions = {
    'x^3 - 3*x': 'x = {0, sqrt(3), -sqrt(3)}',
    '-3 + 3*x**2': 'x = {1.0 + 0.0*I, -1.0 + 0.0*I}',
    '6*x': 'x = 0',
    'x^2 + 1': 'x = {I, -I}',
    '2*x': 'x = 0',
    // Wrong on purpose: a solution is missing.
    'x^4 - 2*x^2': 'x = {0, sqrt(2)}',
    // Wrong on purpose: none of these is a zero of x^4.
    'x^4': 'x = {x**3, 1}',
  };

  @override
  String differentiate(String expression, String symbol) =>
      derivatives[expression] ?? 'Error: differentiate failed';

  @override
  String solve(String expression, String symbol) =>
      solutions[expression] ?? 'Error: solve operation failed';
}

void main() {
  final analysis = AnalysisEngine(NativeAnswers());
  List<(String, double, double?)> points(CurvePoints list) => [
        for (final p in list.points)
          (
            p.kind.name,
            double.parse(p.value.toStringAsFixed(6)),
            switch (p.y) { null => null, final y => double.tryParse(y) }
          ),
      ];

  test('a cubic has its two extrema and its inflection point', () {
    final r = analysis.analyze('x^3 - 3*x');
    expect(r.firstDerivative, '-3 + 3*x**2');
    expect(r.secondDerivative, '6*x');
    expect(r.yIntercept, '0');
    expect([for (final p in r.roots.points) p.x], ['-sqrt(3)', '0', 'sqrt(3)']);
    expect(points(r.criticalPoints), [('maximum', -1, 2), ('minimum', 1, -2)]);
    expect(points(r.inflectionPoints), [('inflection', 0, 0)]);
    for (final list in [r.roots, r.criticalPoints, r.inflectionPoints]) {
      expect(list.coverage, CurveCoverage.complete);
    }
  });

  test('x^4 turns without an inflection point, x^3 bends without turning', () {
    final fourth = analysis.analyze('x^4');
    expect(points(fourth.criticalPoints), [('minimum', 0, 0)]);
    expect(fourth.inflectionPoints.points, isEmpty);
    final third = analysis.analyze('x^3');
    expect(points(third.criticalPoints), [('saddle', 0, 0)]);
    expect(points(third.inflectionPoints), [('inflection', 0, 0)]);
  });

  test('without a solution the range is searched, and says so', () {
    final r = analysis.analyze('sin(x)');
    expect(r.roots.coverage, CurveCoverage.searched);
    expect([for (final p in r.roots.points) p.x],
        ['-3*pi', '-2*pi', '-pi', '0', 'pi', '2*pi', '3*pi']);
    expect([for (final p in r.criticalPoints.points) p.kind.name],
        ['minimum', 'maximum', 'minimum', 'maximum', 'minimum', 'maximum']);
    expect(r.criticalPoints.points[3].x, 'pi/2');
    expect(r.criticalPoints.points[3].value, closeTo(math.pi / 2, 1e-12));

    final decay = analysis.analyze('x*exp(-x)');
    expect(decay.criticalPoints.points.single.kind, CurvePointKind.maximum);
    expect(decay.criticalPoints.points.single.x, '1');
    expect(double.parse(decay.criticalPoints.points.single.y!),
        closeTo(1 / math.e, 1e-6));
    expect(decay.inflectionPoints.points.single.x, '2');
  });

  test('a pole is neither a root nor an extremum', () {
    final r = analysis.analyze('1/x');
    expect(r.yIntercept, isNull);
    expect(r.roots.points, isEmpty);
    expect(r.criticalPoints.points, isEmpty);
    expect(r.inflectionPoints.points, isEmpty);
    final tangent = analysis.analyze('tan(x)');
    expect(tangent.criticalPoints.points, isEmpty);
    expect(tangent.roots.points, hasLength(7));
  });

  test('what the solver gets wrong is not passed on', () {
    final missing = analysis.analyze('x^4 - 2*x^2');
    expect(missing.roots.coverage, CurveCoverage.searched);
    expect([for (final p in missing.roots.points) p.value],
        [closeTo(-math.sqrt2, 1e-6), 0, closeTo(math.sqrt2, 1e-6)]);
    final nonsense = analysis.analyze('x^4');
    expect(points(nonsense.roots), [('root', 0, 0)]);
    expect(nonsense.roots.coverage, CurveCoverage.searched);
  });

  test('complex solutions are no roots of the curve', () {
    final r = analysis.analyze('x^2 + 1');
    expect(r.roots.points, isEmpty);
    expect(r.roots.coverage, CurveCoverage.complete);
    expect(points(r.criticalPoints), [('minimum', 0, 1)]);
  });

  test('a kink is an extremum although it has no derivative', () {
    final r = analysis.analyze('abs(x-1.5)');
    expect(r.firstDerivative, isNull);
    expect(r.criticalPoints.points.single.kind, CurvePointKind.minimum);
    expect(r.criticalPoints.points.single.x, '3/2');
    expect(r.inflectionPoints.coverage, CurveCoverage.unknown);
  });

  test('a constant is flat everywhere instead of having no critical point', () {
    final r = analysis.analyze('5 + 0*x');
    expect(r.roots.points, isEmpty);
    expect(r.criticalPoints.coverage, CurveCoverage.everywhere);
  });

  test('what is no function of x is invalid', () {
    for (final input in [
      '',
      '  ',
      '42',
      'Error',
      '(x',
      'x+*2',
      '!!!',
      'max(3'
    ]) {
      expect(analysis.analyze(input).isValid, isFalse, reason: input);
    }
    // Further variables: nothing is claimed about points.
    final r = analysis.analyze('x + y + z');
    expect(r.roots.points, isEmpty);
  });

  test('works with what is there when the native library is not', () {
    final plain = AnalysisEngine(CalculatorEngine());
    final r = plain.analyze('x^2 - 4');
    expect(r.isValid, isTrue);
    expect(points(r.roots), [('root', -2, 0), ('root', 2, 0)]);
    expect(points(r.criticalPoints), [('minimum', 0, -4)]);
    // Long input ends.
    expect(plain.analyze(List.filled(60, 'x').join('+')).isValid, isTrue);
  });
}
