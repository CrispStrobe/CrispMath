// Sums and products up to a letter: `sum(k, k, 1, n)` is n*(n + 1)/2.
//
// The form is found from exact values and checked at further ones, so a term
// that is no polynomial and no power is left alone.

import '../polynomial.dart' show Rational;
import 'calc_number.dart' show CalcError;

/// An error that says so rather than leaving the input to the CAS, which has no
/// sums.
class NoClosedForm extends CalcError {
  const NoClosedForm() : super('no formula for this sum');
}

final _zero = Rational.zero, _one = Rational.one;

Rational _r(int v) => Rational.fromInt(v);

/// [term] summed from [low] to [n] + [more] as a formula in [n], or null. [term] is null
/// where the value is not an exact fraction.
String? closedSum(Rational? Function(int) term, int low, String n,
    [int more = 0]) {
  const count = 14;
  final terms = [for (var i = 0; i < count; i++) term(low + i)];
  if (terms.any((t) => t == null)) return null;
  final t = terms.cast<Rational>();

  // The sum from `low` to `low + i`; the empty sum starts the polynomial.
  final sums = [_zero];
  for (final v in t) {
    sums.add(sums.last + v);
  }
  final polynomial = _through(low - 1 - more, sums);
  if (polynomial != null) return _factored(polynomial, n);

  final ratio = _ratio(t);
  if (ratio == null) return null;
  // a + a*r + … = a*(r^(n + more - low + 1) - 1)/(r - 1), with r^n on its own
  final scale = t.first / (ratio - _one) * _power(ratio, 1 - low + more);
  return _tidyPower(scale, ratio, n, -t.first / (ratio - _one));
}

/// The same for a product: `n!`, `2^n`.
String? closedProduct(Rational? Function(int) term, int low, String n) {
  final terms = [for (var i = 0; i < 10; i++) term(low + i)];
  if (terms.any((t) => t == null)) return null;
  final t = terms.cast<Rational>();
  if (low == 1 && [for (var i = 0; i < 10; i++) t[i] == _r(i + 1)].every((v) => v)) {
    return '$n!';
  }
  if (t.first.sign > 0 && t.every((v) => v == t.first)) {
    if (t.first == _one) return '1';
    final base = t.first.isInteger ? '${t.first}' : '(${t.first})';
    return switch (low) {
      1 => '$base^$n',
      < 1 => '$base^($n + ${1 - low})',
      _ => '$base^($n - ${low - 1})',
    };
  }
  return null;
}

Rational _power(Rational base, int exponent) =>
    exponent < 0
        ? Rational(base.denominator.pow(-exponent), base.numerator.pow(-exponent))
        : Rational(base.numerator.pow(exponent), base.denominator.pow(exponent));

Rational? _ratio(List<Rational> t) {
  if (t.any((v) => v == _zero)) return null;
  final r = t[1] / t[0];
  if (r == _one || r.sign <= 0) return null;
  for (var i = 1; i < t.length; i++) {
    if (t[i] / t[i - 1] != r) return null;
  }
  return r;
}

/// `2^(n + 1) - 1`, `1 - 1/2^n`
String? _tidyPower(Rational scale, Rational ratio, String n, Rational rest) {
  final down = ratio.numerator < ratio.denominator;
  if (down && ratio.numerator != BigInt.one) return null;
  final base = down ? _one / ratio : ratio;
  if (!base.isInteger) return null;
  // Powers of the base in the factor belong to the exponent.
  var factor = scale, shift = 0;
  while (shift.abs() < 12 && (factor / base).isInteger) {
    factor = factor / base;
    shift++;
  }
  final signed = down ? -shift : shift;
  final exponent = signed == 0
      ? n
      : '($n ${signed < 0 ? '-' : '+'} ${signed.abs()})';
  final size = factor.abs;
  final top = size.numerator, bottom = size.denominator;
  final String power;
  if (down) {
    power = bottom == BigInt.one
        ? '$top/$base^$exponent'
        : '$top/($bottom*$base^$exponent)';
  } else {
    power = '${top == BigInt.one ? '' : '$top*'}$base^$exponent'
        '${bottom == BigInt.one ? '' : '/$bottom'}';
  }
  if (rest == _zero) return factor.sign < 0 ? '-$power' : power;
  if (factor.sign < 0) return rest.sign < 0 ? null : '$rest - $power';
  return '$power ${rest.sign < 0 ? '-' : '+'} ${rest.abs}';
}

/// The polynomial through (from + i, values[i]), lowest power first, or null if
/// the last four points are not on one that the others give.
List<Rational>? _through(int from, List<Rational> values) {
  final used = values.length - 4;
  // Newton's differences
  final d = values.sublist(0, used);
  for (var j = 1; j < used; j++) {
    for (var i = used - 1; i >= j; i--) {
      d[i] = (d[i] - d[i - 1]) / _r(j);
    }
  }
  var out = [d.last];
  for (var i = used - 2; i >= 0; i--) {
    final next = List.filled(out.length + 1, _zero, growable: true);
    for (var k = 0; k < out.length; k++) {
      next[k + 1] += out[k];
      next[k] -= out[k] * _r(from + i);
    }
    next[0] += d[i];
    out = next;
  }
  for (var i = used; i < values.length; i++) {
    if (_at(out, _r(from + i)) != values[i]) return null;
  }
  while (out.length > 1 && out.last == _zero) {
    out.removeLast();
  }
  return out;
}

Rational _at(List<Rational> p, Rational x) =>
    p.reversed.fold(_zero, (sum, c) => sum * x + c);

/// `n^2*(n + 1)^2/4`
String _factored(List<Rational> p, String n) {
  if (p.length == 1) return '${p.first}';
  var common = BigInt.one;
  for (final c in p) {
    common = common ~/ common.gcd(c.denominator) * c.denominator;
  }
  var whole = [for (final c in p) c.numerator * (common ~/ c.denominator)];
  var shared = BigInt.zero;
  for (final c in whole) {
    shared = shared.gcd(c);
  }
  if (whole.last.isNegative) shared = -shared;
  whole = [for (final c in whole) c ~/ shared];
  final factor = Rational(shared, common);

  final factors = <String, int>{};
  void take(int a, int b) {
    // Divide by a*n + b as long as it goes.
    final name = b == 0 ? n : '(${a == 1 ? '' : a}$n ${b < 0 ? '-' : '+'} ${b.abs()})';
    while (whole.length > 1) {
      final out = List.filled(whole.length - 1, BigInt.zero);
      var carry = BigInt.zero;
      for (var i = whole.length - 1; i > 0; i--) {
        final top = whole[i] + carry;
        if (top % BigInt.from(a) != BigInt.zero) return;
        out[i - 1] = top ~/ BigInt.from(a);
        carry = -out[i - 1] * BigInt.from(b);
      }
      if (whole[0] + carry != BigInt.zero) return;
      whole = out;
      factors[name] = (factors[name] ?? 0) + 1;
    }
  }

  take(1, 0);
  for (var a = 1; a <= 4; a++) {
    for (var b = 1; b <= 12; b++) {
      if (a.gcd(b) != 1) continue;
      take(a, b);
      take(a, -b);
    }
  }
  final parts = [
    for (final f in factors.entries) f.value == 1 ? f.key : '${f.key}^${f.value}',
    if (whole.length > 1) factors.isEmpty && factor == _one ? _plain(whole, n) : '(${_plain(whole, n)})',
  ];
  final size = factor.abs;
  return '${factor.sign < 0 ? '-' : ''}'
      '${size.numerator == BigInt.one ? '' : '${size.numerator}*'}'
      '${parts.join('*')}'
      '${size.denominator == BigInt.one ? '' : '/${size.denominator}'}';
}

String _plain(List<BigInt> p, String n) {
  final out = StringBuffer();
  for (var i = p.length - 1; i >= 0; i--) {
    final c = p[i];
    if (c == BigInt.zero) continue;
    out.write(out.isEmpty ? (c.isNegative ? '-' : '') : (c.isNegative ? ' - ' : ' + '));
    final size = c.abs();
    final power = i == 0 ? '' : i == 1 ? n : '$n^$i';
    out.write(size == BigInt.one && i > 0 ? power : i == 0 ? '$size' : '$size*$power');
  }
  return '$out';
}
