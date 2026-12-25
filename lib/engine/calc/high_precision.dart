// lib/engine/calc/high_precision.dart
//
// Real numbers to as many digits as asked for, `pi to 50 digits`, in pure
// Dart: fixed-point arithmetic on whole numbers. A result counts only when
// two calculations with different numbers of places agree on it.

import 'calc_evaluator.dart' show CalcAngleMode;
import 'calc_functions.dart' show calcFunctions;
import 'calc_number.dart';
import 'calc_parser.dart';

class HighPrecision {
  /// [node] with [digits] significant digits, or with that many [decimals].
  /// Null if it has a part that is not known this precisely.
  static String? evaluate(CalcNode node, int digits,
      {bool decimals = false, CalcAngleMode angles = CalcAngleMode.radians}) {
    if (digits < 1 || digits > 1000) return null;
    try {
      String? last;
      var noise = 0;
      for (var places = digits + 20;
          places <= 3 * digits + 400;
          places += 25 + places ~/ 2) {
        final value = _Fixed(places, angles).eval(node);
        // `sin(pi)` is 0 in every number of places but the last few.
        if (value.bitLength < 50 && ++noise == 2) {
          return decimals ? '0.${'0' * digits}' : '0';
        }
        final text = _format(value, places, digits, decimals);
        if (text != null && text == last) return text;
        last = text;
      }
    } on _Unknown {
      return null;
    }
    return null;
  }

  /// Like [evaluate] for text, `sqrt(2) + ln(3)`.
  static String? evaluateText(String source, int digits) {
    try {
      final program = CalcParser(source,
              isVariable: (_) => false, isFunction: calcFunctions.containsKey)
          .parse();
      return program.target != null || program.bindings.isNotEmpty
          ? null
          : evaluate(program.expression, digits);
    } on CalcDecline {
      return null;
    } on CalcError {
      return null;
    }
  }

  static String? _format(BigInt v, int places, int digits, bool decimals) {
    final negative = v.isNegative;
    var s = v.abs().toString().padLeft(places + 1, '0');
    final whole = s.length - places;
    final first = s.indexOf(RegExp('[1-9]'));
    if (first < 0) return null;
    final exponent = whole - 1 - first;
    if (!decimals && (exponent > digits + 6 || exponent < -7)) {
      // 2.6881…e+43
      if (first + digits >= s.length - 8) return null;
      var m = BigInt.parse(s.substring(first, first + digits));
      if (s.codeUnitAt(first + digits) >= 53) m += BigInt.one;
      final grown = '$m'.length > digits;
      final text = '$m'.substring(0, digits);
      final rest = text.substring(1).replaceFirst(RegExp(r'0+$'), '');
      final e = exponent + (grown ? 1 : 0);
      return '${negative ? '-' : ''}${text[0]}${rest.isEmpty ? '' : '.$rest'}'
          'e${e < 0 ? '-' : '+'}${e.abs()}';
    }
    final keep = decimals ? whole + digits : first + digits;
    if (keep >= s.length - 8) return null;
    final up = s.codeUnitAt(keep) >= 53;
    var kept = BigInt.parse('0${s.substring(0, keep)}');
    if (up) kept += BigInt.one;
    s = kept.toString();
    // Digits behind the point; negative where whole digits were dropped.
    final behind = keep - whole;
    if (behind <= 0) {
      s = '$s${'0' * -behind}';
    } else {
      s = s.padLeft(behind + 1, '0');
      s = '${s.substring(0, s.length - behind)}.${s.substring(s.length - behind)}';
      if (!decimals) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return negative && s.contains(RegExp('[1-9]')) ? '-$s' : s;
  }
}

class _Unknown implements Exception {
  const _Unknown();
}

/// Numbers as whole multiples of 10^-[places].
class _Fixed {
  _Fixed(this.places, this.angles) : one = BigInt.from(10).pow(places);
  final int places;
  final CalcAngleMode angles;
  final BigInt one;

  static final _two = BigInt.two;

  BigInt eval(CalcNode node) {
    switch (node) {
      case NumberNode(:final value):
        final q = value.q;
        if (q == null) throw const _Unknown();
        return q.numerator * one ~/ q.denominator;
      case NameNode(name: 'pi' || 'π' || 'PI', asUnit: false):
        return pi;
      case NameNode(name: 'e' || 'E', asUnit: false):
        return exp(one);
      case NameNode(name: 'phi' || 'φ', asUnit: false):
        return (one + sqrt(one * BigInt.from(5))) ~/ _two;
      case UnaryNode(op: '-', :final operand):
        return -eval(operand);
      case UnaryNode(op: '%', :final operand):
        return eval(operand) ~/ BigInt.from(100);
      case UnaryNode(op: '!', :final operand):
        final n = eval(operand);
        if (n.isNegative || n % one != BigInt.zero || n ~/ one > BigInt.from(3000)) {
          throw const _Unknown();
        }
        var out = one;
        for (var i = 2; i <= (n ~/ one).toInt(); i++) {
          out *= BigInt.from(i);
        }
        return out;
      case BinaryNode(op: 'unit', :final left, right: NameNode(name: '°' || 'deg')):
        return multiply(eval(left), pi) ~/ BigInt.from(180);
      case BinaryNode(:final op, :final left, :final right):
        if (op == '^') return _power(left, right);
        final a = eval(left), b = eval(right);
        return switch (op) {
          '+' when right is! UnaryNode || right.op != '%' => a + b,
          '-' when right is! UnaryNode || right.op != '%' => a - b,
          '*' => multiply(a, b),
          '/' => divide(a, b),
          _ => throw const _Unknown(),
        };
      case CallNode(:final name, :final args):
        return _call(name, args);
      default:
        throw const _Unknown();
    }
  }

  BigInt _power(CalcNode base, CalcNode exponent) {
    final y = eval(exponent);
    final x = eval(base);
    if (y % one == BigInt.zero && (y ~/ one).abs() <= BigInt.from(5000)) {
      final n = (y ~/ one).toInt();
      if (x.bitLength * n.abs() > 4000000) throw const _Unknown();
      var out = one, square = x;
      for (var k = n.abs(); k > 0; k >>= 1) {
        if (k.isOdd) out = multiply(out, square);
        if (k > 1) square = multiply(square, square);
      }
      return n < 0 ? divide(one, out) : out;
    }
    if (y * _two == one) return sqrt(x);
    return exp(multiply(y, ln(x)));
  }

  BigInt _angle(CalcNode node) {
    final x = eval(node);
    final marked = node is BinaryNode && node.op == 'unit';
    if (marked || angles == CalcAngleMode.radians) return x;
    return multiply(x, pi) ~/
        BigInt.from(angles == CalcAngleMode.degrees ? 180 : 200);
  }

  BigInt _inverse(BigInt radians) => angles == CalcAngleMode.radians
      ? radians
      : divide(radians * BigInt.from(angles == CalcAngleMode.degrees ? 180 : 200), pi);

  BigInt _call(String name, List<CalcNode> args) {
    if (args.length == 2 && name == 'log') {
      return divide(ln(eval(args[0])), ln(eval(args[1])));
    }
    if (args.length == 2 && name == 'root') {
      return exp(divide(ln(eval(args[0])), eval(args[1])));
    }
    if (args.length != 1) throw const _Unknown();
    final arg = args.single;
    BigInt x() => eval(arg);
    switch (name) {
      case 'sqrt':
        return sqrt(x());
      case 'cbrt':
        final v = x();
        if (v == BigInt.zero) return v;
        final r = exp(ln(v.abs()) ~/ BigInt.from(3));
        return v.isNegative ? -r : r;
      case 'exp':
        return exp(x());
      case 'ln':
        return ln(x());
      case 'log' || 'log10' || 'lg':
        return divide(ln(x()), ln(one * BigInt.from(10)));
      case 'log2' || 'lb':
        return divide(ln(x()), ln2);
      case 'abs':
        return x().abs();
      case 'sin':
        return sin(_angle(arg));
      case 'cos':
        return sin(_angle(arg) + pi ~/ _two);
      case 'tan':
        final a = _angle(arg);
        return divide(sin(a), sin(a + pi ~/ _two));
      case 'cot':
        final a = _angle(arg);
        return divide(sin(a + pi ~/ _two), sin(a));
      case 'atan' || 'arctan':
        return _inverse(atan(x()));
      case 'asin' || 'arcsin':
        return _inverse(_asin(x()));
      case 'acos' || 'arccos':
        return _inverse(pi ~/ _two - _asin(x()));
      case 'sinh':
        final p = exp(x());
        return (p - divide(one, p)) ~/ _two;
      case 'cosh':
        final p = exp(x());
        return (p + divide(one, p)) ~/ _two;
      case 'tanh':
        final p = exp(x() * _two);
        return divide(p - one, p + one);
    }
    throw const _Unknown();
  }

  BigInt multiply(BigInt a, BigInt b) => a * b ~/ one;
  BigInt divide(BigInt a, BigInt b) {
    if (b.abs() < BigInt.from(1000)) throw const _Unknown();
    return a * one ~/ b;
  }

  BigInt sqrt(BigInt x) {
    if (x.isNegative) throw const _Unknown();
    return _root(x * one);
  }

  static BigInt _root(BigInt n) {
    if (n < _two) return n;
    var x = BigInt.one << ((n.bitLength + 1) ~/ 2);
    while (true) {
      final next = (x + n ~/ x) >> 1;
      if (next >= x) return x;
      x = next;
    }
  }

  /// 16·atan(1/5) − 4·atan(1/239)
  late final BigInt pi = () {
    BigInt inverse(int n) {
      final square = BigInt.from(n * n);
      var term = one * BigInt.from(1000000) ~/ BigInt.from(n), sum = term;
      for (var k = 3; term != BigInt.zero; k += 2) {
        term = -term ~/ square;
        sum += term ~/ BigInt.from(k);
      }
      return sum;
    }

    return (inverse(5) * BigInt.from(16) - inverse(239) * BigInt.from(4)) ~/
        BigInt.from(1000000);
  }();

  late final BigInt ln2 = ln(one * _two, reduce: false);

  BigInt exp(BigInt x) {
    if (x.abs() > one * BigInt.from(20000)) throw const _Unknown();
    if (x.isNegative) return one * one ~/ exp(-x);
    // e^x = (e^(x/2^k))^(2^k) with places to spare for the squarings
    final whole = (x ~/ one).toInt();
    final k = 12 + whole.bitLength;
    final spare = BigInt.from(10).pow(10 + whole ~/ 2 + 1);
    final unit = one * spare;
    final small = (x * spare) >> k;
    var term = unit, sum = unit;
    for (var n = 1; term != BigInt.zero; n++) {
      term = term * small ~/ unit ~/ BigInt.from(n);
      sum += term;
    }
    for (var i = 0; i < k; i++) {
      sum = sum * sum ~/ unit;
    }
    return sum ~/ spare;
  }

  BigInt ln(BigInt x, {bool reduce = true}) {
    if (x <= BigInt.zero) throw const _Unknown();
    var twos = 0;
    if (reduce) {
      twos = x.bitLength - one.bitLength;
      x = twos >= 0 ? x >> twos : x << -twos;
    }
    // Square roots bring it close to 1.
    var halves = 0;
    while ((x - one).abs() * BigInt.from(100) > one) {
      x = sqrt(x);
      halves++;
    }
    final z = divide(x - one, x + one), square = multiply(z, z);
    var term = z, sum = z;
    for (var n = 3; term != BigInt.zero; n += 2) {
      term = multiply(term, square);
      sum += term ~/ BigInt.from(n);
    }
    final near = (sum * _two) << halves;
    return twos == 0 ? near : near + ln2 * BigInt.from(twos);
  }

  BigInt sin(BigInt x) {
    final turn = pi * _two;
    x = x % turn;
    if (x > pi) x -= turn;
    // sin 3a = 3 sin a − 4 sin³ a
    var thirds = 0;
    while (x.abs() * BigInt.from(20) > one) {
      x ~/= BigInt.from(3);
      thirds++;
    }
    final square = multiply(x, x);
    var term = x, sum = x;
    for (var n = 2; term != BigInt.zero; n += 2) {
      term = -multiply(term, square) ~/ BigInt.from(n * (n + 1));
      sum += term;
    }
    for (var i = 0; i < thirds; i++) {
      sum = BigInt.from(3) * sum -
          BigInt.from(4) * multiply(multiply(sum, sum), sum);
    }
    return sum;
  }

  BigInt atan(BigInt x) {
    // atan x = 2 atan(x / (1 + sqrt(1 + x²)))
    var halves = 0;
    while (x.abs() * BigInt.from(20) > one) {
      x = divide(x, one + sqrt(one + multiply(x, x)));
      halves++;
    }
    final square = multiply(x, x);
    var term = x, sum = x;
    for (var n = 3; term != BigInt.zero; n += 2) {
      term = -multiply(term, square);
      sum += term ~/ BigInt.from(n);
    }
    return sum << halves;
  }

  BigInt _asin(BigInt x) {
    if (x.abs() > one) throw const _Unknown();
    if (x.abs() == one) return pi ~/ _two * BigInt.from(x.sign);
    return atan(divide(x, sqrt(one - multiply(x, x))));
  }
}
