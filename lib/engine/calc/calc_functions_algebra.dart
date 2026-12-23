// lib/engine/calc/calc_functions_algebra.dart
//
// Polynomial parts, numeric systems and extrema, and notation functions for
// the extended calculator language. Symbolic algebra stays with the CAS.

import 'dart:math' as math;

import 'calc_convert.dart';
import 'calc_evaluator.dart';
import 'calc_format.dart';
import 'calc_functions.dart';
import 'calc_functions_lists.dart';
import 'calc_number.dart';
import 'calc_parser.dart';
import 'calc_value.dart';

const int _maxDegree = 200;

List<Num> _trim(List<Num> p) {
  var n = p.length;
  while (n > 0 && p[n - 1].isZero) {
    n--;
  }
  return p.sublist(0, n);
}

List<Num> _times(CalcEnv env, List<Num> a, List<Num> b) {
  if (a.isEmpty || b.isEmpty) return const [];
  if (a.length + b.length - 2 > _maxDegree) {
    throw const CalcError('the degree is too high (limit $_maxDegree)');
  }
  env.tick(a.length * b.length);
  final out = List.filled(a.length + b.length - 1, Num.zero);
  for (var i = 0; i < a.length; i++) {
    for (var j = 0; j < b.length; j++) {
      out[i + j] = out[i + j] + a[i] * b[j];
    }
  }
  return _trim(out);
}

/// Coefficients of [node] as a polynomial in [name], constant term first.
List<Num> _polynomial(CalcEnv env, CalcNode node, String name) {
  if (!freeNames(env, node).contains(name) &&
      !(node is NameNode && node.name == name)) {
    return _trim([asNum(env.eval(node))]);
  }
  switch (node) {
    case NameNode():
      return [Num.zero, Num.one];
    case UnaryNode(op: '-', :final operand):
      return [for (final c in _polynomial(env, operand, name)) -c];
    case BinaryNode(op: final op && ('+' || '-'), :final left, :final right):
      final a = _polynomial(env, left, name), b = _polynomial(env, right, name);
      Num at(List<Num> p, int i) => i < p.length ? p[i] : Num.zero;
      return _trim([
        for (var i = 0; i < math.max(a.length, b.length); i++)
          op == '+' ? at(a, i) + at(b, i) : at(a, i) - at(b, i)
      ]);
    case BinaryNode(op: '*', :final left, :final right):
      return _times(env, _polynomial(env, left, name),
          _polynomial(env, right, name));
    case BinaryNode(op: '/', :final left, :final right)
        when !freeNames(env, right).contains(name):
      final d = asNum(env.eval(right));
      if (d.isZero) throw const CalcError('division by zero');
      return [for (final c in _polynomial(env, left, name)) c / d];
    case BinaryNode(op: '^', :final left, :final right)
        when !freeNames(env, right).contains(name):
      final n = asNum(env.eval(right));
      if (!n.isInteger || n.re < 0) break;
      final base = _polynomial(env, left, name);
      var out = [Num.one];
      for (var i = n.toInt(max: _maxDegree); i > 0; i--) {
        out = _times(env, out, base);
      }
      return out;
    default:
  }
  throw CalcError('not a polynomial in $name');
}

CalcFunction _poly(String names, String signature, String description,
        String example, String expected, int at,
        CalcValue Function(List<Num> p, String name, CalcEnv env, CallNode node) f) =>
    lazyFn(names, 'Polynomials', signature, description, example, expected,
        (env, node) {
      final name = indexName(env, node, at, node.args[0]);
      return f(_polynomial(env, node.args[0], name), name, env, node);
    });

/// Positive gcd of rational coefficients.
Num _content(List<Num> p) {
  if (p.any((c) => !c.isExact)) {
    throw const CalcError('exact coefficients are required');
  }
  var top = BigInt.zero, bottom = BigInt.one;
  for (final c in p) {
    final d = c.q!.denominator;
    bottom = bottom * d ~/ bottom.gcd(d);
  }
  for (final c in p) {
    top = top.gcd((c * Num.big(bottom)).toBigInt().abs());
  }
  return Num.big(top) / Num.big(bottom);
}

Num _sign(List<Num> p) => p.isNotEmpty && p.last.re < 0 ? -Num.one : Num.one;

String _polynomialText(List<Num> p, String name) {
  final out = StringBuffer();
  for (var i = p.length - 1; i >= 0; i--) {
    if (p[i].isZero) continue;
    final negative = p[i].re < 0;
    out.write(out.isEmpty ? (negative ? '-' : '') : (negative ? ' - ' : ' + '));
    final size = formatNum(negative ? -p[i] : p[i]);
    if (i == 0 || size != '1') out.write(size);
    if (i > 0 && size != '1') out.write('*');
    if (i > 0) out.write(i == 1 ? name : '$name^$i');
  }
  return out.isEmpty ? '0' : out.toString();
}

/// Solves `f(x) = 0` for several unknowns: exactly when the equations are
/// linear with exact coefficients, otherwise by Newton's method.
ListValue _system(CalcEnv env, List<CalcNode> equations, List<String> names,
    List<Num> guess) {
  final n = names.length;
  if (equations.length != n) {
    throw const CalcError('as many equations as unknowns are required');
  }
  if (n > 20) throw const CalcError('at most 20 unknowns');
  List<Num> f(List<Num> x) {
    final values = {for (var i = 0; i < n; i++) names[i]: Quantity(x[i])};
    return [
      for (final e in equations)
        e is BinaryNode && e.op == '=='
            ? asNum(env.evalWith(e.left, values)) -
                asNum(env.evalWith(e.right, values))
            : asNum(env.evalWith(e, values))
    ];
  }

  List<Num>? step(List<List<Num>> slopes, List<Num> rest) {
    final r = reduceRows(env, [
      for (var i = 0; i < n; i++) [...slopes[i], -rest[i]]
    ], n);
    return r.rank < n ? null : [for (final row in r.rows) row[n]];
  }

  List<Num> moved(List<Num> x, int j, Num by) =>
      [for (var i = 0; i < n; i++) i == j ? x[i] + by : x[i]];

  final zeros = List.filled(n, Num.zero);
  try {
    final at0 = f(zeros);
    final units = [for (var j = 0; j < n; j++) f(moved(zeros, j, Num.one))];
    final x = step([
      for (var i = 0; i < n; i++)
        [for (var j = 0; j < n; j++) units[j][i] - at0[i]]
    ], at0);
    if (x != null &&
        x.every((v) => v.isExact) &&
        f(x).every((v) => v.isExact && v.isZero)) {
      return ListValue([for (final v in x) Quantity(v)]);
    }
  } on CalcError {
    // Not defined at the origin: not a linear system.
  }

  var x = [for (final g in guess) Num.real(g.re)];
  var nudges = 0;
  for (var round = 0; round < 200; round++) {
    final y = f(x);
    // A double root is approached slowly and has no usable slope at the end.
    if (y.every((v) => v.magnitude <= 1e-15 * math.max(1, x.map((v) => v.magnitude).reduce(math.max)))) {
      return ListValue([
        for (final v in x) real(double.parse(v.re.toStringAsPrecision(7)))
      ]);
    }
    final columns = <List<Num>>[];
    for (var j = 0; j < n; j++) {
      final h = math.max(x[j].re.abs(), 1e-2) * 1e-6;
      final up = f(moved(x, j, Num.real(h))), down = f(moved(x, j, Num.real(-h)));
      columns.add([for (var i = 0; i < n; i++) (up[i] - down[i]) / Num.real(2 * h)]);
    }
    final d = step([
      for (var i = 0; i < n; i++) [for (var j = 0; j < n; j++) columns[j][i]]
    ], y);
    if (d == null) {
      // Equal slopes, as at x = y in a symmetric system: move off that line.
      if (++nudges > 8) break;
      x = [for (var i = 0; i < n; i++) x[i] + Num.real(0.1 * nudges * (i + 1))];
      continue;
    }
    if (d.any((v) => !v.isReal || !v.re.isFinite)) break;
    x = [for (var i = 0; i < n; i++) x[i] + d[i]];
    if ([for (var i = 0; i < n; i++) d[i].re.abs() / math.max(x[i].re.abs(), 1e-12)]
            .reduce(math.max) <
        1e-13) {
      return ListValue([
        for (final v in x) real(double.parse(v.re.toStringAsPrecision(13)))
      ]);
    }
  }
  throw const CalcError('no solution found; try another starting point');
}

CalcFunction _notation(String names, String description, String target,
        String example, String expected) =>
    lazyFn(names, 'Notation', '${names.split('|').first}(x)', description,
        example, expected,
        (env, node) =>
            convertValue(env, env.eval(node.args[0]), target, node.args[0]));

final List<CalcFunction> algebraFunctions = [
  _poly('degree', 'degree(polynomial[, name])', 'Highest power of a polynomial.', 'degree(3x^4 - x)', '4', 1,
      (p, _, __, ___) => p.isEmpty ? throw const CalcError('the zero polynomial has no degree') : Quantity.int(p.length - 1)),
  _poly('ldegree', 'ldegree(polynomial[, name])', 'Lowest power of a polynomial.', 'ldegree(3x^4 - x^2)', '2', 1,
      (p, _, __, ___) => p.isEmpty ? throw const CalcError('the zero polynomial has no degree') : Quantity.int(p.indexWhere((c) => !c.isZero))),
  _poly('coeff', 'coeff(polynomial, power[, name])', 'Coefficient of a power.', 'coeff((x + 2)^3, 1)', '12', 2, (p, _, env, node) {
    final i = asInt(env.eval(node.args[1]));
    return Quantity(i >= 0 && i < p.length ? p[i] : Num.zero);
  }),
  _poly('lcoeff', 'lcoeff(polynomial[, name])', 'Coefficient of the highest power.', 'lcoeff(5 - 3x^2)', '-3', 1,
      (p, _, __, ___) => Quantity(p.isEmpty ? Num.zero : p.last)),
  _poly('tcoeff', 'tcoeff(polynomial[, name])', 'Coefficient of the lowest power.', 'tcoeff(7x^3 + 4x)', '4', 1,
      (p, _, __, ___) => Quantity(p.isEmpty ? Num.zero : p.firstWhere((c) => !c.isZero))),
  _poly('polycoeffs', 'polycoeffs(polynomial[, name])', 'All coefficients, constant term first.', 'polycoeffs((x - 1)*(x + 3))', '[-3, 2, 1]', 1,
      (p, _, __, ___) => ListValue([for (final c in p) Quantity(c)])),
  _poly('pcontent', 'pcontent(polynomial[, name])', 'Greatest common divisor of the coefficients.', 'pcontent(6x^2 - 9x)', '3', 1,
      (p, _, __, ___) => Quantity(_content(p))),
  _poly('punit', 'punit(polynomial[, name])', 'Sign of the leading coefficient.', 'punit(5 - 3x^2)', '-1', 1,
      (p, _, __, ___) => Quantity(_sign(p))),
  _poly('primpart', 'primpart(polynomial[, name])', 'The polynomial without its content and sign.', 'primpart(4 - 6x^2)', '3*x^2 - 2', 1, (p, name, _, __) {
    if (p.isEmpty) return Quantity.int(0);
    final by = _content(p) * _sign(p);
    final out = [for (final c in p) c / by];
    return ShownValue(ListValue([for (final c in out) Quantity(c)]), _polynomialText(out, name));
  }),
  lazyFn('multisolve', 'Numeric solving', 'multisolve(equations, names[, guess])', 'Solves several equations: exactly if they are linear, otherwise near a starting point (default all 1).', 'multisolve([x + y = 5, x - y = 1], [x, y])', '[3, 2]', (env, node) {
    final a = node.args;
    if (a[0] is! ListNode || a[1] is! ListNode) {
      throw const CalcError('usage: multisolve([equations], [names][, [guess]])');
    }
    final names = [for (final i in (a[1] as ListNode).items) nameOf(i)];
    final guess = a.length > 2 ? [for (final v in flattenArgs([env.eval(a[2])])) asNum(v)] : List.filled(names.length, Num.one);
    if (guess.length != names.length) throw const CalcError('one starting value for each name is required');
    return _system(env, (a[0] as ListNode).items, names, guess);
  }),
  lazyFn('solve2', 'Numeric solving', 'solve2(equation1, equation2[, name1, name2])', 'First unknown of two equations; see multisolve.', 'solve2(x + y = 5, x*y = 6.25)', '2.5', (env, node) {
    final a = node.args;
    final names = [a.length > 2 ? nameOf(a[2]) : 'x', a.length > 3 ? nameOf(a[3]) : 'y'];
    return _system(env, a.sublist(0, 2), names, [Num.one, Num.one]).items.first;
  }),
  lazyFn('extremum', 'Numeric solving', 'extremum(expression, low, high[, name])', 'Places in an interval where the slope changes sign.', 'extremum(x^3 - 3x, -5, 5)', '[-1, 1]', (env, node) {
    final f = realFunction(env, node.args[0], indexName(env, node, 3, node.args[0]));
    final lo = asReal(env.eval(node.args[1])), hi = asReal(env.eval(node.args[2]));
    if (!(lo < hi)) throw const CalcError('the interval is empty');
    double d(double x) => slopeAt(f, x);
    // An uneven count keeps symmetric extrema off the grid points.
    const cells = 211;
    final out = <double>[];
    var a = lo, da = d(lo);
    for (var i = 1; i <= cells; i++) {
      final b = lo + (hi - lo) * i / cells, db = d(b);
      if (da.sign * db.sign < 0) {
        var l = a, r = b;
        for (var k = 0; k < 80 && r - l > 1e-15 * math.max(l.abs(), r.abs()); k++) {
          final m = (l + r) / 2;
          d(m).sign == da.sign ? l = m : r = m;
        }
        final x = (l + r) / 2;
        // The slope of 1/x-like jumps changes sign without passing zero.
        if (d(x).abs() <= 1e-3 * math.max(da.abs(), db.abs())) out.add(x);
      }
      (a, da) = (b, db);
    }
    if (out.isEmpty) throw const CalcError('no extremum in that interval');
    final span = hi - lo;
    return ListValue([for (final x in out) real(x.abs() < span * 1e-10 ? 0 : double.parse(x.toStringAsPrecision(9)))]);
  }),
  lazyFn('entrywise', 'Lists', 'entrywise(expression, list, name, …)', 'Apply an expression to matching elements of several lists or matrices.', 'entrywise(x*y, [1, 2], x, [3, 4], y)', '[3, 8]', (env, node) {
    final a = node.args;
    if (a.length.isEven) throw const CalcError('each list needs a name');
    final names = [for (var i = 2; i < a.length; i += 2) nameOf(a[i])];
    CalcValue go(List<CalcValue> v) {
      if (v.first is! ListValue) return env.evalWith(a[0], Map.fromIterables(names, v));
      final n = (v.first as ListValue).items.length;
      if (v.any((l) => l is! ListValue || l.items.length != n)) throw const CalcError('the lists differ in shape');
      return ListValue([for (var i = 0; i < n; i++) go([for (final l in v) (l as ListValue).items[i].plain])]);
    }
    return go([for (var i = 1; i < a.length; i += 2) env.eval(a[i]).plain]);
  }),
  fn('dirac', 'Special functions', 'dirac(x)', 'Dirac delta: 0 away from 0, infinite at 0.', 'dirac(2)', '0', (env, a) =>
      asNum(a[0]).isZero ? real(double.infinity) : Quantity.int(0)),
  // Notation
  _notation('sci', 'Scientific notation.', 'sci', 'sci(12341)', '1.2341 × 10⁴'),
  _notation('dms', 'Degrees, minutes and seconds.', 'dms', 'dms(7.33)', '7°19′48″'),
  _notation('rat|ratio|rational', 'Fraction notation.', '-fraction', 'rat(0.375)', '3/8'),
  lazyFn('eng', 'Notation', 'eng(x[, exponent])', 'Engineering notation; the exponent can be fixed, as 3 or as 1e3.', 'eng(0.000123456, -3)', '0.123456 × 10⁻³', (env, node) {
    final v = env.eval(node.args[0]).plain;
    if (node.args.length < 2) return convertValue(env, v, 'eng', node.args[0]);
    var e = asNum(env.eval(node.args[1]));
    if (!e.isInteger || e.re.abs() > 30) {
      final power = math.log(e.re) / math.ln10;
      e = (power - power.round()).abs() < 1e-9 ? Num.int(power.round()) : throw const CalcError('the exponent must be a multiple of 3');
    }
    final k = e.toInt();
    if (k % 3 != 0) throw const CalcError('the exponent must be a multiple of 3');
    final q = asQuantity(v);
    final digits = '$k'.split('').map((c) => c == '-' ? '⁻' : '⁰¹²³⁴⁵⁶⁷⁸⁹'[int.parse(c)]).join();
    final number = '${formatNum(q.n / Num.int(10).pow(e))} × 10$digits';
    return ShownValue(v, q.isPlain ? number : attachUnit('($number)', q.unit));
  }),
];
