import 'package:crisp_math/utils/input_notation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void reads(Map<String, String> cases) => cases.forEach(
      (typed, call) => expect(readNotation(typed), call, reason: typed));

  test('derivatives', () {
    reads({
      'd/dx x^2': 'diff(x^2, x)',
      'd/dx (x^2 + 1)': 'diff(x^2 + 1, x)',
      'd/dx(x^2)': 'diff(x^2, x)',
      'd/dx (x+1)^2': 'diff((x+1)^2, x)',
      'd/dt a*t^2': 'diff(a*t^2, t)',
      'd^2/dx^2 x^4': 'diff(x^4, x, 2)',
      'd²/dx² sin(x)': 'diff(sin(x), x, 2)',
      'derivative(x^2)': 'diff(x^2, x)',
      'derivative of x^3': 'diff(x^3, x)',
      'diff(t^2)': 'diff(t^2, t)',
      'f = derivative(x^2)': 'f = diff(x^2, x)',
    });
  });

  test('integrals', () {
    reads({
      '∫x^2 dx': 'integrate(x^2, x)',
      '∫ (x+1) dx': 'integrate(x+1, x)',
      '∫x^2dx': 'integrate(x^2, x)',
      '∫dx': 'integrate(1, x)',
      '∫_0^1 x^2 dx': 'integrate(x^2, x, 0, 1)',
      '∫_{-1}^{pi/2} cos(t) dt': 'integrate(cos(t), t, -1, pi/2)',
      'integrate(x^2)': 'integrate(x^2, x)',
      'integrate(x^2, 0, 1)': 'integrate(x^2, x, 0, 1)',
      'integral of x^2 from 0 to 1': 'integrate(x^2, x, 0, 1)',
      'integrate x^2 dx': 'integrate(x^2, x)',
      'int(x^2, x)': 'integrate(x^2, x)',
      'int(x^2, x, 0, 1)': 'integrate(x^2, x, 0, 1)',
      // The integer part
      'int(3.7)': 'int(3.7)',
    });
  });

  test('limits', () {
    reads({
      'lim(sin(x)/x, x, 0)': 'limit(sin(x)/x, x, 0)',
      'lim(x->0, sin(x)/x)': 'limit(sin(x)/x, x, 0)',
      'lim(sin(x)/x, x→0)': 'limit(sin(x)/x, x, 0)',
      'lim x->0 sin(x)/x': 'limit(sin(x)/x, x, 0)',
      'limit of 1/n as n -> inf': 'limit(1/n, n, inf)',
    });
  });

  test('systems of equations', () {
    const sum = 'linsolve(x+y=3; x-y=1, x, y)';
    reads({
      'x+y=3, x-y=1': sum,
      'x+y=3; x-y=1': sum,
      'x+y=3 and x-y=1': sum,
      'solve(x+y=3, x-y=1)': sum,
      'solve({x+y=3, x-y=1})': sum,
      'solve([x+y=3, x-y=1], [x, y])': sum,
      'solve(x+y=3, x-y=1, x, y)': sum,
      'solve x+y=3, x-y=1': sum,
      'solve([x+y=3,x-y=1], x, y)': sum,
      // Another order of the unknowns
      'solve([a+b=3, a-b=1], [b, a])': 'linsolve(a+b=3; a-b=1, b, a)',
    });
    // One name has a value, so the others are asked for.
    expect(readNotation('x+y=a, x-y=1', known: {'a'}),
        'linsolve(x+y=a; x-y=1, x, y)');
  });

  test('commands without brackets', () {
    reads({
      'solve x^2=4': 'solve(x^2=4)',
      'solve x^2=a for x': 'solve(x^2=a, x)',
      'factor x^2-1': 'factor(x^2-1)',
      'factor (x+1)*x + 2': 'factor((x+1)*x + 2)',
      'expand (x+1)^3': 'expand((x+1)^3)',
      '10 choose 3': 'nCr(10, 3)',
      '1 + 10 choose 3': '1 + nCr(10, 3)',
      'primefactors(84)': 'factor(84)',
    });
  });

  test('matrices in double brackets', () {
    reads({
      'eigenvals([[2,1],[1,2]])': 'eigenvalues(Matrix([[2,1],[1,2]]))',
      'inverse([[2,1],[1,2]])': 'inv(Matrix([[2,1],[1,2]]))',
      'det(Matrix([[1,2],[3,4]]))': 'det(Matrix([[1,2],[3,4]]))',
    });
  });

  test('leaves alone what already means something', () {
    for (final s in [
      '2+3', 'x^2', 'solve(x^2=4, x)', 'solve(x^2-4)', 'solve (x^2=4)', //
      'diff(x^3, x)', 'integrate(x^2, x, 0, 1)', 'a = 2', 'a = 2, b = 3',
      'f(x) = x^2', 'd/2', 'd/dx(x*y, y)', '5 km to mi', 'mean([1, 2, 6])',
      'x < 3 and x > 1', 'if(x == 1, 2, 3)', 'limit(1/x, x, inf)',
      'linsolve(x + y = 3; x - y = 1, x, y)', 'sum(k^2, k, 1, 10)',
      'diff(1)', 'integrate(2)', 'derive', 'solve = 3', '2026-12-24 to days', '20% of 150', 'x + y where x = 2, y = 3',
      'gcd(12, 18)', 'expand((x+1)^2)', 'integrate(x, (x, 0, 1))'
    ]) {
      expect(readNotation(s), s, reason: s);
    }
    // Own definitions win.
    expect(readNotation('lim(3)', functions: {'lim'}), 'lim(3)');
    expect(readNotation('d/dx', known: {'d', 'dx'}), 'd/dx');
  });
}
