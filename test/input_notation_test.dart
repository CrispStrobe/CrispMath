import 'package:crisp_math/utils/expression_preprocessing_utils.dart';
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
      // Was the limit of `sin(x)/x as x`.
      'limit sin(x)/x as x to 0': 'limit(sin(x)/x, x, 0)',
      'limit x to 0 sin(x)/x': 'limit(sin(x)/x, x, 0)',
      'limit of 1/n as n approaches infinity': 'limit(1/n, n, infinity)',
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

  test('functions without brackets, and bases', () {
    for (final (typed, read) in const [
      ('sin x = 0.5', 'sin(x) = 0.5'),
      ('cos 2x = 1', 'cos(2x) = 1'),
      ('ln x^2 + 1', 'ln(x^2) + 1'),
      ('sinx', 'sin(x)'),
      ('sin x cos x', 'sin(x) cos(x)'),
      ('log_2 8', 'log(8, 2)'),
      ('log₂ 32', 'log(32, 2)'),
      ('log_2(x+1)', 'log(x+1, 2)'),
      ('log base 3 of 81', 'log(81, 3)'),
      ('log 81 base 3', 'log(81, 3)'),
      ('arctan(1)', 'atan(1)'),
      ('derivative of ln(x) at 2', 'subst(diff(ln(x), x), x, 2)'),
      ('d/dx x^3 at x = 2', 'subst(diff(x^3, x), x, 2)'),
      ('taylor sin(x)', 'taylor(sin(x), x, 0, 5)'),
      ('taylor e^x at 0 order 3', 'taylor(e^x, x, 0, 3)'),
      ('limit 1/x x->0', 'limit(1/x, x, 0)'),
      ('∫ x² dx', 'integrate(x^2, x)'),
      ('derivative of 3x⁻¹⁰', 'diff(3x^(-10), x)'),
      ('3 x 4 x 5', '3 * 4 * 5'),
      ('3x4', '3 * 4'),
      ('x := 7', 'x = 7'),
      ('1_000 * 2', '1000 * 2'),
    ]) {
      expect(readNotation(typed), read, reason: typed);
    }
    // Names, units and numbers that only look like it
    for (final typed in const [
      'sin 45°', 'sqrt 2 * sqrt 8', '0x3f', '0x10 + 1', '3x + 4', 'x_1', //
      'cosine x', 'login x', 'sinh(x)', '2x 3',
    ]) {
      expect(readNotation(typed), typed, reason: typed);
    }
    expect(readNotation('3 x 4', known: {'x'}), '3 x 4');
    expect(readNotation('sinx', known: {'sinx'}), 'sinx');
    expect(readNotation('sen(x)', functions: {'sen'}), 'sen(x)');
  });

  test('values put into a formula', () {
    const cases = {
      'subst(2x^2 + sin(x), x, 3)': '(2*(3)^2 + sin((3)))',
      'subst(exp(x) + x1 + ax, x, y+1)': '(exp((y+1)) + x1 + ax)',
      'subst(subst(x + y, y, 2), x, 1)': '(((1) + (2)))',
      '1 + subst(x, x, 2)': '1 + ((2))',
      'subst(x, 3)': 'subst(x, 3)',
      'mysubst(x, x, 2)': 'mysubst(x, x, 2)',
    };
    cases.forEach((source, read) =>
        expect(expandSubstitutions(source), read, reason: source));
  });

  test('sums and integrals in words', () {
    const cases = {
      'sum k from 1 to 10': 'sum(k, k, 1, 10)',
      'sum of k^2 from 1 to 10': 'sum(k^2, k, 1, 10)',
      'sum k^2 k=1..10': 'sum(k^2, k, 1, 10)',
      'sum k=1 to 10 k^2': 'sum(k^2, k, 1, 10)',
      'sum from k=1 to 10 of k^2': 'sum(k^2, k, 1, 10)',
      '∑_{k=1}^{10} k^2': 'sum(k^2, k, 1, 10)',
      'product k from 1 to 5': 'product(k, k, 1, 5)',
      'sum(1, 2, 3)': 'sum(1, 2, 3)',
      'int x^2 dx': 'integrate(x^2, x)',
      'int_0^1 x^2 dx': 'integrate(x^2, x, 0, 1)',
      'integral 0 to 1 of x^2': 'integrate(x^2, x, 0, 1)',
      'integral from 0 to pi of sin(x) dx': 'integrate(sin(x), x, 0, pi)',
      'int(3.7)': 'int(3.7)',
      // Which of the two letters runs is not said.
      'sum a*b from 1 to 3': 'sum a*b from 1 to 3',
    };
    cases.forEach(
        (typed, read) => expect(readNotation(typed), read, reason: typed));
  });

  test('a function of a negative number, and derivatives with a tick', () {
    expect(readNotation('abs -5'), 'abs(-5)');
    expect(readNotation('2 + sin -30°'), '2 + sin(-30°)');
    expect(readNotation('abs - 5'), 'abs - 5');
    expect(readNotation('abs -5', known: {'abs'}), 'abs -5');
    const f = {'f'};
    expect(readNotation("f'(x)", functions: f), 'diff(f(x), x)');
    expect(readNotation("f''(x) + 1", functions: f), 'diff(f(x), x, 2) + 1');
    expect(readNotation("f'(2)", functions: f), 'subst(diff(f(x), x), x, 2)');
    expect(readNotation("g'(x)", functions: f), "g'(x)");
    // The notepad reads a line before it knows the functions above it.
    expect(readNotation("g'(x)", anyFunction: true), 'diff(g(x), x)');
    expect(readNotation("y'(0) = 1", anyFunction: true), "y'(0) = 1");
  });
}
