// lib/engine/calc/infinite_sum.dart
//
// The value of `sum(1/n^2, n, 1, inf)`. Three kinds of terms are understood:
// those that shrink like a power of a number, those that shrink like a power
// of n, and both with alternating signs. Everything else is refused, because
// adding up many terms looks like a result even where there is none.

import 'dart:math' as math;

import 'calc_number.dart';

const _diverges = CalcError('the sum does not converge');
const _unknown = CalcError('the infinite sum could not be calculated');

double infiniteSum(double Function(int) term, int first) {
  double t(num n) {
    final double value;
    try {
      value = term(n.toInt());
    } on CalcError {
      // `100!` leaves the range long after the term stopped to matter.
      if (n > first + 100) return 0;
      rethrow;
    }
    return value;
  }

  // Terms that shrink by a factor.
  final head = [for (var n = first; n < first + 60; n++) t(n)];
  if (head.any((v) => v.isNaN || v.isInfinite)) throw _unknown;
  if (head.every((v) => v == 0)) return 0;
  final tail = head.sublist(40);
  if (tail.every((v) => v == 0)) return head.fold(0.0, (a, b) => a + b);
  var fast = true;
  for (var i = 1; i < tail.length; i++) {
    if (tail[i - 1] == 0 || (tail[i] / tail[i - 1]).abs() > 0.985) fast = false;
  }
  // 1/n² shrinks as much at first, but not later on.
  final late = t(first + 1000);
  if (late != 0 && (t(first + 1001) / late).abs() > 0.985) fast = false;
  if (fast) {
    var sum = 0.0, carry = 0.0, small = 0;
    for (var n = first; n < first + 6000; n++) {
      final v = t(n);
      if (!v.isFinite) throw _unknown;
      final y = v - carry, s = sum + y;
      carry = (s - sum) - y;
      sum = s;
      small = v.abs() <= 1e-18 * math.max(sum.abs(), 1e-300) ? small + 1 : 0;
      if (small > 3) return sum;
    }
    throw _unknown;
  }

  // The power of n, measured far out where nothing else is left of it.
  final far = [for (final n in [1000, 1001, 10000, 10001, 100000, 100001]) t(first + n)];
  if (far.any((v) => v == 0 || !v.isFinite)) throw _unknown;
  final alternating = [0, 2, 4].every((i) => far[i].sign != far[i + 1].sign) &&
      [for (var i = 1; i < tail.length; i++) tail[i].sign != tail[i - 1].sign]
          .every((b) => b);
  final oneSign = far.every((v) => v.sign == far.first.sign) &&
      tail.every((v) => v.sign == far.first.sign);
  if (!alternating && !oneSign) throw _unknown;
  double slope(int i, int n) =>
      -math.log((far[i + 2] / far[i]).abs()) /
      math.log((first + n * 10) / (first + n));
  final near = slope(0, 1000), p = slope(2, 10000);
  if (p <= 1e-3) throw _diverges;
  if (oneSign && p <= 1 + 1e-4 && (near - p).abs() < 1e-2) throw _diverges;
  // A logarithm among the terms bends the slope.
  if ((near - p).abs() > 1e-2) throw _unknown;

  if (alternating) {
    final a = _alternating(t, first, 24), b = _alternating(t, first, 32);
    if ((a - b).abs() > 1e-11 * math.max(1, b.abs())) throw _unknown;
    return b;
  }

  // The rest after N terms is N^(1-p)·(c0 + c1/N + …): doubling N and taking
  // the difference removes one part after the other.
  final power = _simple(p);
  if (power == null) throw _unknown;
  final sums = <double>[];
  var sum = 0.0, carry = 0.0, n = 0;
  for (var stop = 16; stop <= 2048; stop *= 2) {
    for (; n < stop; n++) {
      final y = t(first + n) - carry, s = sum + y;
      carry = (s - sum) - y;
      sum = s;
    }
    sums.add(sum);
  }
  var row = sums, previous = double.nan;
  var best = sums.last, error = double.infinity;
  // Half steps, for terms such as 1/(n·sqrt(n + 1)).
  for (var k = 0; row.length > 1; k++) {
    final factor = math.pow(2, power - 1 + k).toDouble();
    row = [
      for (var i = 1; i < row.length; i++)
        (factor * row[i] - row[i - 1]) / (factor - 1)
    ];
    final change = (row.last - previous).abs();
    if (change < error) {
      error = change;
      best = row.last;
    }
    previous = row.last;
  }
  if (!(error < 1e-10 * math.max(1, best.abs()))) throw _unknown;
  return best;
}

/// Cohen, Rodriguez Villegas and Zagier: [n] terms give about 0.76·n digits.
double _alternating(double Function(num) t, int first, int n) {
  var d = math.pow(3 + math.sqrt(8), n).toDouble();
  d = (d + 1 / d) / 2;
  var b = -1.0, c = -d, s = 0.0;
  for (var k = 0; k < n; k++) {
    c = b - c;
    s += c * t(first + k) * (k.isEven ? 1 : -1);
    b = b * (k + n) * (k - n) / ((k + 0.5) * (k + 1));
  }
  return s / d;
}

/// [p] as the halves, thirds and quarters it is meant to be.
double? _simple(double p) {
  for (final d in const [1, 2, 3, 4, 5, 10]) {
    final near = (p * d).roundToDouble() / d;
    if ((near - p).abs() < 2e-3) return near;
  }
  return null;
}
