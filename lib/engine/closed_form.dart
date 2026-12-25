// lib/engine/closed_form.dart
//
// The exact value behind a decimal, as it stands in a schoolbook: 5√2 for
// sqrt(50), √3/2 for sin(60°), 7π/12 for pi/4 + pi/3.

import '../utils/latex_conversion_utils.dart';
import 'calc/calc_evaluator.dart' show CalcAngleMode;
import 'polynomial.dart' show Rational;

/// [text] is for reading (`(1 + √5)/2`), [input] for calculating
/// (`(1 + sqrt(5))/2`).
typedef ClosedForm = ({String text, String input});

/// The closed form of [expression], whose result is [value]. Null if there is
/// none with roots or π, or if it says nothing that was not typed.
ClosedForm? closedForm(String expression, double value,
    {CalcAngleMode mode = CalcAngleMode.radians}) {
  if (expression.length > 200 || !value.isFinite) return null;
  final source = LatexConversionUtils.fromLatex(expression);
  // Who types decimals calculates with measured numbers.
  if (source.contains(RegExp('[.,]')) ||
      !source.contains(RegExp('sqrt|√|pi|π|sin|cos|tan|\\^'))) {
    return null;
  }
  try {
    final parser = _Parser(source, mode);
    final exact = parser.sum();
    if (!parser.atEnd) return null;
    final text = exact.text;
    if (text == null || !text.contains(RegExp('[√π]'))) return null;
    // Whatever was read differently from the calculation is not shown.
    if ((exact.value - value).abs() > 1e-9 * value.abs().clamp(1e-3, 1e300)) {
      return null;
    }
    String bare(String s) => (s
            .replaceAll('sqrt', '√')
            .replaceAll('pi', 'π')
            .replaceAll(RegExp(r'[\s*·×()]'), '')
            .split('')
          ..sort())
        .join();
    if (bare(text) == bare(source)) return null;
    return (
      text: text,
      input: text
          .replaceAllMapped(
              RegExp(r'(?<=[\d)π²³])(?=[√π])'), (_) => '*')
          .replaceAllMapped(RegExp(r'√(\d+)'), (m) => 'sqrt(${m[1]})')
          .replaceAll('π', 'pi')
          .replaceAll('²', '^2')
          .replaceAll('³', '^3'),
    );
  } on _None {
    return null;
  }
}

class _None implements Exception {}

Never _none() => throw _None();

final _limit = BigInt.from(10).pow(12);

/// A sum of `q · √n · π^k`, by (n, k); n has no square factor.
class _Exact {
  _Exact(Map<(int, int), Rational> terms)
      : terms = {
          for (final MapEntry(:key, value: q) in terms.entries)
            if (!q.isZero) key: q
        } {
    if (this.terms.length > 6 ||
        this.terms.keys.any((k) => k.$2.abs() > 3) ||
        this.terms.values.any((q) =>
            q.numerator.abs() > _limit || q.denominator > _limit)) {
      _none();
    }
  }

  _Exact.of(Rational q) : this({(1, 0): q});
  _Exact.whole(int n) : this.of(Rational.fromInt(n));

  static final pi = _Exact({(1, 1): Rational.one});

  final Map<(int, int), Rational> terms;

  double get value => terms.entries.fold(
      0,
      (sum, t) =>
          sum + _double(t.value) * _root(t.key.$1) * _pow(_pi, t.key.$2));

  /// Null unless it is a fraction.
  Rational? get rational => terms.isEmpty
      ? Rational.zero
      : terms.length == 1
          ? terms[(1, 0)]
          : null;

  /// The q of q·π, or null.
  Rational? get ofPi => terms.length == 1 ? terms[(1, 1)] : null;

  _Exact operator +(_Exact o) {
    final sum = {...terms};
    o.terms.forEach((key, q) => sum[key] = (sum[key] ?? Rational.zero) + q);
    return _Exact(sum);
  }

  _Exact operator -() => _Exact(terms.map((k, q) => MapEntry(k, -q)));

  _Exact operator *(_Exact o) {
    final product = <(int, int), Rational>{};
    for (final MapEntry(key: (n, k), value: q) in terms.entries) {
      for (final MapEntry(key: (m, l), value: r) in o.terms.entries) {
        // √n·√m = g·√(n/g · m/g)
        final g = n.gcd(m);
        final key = ((n ~/ g) * (m ~/ g), k + l);
        if (key.$1 > 1000000) _none();
        product[key] = (product[key] ?? Rational.zero) +
            q * r * Rational.fromInt(g);
      }
    }
    return _Exact(product);
  }

  _Exact get inverse {
    switch (terms.entries.toList()) {
      case [MapEntry(key: (final n, final k), value: final q)]:
        return _Exact({(n, -k): Rational.one / (q * Rational.fromInt(n))});
      case [final a, final b] when a.key.$2 == b.key.$2:
        // 1/(a + b) = (a - b)/(a² - b²)
        final first = _Exact({a.key: a.value}), second = _Exact({b.key: b.value});
        return (first + -second) *
            (first * first + -(second * second)).inverse;
      case _:
        _none();
    }
  }

  _Exact get squareRoot {
    if (value < 0) _none();
    final q = rational;
    if (q != null) {
      // √(a/b) = √(ab)/b
      var rest = q.numerator * q.denominator, outside = BigInt.one;
      if (rest > _limit) _none();
      if (rest == BigInt.zero) return _Exact.whole(0);
      var n = rest.toInt(), root = 1;
      for (var d = 2; d * d <= n; d++) {
        while (n % (d * d) == 0) {
          n ~/= d * d;
          root *= d;
        }
      }
      outside = BigInt.from(root);
      if (n > 1000000) _none();
      return _Exact({(n, 0): Rational(outside, q.denominator)});
    }
    // √(a + b√c) = √((a + d)/2) ± √((a - d)/2) with d² = a² - b²c
    final a = terms[(1, 0)];
    if (terms.length != 2 || a == null || a.sign < 0) _none();
    final other = terms.entries.firstWhere((t) => t.key != (1, 0));
    if (other.key.$2 != 0) _none();
    final d = _Exact.of(a * a -
            other.value * other.value * Rational.fromInt(other.key.$1))
        .squareRoot
        .rational;
    if (d == null) _none();
    final half = Rational(BigInt.one, BigInt.two);
    final first = _Exact.of((a + d) * half).squareRoot;
    final second = _Exact.of((a - d) * half).squareRoot;
    return other.value.sign < 0 ? first + -second : first + second;
  }

  _Exact power(_Exact exponent) {
    final e = exponent.rational;
    if (e == null || e.numerator.abs() > BigInt.from(24)) _none();
    if (e.denominator == BigInt.two) {
      return squareRoot.power(_Exact.of(Rational(e.numerator, BigInt.one)));
    }
    if (!e.isInteger || terms.isEmpty) _none();
    var result = _Exact.whole(1);
    for (var i = 0; i < e.numerator.abs().toInt(); i++) {
      result *= this;
    }
    return e.sign < 0 ? result.inverse : result;
  }

  /// Null if it is too long to be read at a glance.
  String? get text {
    if (terms.isEmpty || terms.length > 3) return null;
    final powers = {for (final (_, k) in terms.keys) k};
    final below = terms.length == 1 && powers.first < 0 ? -powers.first : 0;
    if (below == 0 && powers.any((k) => k < 0)) return null;
    var denominator = BigInt.one;
    for (final q in terms.values) {
      denominator =
          denominator * q.denominator ~/ denominator.gcd(q.denominator);
    }
    if (denominator > BigInt.from(1000)) return null;
    final sorted = terms.entries.toList()
      ..sort((a, b) {
        // A minus sign in front is easily missed.
        final sign = b.value.sign.compareTo(a.value.sign);
        if (sign != 0) return sign;
        final power = a.key.$2.compareTo(b.key.$2);
        return power != 0 ? power : a.key.$1.compareTo(b.key.$1);
      });
    const raised = ['', '', '²', '³'];
    final buffer = StringBuffer();
    for (final (i, MapEntry(key: (n, k), value: q)) in sorted.indexed) {
      final whole = (q * Rational(denominator, BigInt.one)).numerator;
      if (whole.abs() > BigInt.from(1000000)) return null;
      buffer.write(i == 0
          ? (whole.isNegative ? '-' : '')
          : (whole.isNegative ? ' - ' : ' + '));
      final factors = [
        if (k > 0) 'π${raised[k]}',
        if (n > 1) '√$n',
      ].join();
      buffer.write(whole.abs() == BigInt.one && factors.isNotEmpty
          ? factors
          : '${whole.abs()}$factors');
    }
    final under = [
      if (denominator != BigInt.one) '$denominator',
      if (below > 0) 'π${raised[below]}',
    ].join();
    if (under.isEmpty) return '$buffer';
    final above = sorted.length > 1 ? '($buffer)' : '$buffer';
    return denominator != BigInt.one && below > 0
        ? '$above/($under)'
        : '$above/$under';
  }
}

const _pi = 3.141592653589793;
double _double(Rational q) =>
    q.numerator.toDouble() / q.denominator.toDouble();
double _pow(double x, int n) => n < 0
    ? 1 / _pow(x, -n)
    : n == 0
        ? 1
        : x * _pow(x, n - 1);
double _root(int n) {
  var x = n.toDouble();
  for (var i = 0; i < 60; i++) {
    x = (x + n / x) / 2;
  }
  return x;
}

/// The sines from 0 to π/2 that have a short form, by the part of π.
final Map<Rational, _Exact> _sines = () {
  _Exact form(int over, Map<int, int> roots) => _Exact({
        for (final MapEntry(key: n, value: q) in roots.entries)
          (n, 0): Rational(BigInt.from(q), BigInt.from(over))
      });
  Rational part(int a, int b) => Rational(BigInt.from(a), BigInt.from(b));
  return {
    part(0, 1): _Exact.whole(0),
    part(1, 12): form(4, {6: 1, 2: -1}),
    part(1, 10): form(4, {5: 1, 1: -1}),
    part(1, 6): form(2, {1: 1}),
    part(1, 4): form(2, {2: 1}),
    part(3, 10): form(4, {5: 1, 1: 1}),
    part(1, 3): form(2, {3: 1}),
    part(5, 12): form(4, {6: 1, 2: 1}),
    part(1, 2): _Exact.whole(1),
  };
}();

_Exact _sine(Rational turn) {
  // [turn] in parts of π, from 0 to 2
  final two = Rational.fromInt(2);
  final whole = (turn / two).numerator ~/ (turn / two).denominator;
  var t = turn - two * Rational(whole, BigInt.one);
  if (t.sign < 0) t += two;
  if ((t - Rational.one).sign >= 0) return -_sine(t - Rational.one);
  if ((t * two - Rational.one).sign > 0) t = Rational.one - t;
  return _sines[t] ?? _none();
}

class _Parser {
  _Parser(this.source, this.mode);
  final String source;
  final CalcAngleMode mode;
  int _at = 0, _depth = 0;

  static final _space = RegExp(r'\s*');
  static final _number = RegExp(r'\d+');
  static final _name = RegExp(r'[A-Za-z]+');

  void _skip() => _at = _space.matchAsPrefix(source, _at)!.end;

  bool get atEnd {
    _skip();
    return _at == source.length;
  }

  String? _match(Pattern pattern) {
    _skip();
    final m = pattern.matchAsPrefix(source, _at);
    if (m == null || m.end == m.start) return null;
    _at = m.end;
    return m[0];
  }

  _Exact sum() {
    if (++_depth > 40) _none();
    var result = product();
    while (true) {
      if (_match('+') != null) {
        result += product();
      } else if (_match(RegExp('[-−–]')) != null) {
        result += -product();
      } else {
        _depth--;
        return result;
      }
    }
  }

  _Exact product() {
    var result = signed();
    while (true) {
      if (_match(RegExp('[*·×⋅]')) != null) {
        result *= signed();
      } else if (_match(RegExp('[/÷:]')) != null) {
        result *= signed().inverse;
      } else if (!atEnd && RegExp('[\\dA-Za-z(√π]').hasMatch(source[_at])) {
        result *= power();
      } else {
        return result;
      }
    }
  }

  _Exact signed() {
    if (_match(RegExp('[-−–]')) != null) return -signed();
    if (_match('+') != null) return signed();
    return power();
  }

  _Exact power() {
    final base = primary();
    if (_match('**') != null || _match('^') != null) {
      return base.power(signed());
    }
    if (_match('²') != null) return base.power(_Exact.whole(2));
    if (_match('³') != null) return base.power(_Exact.whole(3));
    return base;
  }

  _Exact primary() {
    if (_match(_number) case final digits?) {
      if (digits.length > 12) _none();
      final n = _Exact.whole(int.parse(digits));
      return _match(RegExp(r'°|deg(?:rees?)?\b')) != null
          ? n * _Exact.pi * _Exact.whole(180).inverse
          : n;
    }
    if (_match('(') != null) return _closed();
    if (_match('π') != null) return _Exact.pi;
    if (_match('√') != null) return primary().squareRoot;
    final name = _match(_name);
    if (name == 'pi') return _Exact.pi;
    if (name == null || _match('(') == null) _none();
    final argument = _closed();
    switch (name) {
      case 'sqrt':
        return argument.squareRoot;
      case 'sin':
        return _sine(_turn(argument));
      case 'cos':
        return _sine(_turn(argument) + _half);
      case 'tan':
        final turn = _turn(argument);
        return _sine(turn) * _sine(turn + _half).inverse;
      case 'asin' || 'arcsin':
        return _angle(argument);
      case 'acos' || 'arccos':
        return _Exact({(1, 1): _half}) + -_angle(argument);
      case 'atan' || 'arctan':
        // sin(atan(x)) = x/√(1 + x²)
        return _angle(argument *
            (_Exact.whole(1) + argument * argument).squareRoot.inverse);
      case _:
        _none();
    }
  }

  static final _half = Rational(BigInt.one, BigInt.two);

  _Exact _closed() {
    final inside = sum();
    // The last bracket may be left out.
    if (_match(')') == null && !atEnd) _none();
    return inside;
  }

  /// An angle in parts of π.
  Rational _turn(_Exact angle) {
    if (angle.terms.isEmpty) return Rational.zero;
    if (angle.ofPi case final part?) return part;
    final plain = angle.rational;
    if (plain == null || mode == CalcAngleMode.radians) _none();
    return plain /
        Rational.fromInt(mode == CalcAngleMode.degrees ? 180 : 200);
  }

  _Exact _angle(_Exact sine) {
    if (mode != CalcAngleMode.radians) _none();
    final negative = sine.value < 0;
    final wanted = negative ? -sine : sine;
    for (final MapEntry(key: part, value: known) in _sines.entries) {
      if ((known + -wanted).terms.isEmpty) {
        return _Exact({(1, 1): negative ? -part : part});
      }
    }
    _none();
  }
}
