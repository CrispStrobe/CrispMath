// lib/engine/improper_integral.dart
//
// Integrals up to infinity, by two ways that do not depend on each other:
// the antiderivative far out, and double exponential quadrature. A value is
// given where they agree, or where one of them is conclusive by itself.

import 'dart:math' as math;

import 'numeric_fallback.dart';

class ImproperIntegral {
  static const diverges = 'Error: the integral does not converge';
  static const undecided =
      'Error: could not determine whether the integral converges';

  /// 1 for `oo`, -1 for `-oo`, 0 for anything else.
  static int infinity(String bound) {
    final text = bound.trim().toLowerCase().replaceAll(' ', '');
    final m = RegExp(r'^\(?([+-]?)(?:oo|inf|infinity|∞|\\infty)\)?$')
        .firstMatch(text);
    return m == null ? 0 : (m[1] == '-' ? -1 : 1);
  }

  /// The value or an error, or null when neither bound is infinite.
  /// [antiderivative] belongs to [integrand] and may be missing.
  static ({double? value, String? error})? evaluate(
      String integrand, String x, String lower, String upper,
      {String? antiderivative}) {
    final from = infinity(lower), to = infinity(upper);
    if (from == 0 && to == 0) return null;
    if (from == to) return (value: 0, error: null);
    final compiled = NumericFallbackEvaluator.compile(integrand);
    if (compiled == null) return (value: null, error: undecided);
    double f(double at) => compiled.evaluate({x: at}) ?? double.nan;

    double? edge(String bound, int infinite) => infinite != 0
        ? infinite * double.infinity
        : NumericFallbackEvaluator.evalNumeric(bound);
    var a = edge(lower, from), b = edge(upper, to);
    if (a == null || b == null || a.isNaN || b.isNaN) {
      return (
        value: null,
        error: 'Error: integration bounds must evaluate to numbers'
      );
    }
    final sign = a > b ? -1.0 : 1.0;
    if (a > b) (a, b) = (b, a);

    final F = antiderivative == null
        ? null
        : NumericFallbackEvaluator.compile(antiderivative.replaceAll('·', '*'));
    double at(double p) => F?.evaluate({x: p}) ?? double.nan;

    // Both sides on their own: ∞ - ∞ is no value.
    var sum = 0.0;
    final middle = a.isFinite ? a : (b.isFinite ? b : _center(f));
    for (final side in [if (b.isInfinite) 1, if (a.isInfinite) -1]) {
      final part = _half((d) => f(middle + side * d),
          F == null ? null : (d) => side * at(middle + side * d));
      if (part.error != null) return part;
      sum += part.value!;
    }
    // The halves of an odd function cancel but for rounding.
    if (sum.abs() < 1e-13) sum = 0;
    return (value: sign * sum, error: null);
  }

  /// Where to cut the whole line: where most of the function is.
  static double _center(double Function(double) f) {
    var best = 0.0, top = (f(0).isFinite ? f(0).abs() : 0.0) * 1.001;
    for (var i = -400; i <= 400; i++) {
      final p = i / 4, v = f(p).abs();
      if (v.isFinite && v > top) (best, top) = (p, v);
    }
    return best;
  }

  /// ∫₀^∞ g, with G the antiderivative.
  static ({double? value, String? error}) _half(
      double Function(double) g, double Function(double)? antiderivative) {
    final direct = _expSinh(g);
    final far = antiderivative == null ? null : _limit(antiderivative);
    if (far == null || far.isNaN) {
      return direct == null
          ? (value: null, error: undecided)
          : (value: direct, error: null);
    }
    if (far.isInfinite) {
      return direct == null
          ? (value: null, error: diverges)
          : (value: direct, error: null);
    }
    final start = _start(antiderivative!);
    if (start == null) {
      return direct == null
          ? (value: null, error: undecided)
          : (value: direct, error: null);
    }
    final difference = far - start;
    if (direct != null &&
        (direct - difference).abs() <=
            1e-9 * math.max(1.0, difference.abs())) {
      return (value: direct, error: null);
    }
    // The antiderivative may jump at a pole. Piece by piece it has to give
    // what the integrand gives.
    var piece = start;
    for (var i = 0; i < 48; i++) {
      final next = antiderivative(i + 1.0);
      final measured = _tanhSinh(g, i.toDouble(), i + 1.0);
      if (measured == null ||
          !next.isFinite ||
          (next - piece - measured).abs() >
              1e-8 * math.max(1.0, measured.abs())) {
        return direct == null
            ? (value: null, error: undecided)
            : (value: direct, error: null);
      }
      piece = next;
    }
    return (value: difference, error: null);
  }

  /// G at 0, also where it has only a limit there.
  static double? _start(double Function(double) g) {
    final there = g(0);
    if (there.isFinite) return there;
    final near = g(1e-14), nearer = g(1e-16);
    return near.isFinite && nearer.isFinite && (near - nearer).abs() < 1e-6
        ? nearer
        : null;
  }

  /// G far out: a number, infinity where it grows without end, or NaN.
  static double _limit(double Function(double) g) {
    final values = [for (var k = 4; k <= 14; k += 2) g(math.pow(10.0, k) * 1.7)];
    final finite = values.where((v) => v.isFinite).toList();
    if (values.any((v) => v.isInfinite)) return double.infinity;
    if (finite.length < values.length) return double.nan;
    final last = finite.last;
    final size = math.max(1.0, last.abs());
    if ((last - finite[finite.length - 2]).abs() < 1e-11 * size &&
        (last - finite[finite.length - 3]).abs() < 1e-9 * size) {
      return last;
    }
    // Steady growth over ten decades, as of ln(x) or √x. Slower growth, as of
    // ln(ln(x)), looks like slow convergence and is left open.
    var growing = true;
    for (var i = 2; i < finite.length; i++) {
      final step = finite[i] - finite[i - 1], before = finite[i - 1] - finite[i - 2];
      if (step * before <= 0 || step.abs() < 0.98 * before.abs()) growing = false;
    }
    if (growing) return double.infinity;
    // Waves that never get smaller, as of cos(x)
    double spread(double from) {
      final wave = [for (var i = 0; i < 200; i++) g(from + i * 0.0731)];
      return wave.any((v) => !v.isFinite)
          ? double.nan
          : wave.reduce(math.max) - wave.reduce(math.min);
    }

    final near = spread(1e5), distant = spread(1e8);
    return near > 1e-3 && distant > 0.9 * near ? double.infinity : double.nan;
  }

  /// ∫₀^∞ g with x = exp(π/2·sinh t), or null where it does not settle.
  static double? _expSinh(double Function(double) g) {
    double term(double t) {
      final x = math.exp(math.pi / 2 * _sinh(t));
      if (x == 0 || x.isInfinite) return 0;
      final v = g(x);
      return v == 0 ? 0 : v * (math.pi / 2 * _cosh(t) * x);
    }

    double? before;
    for (var level = 4; level <= 8; level++) {
      final h = 1.0 / (1 << level);
      var sum = 0.0, largest = 0.0;
      final span = (6 / h).round();
      final terms = [for (var i = -span; i <= span; i++) term(i * h)];
      // Next to 0 and far out `x³/(e^x - 1)` is 0/0 or ∞/∞ for a computer.
      var first = 0, last = terms.length - 1;
      while (first < last && !terms[first].isFinite) {
        first++;
      }
      while (last > first && !terms[last].isFinite) {
        last--;
      }
      if (first * h > 3.2 || (terms.length - 1 - last) * h > 3.2) return null;
      for (var i = first; i <= last; i++) {
        if (!terms[i].isFinite) return null;
        sum += terms[i];
        largest = math.max(largest, terms[i].abs());
      }
      // What lies beyond the ends has to be nothing.
      for (final end in [first, first + 1, last - 1, last]) {
        if (terms[end].abs() > 1e-13 * largest) return null;
      }
      sum *= h;
      if (before != null &&
          (sum - before).abs() <= 1e-12 * math.max(1e-3, sum.abs())) {
        // A narrow peak can lie between all points.
        return sum == 0 && largest == 0 ? null : sum;
      }
      before = sum;
    }
    return null;
  }

  static double? _tanhSinh(double Function(double) g, double a, double b) {
    final half = (b - a) / 2, middle = (a + b) / 2;
    double? before;
    for (var level = 3; level <= 7; level++) {
      final h = 1.0 / (1 << level);
      var sum = 0.0;
      final span = (3.2 / h).round();
      for (var i = -span; i <= span; i++) {
        final s = math.pi / 2 * _sinh(i * h);
        final u = _tanh(s);
        final x = middle + half * u;
        if (x <= a || x >= b) continue;
        final v = g(x);
        if (!v.isFinite) return null;
        sum += v * math.pi / 2 * _cosh(i * h) / (_cosh(s) * _cosh(s));
      }
      sum *= h * half;
      if (before != null && (sum - before).abs() < 1e-10 * math.max(1.0, sum.abs())) {
        return sum;
      }
      before = sum;
    }
    return null;
  }

  static double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;
  static double _cosh(double x) => (math.exp(x) + math.exp(-x)) / 2;
  static double _tanh(double x) => _sinh(x) / _cosh(x);
}
