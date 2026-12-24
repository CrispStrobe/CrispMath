// lib/engine/numerical.dart
//
// Pure-Dart numerical helpers extracted from CalculatorEngine so they can be
// unit tested without the SymEngine bridge.

/// Composite Simpson's rule with `n` subintervals (must be even).
/// `f` is the integrand. Returns null if any sample is non-finite.
double? simpson(double Function(double x) f, double a, double b,
    {int n = 200}) {
  if (n.isOdd) n++;
  if (a == b) return 0;
  final sign = b > a ? 1.0 : -1.0;
  final lo = a < b ? a : b;
  final hi = a < b ? b : a;
  final h = (hi - lo) / n;
  final f0 = f(lo);
  final fn = f(hi);
  if (!f0.isFinite || !fn.isFinite) return null;
  var sum = f0 + fn;
  for (var i = 1; i < n; i++) {
    final x = lo + i * h;
    final fi = f(x);
    if (!fi.isFinite) return null;
    sum += (i.isEven ? 2 : 4) * fi;
  }
  return sign * sum * h / 3.0;
}

/// One-sided numerical limit. Evaluates `f` near `point ± eps` and at a
/// tighter `eps2`. Returns the converged value or null if the two sides
/// disagree.
double? oneSidedLimit(double Function(double x) f, double point,
    {double eps = 1e-4, double eps2 = 1e-7, double tolerance = 1e-3}) {
  final l2 = f(point - eps2);
  final r2 = f(point + eps2);
  if (!l2.isFinite || !r2.isFinite) return null;
  if ((l2 - r2).abs() / (1 + l2.abs()) > tolerance) return null;
  return (l2 + r2) / 2;
}

/// Limit at +infinity. Evaluates `f` at two large positive arguments;
/// returns the converged value or null if they disagree.
double? limitAtInfinity(double Function(double x) f,
    {double tolerance = 1e-6}) {
  final a = f(1e10);
  final b = f(1e12);
  if (!a.isFinite || !b.isFinite) return null;
  if ((a - b).abs() / (1 + a.abs()) > tolerance) return null;
  return b;
}

/// The limit of `f(t)` as `t` falls to 0, from samples at ever smaller `t`:
/// a number, ±infinity where the values keep growing, or NaN where `f` is
/// defined nowhere near 0. Null where the values do not settle.
double? limitFromAbove(double Function(double t) f) {
  // Not 1/2, 1/4, …, where `sin(pi/t)` would look like a constant.
  final t = [0.0617];
  // `1 << k` would be wrong in a browser, where shifts end at 32 bits.
  while (t.length < 36) {
    t.add(t.last / 2);
  }
  final y = [for (final v in t) f(v)];
  if (y.every((v) => v.isNaN)) return double.nan;

  // Growing without end. A value that is too large for a double ends the
  // samples early.
  final end = y.indexWhere((v) => !v.isFinite);
  final grown = end < 0 ? y : y.sublist(0, end);
  final huge = end > 0 && grown.last.abs() > 1e100;
  if (end < 0 || huge) {
    final last = grown.length > 14 ? grown.sublist(grown.length - 14) : grown;
    final rise = [
      for (var i = 1; i < last.length; i++) last[i] - last[i - 1]
    ];
    // How much larger each step is than the one before.
    final pace = [
      for (var i = 1; i < rise.length; i++) (rise[i] / rise[i - 1]).abs()
    ];
    final oneWay = rise.length >= 3 &&
        rise.every((r) => r != 0 && r.sign == rise.first.sign);
    if (oneWay &&
        last.last.abs() > last.first.abs() &&
        last.last.sign == rise.first.sign &&
        // The steps of a series that converges become smaller.
        pace.every((p) => p >= 0.98) &&
        pace.last >= 0.95 * pace[pace.length - 2]) {
      return rise.first.sign * double.infinity;
    }
    // Steps that shrink at a steady pace, as those of `sqrt(t)`, add up.
    if (oneWay && end < 0) {
      final p = pace.last;
      if (p < 0.98 && pace.every((q) => (q - p).abs() < 1e-6 * p)) {
        final rest = last.last + rise.last * p / (1 - p);
        return rest.abs() < 1e-6 * last.first.abs() ? 0 : rest;
      }
    }
  }

  bool close(double a, double b, double by) =>
      (a - b).abs() <= by * (1 + b.abs());

  // Extrapolated from farther away, where it does not.
  double? best;
  var gap = 1e-9;
  final size = y.fold(0.0, (m, v) => v.isFinite && v.abs() > m ? v.abs() : m);
  var row = <double>[];
  double? before, beforeThat;
  for (final v in y.take(20)) {
    if (!v.isFinite) {
      row = [];
      before = beforeThat = null;
      continue;
    }
    final next = [v];
    for (var j = 0; j < row.length && j < 8; j++) {
      next.add(next[j] + (next[j] - row[j]) / ((1 << (j + 1)) - 1));
    }
    row = next;
    final now = next.last;
    if (before != null && beforeThat != null) {
      final apart = ((now - before).abs() + (now - beforeThat).abs()) /
          (now.abs() > 1e-3 * size ? now.abs() : 1e-3 * size + 1e-300);
      if (apart < gap) {
        gap = apart;
        best = now;
      }
    }
    beforeThat = before;
    before = now;
  }
  if (best != null && close(f(1e-5), best, 0.02)) {
    // Very near 0 rounding may leave nothing of a difference. But a value
    // there that is no rounding error speaks against what was extrapolated.
    final there = f(1e-12), beside = f(1.0007e-12);
    final moved = there.isFinite &&
        there != 0 &&
        !close(there, best, 1e-3) &&
        (there - beside).abs() < 1e-2 * (there - best).abs();
    if (!moved) return best.abs() <= 1e-13 * size ? 0 : best;
  }
  final near = f(1e-10), nearest = f(1e-12);
  return near.isFinite && nearest.isFinite && close(near, nearest, 1e-6)
      ? nearest
      : null;
}
