// lib/engine/calc/calc_float.dart
//
// IEEE 754 binary interchange formats of any width, computed exactly.

import '../polynomial.dart' show Rational;
import 'calc_format.dart';
import 'calc_number.dart';

class FloatFormat {
  const FloatFormat(this.exponentBits, this.fractionBits, [this._bias]);

  factory FloatFormat.ofBits(int bits, [int? exponentBits]) {
    if (exponentBits == null) {
      return switch (bits) {
        16 => half,
        32 => single,
        64 => double_,
        80 => const FloatFormat(15, 64),
        128 => quad,
        _ => throw const CalcError(
            'give the exponent width for formats other than 16, 32, 64 and 128 bits'),
      };
    }
    if (exponentBits < 2 || exponentBits > 30 || bits - exponentBits < 2 || bits > 512) {
      throw const CalcError('unsupported floating-point format');
    }
    return FloatFormat(exponentBits, bits - exponentBits - 1);
  }

  static const half = FloatFormat(5, 10);
  static const single = FloatFormat(8, 23);
  static const double_ = FloatFormat(11, 52);
  static const quad = FloatFormat(15, 112);

  final int exponentBits;
  final int fractionBits;
  final int? _bias;

  int get bits => 1 + exponentBits + fractionBits;
  int get bias => _bias ?? (1 << (exponentBits - 1)) - 1;
  int get maxExponent => (1 << exponentBits) - 1;

  /// Nearest encoding of [v], ties to even.
  BigInt encode(Num v) {
    final x = v.real;
    final negative = x < 0;
    BigInt pack(int exponent, BigInt fraction) =>
        ((negative ? BigInt.one : BigInt.zero) << (bits - 1)) |
        (BigInt.from(exponent) << fractionBits) |
        fraction;
    if (x.isInfinite) return pack(maxExponent, BigInt.zero);
    final exact = exactRational(v);
    if (exact.isZero) return BigInt.zero;
    final q = Rational(exact.numerator.abs(), exact.denominator);
    var e = q.numerator.bitLength - q.denominator.bitLength;
    if (e >= 0
        ? q.numerator < q.denominator << e
        : q.numerator << -e < q.denominator) {
      e--;
    }
    // Below the smallest normal exponent the significand loses bits.
    final least = 1 - bias;
    final subnormal = e < least;
    if (subnormal) e = least;
    final shift = fractionBits - e;
    final n = shift >= 0 ? q.numerator << shift : q.numerator;
    final d = shift >= 0 ? q.denominator : q.denominator << -shift;
    var m = n ~/ d;
    final rest = (n % d) * BigInt.two;
    if (rest > d || rest == d && m.isOdd) m += BigInt.one;
    final hidden = BigInt.one << fractionBits;
    if (subnormal) {
      return m >= hidden ? pack(1, m - hidden) : pack(0, m);
    }
    if (m >= hidden << 1) {
      m >>= 1;
      e++;
    }
    if (e + bias >= maxExponent) return pack(maxExponent, BigInt.zero);
    return pack(e + bias, m - hidden);
  }

  ({bool negative, int exponent, BigInt fraction}) split(BigInt code) {
    if (code.isNegative || code.bitLength > bits) {
      throw CalcError('the bit pattern must fit in $bits bits');
    }
    return (
      negative: (code >> (bits - 1)).isOdd,
      exponent: ((code >> fractionBits) & BigInt.from(maxExponent)).toInt(),
      fraction: code & ((BigInt.one << fractionBits) - BigInt.one),
    );
  }

  Num decode(BigInt code) {
    final p = split(code);
    if (p.exponent == maxExponent) {
      if (p.fraction != BigInt.zero) throw const CalcError('not a number (NaN)');
      return Num.real(p.negative ? double.negativeInfinity : double.infinity);
    }
    final m = p.exponent == 0
        ? p.fraction
        : p.fraction + (BigInt.one << fractionBits);
    final e = (p.exponent == 0 ? 1 : p.exponent) - bias - fractionBits;
    final value = Num.big(p.negative ? -m : m) * Num.int(2).pow(Num.int(e));
    return value;
  }

  Num round(Num v) => decode(encode(v));

  /// Stored minus requested value.
  Num error(Num v) => round(v) - Num.rational(exactRational(v));
}
