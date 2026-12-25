// lib/engine/calc/calc_format.dart
//
// Turning values into text. Everything printed without an explicit notation
// parses back to the same value, because `Ans` is substituted as text.

import 'dart:math' as math;

import 'calc_number.dart';
import 'calc_units.dart';
import 'calc_value.dart';
import '../polynomial.dart' show Rational;

String trimZeros(String s) {
  final e = s.indexOf('e');
  var mantissa = e < 0 ? s : s.substring(0, e);
  if (mantissa.contains('.')) {
    mantissa =
        mantissa.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return e < 0 ? mantissa : '$mantissa${s.substring(e)}';
}

String formatDouble(double v, [int digits = 15]) {
  if (v.isNaN) throw const CalcError('result is undefined');
  if (v.isInfinite) return v < 0 ? '-∞' : '∞';
  if (v == 0) return '0';
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toStringAsFixed(0);
  return trimZeros(v.toStringAsPrecision(digits));
}

/// Digits after the point of an exact decimal, or null if it never ends.
int? _decimalLength(Rational q) {
  var d = q.denominator, twos = 0, fives = 0;
  final two = BigInt.two, five = BigInt.from(5);
  if (d.bitLength > 256) return null;
  while (d.isEven) {
    d ~/= two;
    twos++;
  }
  while (d % five == BigInt.zero) {
    d ~/= five;
    fives++;
  }
  return d == BigInt.one ? math.max(twos, fives) : null;
}

/// [n] with exactly [places] decimals, `3.140`.
String formatDecimals(Num n, int places) {
  if (!n.isReal || !n.re.isFinite) return formatNum(n);
  final q = n.q;
  if (q == null) {
    // A double has no more than about 17 digits to show.
    final whole = n.re.abs() < 1 ? 0 : n.re.abs().toStringAsFixed(0).length;
    if (places + whole > 16) {
      throw const CalcError('only about 15 digits of this number are known');
    }
    return n.re.toStringAsFixed(places);
  }
  final scale = BigInt.from(10).pow(places);
  final twice = q.numerator.abs() * scale * BigInt.two + q.denominator;
  final digits = (twice ~/ (q.denominator * BigInt.two))
      .toString()
      .padLeft(places + 1, '0');
  final cut = digits.length - places;
  final sign = q.numerator.isNegative && BigInt.parse(digits) != BigInt.zero
      ? '-'
      : '';
  return '$sign${digits.substring(0, cut)}'
      '${places == 0 ? '' : '.${digits.substring(cut)}'}';
}

/// [n] rounded to [count] significant digits.
String formatDigits(Num n, int count) {
  if (!n.isReal || !n.re.isFinite || n.re == 0) return formatNum(n);
  if (count < 1) throw const CalcError('at least 1 digit is required');
  final size = (math.log(n.re.abs()) / math.ln10 + 1e-12).floor();
  final places = count - 1 - size;
  if (places >= 0) return formatDecimals(n, places);
  final scale = BigInt.from(10).pow(-places);
  final whole = formatDecimals(
      n / Num.big(scale), 0);
  return '${BigInt.parse(whole) * scale}';
}

String formatNum(Num v, {int digits = 15}) {
  if (v.isUncertain) return _uncertain(v);
  if (!v.isReal) {
    final scale = v.magnitude;
    // Components that are pure rounding noise beside the other one.
    final re = v.re.abs() < scale * 1e-15 ? 0.0 : v.re;
    final im = v.im.abs() < scale * 1e-15 ? 0.0 : v.im;
    if (im == 0) return formatDouble(re, digits);
    final size = im.abs() == 1 ? '' : formatDouble(im.abs(), digits);
    // `1e-5i` would read as a name; keep the product explicit.
    final part = size.contains('e') ? '$size*i' : '${size}i';
    if (re == 0) return im < 0 ? '-$part' : part;
    return '${formatDouble(re, digits)} ${im < 0 ? '-' : '+'} $part';
  }
  final q = v.q;
  if (q == null) return formatDouble(v.re, digits);
  if (q.isInteger) {
    final text = q.numerator.toString();
    if (text.length <= 16 || digits >= 15) return text;
    return formatDouble(v.re, digits);
  }
  final places = _decimalLength(q);
  if (places != null && places <= 24) {
    final scaled =
        q.numerator * BigInt.from(10).pow(places) ~/ q.denominator;
    final text = scaled.abs().toString();
    // An exact decimal is worth showing in full.
    if (text.length <= 15 && places - text.length < 5) {
      final padded = text.padLeft(places + 1, '0');
      final cut = padded.length - places;
      return '${q.numerator.isNegative ? '-' : ''}'
          '${padded.substring(0, cut)}.${padded.substring(cut)}';
    }
  }
  return formatDouble(v.re, digits);
}

/// `20.50 ± 0.30`: two significant digits of uncertainty, and the value
/// rounded to the same place.
String _uncertain(Num v) {
  final sigma = v.sigma, value = v.re;
  if (!sigma.isFinite || sigma == 0) return formatDouble(value);
  final e = (math.log(sigma) / math.ln10).floor();
  final places = 1 - e;
  if (places >= 0 && places <= 12 && value.abs() < 1e12) {
    return '${value.toStringAsFixed(places)} ± ${sigma.toStringAsFixed(places)}';
  }
  final valueExp =
      value == 0 ? e : (math.log(value.abs()) / math.ln10).floor();
  final digits = (valueExp - e + 1).clamp(0, 15);
  return '${value.toStringAsExponential(digits)} ± '
      '${sigma.toStringAsExponential(1)}';
}

String formatQuantity(Quantity q, {int digits = 12}) {
  if (q.unit.isEmpty) return formatNum(q.n);
  var number = formatNum(q.n, digits: digits);
  if (q.n.isUncertain || !q.n.isReal) number = '($number)';
  return attachUnit(number, q.unit);
}

/// Degree-style marks touch the number, everything else takes a space.
String attachUnit(String number, UnitExpr unit) {
  final text = unit.toString();
  return const {'°'}.contains(text) ? '$number$text' : '$number $text';
}

String formatDate(DateValue d) {
  String two(int v) => v.toString().padLeft(2, '0');
  final t = d.time;
  final date = '${t.year.toString().padLeft(4, '0')}-${two(t.month)}-${two(t.day)}';
  if (!d.hasTime) return date;
  final seconds = t.second == 0 ? '' : ':${two(t.second)}';
  return '$date ${two(t.hour)}:${two(t.minute)}$seconds';
}

String formatValue(CalcValue v) {
  switch (v) {
    case ShownValue(:final text):
      return text;
    case final Quantity q:
      return formatQuantity(tidyUnit(q));
    case BoolValue(:final value):
      return value ? 'true' : 'false';
    case TextValue(:final text):
      return text;
    case final DateValue d:
      return formatDate(d);
    case ListValue(:final items):
      return '[${items.map((i) => i is TextValue ? '"${i.text}"' : formatValue(i)).join(', ')}]';
  }
}

const _digits = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';

/// [v] in [radix]; up to [places] fractional digits, exact when it ends.
String toRadix(Num v, int radix, {int places = 32, int minDigits = 1}) {
  if (radix < 2 || radix > 62) {
    throw const CalcError('the base must be between 2 and 62');
  }
  final q = v.q ?? _exactOf(v.real);
  final negative = q.numerator.isNegative;
  final d = q.denominator;
  var whole = q.numerator.abs() ~/ d;
  var rest = q.numerator.abs() % d;
  final big = BigInt.from(radix);
  final out = <String>[];
  while (whole > BigInt.zero) {
    out.add(_digits[(whole % big).toInt()]);
    whole ~/= big;
  }
  while (out.length < minDigits) {
    out.add('0');
  }
  final text = StringBuffer(negative ? '-' : '')..write(out.reversed.join());
  if (rest > BigInt.zero) {
    text.write('.');
    for (var i = 0; i < places && rest > BigInt.zero; i++) {
      rest *= big;
      text.write(_digits[(rest ~/ d).toInt()]);
      rest %= d;
    }
  }
  return text.toString();
}

/// The rational a finite double stands for, bit for bit.
Rational _exactOf(double v) {
  if (!v.isFinite) throw const CalcError('a finite number is required');
  var scale = 0;
  while (v != v.truncateToDouble() && scale < 1100) {
    v *= 2;
    scale++;
  }
  return Rational(BigInt.from(v), BigInt.one << scale);
}

Rational exactRational(Num v) => v.q ?? _exactOf(v.real);

const Map<int, String> radixPrefix = {2: '0b', 8: '0o', 16: '0x'};

/// `0xFF`, `-0b101`; two's complement in [bits] when that is given.
String formatRadix(Num v, int radix, {int? bits}) {
  final prefix = radixPrefix[radix];
  if (bits != null) {
    var n = v.toBigInt();
    final span = BigInt.one << bits;
    if (n >= span || n < -(span >> 1)) {
      throw CalcError('$n does not fit in $bits bits');
    }
    if (n.isNegative) n += span;
    final perDigit = radix == 16 ? 4 : (radix == 8 ? 3 : 1);
    return '$prefix${n.toRadixString(radix).toUpperCase().padLeft((bits / perDigit).ceil(), '0')}';
  }
  final text = toRadix(v, radix);
  if (radix == 10) return text;
  if (prefix == null) return '$text (base $radix)';
  return text.startsWith('-') ? '-$prefix${text.substring(1)}' : '$prefix$text';
}

String formatScientific(Num v, {int digits = 15, bool engineering = false, int? exponent}) {
  final x = v.real;
  if (x == 0) return '0';
  if (!x.isFinite) return formatDouble(x);
  var e = int.parse(x.toStringAsExponential(digits - 1).split('e').last);
  if (exponent != null) {
    e = exponent;
  } else if (engineering) {
    e = (e / 3).floor() * 3;
  }
  final scaled = v / Num.int(10).pow(Num.int(e));
  return '${formatDouble(scaled.re, digits)} × 10${superscript(e)}';
}

String superscript(int n) => n
    .toString()
    .split('')
    .map((c) => c == '-' ? '⁻' : '⁰¹²³⁴⁵⁶⁷⁸⁹'[int.parse(c)])
    .join();

/// `5/4`, or `1 + 1/4` when [mixed].
String formatFraction(Num v, {bool mixed = true, BigInt? denominator}) {
  Rational? q = v.q ?? approximateFraction(v.real);
  if (denominator != null) {
    final scaled = Rational(denominator, BigInt.one) * exactRational(v);
    final n = roundHalfAwayRational(scaled);
    q = null;
    final sign = n.isNegative ? '-' : '';
    final a = n.abs();
    if (!mixed || a < denominator) return '$sign$a/$denominator';
    final rest = a % denominator;
    final whole = a ~/ denominator;
    if (rest == BigInt.zero) return '$sign$whole';
    return '$sign$whole ${sign.isEmpty ? '+' : '-'} $rest/$denominator';
  }
  if (q == null) return formatNum(v);
  if (q.isInteger) return '${q.numerator}';
  final n = q.numerator.abs();
  final sign = q.numerator.isNegative ? '-' : '';
  if (!mixed || n < q.denominator) return '$sign$n/${q.denominator}';
  return '$sign${n ~/ q.denominator} ${sign.isEmpty ? '+' : '-'} '
      '${n % q.denominator}/${q.denominator}';
}

BigInt roundHalfAwayRational(Rational q) {
  final n = q.numerator.abs() * BigInt.two + q.denominator;
  final r = n ~/ (q.denominator * BigInt.two);
  return q.numerator.isNegative ? -r : r;
}

/// `7°19′48″`; [secondDigits] of 0 rounds the seconds, null hides them.
String formatSexagesimal(Num degrees,
    {String first = '°',
    String second = '′',
    String third = '″',
    int? secondDigits = 4,
    bool pad = false}) {
  final negative = degrees.real < 0;
  final exact = exactRational(degrees);
  final q = Rational(exact.numerator.abs(), exact.denominator);
  final unit = secondDigits == null
      ? BigInt.from(60)
      : BigInt.from(3600) * BigInt.from(10).pow(secondDigits);
  final total = roundHalfAwayRational(q * Rational(unit, BigInt.one));
  String pre(String s) => pad ? s.padLeft(2, '0') : s;
  final sign = negative ? '-' : '';
  if (secondDigits == null) {
    final sixty = BigInt.from(60);
    return '$sign${total ~/ sixty}$first${pre('${total % sixty}')}$second';
  }
  final perSecond = BigInt.from(10).pow(secondDigits);
  final perMinute = perSecond * BigInt.from(60);
  final perDegree = perMinute * BigInt.from(60);
  final d = total ~/ perDegree;
  final m = total % perDegree ~/ perMinute;
  final s = total % perMinute;
  final whole = pre('${s ~/ perSecond}');
  final frac = secondDigits == 0
      ? ''
      : trimZeros('0.${(s % perSecond).toString().padLeft(secondDigits, '0')}')
          .substring(1);
  final seconds = '$whole$frac';
  if (pad && s == BigInt.zero) return '$sign$d$first${pre('$m')}';
  return '$sign$d$first${pre('$m')}$second$seconds$third';
}

const _roman = [
  (1000, 'M'), (900, 'CM'), (500, 'D'), (400, 'CD'), (100, 'C'), //
  (90, 'XC'), (50, 'L'), (40, 'XL'), (10, 'X'), (9, 'IX'), (5, 'V'), //
  (4, 'IV'), (1, 'I'),
];

String toRoman(int n) {
  if (n < 1 || n > 9999) {
    throw const CalcError('Roman numerals cover 1 to 9999');
  }
  final out = StringBuffer();
  for (final (value, text) in _roman) {
    while (n >= value) {
      out.write(text);
      n -= value;
    }
  }
  return out.toString();
}

int fromRoman(String text) {
  final s = text.trim().toUpperCase();
  var rest = s, total = 0;
  for (final (value, digit) in _roman) {
    while (rest.startsWith(digit)) {
      total += value;
      rest = rest.substring(digit.length);
    }
  }
  if (s.isEmpty || rest.isNotEmpty || total > 9999 || toRoman(total) != s) {
    throw CalcError('"$text" is not a Roman numeral');
  }
  return total;
}

String toBijective(BigInt n) {
  if (n <= BigInt.zero) throw const CalcError('a positive integer is required');
  final out = <String>[];
  final base = BigInt.from(26);
  while (n > BigInt.zero) {
    n -= BigInt.one;
    out.add(String.fromCharCode(65 + (n % base).toInt()));
    n ~/= base;
  }
  return out.reversed.join();
}

BigInt fromBijective(String text) {
  final s = text.trim().toUpperCase();
  if (!RegExp(r'^[A-Z]{1,60}$').hasMatch(s)) {
    throw CalcError('"$text" is not a bijective base-26 number');
  }
  return s.codeUnits.fold(BigInt.zero,
      (acc, c) => acc * BigInt.from(26) + BigInt.from(c - 64));
}
