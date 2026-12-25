import 'dart:math' as math;

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/calc_number.dart';
import 'package:crisp_math/engine/calc/infinite_sum.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sums with a known value', () {
    final cases = <String, (double Function(int), int, double)>{
      '1/n^2': ((n) => 1 / (n * n), 1, math.pi * math.pi / 6),
      '1/n^4': ((n) => 1 / math.pow(n.toDouble(), 4), 1, math.pow(math.pi, 4) / 90),
      '1/n^1.5': ((n) => 1 / (n * math.sqrt(n)), 1, 2.6123753486854883),
      '1/(n(n+1))': ((n) => 1 / (n * (n + 1)), 1, 1),
      '1/(n^2+1)': ((n) => 1 / (n * n + 1), 0, 2.0766740474685811),
      '1/2^n': ((n) => math.pow(0.5, n).toDouble(), 0, 2),
      '0.9^n': ((n) => math.pow(0.9, n).toDouble(), 0, 10),
      'n/2^n': ((n) => n * math.pow(0.5, n).toDouble(), 1, 2),
      '(-1)^n/(2n+1)': ((n) => (n.isEven ? 1 : -1) / (2 * n + 1), 0, math.pi / 4),
      '(-1)^(n+1)/n': ((n) => (n.isOdd ? 1 : -1) / n, 1, math.ln2),
      '(-1)^n/sqrt(n+1)': ((n) => (n.isEven ? 1 : -1) / math.sqrt(n + 1), 0, 0.6048986434216305),
    };
    cases.forEach((name, c) =>
        expect(infiniteSum(c.$1, c.$2), closeTo(c.$3, 1e-10), reason: name));
  });

  test('no value is made up', () {
    final cases = <String, double Function(int)>{
      '1/n': (n) => 1 / n,
      '1/sqrt(n)': (n) => 1 / math.sqrt(n),
      'n': (n) => n.toDouble(),
      '1': (n) => 1,
      '(-1)^n': (n) => n.isEven ? 1 : -1,
      'n/(n+1)': (n) => n / (n + 1),
      '1/(n ln n)': (n) => 1 / ((n + 1) * math.log(n + 1)),
      'sin(n)': (n) => math.sin(n.toDouble()),
      'sin(n)/n': (n) => math.sin(n.toDouble()) / n,
      '2^n': (n) => math.pow(2, n).toDouble(),
    };
    cases.forEach((name, f) => expect(() => infiniteSum(f, 1), throwsA(isA<CalcError>()),
        reason: name));
  });

  test('as it is typed', () {
    String of(String s) => ExtendedCalculator.evaluate(s).text;
    expect(double.parse(of('sum(1/n^2, n, 1, inf)')), closeTo(1.6449340668, 1e-9));
    expect(double.parse(of('sum(1/n!, n, 0, oo)')), closeTo(math.e, 1e-12));
    expect(double.parse(of('sum(x^k/k!, k, 0, ∞) where x = 2')),
        closeTo(math.exp(2), 1e-9));
    expect(of('sum(1/n, n, 1, inf)'), 'Error: the sum does not converge');
    expect(of('sum(k, 1, 100)'), '5050');
  });
}
