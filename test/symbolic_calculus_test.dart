import 'package:crisp_math/engine/symbolic_calculus.dart';
import 'package:crisp_math/engine/symbolic_integral.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('derivatives, written as in a book', () {
    const cases = {
      'x^2*exp(3x)/(x+1)': 'x*(3x^2 + 4x + 2)*exp(3x)/(x + 1)^2',
      'ln(x)/x': '(1 - ln(x))/x^2',
      'sqrt(x^2+1)': 'x/sqrt(x^2 + 1)',
      'x*sqrt(x^2+1)': '(2x^2 + 1)/sqrt(x^2 + 1)',
      'x^x': 'x^x*(ln(x) + 1)',
      'sin(2x)^2': '4*cos(2x)*sin(2x)',
      '(x+1)/(x-1)': '-2/(x - 1)^2',
      '2^x': '2^x*ln(2)',
      '1/sqrt(x)': '-1/(2*x^(3/2))',
      'a*x^2+b*x': '2*a*x + b',
      'atan(x)': '1/(x^2 + 1)',
      'sqrt(12)*x': '2*sqrt(3)',
      'log10(x)': '1/(x*ln(10))',
      'abs(x)': 'x/abs(x)',
    };
    cases.forEach((f, d) =>
        expect(SymbolicCalculus.differentiate(f, 'x'), d, reason: f));
  });

  test('what has no rule gives no answer', () {
    for (final f in ['gamma(x)', 'floor(x)', 'x = 2', 'foo(x)', '3', 'x +']) {
      expect(SymbolicCalculus.differentiate(f, 'x'), isNull, reason: f);
    }
  });

  test('a wrong slope is told from a right one', () {
    bool check(String f, String d) => SymbolicCalculus.isDerivativeOf(
        SymbolicCalculus.read(f)!, SymbolicCalculus.read(d)!, 'x');
    expect(check('sin(x)', 'cos(x)'), isTrue);
    expect(check('sin(x)', '-cos(x)'), isFalse);
    expect(check('x^2', '2x + 1/1000'), isFalse);
    expect(check('ln(x)', '1/x^2'), isFalse);
  });

  test('antiderivatives by table, parts and substitution', () {
    const cases = {
      'ln(x)': 'x*ln(x) - x',
      'x^2*ln(x)': 'x^3*ln(x)/3 - x^3/9',
      'cos(x)^2': 'sin(2x)/4 + x/2',
      'sin(x)^2*cos(x)': 'sin(x)^3/3',
      'tan(x)': '-ln(abs(cos(x)))',
      'x^2*exp(x)': '(x^2 - 2x + 2)*exp(x)',
      'x*exp(-x)': '-(x + 1)*exp(-x)',
      'exp(x)*sin(x)': '(sin(x) - cos(x))*exp(x)/2',
      'x*exp(x^2)': 'exp(x^2)/2',
      'x/sqrt(x^2+1)': 'sqrt(x^2 + 1)',
      '1/sqrt(1-x^2)': 'asin(x)',
      '1/(x*ln(x))': 'ln(abs(ln(x)))',
      'exp(x)/(1+exp(x))': 'ln(exp(x) + 1)',
      'x*sqrt(x+1)': '2*(x + 1)^(5/2)/5 - 2*(x + 1)^(3/2)/3',
      'sin(sqrt(x))': '2*sin(sqrt(x)) - 2*cos(sqrt(x))*sqrt(x)',
    };
    cases.forEach((f, anti) =>
        expect(SymbolicIntegral.integrate(f, 'x'), anti, reason: f));
  });

  test('without an elementary antiderivative there is none', () {
    for (final f in ['exp(-x^2)', 'sin(x)/x', 'sin(x^2)', '1/ln(x)', 'x^x']) {
      expect(SymbolicIntegral.integrate(f, 'x'), isNull, reason: f);
    }
  });
}
