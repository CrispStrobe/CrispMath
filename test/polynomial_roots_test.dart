import 'dart:math' as math;

import 'package:crisp_math/engine/polynomial_roots.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('exact where every factor has degree 1 or 2', () {
    final four = PolynomialRoots.solve('x^4 - 5*x^2 + 4', 'x')!;
    expect(four.exact, isTrue);
    expect(four.roots, ['-2', '-1', '1', '2']);
    final cube = PolynomialRoots.solve('x^3 - 1', 'x')!;
    expect(cube.exact, isTrue);
    expect(cube.roots, hasLength(3));
    expect(cube.roots.first, '1');
    // A double root counts once.
    expect(PolynomialRoots.solve('(x-1/3)^2*(x+2)', 'x')!.roots, ['-2', '1/3']);
  });

  test('all roots of a quintic, in decimals', () {
    final all = PolynomialRoots.solve('x^5 - x - 1', 'x')!;
    expect(all.exact, isFalse);
    expect(all.roots, hasLength(5));
    expect(all.roots.first, '1.16730397826');
    for (final root in all.roots) {
      final m = RegExp(r'^(-?[\d.]+)(?: ([+-]) ([\d.]+)\*I)?$').firstMatch(root)!;
      final re = double.parse(m[1]!);
      final im = m[3] == null
          ? 0.0
          : double.parse(m[3]!) * (m[2] == '-' ? -1 : 1);
      final size = math.pow(re * re + im * im, 2.5), turn = 5 * math.atan2(im, re);
      expect(size * math.cos(turn) - re - 1, closeTo(0, 1e-9));
      expect(size * math.sin(turn) - im, closeTo(0, 1e-9));
    }
  });

  test('declines what is no polynomial in the variable', () {
    for (final f in ['sin(x)', 'x*y', '5', '1/x', 'y^2 - 1']) {
      expect(PolynomialRoots.solve(f, 'x'), isNull, reason: f);
    }
  });
}
