// lib/engine/polynomial_roots.dart
//
// All roots of a polynomial of any degree up to 24, for those without a
// readable formula. Rational roots are split off exactly, and what is left up
// to degree 2 is solved exactly as well.

import 'dart:math' as math;

import 'polynomial.dart';
import 'symbolic_web.dart';

abstract final class PolynomialRoots {
  /// The distinct roots of `source = 0` and whether all are exact, or null if
  /// that is no polynomial in [variable].
  static ({List<String> roots, bool exact})? solve(
      String source, String variable) {
    final expanded = SymbolicWeb.expand(source);
    var p = expanded == null ? null : Polynomial.tryParse(expanded);
    if (p == null || p.degree < 1 || p.degree > 24 || p.variable != variable) {
      return null;
    }
    // Each root once.
    final shared = Polynomial.gcd(p, p.derivative());
    if (shared.degree > 0) p = p.divmod(shared).quotient;

    final roots = <String>[];
    final first = p;
    for (final (re, im) in _all(first) ?? const <(double, double)>[]) {
      if (im.abs() > 1e-7) continue;
      final rational = _rational(p!, re);
      if (rational == null) continue;
      roots.add('$rational');
      p = p
          .divmod(Polynomial.fromCoeffs([-rational, Rational.one], variable))
          .quotient;
    }
    if (p!.degree < 1) return (roots: roots, exact: true);
    if (p.degree <= 2) {
      final rest = SymbolicWeb.solveList(p.toString(), variable);
      if (rest != null) return (roots: [...roots, ...rest], exact: true);
    }
    final rest = _all(p);
    if (rest == null) return null;
    for (final (re, im) in rest) {
      if (im.abs() <= 1e-9 * (1 + re.abs())) {
        roots.add(_digits(re));
      } else {
        final real = re.abs() < 1e-12 ? '' : _digits(re);
        final sign = im < 0 ? '-' : (real.isEmpty ? '' : '+');
        roots.add(real.isEmpty
            ? '$sign${_digits(im.abs())}*I'
            : '$real $sign ${_digits(im.abs())}*I');
      }
    }
    return (roots: roots, exact: false);
  }

  static double _double(Rational r) {
    // Large numerators and denominators still have an ordinary quotient.
    final shift = math.max(r.numerator.bitLength, r.denominator.bitLength) - 1000;
    return shift <= 0
        ? r.numerator.toDouble() / r.denominator.toDouble()
        : (r.numerator >> shift).toDouble() /
            (r.denominator >> shift).toDouble();
  }

  /// A fraction near [x] that is a root of [p] in exact arithmetic.
  static Rational? _rational(Polynomial p, double x) {
    for (var d = 1; d <= 60; d++) {
      final n = (x * d).roundToDouble();
      if ((n / d - x).abs() > 1e-7 * (1 + x.abs()) || n.abs() > 1e12) continue;
      final r = Rational(BigInt.from(n), BigInt.from(d));
      var value = Rational.zero;
      for (final c in p.coeffs.reversed) {
        value = value * r + c;
      }
      if (value.isZero) return r;
    }
    return null;
  }

  /// All roots at once by the method of Durand and Kerner: real ones from left
  /// to right, then the pairs.
  static List<(double, double)>? _all(Polynomial p) {
    final n = p.degree;
    if (n < 1) return const [];
    final lead = p.leading;
    final a = [for (final c in p.coeffs) _double(c / lead)];
    if (a.any((c) => !c.isFinite)) return null;
    var radius = 0.0;
    for (var i = 0; i < n; i++) {
      radius = math.max(
          radius, 2 * math.pow(a[i].abs(), 1 / (n - i)).toDouble());
    }
    if (radius == 0) return [for (var i = 0; i < n; i++) (0.0, 0.0)];
    final re = [
      for (var i = 0; i < n; i++)
        radius / 2 * math.cos(2 * math.pi * i / n + 0.4)
    ];
    final im = [
      for (var i = 0; i < n; i++)
        radius / 2 * math.sin(2 * math.pi * i / n + 0.4)
    ];
    for (var round = 0; round < 2000; round++) {
      var moved = 0.0;
      for (var i = 0; i < n; i++) {
        var (x, y) = (1.0, 0.0);
        for (var k = n - 1; k >= 0; k--) {
          (x, y) = (x * re[i] - y * im[i] + a[k], x * im[i] + y * re[i]);
        }
        var (u, v) = (1.0, 0.0);
        for (var j = 0; j < n; j++) {
          if (j == i) continue;
          final (s, t) = (re[i] - re[j], im[i] - im[j]);
          (u, v) = (u * s - v * t, u * t + v * s);
        }
        final size = u * u + v * v;
        if (size == 0) return null;
        final dx = (x * u + y * v) / size, dy = (y * u - x * v) / size;
        re[i] -= dx;
        im[i] -= dy;
        moved = math.max(moved, dx.abs() + dy.abs());
      }
      if (!moved.isFinite) return null;
      if (moved <= 1e-15 * radius) break;
      if (round == 1999 && moved > 1e-11 * radius) return null;
    }
    return [
      for (var i = 0; i < n; i++)
        (re[i], im[i].abs() <= 1e-10 * (1 + re[i].abs()) ? 0.0 : im[i])
    ]..sort((a, b) {
        final kind = (a.$2 == 0 ? 0 : 1).compareTo(b.$2 == 0 ? 0 : 1);
        if (kind != 0) return kind;
        if ((a.$1 - b.$1).abs() > 1e-9) return a.$1.compareTo(b.$1);
        final pair = a.$2.abs().compareTo(b.$2.abs());
        return (a.$2.abs() - b.$2.abs()).abs() > 1e-9
            ? pair
            : b.$2.compareTo(a.$2);
      });
  }

  static String _digits(double x) {
    final text = x.toStringAsPrecision(12);
    return text.contains('e') || !text.contains('.')
        ? text
        : text
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
  }
}
