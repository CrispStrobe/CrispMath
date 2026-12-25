import 'dart:math' as math;

import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/engine/numerical.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final engine = CalculatorEngine();
  void check(Map<(String, String), Object> limits) {
    for (final MapEntry(key: (f, at), value: want) in limits.entries) {
      final got = engine.limit(f, 'x', at);
      final reason = 'limit of $f at $at';
      if (want is num) {
        final value = NumericFallbackEvaluator.evalNumeric(got);
        expect(value, isNotNull, reason: '$reason: $got');
        expect(value, closeTo(want, 1e-7 * (1 + want.abs())),
            reason: reason);
      } else {
        expect(got, contains(want), reason: reason);
      }
    }
  }

  test('limits that textbooks have', () {
    check({
      ('(1+1/x)^x', 'oo'): math.e,
      ('(1+2/x)^(3*x)', 'oo'): math.exp(6),
      ('((x+1)/(x-1))^x', 'oo'): math.exp(2),
      ('(1+x)^(1/x)', '0'): math.e,
      ('sin(x)/x', '0'): 1,
      ('(1-cos(x))/x^2', '0'): 0.5,
      ('(x^2-4)/(x-2)', '2'): 4,
      ('(exp(x)-1)/x', '0'): 1,
      ('sin(x)/x', 'oo'): 0,
      ('x*sin(1/x)', '0'): 0,
      ('exp(-x)', 'oo'): 0,
      ('atan(x)', 'oo'): math.pi / 2,
      ('atan(x)', '-oo'): -math.pi / 2,
      ('sqrt(x^2+x)-x', 'oo'): 0.5,
      // Rounding leaves 0 of these very near the limit.
      ('x*(sqrt(x^2+1)-x)', 'oo'): 0.5,
      ('x^2*(1-cos(1/x))', 'oo'): 0.5,
      ('(1-cos(x-1))/(x-1)^2', '1'): 0.5,
      ('(tan(x)-sin(x))/x^3', '0'): 0.5,
      ('(exp(x)-1-x)/x^2', '0'): 0.5,
    });
  });

  test('beyond every number is infinity, not a large number', () {
    check({
      ('1/x^2', '0'): RegExp(r'^∞$'),
      ('-1/(x-3)^2', '3'): RegExp(r'^-∞$'),
      ('x^2', 'oo'): RegExp(r'^∞$'),
      ('x^3', '-oo'): RegExp(r'^-∞$'),
      ('exp(x)', 'oo'): RegExp(r'^∞$'),
      ('ln(x)', '0'): RegExp(r'^-∞$'),
      ('ln(x)', 'oo'): RegExp(r'^∞$'),
      ('sqrt(x)', 'oo'): RegExp(r'^∞$'),
    });
  });

  test('defined on one side only', () {
    check({
      ('x*ln(x)', '0'): 0,
      ('x^x', '0'): 1,
      ('sqrt(x)', '0'): 0,
      ('3+x^(1/3)', '0'): 3,
    });
  });

  test('no limit is not given one', () {
    check({
      ('1/x', '0'): 'left and right limits differ (left=-∞, right=∞)',
      ('abs(x)/x', '0'): 'left and right limits differ (left=-1, right=1)',
      // Defined on both sides: 0 from the left, infinity from the right.
      ('exp(1/x)', '0'): 'left and right limits differ (left=0, right=∞)',
      ('sin(x)', 'oo'): 'Error',
      ('sin(1/x)', '0'): 'Error',
      ('sin(pi*x)', 'oo'): 'Error',
      ('x*(1+sin(x))', 'oo'): 'Error',
      ('cos(x)*x', 'oo'): 'Error',
      ('sqrt(-x^2-1)', '0'): 'Error',
    });
  });

  test('a sum with a quotient in it is no quotient', () {
    check({
      ('x + sin(x)/x', '0'): 1,
      ('sin(x)/x + x', '0'): 1,
      ('x - (1-cos(x))/x', '0'): 0,
      ('2 + (x^2-4)/(x-2)', '2'): 6,
      ('(x^2-4)/(x-2)*x', '2'): 8,
      ('1 + x/3^x', 'oo'): 1,
      ('-x/(x+1)', 'oo'): -1,
      ('1e-3/x', 'oo'): 0,
    });
  });

  test('numerator and denominator too large for a number', () {
    check({
      ('2^x/3^x', 'oo'): 0,
      ('(3^x+1)/(3^x-1)', 'oo'): 1,
      ('(2*3^x+1)/(3^x-x)', 'oo'): 2,
      ('exp(x)/2^x', 'oo'): RegExp(r'^∞$'),
      ('exp(x)/exp(x^2)', 'oo'): 0,
      ('2^x*sin(x)/2^x', 'oo'): 'Error',
      ('sqrt(100-x)/x', 'oo'): 'Error',
    });
  });

  test('derivatives that grow without end are given up', () {
    // With the native library each of these took minutes.
    final time = Stopwatch()..start();
    check({
      ('((x+1)/(x-1))^x', 'oo'): math.exp(2),
      ('(1+1/x)^x', '-oo'): math.e,
      ('(x+1)^x/x^x', 'oo'): 'Error',
    });
    expect(time.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('a function that changes only far out is not judged too early', () {
    // 0 as far as the samples in the middle can tell, 1 in the end.
    for (final far in [1e6, 1e8, 1e9, 1e11, 1e12]) {
      final v = limitFromAbove((t) => 1 / (1 + far * t));
      expect(v == null || (v - 1).abs() < 1e-5, isTrue, reason: '$far: $v');
    }
    expect(limitFromAbove((t) => 1e-11 + t), closeTo(1e-11, 1e-13));
  });
}
