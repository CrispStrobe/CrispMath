// lib/engine/polynomial_equation.dart
//
// Reads an equation between polynomials in x, y and z as people write it:
// `(x−2)² + (y−3)² = 9`, `x²/9 + y²/4 = 1`, `y = 2x^2`, `x + 2y − 2z = 6`.
// Small enough to run on every keystroke, on the web too, without the CAS.

import 'dart:math' as math;

/// The powers of x, y and z in a term.
typedef Powers = (int x, int y, int z);

/// Coefficients by powers; a term that is not there is zero.
class Polynomial {
  const Polynomial(this.terms);
  factory Polynomial.constant(double value) =>
      Polynomial({if (value != 0) (0, 0, 0): value});

  final Map<Powers, double> terms;

  double at(int x, int y, [int z = 0]) => terms[(x, y, z)] ?? 0;

  int get degree =>
      terms.keys.fold(0, (most, p) => math.max(most, p.$1 + p.$2 + p.$3));

  bool get isConstant => degree == 0;
  double get constant => at(0, 0);

  Polynomial plus(Polynomial other, [double factor = 1]) {
    final sum = Map.of(terms);
    other.terms.forEach((p, c) {
      final value = (sum[p] ?? 0) + factor * c;
      // What is left of a cancelled term is rounding.
      if (value.abs() <= 1e-14 * math.max((sum[p] ?? 0).abs(), c.abs())) {
        sum.remove(p);
      } else {
        sum[p] = value;
      }
    });
    return Polynomial(sum);
  }

  Polynomial times(Polynomial other) {
    var product = const Polynomial({});
    terms.forEach((p, c) {
      product = product.plus(Polynomial({
        for (final MapEntry(key: q, value: d) in other.terms.entries)
          (p.$1 + q.$1, p.$2 + q.$2, p.$3 + q.$3): c * d
      }));
    });
    return product;
  }

  Polynomial scaled(double factor) => Polynomial({
        for (final MapEntry(:key, :value) in terms.entries) key: value * factor
      });
}

/// The polynomial that [text] says is zero, or null when it is not such an
/// equation. Without an equals sign, `= 0` is meant.
Polynomial? parsePolynomialEquation(String text) {
  try {
    final sides = normalizeEquation(text).split('=');
    if (sides.length > 2) return null;
    final left = _Reader(sides[0]).read();
    final result =
        sides.length == 1 ? left : left.plus(_Reader(sides[1]).read(), -1);
    return result.terms.values.every((c) => c.isFinite) ? result : null;
  } on FormatException {
    return null;
  }
}

const _superscripts = '⁰¹²³⁴⁵⁶⁷⁸⁹';

/// The same with plain signs: `·` is `*` and `²` is `^2`.
String normalizeEquation(String text) => text
    .replaceAll(RegExp('[−–]'), '-')
    .replaceAll(RegExp('[·×⋅]'), '*')
    .replaceAll('÷', '/')
    .replaceAll(':', '/')
    .replaceAll('**', '^')
    .replaceAll('π', 'pi')
    .replaceAll('√', 'sqrt')
    .replaceAllMapped(RegExp('[$_superscripts]+'),
        (m) => '^${m[0]!.split('').map(_superscripts.indexOf).join()}')
    .replaceAllMapped(RegExp(r'(\d),(?=\d)'), (m) => '${m[1]}.');

class _Reader {
  _Reader(this.text);
  final String text;
  int at = 0;

  static final _number = RegExp(r'\d+(?:\.\d*)?|\.\d+');

  Polynomial read() {
    final result = _sum();
    if (_peek() != null) throw const FormatException();
    return result;
  }

  String? _peek() {
    while (at < text.length && text[at].trim().isEmpty) {
      at++;
    }
    return at < text.length ? text[at] : null;
  }

  bool _take(String token) {
    if (_peek() == null || !text.startsWith(token, at)) return false;
    at += token.length;
    return true;
  }

  Polynomial _sum() {
    var result = _product();
    while (true) {
      if (_take('+')) {
        result = result.plus(_product());
      } else if (_take('-')) {
        result = result.plus(_product(), -1);
      } else {
        return result;
      }
    }
  }

  Polynomial _product() {
    if (_take('-')) return _product().scaled(-1);
    if (_take('+')) return _product();
    var result = _power();
    while (true) {
      if (_take('*')) {
        result = result.times(_signed());
      } else if (_take('/')) {
        final divisor = _signed();
        if (!divisor.isConstant || divisor.constant == 0) {
          throw const FormatException();
        }
        result = result.scaled(1 / divisor.constant);
      } else {
        final next = _peek();
        if (next == null || !RegExp(r'[a-z(]').hasMatch(next)) return result;
        // `2x`, `xy` and `3(x+1)` are products.
        result = result.times(_power());
      }
      if (result.degree > 12) throw const FormatException();
    }
  }

  Polynomial _signed() => _take('-') ? _signed().scaled(-1) : _power();

  Polynomial _power() {
    final base = _atom();
    if (!_take('^')) return base;
    final exponent = _signed();
    if (!exponent.isConstant) throw const FormatException();
    final n = exponent.constant;
    if (base.isConstant) {
      return Polynomial.constant(math.pow(base.constant, n).toDouble());
    }
    if (n != n.roundToDouble() || n < 0 || n > 12) {
      throw const FormatException();
    }
    var result = Polynomial.constant(1);
    for (var i = 0; i < n; i++) {
      result = result.times(base);
      if (result.degree > 12) throw const FormatException();
    }
    return result;
  }

  Polynomial _atom() {
    final next = _peek();
    if (next == null) throw const FormatException();
    if (_take('(')) {
      final inner = _sum();
      if (!_take(')')) throw const FormatException();
      return inner;
    }
    if (_take('sqrt')) {
      final inner = _atom();
      if (!inner.isConstant || inner.constant < 0) {
        throw const FormatException();
      }
      return Polynomial.constant(math.sqrt(inner.constant));
    }
    if (_take('pi')) return Polynomial.constant(math.pi);
    if (_take('x')) return const Polynomial({(1, 0, 0): 1});
    if (_take('y')) return const Polynomial({(0, 1, 0): 1});
    if (_take('z')) return const Polynomial({(0, 0, 1): 1});
    final number = _number.matchAsPrefix(text, at);
    if (number == null) throw const FormatException();
    at = number.end;
    return Polynomial.constant(double.parse(number[0]!));
  }
}
