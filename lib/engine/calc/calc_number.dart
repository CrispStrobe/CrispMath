// lib/engine/calc/calc_number.dart
//
// Scalar arithmetic for the extended calculator language. One type covers the
// three things a desk calculator needs at once: exact rationals (so `0x10 / 3`
// and `5 ft + 2 in to m` carry no rounding), complex doubles, and real values
// with a propagated standard uncertainty.

import 'dart:math' as math;

import '../polynomial.dart' show Rational;

/// A failure the user should see: the input was understood and is wrong.
class CalcError implements Exception {
  const CalcError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The input is outside this language; the caller's normal route handles it.
class CalcDecline implements Exception {
  const CalcDecline([this.reason = '']);
  final String reason;
  @override
  String toString() => 'CalcDecline: $reason';
}

/// Exact values above this size continue as doubles instead of growing.
const int _maxExactBits = 1 << 15;

double rationalToDouble(Rational r) {
  final n = r.numerator, d = r.denominator;
  if (n.bitLength <= 1000 && d.bitLength <= 1000) return n / d;
  // Scale to a 64-bit quotient first: a direct conversion of either side
  // would overflow although their ratio is representable.
  final shift = d.bitLength - n.bitLength + 64;
  final scaled = shift >= 0 ? (n << shift) ~/ d : n ~/ (d << -shift);
  var value = scaled.toDouble();
  var remaining = -shift;
  while (remaining != 0) {
    final step = remaining.clamp(-1000, 1000);
    value *= math.pow(2.0, step).toDouble();
    remaining -= step;
  }
  return value;
}

class Num {
  const Num._(this.q, this.re, this.im, this.u);

  factory Num.rational(Rational r) {
    if (r.numerator.bitLength > _maxExactBits ||
        r.denominator.bitLength > _maxExactBits) {
      final value = rationalToDouble(r);
      if (!value.isFinite) throw const CalcError('result is too large');
      return Num._(null, value, 0, const {});
    }
    return Num._(r, rationalToDouble(r), 0, const {});
  }
  factory Num.int(int v) => Num.rational(Rational.fromInt(v));
  factory Num.big(BigInt v) => Num.rational(Rational(v, BigInt.one));
  factory Num.real(double v) {
    if (v.isNaN) throw const CalcError('result is undefined');
    return Num._(null, v, 0, const {});
  }
  factory Num.complex(double re, double im) {
    if (re.isNaN || im.isNaN) throw const CalcError('result is undefined');
    return Num._(null, re, im == 0 ? 0 : im, const {});
  }

  /// A measured value: [sigma] is a new, independent source of uncertainty.
  factory Num.measured(Num value, double sigma) {
    if (value.im != 0) throw const CalcError('uncertainty needs a real value');
    if (sigma == 0) return value;
    return Num._(null, value.re, 0, {...value.u, _nextSource++: sigma.abs()});
  }
  static int _nextSource = 1;

  static final Num zero = Num.int(0);
  static final Num one = Num.int(1);

  /// Exact value, or null once the value is approximate.
  final Rational? q;
  final double re;
  final double im;

  /// First-order contribution of each independent source (∂f/∂xᵢ · σᵢ).
  /// Keeping sources separate makes `x - x` exact zero rather than √2·σ.
  final Map<int, double> u;

  bool get isExact => q != null;
  bool get isReal => im == 0;
  bool get isZero => q != null ? q!.isZero : re == 0 && im == 0;
  bool get isInteger =>
      q != null ? q!.isInteger : im == 0 && re.isFinite && re == re.roundToDouble();
  bool get isUncertain => u.isNotEmpty;
  double get sigma =>
      math.sqrt(u.values.fold<double>(0, (sum, v) => sum + v * v));
  double get magnitude => im == 0 ? re.abs() : _hypot(re, im);

  static double _hypot(double a, double b) {
    final x = a.abs(), y = b.abs();
    final big = math.max(x, y), small = math.min(x, y);
    if (big == 0) return 0;
    final r = small / big;
    return big * math.sqrt(1 + r * r);
  }

  /// The real value, rejecting complex input with a readable message.
  double get real {
    if (im != 0) throw const CalcError('a real number is required');
    return re;
  }

  BigInt toBigInt() {
    if (q != null && q!.isInteger) return q!.numerator;
    if (isInteger && re.abs() < 9007199254740992) return BigInt.from(re);
    throw const CalcError('an integer is required');
  }

  int toInt({int max = 1000000000}) {
    final v = toBigInt();
    if (v.abs() > BigInt.from(max)) {
      throw CalcError('argument is too large (limit $max)');
    }
    return v.toInt();
  }

  static Map<int, double> _combine(
      Map<int, double> a, double fa, Map<int, double> b, double fb) {
    if (a.isEmpty && b.isEmpty) return const {};
    final out = <int, double>{};
    a.forEach((k, v) => out[k] = v * fa);
    b.forEach((k, v) => out[k] = (out[k] ?? 0) + v * fb);
    out.removeWhere((_, v) => v == 0);
    return out;
  }

  Num operator +(Num o) {
    if (q != null && o.q != null) return Num.rational(q! + o.q!);
    return Num._(null, _ok(re + o.re), im + o.im, _combine(u, 1, o.u, 1));
  }

  Num operator -(Num o) {
    if (q != null && o.q != null) return Num.rational(q! - o.q!);
    return Num._(null, _ok(re - o.re), im - o.im, _combine(u, 1, o.u, -1));
  }

  Num operator -() => q != null
      ? Num.rational(-q!)
      : Num._(null, -re, im == 0 ? 0 : -im, _combine(u, -1, const {}, 0));

  Num operator *(Num o) {
    if (q != null && o.q != null) return Num.rational(q! * o.q!);
    if (im == 0 && o.im == 0) {
      return Num._(null, _ok(re * o.re), 0, _combine(u, o.re, o.u, re));
    }
    return Num.complex(re * o.re - im * o.im, re * o.im + im * o.re);
  }

  Num operator /(Num o) {
    if (o.isZero) throw const CalcError('division by zero');
    if (q != null && o.q != null) return Num.rational(q! / o.q!);
    if (im == 0 && o.im == 0) {
      final value = re / o.re;
      return Num._(
          null, _ok(value), 0, _combine(u, 1 / o.re, o.u, -value / o.re));
    }
    final d = o.re * o.re + o.im * o.im;
    return Num.complex(
        (re * o.re + im * o.im) / d, (im * o.re - re * o.im) / d);
  }

  static double _ok(double v) {
    if (v.isNaN) throw const CalcError('result is undefined');
    return v;
  }

  /// Apply a real function, carrying uncertainty through its derivative.
  Num map(double Function(double) f, [double Function(double)? derivative]) {
    final x = real;
    final value = f(x);
    if (value.isNaN) throw const CalcError('argument is outside the domain');
    if (u.isEmpty) return Num._(null, value, 0, const {});
    // Central difference when no closed form is given: the propagated
    // uncertainty only needs a few digits.
    final h = math.max(x.abs(), 1e-3) * 1e-6;
    final slope = derivative?.call(x) ?? (f(x + h) - f(x - h)) / (2 * h);
    return Num._(null, value, 0, _combine(u, slope, const {}, 0));
  }

  Num pow(Num e) {
    if (e.isReal && e.q != null && e.q!.isInteger) {
      final n = e.q!.numerator;
      if (q != null) {
        if (q!.isZero && n.isNegative) {
          throw const CalcError('division by zero');
        }
        final size =
            math.max(q!.numerator.bitLength, q!.denominator.bitLength);
        if (q == Rational.one || q!.isZero && n != BigInt.zero) return this;
        if (n.bitLength < 32 && size * n.abs().toInt() <= _maxExactBits) {
          final k = n.abs().toInt();
          final num = q!.numerator.pow(k), den = q!.denominator.pow(k);
          return Num.rational(n.isNegative ? Rational(den, num) : Rational(num, den));
        }
      }
      if (im != 0 && n.bitLength < 32) return _complexIntPow(n.toInt());
    }
    // Exact square roots and other roots of perfect powers.
    if (q != null && e.q != null && !q!.numerator.isNegative && !q!.isZero) {
      final root = e.q!.denominator;
      if (root > BigInt.one && root < BigInt.from(64)) {
        final k = root.toInt();
        final num = integerRoot(q!.numerator, k);
        final den = integerRoot(q!.denominator, k);
        if (num.pow(k) == q!.numerator && den.pow(k) == q!.denominator) {
          return Num.rational(Rational(num, den)).pow(Num.big(e.q!.numerator));
        }
      }
    }
    if (im == 0 && e.im == 0 && (re >= 0 || e.isInteger)) {
      final value = math.pow(re, e.re).toDouble();
      if (value.isNaN) throw const CalcError('result is undefined');
      if (value.isInfinite && re.isFinite && e.re.isFinite) {
        throw CalcError(re == 0 ? 'division by zero' : 'result is too large');
      }
      final dBase = re == 0 ? 0.0 : e.re * value / re;
      final dExp = re > 0 ? value * math.log(re) : 0.0;
      return Num._(null, value, 0, _combine(u, dBase, e.u, dExp));
    }
    if (isZero) return zero;
    // Principal value for everything else: (-8)^(1/3) is complex.
    final logR = math.log(magnitude), arg = math.atan2(im, re);
    final r = math.exp(e.re * logR - e.im * arg);
    final t = e.im * logR + e.re * arg;
    return Num.complex(_snap(r * math.cos(t), r), _snap(r * math.sin(t), r));
  }

  Num _complexIntPow(int n) {
    var result = Num.complex(1, 0);
    var base = this;
    for (var k = n.abs(); k > 0; k >>= 1) {
      if (k.isOdd) result = result * base;
      base = base * base;
    }
    return n < 0 ? Num.one / result : result;
  }

  /// Remove rounding dust far below the scale of the result, so `(-4)^0.5`
  /// is `2i` rather than `1.2e-16 + 2i`.
  static double _snap(double v, double scale) =>
      v.abs() < scale * 1e-15 ? 0 : v;

  int compareTo(Num o) {
    if (q != null && o.q != null) return (q! - o.q!).sign;
    return real.compareTo(o.real);
  }

  bool sameAs(Num o) => q != null && o.q != null
      ? q == o.q
      : (re == o.re && im == o.im) ||
          ((re - o.re).abs() <= 1e-12 * math.max(re.abs(), o.re.abs()) &&
              (im - o.im).abs() <= 1e-12 * math.max(im.abs(), o.im.abs()));
}

/// ⌊n^(1/k)⌋ for n ≥ 0, by integer Newton iteration.
BigInt integerRoot(BigInt n, int k) {
  if (n < BigInt.two || k == 1) return n;
  final bigK = BigInt.from(k);
  var root = BigInt.one << (n.bitLength ~/ k + 1);
  while (true) {
    final next = ((bigK - BigInt.one) * root + n ~/ root.pow(k - 1)) ~/ bigK;
    if (next >= root) return root;
    root = next;
  }
}

/// Round toward −∞.
BigInt floorRational(Rational r) {
  final t = r.numerator ~/ r.denominator;
  return r.numerator.isNegative && t * r.denominator != r.numerator
      ? t - BigInt.one
      : t;
}

/// The simplest fraction within relative [tolerance] of [x], or null when
/// none with a denominator up to [maxDenominator] exists.
Rational? approximateFraction(double x,
    {int maxDenominator = 1000000, double tolerance = 1e-13}) {
  if (!x.isFinite || x.abs() > 1e15) return null;
  var h0 = BigInt.zero, h1 = BigInt.one, k0 = BigInt.one, k1 = BigInt.zero;
  var rest = x.abs();
  for (var i = 0; i < 40; i++) {
    final a = BigInt.from(rest.floorToDouble());
    final h = a * h1 + h0, k = a * k1 + k0;
    if (k > BigInt.from(maxDenominator)) return null;
    h0 = h1;
    h1 = h;
    k0 = k1;
    k1 = k;
    if ((h / k - x.abs()).abs() <= tolerance * x.abs()) {
      return Rational(x < 0 ? -h : h, k);
    }
    final frac = rest - rest.floorToDouble();
    if (frac == 0) return null;
    rest = 1 / frac;
  }
  return null;
}
