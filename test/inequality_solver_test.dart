// Unit tests for the polynomial inequality solver (roadmap C3).
// Headless: roots come from the pure-Dart SymbolicWeb path, which is
// exactly what the pre-WASM web fallback uses. The SymPy-certified
// corpus (cas_corpus) covers the same cases plus the native root path.

import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/inequality_solver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final engine = CalculatorEngine();

  String solve(String ineq, [String v = 'x']) =>
      InequalitySolver.solve(engine, ineq, v);

  group('InequalitySolver', () {
    test('strict quadratic, two roots', () {
      expect(solve('x^2 - 4 > 0'), 'x < -2 ∨ x > 2');
      expect(solve('x^2 - 4 < 0'), '-2 < x < 2');
    });

    test('non-strict quadratic includes endpoints', () {
      expect(solve('x^2 - 4 >= 0'), 'x ≤ -2 ∨ x ≥ 2');
      expect(solve('x^2 - 4 <= 0'), '-2 ≤ x ≤ 2');
    });

    test('linear', () {
      expect(solve('2*x + 3 < 0'), 'x < -3/2');
      expect(solve('-x + 1 > 0'), 'x < 1'); // negative leading coefficient
    });

    test('rhs not zero is moved over', () {
      expect(solve('x^2 < 4'), '-2 < x < 2');
      expect(solve('2*x + 3 < x'), 'x < -3');
    });

    test('double root', () {
      expect(solve('x^2 - 2*x + 1 > 0'), 'x ≠ 1');
      expect(solve('x^2 - 2*x + 1 >= 0'), 'x ∈ ℝ');
      expect(solve('x^2 - 2*x + 1 <= 0'), 'x = 1');
      expect(solve('x^2 - 2*x + 1 < 0'), 'x ∈ ∅');
    });

    test('no real roots', () {
      expect(solve('x^2 + 1 > 0'), 'x ∈ ℝ');
      expect(solve('x^2 + 1 < 0'), 'x ∈ ∅');
    });

    test('unicode operators accepted', () {
      expect(solve('x^2 - 4 ≤ 0'), '-2 ≤ x ≤ 2');
      expect(solve('x^2 - 4 ≥ 0'), 'x ≤ -2 ∨ x ≥ 2');
    });

    test('surd endpoints stay exact', () {
      final r = solve('x^2 - 2 >= 0');
      expect(r, contains('sqrt(2)'));
      expect(r, isNot(contains('1.41')));
    });

    test('looksLikeInequality', () {
      expect(InequalitySolver.looksLikeInequality('x^2 - 4 > 0'), isTrue);
      expect(InequalitySolver.looksLikeInequality('x >= 2'), isTrue);
      expect(InequalitySolver.looksLikeInequality('x + 2'), isFalse);
      expect(InequalitySolver.looksLikeInequality('x = 2'), isFalse);
    });

    test('roots, logarithms and quotients respect their domain', () {
      const cases = {
        'exp(x) > 3': 'x > ln(3)',
        // Not `x < 1`: there is no logarithm of 0 and below.
        'ln(x) < 0': '0 < x < 1',
        // Not `x < 1/2`: the sign changes at the pole as well.
        '1/x > 2': '0 < x < 1/2',
        '1/x <= 2': 'x < 0 ∨ x ≥ 1/2',
        '1/x^2 > 0': 'x ≠ 0',
        '1/x >= 0': 'x > 0',
        'sqrt(x) < 2': '0 ≤ x < 4',
        'sqrt(x) + 1 > 0': 'x ≥ 0',
        'sqrt(1-x) < 1': '0 < x ≤ 1',
        'sqrt(x) <= -1': 'x ∈ ∅',
        'abs(x-1) >= 3': 'x ≤ -2 ∨ x ≥ 4',
        '(x-1)/(x+2) >= 0': 'x < -2 ∨ x ≥ 1',
        '2^x >= 8': 'x ≥ 3',
        'asin(x) >= 0': '0 ≤ x ≤ 1',
      };
      cases.forEach((source, set) => expect(solve(source), set, reason: source));
    });

    test('what cannot be solved exactly errors cleanly', () {
      expect(solve('cos(x) > x'), startsWith('Error'));
      expect(solve('sin(x) > 0'), startsWith('Error'));
    });
  });
}
