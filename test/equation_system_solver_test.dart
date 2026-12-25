import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final engine = CalculatorEngine();

  test('linear systems keep their exact solver', () {
    expect(engine.solveLinearSystem(['x+y=3', 'x-y=1'], ['x', 'y']),
        'x = 2, y = 1');
    expect(engine.solveLinearSystem(['x+y=1', 'x+y=2'], ['x', 'y']),
        'Error: linsolve has no solutions');
    expect(engine.solveLinearSystem(['x+y=1', '2x+2y=2'], ['x', 'y']),
        'Error: linsolve has no unique solution');
  });

  test('systems by substitution', () {
    const cases = {
      'x^2+y^2=25; x+y=7': '(x, y) = {(3, 4), (4, 3)}',
      'x*y=12; x+y=7': '(x, y) = {(3, 4), (4, 3)}',
      'y=x^2; y=x+2': '(x, y) = {(-1, 1), (2, 4)}',
      'x^2+y^2=1; x+y=5': '(x, y) = (no real solutions)',
      // The parabola touches the line.
      'y=x^2; y=2x-1': 'x = 1, y = 1',
      'y=exp(x); y=3': 'x = ln(3), y = 3',
      // Squaring would add x = -1.
      'y=sqrt(x+1); y=x-1': 'x = 3, y = 2',
      'y=x^2-2; y=x-1':
          '(x, y) = {((1 - sqrt(5))/2, (-1 - sqrt(5))/2), ((1 + sqrt(5))/2, (-1 + sqrt(5))/2)}',
    };
    cases.forEach((system, solution) => expect(
        engine.solveLinearSystem(system.split('; '), ['x', 'y']), solution,
        reason: system));
  });

  test('three unknowns', () {
    expect(
        engine.solveLinearSystem(
            ['x+y+z=6', 'x*y=2', 'z=3'], ['x', 'y', 'z']),
        '(x, y, z) = {(1, 2, 3), (2, 1, 3)}');
  });

  test('rounded solutions say so and hold', () {
    final text = engine.solveLinearSystem(['y=cos(x)', 'y=x'], ['x', 'y']);
    final m = RegExp(r'^x ≈ (\S+), y ≈ (\S+)$').firstMatch(text)!;
    expect(NumericFallbackEvaluator.evalNumeric('cos(${m[1]}) - ${m[2]}'),
        closeTo(0, 1e-9));
  });

  test('higher derivatives', () {
    expect(engine.differentiateTimes('x^4', 'x', 2), '12x^2');
    expect(engine.differentiateTimes('sin(x)', 'x', 4), 'sin(x)');
  });

  test('eigenvectors in whole numbers', () {
    expect(engine.evaluate('eigenvectors(Matrix([[2, 1], [1, 2]]))'),
        startsWith('λ_1 = 3, v_1 = [1, 1]; λ_2 = 1, v_2 = ['));
  }, skip: !engine.isNativeAvailable);
}
