// lib/engine/symbolic_calculus.dart
//
// Exact calculus on the expression tree of `symbolic_expr.dart`, on every
// platform. Roots are powers in here and `exp(u)` is the power `e^u`, so that
// like factors meet; [SymbolicCalculus.show] turns them back.

import 'dart:math' as math;

import 'numeric_fallback.dart';
import 'polynomial.dart';
import 'symbolic_expr.dart';

final Rational _half = Rational(BigInt.one, BigInt.two);
const SymSym eulerE = SymSym('e');

SymNum symInt(int n) => SymNum.fromInt(n);
SymNum symRatio(int n, int d) =>
    SymNum(Rational(BigInt.from(n), BigInt.from(d)));
SymExpr symAdd(List<SymExpr> terms) => tidyTree(SymAdd(terms));
SymExpr symMul(List<SymExpr> factors) => tidyTree(SymMul(factors));
SymExpr symPow(SymExpr base, SymExpr exponent) =>
    tidyTree(SymPow(base, exponent));
SymExpr symNeg(SymExpr e) => e is SymAdd
    ? symAdd([for (final t in e.terms) symNeg(t)])
    : symMul([symInt(-1), e]);
SymExpr symDiv(SymExpr a, SymExpr b) => symMul([a, SymPow(b, symInt(-1))]);
SymExpr symSqrt(SymExpr e) => symPow(e, SymNum(_half));
SymExpr symExp(SymExpr e) => symPow(eulerE, e);
SymExpr symCall(String name, SymExpr e) => tidyTree(SymCall(name, [e]));

/// Whether [name] stands anywhere in [e].
bool containsSymbol(SymExpr e, String name) => switch (e) {
      SymSym s => s.name == name,
      SymAdd a => a.terms.any((t) => containsSymbol(t, name)),
      SymMul m => m.factors.any((t) => containsSymbol(t, name)),
      SymPow p =>
        containsSymbol(p.base, name) || containsSymbol(p.exponent, name),
      SymCall c => c.args.any((t) => containsSymbol(t, name)),
      _ => false,
    };

/// [e] with [change] applied to each part, the innermost first.
SymExpr mapTree(SymExpr e, SymExpr Function(SymExpr) change) =>
    change(switch (e) {
      SymAdd a => SymAdd([for (final t in a.terms) mapTree(t, change)]),
      SymMul m => SymMul([for (final t in m.factors) mapTree(t, change)]),
      SymPow p => SymPow(mapTree(p.base, change), mapTree(p.exponent, change)),
      SymCall c => SymCall(c.name, [for (final t in c.args) mapTree(t, change)]),
      _ => e,
    });

/// Every part of [e], the outermost first.
Iterable<SymExpr> partsOf(SymExpr e) sync* {
  yield e;
  for (final part in switch (e) {
    SymAdd a => a.terms,
    SymMul m => m.factors,
    SymPow p => [p.base, p.exponent],
    SymCall c => c.args,
    _ => const <SymExpr>[],
  }) {
    yield* partsOf(part);
  }
}

/// `v^(k/2)` with the squares taken out of the root: `12^(1/2)` is `2·3^(1/2)`.
SymExpr? _surd(Rational v, Rational exponent) {
  if (v.sign <= 0 || exponent.denominator != BigInt.two) return null;
  if (v.numerator.bitLength > 80 || v.denominator.bitLength > 80) return null;
  // v^(k/2) = v^((k-1)/2) · √v and √(n/d) = √(n·d)/d.
  final whole = (exponent.numerator - BigInt.one) ~/ BigInt.two;
  if (whole.abs() > BigInt.from(64)) return null;
  var rest = v.numerator * v.denominator;
  var outside = BigInt.one;
  for (var p = 2; p < 2000; p++) {
    final square = BigInt.from(p) * BigInt.from(p);
    if (square > rest) break;
    while (rest % square == BigInt.zero) {
      rest ~/= square;
      outside *= BigInt.from(p);
    }
  }
  final factor = SymMul([
    SymNum(Rational(outside, v.denominator)),
    SymPow(SymNum(v), SymNum(Rational(whole, BigInt.one))),
  ]).simplify();
  if (rest == BigInt.one) return factor;
  final root = SymPow(SymNum(Rational(rest, BigInt.one)), SymNum(_half));
  if (whole == BigInt.zero && outside == BigInt.one && v.isInteger) return null;
  return SymMul([factor, root]).simplify();
}

/// Whether [e] is above 0 for every real value of its letters.
bool _isPositive(SymExpr e) => switch (e) {
      SymNum(:final value) => value.sign > 0,
      SymSym(:final name) => name == 'e' || name == 'pi',
      SymPow(:final base, :final exponent) => _isPositive(base) ||
          // Only defined above 0.
          exponent is SymNum &&
              exponent.value.denominator.isEven &&
              exponent.value.sign < 0,
      SymMul(:final factors) => factors.every(_isPositive),
      SymAdd(:final terms) => terms.any(_isPositive) &&
              terms.every((t) => _isPositive(t) || _isNotNegative(t)) ||
          _isParabolaAbove(e),
      SymCall(name: 'ln', args: [SymNum(:final value)]) =>
        value.numerator > value.denominator,
      SymCall(:final name) => name == 'cosh',
      _ => false,
    };

/// `x^2 - x + 1` never reaches 0.
bool _isParabolaAbove(SymExpr e) {
  if (partsOf(e).any((p) => p is SymCall)) return false;
  final p = Polynomial.tryParse(renderSymExpr(e));
  return p != null &&
      p.degree == 2 &&
      p.leading.sign > 0 &&
      Polynomial.discriminant(p).sign < 0;
}

bool _isNotNegative(SymExpr e) => switch (e) {
      SymPow(exponent: SymNum(:final value)) =>
        value.numerator.isEven || value.denominator.isEven,
      SymMul(:final factors) =>
        factors.every((f) => _isPositive(f) || _isNotNegative(f)),
      SymCall(:final name) => name == 'abs',
      _ => false,
    };

/// [SymExpr.simplify] with surds in lowest form and `ln(e^u)`, `e^ln(u)` gone.
SymExpr tidyTree(SymExpr e) {
  for (var round = 0; round < 6; round++) {
    final before = e.key;
    e = mapTree(e.simplify(), (part) {
      if (part case SymPow(base: SymNum(:final value), exponent: SymNum p)) {
        return _surd(value, p.value) ?? part;
      }
      // √(4·ln(10)²) = 2·ln(10)
      if (part case SymPow(base: SymMul(:final factors), exponent: SymNum p)
          when !p.value.isInteger &&
              factors.every(_isPositive) &&
              factors.any((f) =>
                  f is SymPow &&
                  f.exponent is SymNum &&
                  ((f.exponent as SymNum).value * p.value).isInteger)) {
        return SymMul([
          for (final f in factors)
            if (f case SymPow(:final base, exponent: SymNum(:final value)))
              SymPow(base, SymNum(value * p.value))
            else
              SymPow(f, p)
        ]);
      }
      if (part case SymPow(base: SymSym(name: 'e'), :final exponent)) {
        if (exponent case SymCall(name: 'ln', :final args)) return args.single;
        // e^(n·ln u) = u^n
        if (exponent case SymMul(:final factors)) {
          final logs = factors.whereType<SymCall>().where((c) => c.name == 'ln');
          if (logs.length == 1) {
            return SymPow(logs.single.args.single,
                SymMul([...factors.where((f) => f != logs.single)]));
          }
        }
      }
      if (part case SymCall(name: 'abs', args: [final u]) when _isPositive(u)) {
        return u;
      }
      if (part case SymCall(name: 'ln', args: [final u])) {
        if (u is SymSym && u.name == 'e') return SymNum.one;
        // ln(1/2) = -ln(2)
        if (u is SymNum && u.value.sign > 0 &&
            u.value.numerator < u.value.denominator) {
          return SymMul([
            symInt(-1),
            SymCall('ln', [SymNum(Rational.one / u.value)])
          ]);
        }
        if (u case SymPow(base: SymSym(name: 'e'), :final exponent)) {
          return exponent;
        }
      }
      return part;
    }).simplify();
    if (e.key == before) break;
  }
  return e;
}

abstract final class SymbolicCalculus {
  /// The Taylor polynomial of [source] about [point] with [order] terms, or
  /// null if a derivative is unknown or has no value there.
  static String? taylor(
      String source, String variable, String point, int order) {
    final at = read(point);
    var f = read(source);
    if (at == null || f == null || containsSymbol(at, variable)) return null;
    try {
      final step = symAdd([SymSym(variable), symNeg(at)]);
      final terms = <SymExpr>[SymNum.zero];
      var factorial = BigInt.one;
      for (var k = 0; k < order; k++) {
        final c = tidyTree(mapTree(
            f!, (p) => p is SymSym && p.name == variable ? at : p));
        final size = value(c);
        final free = partsOf(c).any(
            (p) => p is SymSym && p.name != 'e' && p.name != 'pi');
        if (!free && (size == null || !size.isFinite)) return null;
        terms.add(symMul([
          c,
          SymNum(Rational(BigInt.one, factorial)),
          if (k > 0) symPow(step, symInt(k)),
        ]));
        f = derivative(f, variable);
        if (f == null) return null;
        factorial *= BigInt.from(k + 1);
      }
      return show(expand(symAdd(terms)));
    } on SymbolicException {
      return null;
    }
  }

  /// The tree of [source], or null if it has parts without a derivative rule
  /// or is no single expression. `log` is the natural logarithm here, as in
  /// the rest of the engine.
  static SymExpr? read(String source) {
    if (source.length > 600 || RegExp(r'[=<>{}\[\]]').hasMatch(source)) {
      return null;
    }
    final parsed = SymbolicExpressionEvaluator.tryParse(
        source.replaceAll('**', '^').replaceAll('·', '*'));
    if (parsed == null || partsOf(parsed).length > 400) return null;
    SymExpr ln(SymExpr e) => SymCall('ln', [e]);
    try {
      return tidyTree(mapTree(
          parsed,
          (part) => switch (part) {
                SymSym(name: 'E') => eulerE,
                SymCall(name: 'exp', args: [final u]) => SymPow(eulerE, u),
                SymCall(name: 'sqrt', args: [final u]) =>
                  SymPow(u, SymNum(_half)),
                SymCall(name: 'log', args: [final u]) => ln(u),
                SymCall(name: 'log', args: [final u, final base]) =>
                  SymMul([ln(u), SymPow(ln(base), symInt(-1))]),
                SymCall(name: 'log10', args: [final u]) =>
                  SymMul([ln(u), SymPow(ln(symInt(10)), symInt(-1))]),
                SymCall(name: 'log2', args: [final u]) =>
                  SymMul([ln(u), SymPow(ln(symInt(2)), symInt(-1))]),
                _ => part,
              }));
    } on SymbolicException {
      return null;
    }
  }

  static String show(SymExpr e) => renderSymExpr(mapTree(e, (part) {
        if (part is! SymPow) return part;
        final SymPow(:base, :exponent) = part;
        if (base is SymSym && base.name == 'e') {
          return SymCall('exp', [exponent]);
        }
        if (exponent is! SymNum || exponent.value.isInteger) return part;
        final below = exponent.value.sign < 0;
        final size = exponent.value.abs;
        final power = size == _half
            ? SymCall('sqrt', [base])
            : SymPow(base, SymNum(size));
        return below ? SymPow(power, symInt(-1)) : power;
      }));

  static double? value(SymExpr e, [Map<String, double> variables = const {}]) =>
      NumericFallbackEvaluator.evalNumeric(show(e), variables);

  /// d[source]/d[variable], or null where no rule fits.
  static String? differentiate(String source, String variable) {
    final tree = read(source);
    if (tree == null || !containsSymbol(tree, variable)) return null;
    try {
      final raw = derivative(tree, variable);
      if (raw == null) return null;
      final result = shortest([raw, together(raw)]);
      return _isDerivative(tree, result, variable) ? show(result) : null;
    } on SymbolicException {
      return null;
    }
  }

  /// [found], an antiderivative of [source], without needless factors.
  static String? tidyAntiderivative(
      String found, String source, String variable) {
    final plain = read(found), integrand = read(source);
    if (plain == null || integrand == null) return null;
    // ln|u| also holds where u is below 0.
    final tree = tidyTree(mapTree(
        plain,
        (p) => p is SymCall && p.name == 'ln' && containsSymbol(p, variable)
            ? SymCall('ln', [SymCall('abs', p.args)])
            : p));
    return _isDerivative(tree, integrand, variable) ? show(tree) : null;
  }

  static SymExpr shortest(List<SymExpr> forms) =>
      forms.reduce((a, b) => show(b).length <= show(a).length ? b : a);

  static SymExpr? derivative(SymExpr e, String x) {
    if (!containsSymbol(e, x)) return SymNum.zero;
    switch (e) {
      case SymSym():
        return SymNum.one;
      case SymAdd(:final terms):
        final parts = [for (final t in terms) derivative(t, x)];
        return parts.contains(null) ? null : symAdd(parts.cast());
      case SymMul(:final factors):
        final sum = <SymExpr>[];
        for (var i = 0; i < factors.length; i++) {
          final d = derivative(factors[i], x);
          if (d == null) return null;
          sum.add(SymMul([
            for (var j = 0; j < factors.length; j++) i == j ? d : factors[j]
          ]));
        }
        return symAdd(sum);
      case SymPow(:final base, :final exponent):
        final db = derivative(base, x), de = derivative(exponent, x);
        if (db == null || de == null) return null;
        return symAdd([
          if (containsSymbol(base, x))
            SymMul([
              exponent,
              SymPow(base, SymAdd([exponent, symInt(-1)])),
              db
            ]),
          if (containsSymbol(exponent, x))
            SymMul([
              e,
              SymCall('ln', [base]),
              de
            ]),
        ]);
      case SymCall(:final name, args: [final u]):
        final outer = _outer(name, u), inner = derivative(u, x);
        return outer == null || inner == null ? null : symMul([outer, inner]);
      default:
        return null;
    }
  }

  static SymExpr? _outer(String name, SymExpr u) {
    SymExpr f(String n) => SymCall(n, [u]);
    SymExpr square(SymExpr e) => SymPow(e, symInt(2));
    SymExpr over(SymExpr e) => SymPow(e, symInt(-1));
    SymExpr minus(SymExpr e) => SymMul([symInt(-1), e]);
    // 1/√(a + b·u²)
    SymExpr overRoot(int a, int b) => SymPow(
        SymAdd([
          symInt(a),
          SymMul([symInt(b), square(u)])
        ]),
        symRatio(-1, 2));
    return switch (name) {
      'sin' => f('cos'),
      'cos' => minus(f('sin')),
      'tan' => over(square(f('cos'))),
      'cot' => minus(over(square(f('sin')))),
      'sec' => SymMul([f('sec'), f('tan')]),
      'csc' => minus(SymMul([f('csc'), f('cot')])),
      'asin' => overRoot(1, -1),
      'acos' => minus(overRoot(1, -1)),
      'atan' => over(SymAdd([SymNum.one, square(u)])),
      'sinh' => f('cosh'),
      'cosh' => f('sinh'),
      'tanh' => over(square(f('cosh'))),
      'asinh' => overRoot(1, 1),
      'acosh' => overRoot(-1, 1),
      'atanh' => over(SymAdd([SymNum.one, minus(square(u))])),
      'ln' => over(u),
      'abs' => SymMul([u, over(f('abs'))]),
      'cbrt' => over(SymMul([symInt(3), square(f('cbrt'))])),
      'erf' || 'erfi' => SymMul([
          symInt(2),
          symPow(const SymSym('pi'), symRatio(-1, 2)),
          SymPow(eulerE, name == 'erf' ? minus(square(u)) : square(u))
        ]),
      'Si' => SymMul([f('sin'), over(u)]),
      'Ci' => SymMul([f('cos'), over(u)]),
      'Ei' => SymMul([SymPow(eulerE, u), over(u)]),
      'li' => over(f('ln')),
      'fresnels' || 'fresnelc' => SymCall(name == 'fresnels' ? 'sin' : 'cos', [
          SymMul([symRatio(1, 2), const SymSym('pi'), square(u)])
        ]),
      _ => null,
    };
  }

  /// Sum of products over one denominator, with what all terms share in front:
  /// `2x·e^x + x²·e^x` is `x·e^x·(x + 2)`.
  static SymExpr together(SymExpr e) {
    if (e is SymMul) {
      return symMul([for (final f in e.factors) f is SymAdd ? together(f) : f]);
    }
    if (e is! SymAdd) return e;
    final bases = <String, SymExpr>{};
    final powers = <Map<String, SymExpr>>[];
    for (final term in e.terms) {
      final of = <String, SymExpr>{};
      for (final f in term is SymMul ? term.factors : [term]) {
        if (f is SymNum) continue;
        final (base, power) =
            f is SymPow ? (f.base, f.exponent) : (f, SymNum.one as SymExpr);
        bases[base.key] = base;
        of[base.key] = power;
      }
      powers.add(of);
    }
    final shared = <SymExpr>[], taken = <SymExpr>[];
    var onlyPolynomial = true;
    for (final MapEntry(:key, value: base) in bases.entries) {
      final all = [for (final p in powers) p[key]];
      if (base is! SymSym || base.name == 'e') onlyPolynomial = false;
      SymExpr? common;
      if (all.every((p) => p == null || p is SymNum)) {
        final least = [
          for (final p in all) p == null ? Rational.zero : (p as SymNum).value
        ].reduce((a, b) => (a - b).sign < 0 ? a : b);
        if (!least.isInteger || least.sign < 0) onlyPolynomial = false;
        if (!least.isZero) common = SymNum(least);
      } else if (all.every((p) => p != null && p.key == all.first!.key)) {
        common = all.first;
      }
      if (common == null) continue;
      shared.add(SymPow(base, common));
      taken.add(SymPow(base, symMul([symInt(-1), common])));
    }
    if (shared.isEmpty || onlyPolynomial) return e;
    final inner =
        expand(symAdd([for (final t in e.terms) SymMul([t, ...taken])]));
    // `-(x + 1)·e^(-x)` rather than `(-x - 1)·e^(-x)`
    if (inner is SymAdd &&
        inner.terms.every((t) => switch (t) {
              SymNum(:final value) => value.sign < 0,
              SymMul(factors: [SymNum(:final value), ...]) => value.sign < 0,
              _ => false,
            })) {
      return symMul([symInt(-1), ...shared, symNeg(inner)]);
    }
    // `(ln(x) + 2)/(2·√x)` rather than `(ln(x)/2 + 1)/√x`
    if (inner is SymAdd &&
        shared.any((f) =>
            f is SymPow &&
            f.exponent is SymNum &&
            (f.exponent as SymNum).value.sign < 0)) {
      var common = BigInt.one;
      for (final t in inner.terms) {
        final d = switch (t) {
          SymNum(:final value) => value.denominator,
          SymMul(factors: [SymNum(:final value), ...]) => value.denominator,
          _ => BigInt.one,
        };
        common = common * d ~/ common.gcd(d);
      }
      if (common > BigInt.one) {
        return symMul([
          SymNum(Rational(BigInt.one, common)),
          ...shared,
          symAdd([
            for (final t in inner.terms)
              symMul([SymNum(Rational(common, BigInt.one)), t])
          ]),
        ]);
      }
    }
    return symMul([...shared, inner]);
  }

  /// Products of sums multiplied out, unless that gets too long.
  static SymExpr expand(SymExpr e, {int limit = 60}) {
    List<SymExpr> termsOf(SymExpr e) => e is SymAdd ? e.terms : [e];
    SymExpr? go(SymExpr e) {
      switch (e) {
        case SymAdd(:final terms):
          final parts = [for (final t in terms) go(t)];
          return parts.contains(null) ? null : symAdd(parts.cast());
        case SymMul(:final factors):
          var out = <SymExpr>[SymNum.one];
          for (final f in factors) {
            final g = go(f);
            if (g == null) return null;
            final next = termsOf(g);
            if (out.length * next.length > limit) return null;
            out = [
              for (final a in out)
                for (final b in next) SymMul([a, b])
            ];
          }
          return symAdd(out);
        case SymPow(base: final SymAdd base, exponent: SymNum(:final value))
            when value.isInteger &&
                value.sign > 0 &&
                value.numerator <= BigInt.from(8):
          return go(SymMul(
              [for (var i = 0; i < value.numerator.toInt(); i++) base]));
        default:
          return e;
      }
    }

    return go(e) ?? e;
  }

  static const _samples = [0.37, 0.73, 1.31, 2.17, 3.41, -0.58, -1.67, 11.3];

  static Map<String, double> _point(Iterable<SymExpr> trees, String x, double at) {
    var other = 0.83;
    return {
      for (final tree in trees)
        for (final part in partsOf(tree))
          if (part is SymSym && part.name != 'e' && part.name != 'pi')
            part.name: part.name == x ? at : other += 0.29
    };
  }

  /// Whether [d] is the slope of [f] wherever both can be computed. A rule
  /// that fails this is never shown.
  static bool _isDerivative(SymExpr f, SymExpr d, String x) {
    final of = NumericFallbackEvaluator.compile(show(f));
    final slope = NumericFallbackEvaluator.compile(show(d));
    if (of == null || slope == null) return false;
    var agreed = 0;
    for (final at in _samples) {
      final point = _point([f, d], x, at);
      final expected = slope.evaluate(point);
      double? difference(double h) {
        final up = of.evaluate({...point, x: at + h});
        final down = of.evaluate({...point, x: at - h});
        return up == null || down == null ? null : (up - down) / (2 * h);
      }

      final wide = difference(2e-4), narrow = difference(1e-4);
      if (expected == null || wide == null || narrow == null) continue;
      final measured = (4 * narrow - wide) / 3;
      if (!expected.isFinite || !measured.isFinite) continue;
      final size = math.max(1.0, math.max(expected.abs(), measured.abs()));
      if (size > 1e9 || (of.evaluate(point) ?? 0).abs() > 1e6 * size) continue;
      if ((expected - measured).abs() > 1e-5 * size) return false;
      agreed++;
    }
    return agreed > 0;
  }

  /// Whether [d] is the slope of [f]; for antiderivatives.
  static bool isDerivativeOf(SymExpr f, SymExpr d, String x) =>
      _isDerivative(f, d, x);
}
