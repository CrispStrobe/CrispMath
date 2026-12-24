import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/equation_isolation.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const exact = {
    'exp(x) = 3': ['ln(3)'],
    '2^x = 5': ['ln(5)/ln(2)'],
    '4^x = 2': ['1/2'],
    'ln(x) = 2': ['exp(2)'],
    'sqrt(x) = 3': ['9'],
    'abs(2x-1) = 3': ['-1', '2'],
    'sin(x) = 1/2': ['pi/6 + 2*pi*n', '5*pi/6 + 2*pi*n'],
    'cos(x) = 0': ['pi/2 + pi*n'],
    'sin(2x) = sin(x)': ['-pi/3 + 2*pi*n', 'pi*n', 'pi/3 + 2*pi*n'],
    'exp(2x) - 3exp(x) + 2 = 0': ['0', 'ln(2)'],
    'ln(x)^2 - ln(x) - 2 = 0': ['exp(-1)', 'exp(2)'],
    'x - sqrt(x) - 2 = 0': ['4'],
    '1000*exp(-0.05x) = 500': ['20*ln(2)'],
    'exp(x) = a': ['ln(a)'],
  };

  test('exact solutions', () {
    exact.forEach((equation, roots) {
      expect(EquationIsolation.solve(equation, 'x'), roots, reason: equation);
    });
    expect(EquationIsolation.solve('sin(x) = cos(x)', 'x'), ['pi/4 + pi*n']);
  });

  test('every solution solves its equation, for every n', () {
    exact.forEach((equation, _) {
      if (equation.contains('a')  && !equation.contains('abs')) return;
      final sides = equation.split('=');
      for (final root in EquationIsolation.solve(equation, 'x')!) {
        for (final n in [-3.0, 0.0, 2.0]) {
          final x = NumericFallbackEvaluator.evalNumeric(root, {'n': n})!;
          double at(String side) =>
              NumericFallbackEvaluator.evalNumeric(side, {'x': x})!;
          expect(at(sides[0]), closeTo(at(sides[1]), 1e-9),
              reason: '$equation at $root');
        }
      }
    });
  });

  test('false solutions are left out', () {
    // Squaring would bring 0 in; √x cannot be -3; a pole is no solution.
    for (final equation in [
      'sqrt(x) = -3', 'exp(x) = -1', 'sin(x) = 2', 'abs(x) = -1', '1/x = 0' //
    ]) {
      expect(EquationIsolation.solve(equation, 'x'), isEmpty, reason: equation);
    }
    expect(EquationIsolation.search('sqrt(x+1) = x - 1', 'x')!.roots, ['3']);
    expect(EquationIsolation.search('1/x = 0', 'x')!.roots, isEmpty);
    // n = 0 is outside the domain, so no single formula is right.
    expect(EquationIsolation.solve('sin(x)/x = 0', 'x'), isNull);
    expect(EquationIsolation.search('sin(x)/x = 0', 'x')!.roots,
        isNot(contains('0')));
  });

  test('numeric solutions are marked as such', () {
    final engine = CalculatorEngine();
    expect(engine.solve('cos(x) - x', 'x'), 'x ≈ 0.739085133215');
    expect(engine.solve('tan(x) - x', 'x'), endsWith(', …}'));
    // Checked by exact arithmetic
    expect(engine.solve('x^4 - 5x^2 + 4', 'x'), 'x = {-2, -1, 1, 2}');
    expect(engine.solve('ln(x) - x', 'x'), 'Error: no real solution found');
    expect(engine.solve('exp(x) + 1', 'x'), 'x = (no real solutions)');
  });

  test('integers are factored', () {
    final engine = CalculatorEngine();
    expect(engine.factor('360'), '2^3*3^2*5');
    expect(engine.factor('97'), '97');
    expect(engine.factor('1000036000099'), '1000003*1000033');
  });
}
