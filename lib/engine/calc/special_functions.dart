// lib/engine/calc/special_functions.dart
//
// Double-precision special functions for the extended calculator language.
// Each routine picks a representation without cancellation for its argument
// range; test/calc_special_functions_test.dart checks them against mpmath values.

import 'dart:math' as math;

import '../polynomial.dart' show Rational;
import 'calc_number.dart';

const double eulerGamma = 0.5772156649015329;
const double _eps = 1e-17;
const double _tiny = 1e-300;

const List<double> _lanczos = [
  0.99999999999980993, 676.5203681218851, -1259.1392167224028, //
  771.32342877765313, -176.61502916214059, 12.507343278686905, //
  -0.13857109526572012, 9.9843695780195716e-6, 1.5056327351493116e-7,
];

double lgamma(double x) {
  if (x <= 0 && x == x.floorToDouble()) return double.infinity;
  if (x < 0.5) {
    return math.log(math.pi / math.sin(math.pi * x).abs()) - lgamma(1 - x);
  }
  if (x > 1e6) {
    return (x - 0.5) * math.log(x) - x + 0.5 * math.log(2 * math.pi) +
        1 / (12 * x);
  }
  x -= 1;
  var a = _lanczos[0];
  for (var i = 1; i < 9; i++) {
    a += _lanczos[i] / (x + i);
  }
  final t = x + 7.5;
  return 0.5 * math.log(2 * math.pi) + (x + 0.5) * math.log(t) - t + math.log(a);
}

double gammaFn(double x) {
  if (x == x.floorToDouble()) {
    if (x <= 0) throw const CalcError('gamma has a pole there');
    if (x <= 171) {
      var f = 1.0;
      for (var i = 2; i < x; i++) {
        f *= i;
      }
      return f;
    }
  }
  if (x < 0.5) return math.pi / (math.sin(math.pi * x) * gammaFn(1 - x));
  if (x > 171.7) throw const CalcError('result is too large');
  x -= 1;
  var a = _lanczos[0];
  for (var i = 1; i < 9; i++) {
    a += _lanczos[i] / (x + i);
  }
  final t = x + 7.5;
  // Split the power so 170! does not overflow on the way.
  final half = math.pow(t, (x + 0.5) / 2).toDouble();
  return math.sqrt(2 * math.pi) * half * math.exp(-t) * half * a;
}

Num gammaComplex(Num z) {
  if (z.isReal) return Num.real(gammaFn(z.re));
  if (z.re < 0.5) {
    final s = complexSin(z * Num.real(math.pi));
    return Num.real(math.pi) / (s * gammaComplex(Num.one - z));
  }
  final x = z - Num.one;
  var a = Num.real(_lanczos[0]);
  for (var i = 1; i < 9; i++) {
    a = a + Num.real(_lanczos[i]) / (x + Num.int(i));
  }
  final t = x + Num.real(7.5);
  return Num.real(math.sqrt(2 * math.pi)) *
      t.pow(x + Num.real(0.5)) *
      complexExp(-t) *
      a;
}

double digamma(double x) {
  if (x <= 0 && x == x.floorToDouble()) {
    throw const CalcError('digamma has a pole there');
  }
  if (x < 0) return digamma(1 - x) - math.pi / math.tan(math.pi * x);
  var out = 0.0;
  while (x < 12) {
    out -= 1 / x;
    x += 1;
  }
  final f = 1 / (x * x);
  return out + math.log(x) - 0.5 / x -
      f * (1 / 12 - f * (1 / 120 - f * (1 / 252 - f * (1 / 240 -
          f * (1 / 132 - f * (691 / 32760 - f / 12))))));
}

/// Regularized lower (P) and upper (Q) incomplete gamma.
double gammaP(double a, double x) =>
    x < a + 1 ? _gammaSeries(a, x) : 1 - _gammaFraction(a, x);
double gammaQ(double a, double x) =>
    x < a + 1 ? 1 - _gammaSeries(a, x) : _gammaFraction(a, x);

double _gammaSeries(double a, double x) {
  if (x < 0 || a <= 0) throw const CalcError('argument is outside the domain');
  if (x == 0) return 0;
  var term = 1 / a, sum = term;
  for (var n = 1; n < 100000; n++) {
    term *= x / (a + n);
    sum += term;
    if (term.abs() < sum.abs() * _eps) break;
  }
  return sum * math.exp(-x + a * math.log(x) - lgamma(a));
}

double _gammaFraction(double a, double x) {
  if (x.isInfinite) return 0;
  return math.exp(-x + a * math.log(x) - lgamma(a)) * _gammaTail(a, x);
}

/// Continued fraction for e^x x^-a Γ(a, x); also valid for a ≤ 0.
double _gammaTail(double a, double x) {
  var b = x + 1 - a, c = 1 / _tiny, d = 1 / b, h = d;
  for (var i = 1; i < 100000; i++) {
    final an = -i * (i - a);
    b += 2;
    d = an * d + b;
    if (d.abs() < _tiny) d = _tiny;
    c = b + an / c;
    if (c.abs() < _tiny) c = _tiny;
    d = 1 / d;
    final delta = d * c;
    h *= delta;
    if ((delta - 1).abs() < 1e-16) break;
  }
  return h;
}

/// Unregularized upper incomplete gamma, for any real [a] when x > 0.
double upperGamma(double a, double x) {
  if (x < 0 || x == 0 && a <= 0) {
    throw const CalcError('argument is outside the domain');
  }
  if (x == 0) return gammaFn(a);
  if (a > 0) return gammaQ(a, x) * gammaFn(a);
  if (x > 1.5) return math.exp(-x + a * math.log(x)) * _gammaTail(a, x);
  if (a == 0) return expIntegralE1(x);
  // Γ(a, x) = (Γ(a+1, x) − x^a e^−x) / a
  return (upperGamma(a + 1, x) - math.exp(-x + a * math.log(x))) / a;
}

double erf(double x) {
  if (x < 0) return -erf(-x);
  return x < 2 ? _erfSeries(x) : 1 - erfc(x);
}

double _erfSeries(double x) {
  // e^{-x²} Σ 2^n x^{2n+1}/(2n+1)!!, all terms positive.
  var term = x, sum = x;
  for (var n = 1; n < 200; n++) {
    term *= 2 * x * x / (2 * n + 1);
    sum += term;
    if (term < sum * _eps) break;
  }
  return 2 / math.sqrt(math.pi) * math.exp(-x * x) * sum;
}

double erfc(double x) {
  if (x < 0) return 2 - erfc(-x);
  if (x < 0.5) return 1 - _erfSeries(x);
  if (x > 27.3) return 0;
  return _gammaFractionHalf(x);
}

double _gammaFractionHalf(double x) {
  // Q(1/2, x²), evaluated with e^{-x²} split to keep its relative accuracy.
  final head = (x * 16).truncateToDouble() / 16;
  final factor = math.exp(-head * head) * math.exp(-(x - head) * (x + head));
  return factor * x / math.sqrt(math.pi) * _gammaTail(0.5, x * x);
}

double erfi(double x) {
  if (x < 0) return -erfi(-x);
  if (x > 26.6) throw const CalcError('result is too large');
  var term = x, sum = x;
  for (var n = 1; n < 2000; n++) {
    term *= x * x / n;
    final add = term / (2 * n + 1);
    sum += add;
    if (add < sum * _eps) break;
  }
  return 2 / math.sqrt(math.pi) * sum;
}

double erfinv(double y) {
  if (y.abs() > 1) throw const CalcError('erfinv needs a value from -1 to 1');
  if (y.abs() == 1) return y * double.infinity;
  if (y < 0) return -erfinv(-y);
  if (y == 0) return 0;
  // Work on the complement near 1, where erf itself has no resolution left.
  final tail = 1 - y;
  var x = _bisect((t) => y < 0.5 ? erf(t) - y : tail - erfc(t), 0, 27);
  for (var i = 0; i < 2; i++) {
    final slope = 2 / math.sqrt(math.pi) * math.exp(-x * x);
    x -= (y < 0.5 ? erf(x) - y : tail - erfc(x)) / slope;
  }
  return x;
}

double normalCdf(double z) => 0.5 * erfc(-z / math.sqrt2);
double normalQuantile(double p) {
  if (p < 0 || p > 1) {
    throw const CalcError('a probability from 0 to 1 is required');
  }
  if (p == 0) return double.negativeInfinity;
  if (p == 1) return double.infinity;
  if (p == 0.5) return 0;
  if (p > 0.5) return -normalQuantile(1 - p);
  // Solve on the log so quantiles stay accurate far into the tail.
  var z = _bisect((t) => math.log(normalCdf(t) + _tiny) - math.log(p), -38, 0);
  for (var i = 0; i < 2; i++) {
    final density = math.exp(-0.5 * z * z) / math.sqrt(2 * math.pi);
    if (density > 0) z -= (normalCdf(z) - p) / density;
  }
  return z;
}

double lbeta(double a, double b) => a > 0 && b > 0 && a + b < 160
    ? math.log(betaFn(a, b))
    : lgamma(a) + lgamma(b) - lgamma(a + b);

/// Euler beta function for positive arguments.
double betaFn(double a, double b) => a + b < 160
    ? gammaFn(a) / gammaFn(a + b) * gammaFn(b)
    : math.exp(lgamma(a) + lgamma(b) - lgamma(a + b));

/// Regularized incomplete beta I_x(a, b).
double betaI(double x, double a, double b) {
  if (a <= 0 || b <= 0 || x < 0 || x > 1) {
    throw const CalcError('argument is outside the domain');
  }
  if (x == 0 || x == 1) return x;
  final front =
      math.exp(a * math.log(x) + b * _log1p(-x) - lbeta(a, b));
  return x < (a + 1) / (a + b + 2)
      ? front * _betaFraction(x, a, b) / a
      : 1 - front * _betaFraction(1 - x, b, a) / b;
}

double _log1p(double x) {
  final u = 1 + x;
  return u == 1 ? x : math.log(u) * x / (u - 1);
}

double _betaFraction(double x, double a, double b) {
  double keep(double v) => v.abs() < _tiny ? _tiny : v;
  var c = 1.0, d = 1 / keep(1 - (a + b) * x / (a + 1)), h = d;
  for (var m = 1; m < 100000; m++) {
    final m2 = 2 * m;
    final even = m * (b - m) * x / ((a - 1 + m2) * (a + m2));
    d = 1 / keep(1 + even * d);
    c = keep(1 + even / c);
    h *= d * c;
    final odd = -(a + m) * (a + b + m) * x / ((a + m2) * (a + 1 + m2));
    d = 1 / keep(1 + odd * d);
    c = keep(1 + odd / c);
    h *= d * c;
    if ((d * c - 1).abs() < 1e-16) break;
  }
  return h;
}

/// Root of an increasing [f] in [lo, hi], to the last representable bit.
double _bisect(double Function(double) f, double lo, double hi) {
  for (var i = 0; i < 200; i++) {
    final mid = 0.5 * (lo + hi);
    if (mid == lo || mid == hi) break;
    if (f(mid) < 0) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return 0.5 * (lo + hi);
}

/// Smallest x with cdf(x) ≥ p on [lo, ∞) or, without [lo], on the real line.
double quantile(double Function(double) cdf, double p, {double? lo, double? hi}) {
  if (!(p >= 0 && p <= 1)) {
    throw const CalcError('a probability from 0 to 1 is required');
  }
  if (p == 0) return lo ?? double.negativeInfinity;
  if (p == 1) return hi ?? double.infinity;
  var a = lo ?? -1.0, b = hi ?? (lo ?? 0) + 1.0;
  while (lo == null && cdf(a) > p) {
    a *= 2;
  }
  while (hi == null && cdf(b) < p) {
    b = b <= 0 ? 1 : b * 2;
    if (b > 1e300) throw const CalcError('result is too large');
  }
  // Bisect on a logarithmic scale first: quantiles may be tiny.
  if (lo == 0) {
    var small = b;
    while (small > 1e-300 && cdf(small) > p) {
      small /= 1024;
    }
    a = small > 1e-300 ? small : 0;
  }
  return _bisect((x) => cdf(x) - p, a, b);
}

// --- Exponential, trigonometric and Fresnel integrals ---

double expIntegralE1(double x) {
  if (x <= 0) throw const CalcError('argument is outside the domain');
  if (x > 1.5) return math.exp(-x) * _gammaTail(0, x);
  var term = 1.0, sum = 0.0;
  for (var k = 1; k < 100; k++) {
    term *= -x / k;
    sum += term / k;
    if (term.abs() < _eps) break;
  }
  return -eulerGamma - math.log(x) - sum;
}

double expIntegralEi(double x) {
  if (x == 0) return double.negativeInfinity;
  if (x < 0) return -expIntegralE1(-x);
  if (x > 40) {
    var term = 1.0, sum = 1.0;
    for (var k = 1; k < 100; k++) {
      final next = term * k / x;
      if (next > term || next < _eps) break;
      term = next;
      sum += term;
    }
    return math.exp(x) / x * sum;
  }
  var term = 1.0, sum = 0.0;
  for (var k = 1; k < 400; k++) {
    term *= x / k;
    sum += term / k;
    if (term / k < sum * _eps) break;
  }
  return eulerGamma + math.log(x) + sum;
}

/// (Ci(x), Si(x)) for x > 0.
(double, double) cosSinIntegral(double x) {
  if (x > 2) {
    // E1(ix) by its continued fraction.
    var b = Num.complex(1, x);
    var c = Num.real(1e300);
    var d = Num.one / b;
    var h = d;
    for (var i = 1; i < 10000; i++) {
      final a = Num.real(-(i * i).toDouble());
      b = b + Num.real(2);
      d = Num.one / (a * d + b);
      c = b + a / c;
      final delta = c * d;
      h = h * delta;
      if ((delta.re - 1).abs() + delta.im.abs() < 1e-16) break;
    }
    h = Num.complex(math.cos(x), -math.sin(x)) * h;
    return (-h.re, math.pi / 2 + h.im);
  }
  return (
    eulerGamma + math.log(x) + _integralSeries(x, 2, true),
    _integralSeries(x, 1, true)
  );
}

/// Σ (±1)^… x^k/(k·k!) over k = start, start+2, …
double _integralSeries(double x, int start, bool alternate) {
  var term = 1.0, sum = 0.0;
  for (var k = 1; k < 2000; k++) {
    term *= x / k;
    if ((k - start) % 2 == 0 && k >= start) {
      final half = k ~/ 2;
      sum += alternate && half.isOdd ? -term / k : term / k;
      if (term / k < sum.abs() * _eps && k > x) break;
    }
  }
  return sum;
}

double sinIntegral(double x) =>
    x == 0 ? 0 : (x < 0 ? -sinIntegral(-x) : cosSinIntegral(x).$2);
double cosIntegral(double x) {
  if (x == 0) return double.negativeInfinity;
  if (x < 0) throw const CalcError('Ci of a negative number is complex');
  return cosSinIntegral(x).$1;
}

double sinhIntegral(double x) => x < 0
    ? -sinhIntegral(-x)
    : x > 700
        ? throw const CalcError('result is too large')
        : _integralSeries(x, 1, false);
double coshIntegral(double x) {
  if (x == 0) return double.negativeInfinity;
  if (x < 0) throw const CalcError('Chi of a negative number is complex');
  if (x > 700) throw const CalcError('result is too large');
  return eulerGamma + math.log(x) + _integralSeries(x, 2, false);
}

/// Fresnel C and S with the π/2 normalization.
(double, double) fresnel(double x) {
  final t = x.abs();
  double c, s;
  if (t < 1.8) {
    final f = math.pi / 2 * t * t;
    c = 0;
    s = 0;
    var term = t;
    for (var k = 0; k < 200; k++) {
      final add = term / (2 * k + 1);
      switch (k % 4) {
        case 0:
          c += add;
        case 1:
          s += add;
        case 2:
          c -= add;
        case 3:
          s -= add;
      }
      if (add.abs() < _eps * t && k > 2) break;
      term *= f / (k + 1);
    }
  } else if (t > 1e8) {
    c = s = 0.5;
  } else {
    // erfc on the diagonal, by continued fraction.
    final pix2 = math.pi * t * t;
    var b = Num.complex(1, -pix2);
    var cc = Num.real(1e300);
    var d = Num.one / b;
    var h = d;
    for (var k = 1; k < 10000; k++) {
      final n = 2 * k - 1;
      final a = Num.real(-(n * (n + 1)).toDouble());
      b = b + Num.real(4);
      d = Num.one / (a * d + b);
      cc = b + a / cc;
      final delta = cc * d;
      h = h * delta;
      if ((delta.re - 1).abs() + delta.im.abs() < 1e-16) break;
    }
    h = Num.complex(t, -t) * h;
    // Reduce the phase before scaling by π; it is large for large t.
    final phase = math.pi / 2 * ((t * t) % 4);
    final cs = Num.complex(0.5, 0.5) *
        (Num.one - Num.complex(math.cos(phase), math.sin(phase)) * h);
    c = cs.re;
    s = cs.im;
  }
  return x < 0 ? (-c, -s) : (c, s);
}

// --- Bessel and Airy ---

final List<(double, double)> _gauss = _gaussNodes(20);

List<(double, double)> _gaussNodes(int n) => [
      for (var i = 0; i < n; i++)
        () {
          var x = math.cos(math.pi * (i + 0.75) / (n + 0.5));
          late double dp;
          for (var k = 0; k < 100; k++) {
            var p0 = 1.0, p1 = x;
            for (var j = 2; j <= n; j++) {
              final p2 = ((2 * j - 1) * x * p1 - (j - 1) * p0) / j;
              p0 = p1;
              p1 = p2;
            }
            dp = n * (x * p1 - p0) / (x * x - 1);
            final dx = p1 / dp;
            x -= dx;
            if (dx.abs() < 1e-16) break;
          }
          return (x, 2 / ((1 - x * x) * dp * dp));
        }(),
    ];

/// Composite 20-point Gauss–Legendre quadrature.
double quadrature(double Function(double) f, double a, double b, int panels) {
  final h = (b - a) / panels;
  var sum = 0.0;
  for (var i = 0; i < panels; i++) {
    final mid = a + (i + 0.5) * h;
    for (final (x, w) in _gauss) {
      sum += w * f(mid + 0.5 * h * x);
    }
  }
  return sum * h / 2;
}

double besselJ(double nu, double x) {
  if (x < 0) {
    if (nu != nu.roundToDouble()) {
      throw const CalcError('result is complex for a negative argument');
    }
    return nu.round().isOdd ? -besselJ(nu, -x) : besselJ(nu, -x);
  }
  if (nu < 0 && nu == nu.roundToDouble()) {
    return nu.round().isOdd ? -besselJ(-nu, x) : besselJ(-nu, x);
  }
  if (x == 0) return nu == 0 ? 1 : (nu > 0 ? 0 : double.infinity);
  if (x > 1e5) throw const CalcError('argument is too large (limit 100000)');
  final q = x * x / 4;
  if (nu > -1 && q / (nu + 1) <= 4) {
    var term = math.exp(nu * math.log(x / 2) - lgamma(nu + 1)), sum = term;
    if (nu < 0) term = sum = math.pow(x / 2, nu) / gammaFn(nu + 1);
    if (term == 0) return 0;
    for (var k = 1; k < 500; k++) {
      term *= -q / (k * (nu + k));
      sum += term;
      if (term.abs() < sum.abs() * _eps) break;
    }
    return sum;
  }
  final panels = ((x + nu.abs()) / 8).ceil() + 4;
  final first = quadrature(
      (t) => math.cos(nu * t - x * math.sin(t)), 0, math.pi, panels);
  if (nu == nu.roundToDouble()) return first / math.pi;
  return (first - math.sin(nu * math.pi) * _besselTail((t) => math.exp(-x * _sinh(t) - nu * t), nu, x)) /
      math.pi;
}

double besselY(double nu, double x) {
  if (x <= 0) {
    if (x == 0) return double.negativeInfinity;
    throw const CalcError('result is complex for a negative argument');
  }
  if (x > 1e5) throw const CalcError('argument is too large (limit 100000)');
  if (nu < 0 && nu == nu.roundToDouble()) {
    return nu.round().isOdd ? -besselY(-nu, x) : besselY(-nu, x);
  }
  final panels = ((x + nu.abs()) / 8).ceil() + 4;
  final first = quadrature(
      (t) => math.sin(x * math.sin(t) - nu * t), 0, math.pi, panels);
  final cosine = nu == nu.roundToDouble()
      ? (nu.round().isOdd ? -1.0 : 1.0)
      : math.cos(nu * math.pi);
  final second = _besselTail((t) {
    final s = -x * _sinh(t);
    return math.exp(s + nu * t) + math.exp(s - nu * t) * cosine;
  }, nu, x);
  final value = (first - second) / math.pi;
  if (value.isInfinite || value.isNaN) return double.negativeInfinity;
  return value;
}

double _sinh(double t) =>
    t < 0.5 ? _sinhSeries(t) : (math.exp(t) - math.exp(-t)) / 2;
double _sinhSeries(double t) {
  var term = t, sum = t;
  for (var k = 1; k < 12; k++) {
    term *= t * t / ((2 * k) * (2 * k + 1));
    sum += term;
  }
  return sum;
}

double _besselTail(double Function(double) f, double nu, double x) {
  // Past `end` the integrand is below e^-750 of its peak.
  final reach = (750 + 60 * nu.abs()) / x;
  final end = math.log(reach + math.sqrt(reach * reach + 1));
  return quadrature(f, 0, end, 24 + (end * 8).ceil() + nu.abs().ceil() ~/ 2);
}

double airyAi(double x) {
  if (x >= 1) {
    // Ai(x) = √(x/3)/π · K₁/₃(ζ), with K by its cosh integral.
    final z = 2 / 3 * x * math.sqrt(x);
    if (z > 740) return 0;
    final k = quadrature((t) {
      final c = (math.exp(t) + math.exp(-t)) / 2;
      return math.exp(-z * (c - 1)) * (math.exp(t / 3) + math.exp(-t / 3)) / 2;
    }, 0, math.log(2 * (1 + 800 / z)), 24);
    return math.sqrt(x / 3) / math.pi * math.exp(-z) * k;
  }
  if (x < -4) {
    final z = 2 / 3 * -x * math.sqrt(-x);
    return math.sqrt(-x) / 3 * (besselJ(1 / 3, z) + besselJ(-1 / 3, z));
  }
  final cube = x * x * x;
  var f = 1.0, g = x, tf = 1.0, tg = x;
  for (var k = 1; k < 100; k++) {
    tf *= cube / ((3 * k - 1) * (3 * k));
    tg *= cube / ((3 * k) * (3 * k + 1));
    f += tf;
    g += tg;
    if (tf.abs() + tg.abs() < _eps) break;
  }
  return 0.3550280538878172 * f - 0.2588194037928068 * g;
}

// --- Zeta, polylogarithm, Lambert W, Bernoulli ---

final List<Rational> _bernoulli = [Rational.one];

/// Bernoulli number with B₁ = −1/2.
Rational bernoulli(int n) {
  if (n > 1 && n.isOdd) return Rational.zero;
  if (n > 400) throw const CalcError('index is too large (limit 400)');
  while (_bernoulli.length <= n) {
    final m = _bernoulli.length;
    if (m > 1 && m.isOdd) {
      _bernoulli.add(Rational.zero);
      continue;
    }
    var sum = Rational.zero;
    var choose = BigInt.one; // C(m+1, k)
    for (var k = 0; k < m; k++) {
      if (!_bernoulli[k].isZero) {
        sum = sum + _bernoulli[k] * Rational(choose, BigInt.one);
      }
      choose = choose * BigInt.from(m + 1 - k) ~/ BigInt.from(k + 1);
    }
    _bernoulli.add(-(sum * Rational(BigInt.one, BigInt.from(m + 1))));
  }
  return _bernoulli[n];
}

/// Hurwitz zeta by Euler–Maclaurin summation; a > 0.
double hurwitzZeta(double s, double a) {
  if (s == 1) return double.infinity;
  if (a <= 0) throw const CalcError('argument is outside the domain');
  const n = 16;
  var sum = 0.0;
  for (var k = 0; k < n; k++) {
    sum += math.pow(a + k, -s);
  }
  final x = a + n;
  final tail = math.pow(x, -s).toDouble();
  sum += x * tail / (s - 1) + tail / 2;
  var term = s * tail / x; // s(s+1)…(s+2j-2) x^{-s-2j+1} / (2j)! · (2j)!
  var factorial = 2.0;
  for (var j = 1; j <= 14; j++) {
    final add = rationalToDouble(bernoulli(2 * j)) / factorial * term;
    sum += add;
    if (add.abs() < sum.abs() * _eps) break;
    term *= (s + 2 * j - 1) * (s + 2 * j) / (x * x);
    factorial *= (2 * j + 1) * (2 * j + 2);
  }
  return sum;
}

double zetaFn(double s) {
  if (s == 0) return -0.5;
  if (s >= 0.5) return s > 60 ? 1 : hurwitzZeta(s, 1);
  if (s == s.roundToDouble() && s.round().isEven) return 0;
  final log = s * math.log(2 * math.pi) - math.log(math.pi) + lgamma(1 - s);
  if (log > 709) throw const CalcError('result is too large');
  return math.exp(log) * math.sin(math.pi * s / 2) * zetaFn(1 - s);
}

Num polylog(double s, Num z) {
  if (z.isZero) return Num.zero;
  if (z.magnitude <= 0.5) {
    var power = z, sum = z;
    for (var k = 2; k < 200; k++) {
      power = power * z;
      final add = power * Num.real(math.pow(k, -s).toDouble());
      sum = sum + add;
      if (add.magnitude < sum.magnitude * _eps) break;
    }
    return sum;
  }
  if (z.isReal && z.re == 1) {
    if (s <= 1) return Num.real(double.infinity);
    return Num.real(zetaFn(s));
  }
  // Expansion in μ = ln z, valid for |μ| < 2π.
  final mu = complexLog(z);
  if (mu.magnitude > 5.5) {
    throw const CalcError('argument is too large for the polylogarithm');
  }
  var sum = Num.zero;
  final integer = s == s.roundToDouble() && s >= 1;
  final n = integer ? s.round() : -1;
  var power = Num.complex(1, 0);
  for (var k = 0; k < 200; k++) {
    if (k > 0) power = power * mu / Num.int(k);
    if (integer && k == n - 1) {
      var harmonic = 0.0;
      for (var j = 1; j < n; j++) {
        harmonic += 1 / j;
      }
      sum = sum + power * (Num.real(harmonic) - complexLog(-mu));
      continue;
    }
    final add = power * Num.real(zetaFn(s - k));
    sum = sum + add;
    if (k > s + 4 && add.magnitude > 0 && add.magnitude < sum.magnitude * 1e-18) {
      break;
    }
  }
  if (!integer) {
    sum = sum +
        Num.real(gammaFn(1 - s)) * (-mu).pow(Num.real(s - 1));
  }
  if (z.isReal && z.re < 1) return Num.real(sum.re);
  return sum;
}

double lambertW(double x, [int branch = 0]) {
  const edge = -1 / math.e;
  if (branch != 0 && branch != -1) {
    throw const CalcError('only the real branches 0 and -1 are supported');
  }
  if (x < edge - 1e-16 || branch == -1 && x >= 0) {
    throw const CalcError('no real value there');
  }
  if (x == 0) return 0;
  if ((x - edge).abs() < 1e-16) return -1;
  double w;
  if (branch == -1 || x < -0.25) {
    final p = math.sqrt(math.max(0, 2 * (math.e * x + 1)));
    w = branch == 0 ? -1 + p - p * p / 3 : -1 - p - p * p / 3;
    if (branch == -1 && x > -0.2) {
      final l = math.log(-x);
      w = l - math.log(-l);
    }
  } else {
    w = x < 3 ? math.log(1 + x) * 0.75 : math.log(x) - math.log(math.log(x));
  }
  for (var i = 0; i < 60; i++) {
    final e = math.exp(w), f = w * e - x;
    if (w == -1) break;
    final step = f / (e * (w + 1) - (w + 2) * f / (2 * w + 2));
    w -= step;
    if (step.abs() <= 1e-16 * w.abs()) break;
  }
  return w;
}

// --- Elementary functions of a complex argument ---

Num complexExp(Num z) {
  final r = math.exp(z.re);
  return Num.complex(r * math.cos(z.im), r * math.sin(z.im));
}

Num complexLog(Num z) {
  if (z.isZero) throw const CalcError('logarithm of zero');
  return Num.complex(math.log(z.magnitude), math.atan2(z.im, z.re));
}

double cosh(double x) => (math.exp(x) + math.exp(-x)) / 2;
double sinh(double x) => x.abs() < 0.5
    ? _sinhSeries(x)
    : (math.exp(x) - math.exp(-x)) / 2;
double tanh(double x) => x.abs() > 20
    ? x.sign
    : sinh(x) / cosh(x);

Num complexSin(Num z) => Num.complex(
    math.sin(z.re) * cosh(z.im), math.cos(z.re) * sinh(z.im));
Num complexCos(Num z) => Num.complex(
    math.cos(z.re) * cosh(z.im), -math.sin(z.re) * sinh(z.im));

final Num _i = Num.complex(0, 1);
final Num _minusI = Num.complex(0, -1);

Num complexAsin(Num z) =>
    _minusI * complexLog(_i * z + (Num.one - z * z).pow(Num.real(0.5)));
Num complexAcos(Num z) => Num.real(math.pi / 2) - complexAsin(z);
Num complexAtan(Num z) =>
    (complexLog(Num.one + _i * z) - complexLog(Num.one - _i * z)) /
    Num.complex(0, 2);
Num complexAsinh(Num z) => _i * complexAsin(_minusI * z);
Num complexAcosh(Num z) =>
    complexLog(z +
        (z + Num.one).pow(Num.real(0.5)) * (z - Num.one).pow(Num.real(0.5)));
Num complexAtanh(Num z) =>
    (complexLog(Num.one + z) - complexLog(Num.one - z)) / Num.int(2);
