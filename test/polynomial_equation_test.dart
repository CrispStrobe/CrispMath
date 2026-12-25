import 'dart:math' as math;

import 'package:crisp_math/engine/polynomial_equation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void reads(String text, Map<Powers, double> terms) {
    final read = parsePolynomialEquation(text);
    expect(read, isNotNull, reason: text);
    expect(read!.terms.keys.toSet(), terms.keys.toSet(), reason: text);
    terms.forEach((powers, value) =>
        expect(read.terms[powers], closeTo(value, 1e-12), reason: text));
  }

  const x2 = (2, 0, 0), xy = (1, 1, 0), y2 = (0, 2, 0);
  const x = (1, 0, 0), y = (0, 1, 0), z = (0, 0, 1), one = (0, 0, 0);

  test('equations as they are written', () {
    reads('x^2/9 + y^2/4 = 1', {x2: 1 / 9, y2: 1 / 4, one: -1});
    reads('(x − 2)² + (y − 3)² = 9', {x2: 1, x: -4, y2: 1, y: -6, one: 4});
    reads('y = 2x²', {y: 1, x2: -2});
    reads('2xy = 3', {xy: 2, one: -3});
    reads('x·y=1', {xy: 1, one: -1});
    reads('0,5x**2 = 2', {x2: .5, one: -2});
    reads('-x^2 = 4', {x2: -1, one: -4});
    reads('x^2 + y^2 - 25', {x2: 1, y2: 1, one: -25});
    reads('(x+y)(x-y) = 1', {x2: 1, y2: -1, one: -1});
    reads('x + 2y − 2z = 6', {x: 1, y: 2, z: -2, one: -6});
    reads('sqrt(4)x = 2pi', {x: 2, one: -2 * math.pi});
    reads('3x/2 = -(y - 1)', {x: 1.5, y: 1, one: -1});
    reads('x/2y = 1', {xy: .5, one: -1});
  });

  test('what is none is not read', () {
    for (final text in [
      '', '=', 'x =', '= 1', 'x = 1 = 2', 'sin(x) = 1', 'x + a = 1', //
      '1/x = 2', 'x^y = 2', 'x^-1 = 2', 'x^0.5 = 1', '(x = 1', 'x) = 1',
      'x +', '2 3', 'x^999 = 1', '1/0 = x', 'sqrt(x) = 1',
    ]) {
      expect(parsePolynomialEquation(text), isNull, reason: text);
    }
  });

  test('what is equal cancels', () {
    expect(parsePolynomialEquation('(x+1)^2 = x^2 + 2x + 1')!.terms, isEmpty);
    reads('0.1x + 0.2x = 0.3x + 1', {one: -1});
  });
}
