// lib/engine/symbolic_integral.dart
//
// Antiderivatives by the rules of a textbook: table, substitution, parts,
// products of sines and cosines. Every answer is differentiated again and
// compared with the integrand before it is returned.

import 'polynomial.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';

/// One step of the way to an antiderivative.
typedef IntegralStep = ({
  String rule,
  String before,
  String after,
  String? note,
  Map<String, String> values
});

abstract final class SymbolicIntegral {
  /// An antiderivative of [source] without `+ C`, or null. [rational] answers
  /// for quotients of polynomials.
  static String? integrate(String source, String variable,
      {String? Function(String source, String variable)? rational,
      List<IntegralStep>? steps}) {
    final read = SymbolicCalculus.read(source);
    if (read == null || !containsSymbol(read, variable)) return null;
    try {
      final odd = partsOf(read).any((p) =>
          p is SymCall && (p.name == 'sec' || p.name == 'csc'));
      final tree = tidyTree(mapTree(
          read,
          (p) => switch (p) {
                SymCall(name: 'tan', :final args) when odd => SymMul(
                    [SymCall('sin', args), SymPow(SymCall('cos', args), symInt(-1))]),
                SymCall(name: 'cot', :final args) when odd => SymMul(
                    [SymCall('cos', args), SymPow(SymCall('sin', args), symInt(-1))]),
                SymCall(name: 'sec', :final args) =>
                  SymPow(SymCall('cos', args), symInt(-1)),
                SymCall(name: 'csc', :final args) =>
                  SymPow(SymCall('sin', args), symInt(-1)),
                _ => p,
              }));
      final raw = _Integrator(variable, rational, steps).of(tree, 0);
      if (raw == null) return null;
      final hasPower = partsOf(raw).any((p) =>
          p is SymPow && containsSymbol(p.exponent, variable));
      final result = SymbolicCalculus.shortest([
        raw,
        SymbolicCalculus.expand(raw),
        if (hasPower) SymbolicCalculus.together(raw)
      ]);
      return SymbolicCalculus.isDerivativeOf(result, tree, variable)
          ? SymbolicCalculus.show(result)
          : null;
    } on SymbolicException {
      return null;
    }
  }

  /// [source] as one polynomial over another without common factors, or null.
  static (Polynomial, Polynomial)? quotient(String source, String variable) {
    final tree = SymbolicCalculus.read(source);
    if (tree == null) return null;
    final whole = _Integrator(variable, null)._asQuotient(tree);
    return whole == null || whole.$2.isZero
        ? null
        : _Integrator._lowest(whole.$1, whole.$2);
  }
}

class _Integrator {
  _Integrator(this.x, this.rational, [this.steps]) : _x = SymSym(x);
  final List<IntegralStep>? steps;
  final String? Function(String, String)? rational;
  final String x;
  final SymSym _x;
  int _work = 0;

  bool _has(SymExpr e) => containsSymbol(e, x);

  String _integral(SymExpr e) => e is SymAdd
      ? '∫ (${SymbolicCalculus.show(e)}) d$x'
      : '∫ ${SymbolicCalculus.show(e)} d$x';

  void _tell(String rule, SymExpr e, String after,
          [String? note, Map<String, SymExpr> values = const {}]) =>
      steps?.add((
        rule: rule,
        before: _integral(e),
        after: after,
        note: note,
        values: {
          'var': x,
          for (final v in values.entries) v.key: SymbolicCalculus.show(v.value)
        }
      ));

  /// What [rule] finds; the steps of a rule that finds nothing are dropped.
  SymExpr? _try(SymExpr? Function() rule) {
    final mark = steps?.length ?? 0;
    final found = rule();
    if (found == null) steps?.length = mark;
    return found;
  }

  /// The same, for a rule of a single step.
  SymExpr? _one(String name, SymExpr e, SymExpr? Function() rule,
      [String? note]) {
    final found = rule();
    if (found != null) {
      _tell(name, e, SymbolicCalculus.show(found), note);
    }
    return found;
  }

  SymExpr? of(SymExpr e, int depth) => _try(() => _of(e, depth));

  SymExpr? _of(SymExpr e, int depth) {
    if (depth > 8 || ++_work > 400) return null;
    if (!_has(e)) return symMul([e, _x]);
    if (e is SymAdd) {
      _tell('Sum/difference rule', e, e.terms.map(_integral).join(' + '));
      final parts = [for (final t in e.terms) of(t, depth + 1)];
      return parts.contains(null) ? null : symAdd(parts.cast());
    }
    if (e is SymMul) {
      final constant = [for (final f in e.factors) if (!_has(f)) f];
      if (constant.isNotEmpty) {
        final rest = symMul([for (final f in e.factors) if (_has(f)) f]);
        _tell('Constant multiple', e,
            switch (SymbolicCalculus.show(symMul(constant))) {
              '-1' => '-${_integral(rest)}',
              final c => '$c · ${_integral(rest)}',
            });
        final inner = of(rest, depth + 1);
        return inner == null ? null : symMul([...constant, inner]);
      }
    }
    return _one('Table of integrals', e, () => _table(e)) ??
        _one('Integrate the fraction', e, () => _quotient(e)) ??
        _try(() => _waves(e, depth)) ??
        _one('Integration by parts', e, () => _expTimesWave(e), 'ibpTwice') ??
        _try(() => _parts(e, depth)) ??
        _try(() => _substitute(e, depth)) ??
        _try(() => _expanded(e, depth)) ??
        _try(() => _special(e, depth)) ??
        _try(() => _halfAngle(e));
  }

  /// A quotient of polynomials.
  SymExpr? _quotient(SymExpr e) {
    if (rational == null || !_isQuotient(e)) return null;
    final whole = _asQuotient(e);
    final found = whole == null
        ? rational!(SymbolicCalculus.show(e), x)
        : rational!('(${whole.$1})/(${whole.$2})', x);
    final tree = found == null ? null : SymbolicCalculus.read(found);
    return tree == null || !SymbolicCalculus.isDerivativeOf(tree, e, x)
        ? null
        : tree;
  }

  bool _isQuotient(SymExpr e) =>
      partsOf(e).any((p) =>
          p is SymPow && p.exponent is SymNum &&
          (p.exponent as SymNum).value.sign < 0) &&
      partsOf(e).every((p) => switch (p) {
            SymSym(:final name) => name == x,
            SymPow(exponent: SymNum(:final value)) => value.isInteger,
            SymPow() || SymCall() => false,
            _ => true,
          });

  /// [e] as one polynomial over another, both in x with numbers only.
  (Polynomial, Polynomial)? _asQuotient(SymExpr e) {
    final one = Polynomial.constant(Rational.one, x);
    switch (e) {
      case SymNum(:final value):
        return (Polynomial.constant(value, x), one);
      case SymSym(:final name):
        return name == x ? (Polynomial.variable(x), one) : null;
      case SymAdd(:final terms):
        var (top, bottom) = (Polynomial.zero(x), one);
        for (final t in terms) {
          final part = _asQuotient(t);
          if (part == null || bottom.degree + part.$2.degree > 24) return null;
          final (n, d) = part;
          if ('$d' == '$bottom') {
            top = top + n;
          } else {
            (top, bottom) = (top * d + n * bottom, bottom * d);
          }
        }
        return (top, bottom);
      case SymMul(:final factors):
        var (top, bottom) = (one, one);
        for (final f in factors) {
          final part = _asQuotient(f);
          if (part == null) return null;
          top = top * part.$1;
          bottom = bottom * part.$2;
          if (top.degree > 24 || bottom.degree > 24) return null;
        }
        return (top, bottom);
      case SymPow(:final base, exponent: SymNum(:final value))
          when value.isInteger && value.abs.numerator <= BigInt.from(12):
        final part = _asQuotient(base);
        final n = value.numerator.toInt();
        if (part == null || part.$1.isZero ||
            (part.$1.degree + part.$2.degree) * n.abs() > 24) {
          return null;
        }
        final top = part.$1.pow(n.abs()), bottom = part.$2.pow(n.abs());
        return n < 0 ? (bottom, top) : (top, bottom);
      default:
        return null;
    }
  }

  /// `1/(2 + cos(x))`: with t = tan(x/2) it is a quotient of polynomials.
  SymExpr? _halfAngle(SymExpr e) {
    if (rational == null) return null;
    SymExpr? angle;
    for (final p in partsOf(e)) {
      if (p is! SymCall || !_has(p)) continue;
      if (!const {'sin', 'cos', 'tan'}.contains(p.name)) return null;
      if (angle != null && angle.key != p.args.single.key) return null;
      angle = p.args.single;
    }
    final slope = angle == null ? null : _slope(angle);
    if (angle == null || slope is! SymNum) return null;
    final t = _x;
    final wide = SymAdd([SymNum.one, SymPow(t, symInt(2))]);
    final over = SymPow(wide, symInt(-1));
    // Every x stands inside the angle, so the letter is free for t.
    SymExpr swap(SymExpr n) => switch (n) {
          SymCall(name: 'sin') => SymMul([symInt(2), t, over]),
          SymCall(name: 'cos') => SymMul([
              SymAdd([SymNum.one, symNeg(SymPow(t, symInt(2)))]),
              over
            ]),
          SymCall(name: 'tan') => SymMul([
              symInt(2),
              t,
              SymPow(SymAdd([SymNum.one, symNeg(SymPow(t, symInt(2)))]),
                  symInt(-1))
            ]),
          SymAdd(:final terms) => SymAdd([for (final p in terms) swap(p)]),
          SymMul(:final factors) => SymMul([for (final p in factors) swap(p)]),
          SymPow(:final base, :final exponent) =>
            SymPow(swap(base), exponent),
          _ => n,
        };
    bool outside(SymExpr n) => switch (n) {
          SymCall() => false,
          SymSym(:final name) => name == x,
          SymAdd(:final terms) => terms.any(outside),
          SymMul(:final factors) => factors.any(outside),
          SymPow(:final base, :final exponent) =>
            outside(base) || _has(exponent),
          _ => false,
        };
    if (outside(e)) return null;
    final whole = _asQuotient(SymMul([swap(e), symInt(2), over]));
    if (whole == null) return null;
    final (top, bottom) = _lowest(whole.$1, whole.$2);
    final found = rational!('($top)/($bottom)', x);
    final tree = found == null ? null : SymbolicCalculus.read(found);
    if (tree == null) return null;
    final half = symCall('tan', symMul([symRatio(1, 2), angle]));
    SymExpr back(SymExpr f) =>
        tidyTree(mapTree(f, (p) => p is SymSym && p.name == x ? half : p));
    final result = symDiv(back(tree), slope);
    if (steps != null) {
      final letter = x == 't' ? 'u' : 't';
      String named(SymExpr f) => SymbolicCalculus.show(tidyTree(mapTree(
          f, (p) => p is SymSym && p.name == x ? SymSym(letter) : p)));
      final inner = SymbolicCalculus.read('($top)/($bottom)')!;
      final factor =
          slope == SymNum.one ? '' : '${SymbolicCalculus.show(symDiv(SymNum.one, slope))} · ';
      _tell('u-substitution ($letter = ${SymbolicCalculus.show(half)})', e,
          '$factor∫ ${named(inner)} d$letter', 'halfAngle');
      steps!.add((
        rule: 'Integrate the fraction',
        before: '∫ ${named(inner)} d$letter',
        after: named(tree),
        note: null,
        values: const {}
      ));
      steps!.add((
        rule: 'Substitute back',
        before: '$factor(${named(tree)})',
        after: SymbolicCalculus.show(result),
        note: null,
        values: const {}
      ));
    }
    return result;
  }

  /// A quotient without the factor that both sides share.
  static (Polynomial, Polynomial) _lowest(Polynomial top, Polynomial bottom) {
    var a = top, b = bottom;
    while (!b.isZero) {
      (a, b) = (b, a.divmod(b).remainder);
      if (!b.isZero) b = b.monic();
    }
    return a.degree < 1
        ? (top, bottom)
        : (top.divmod(a).quotient, bottom.divmod(a).quotient);
  }

  /// Integrals that need a function of their own: `e^(-x²)`, `sin(x)/x`,
  /// `1/ln(x)` and their like.
  SymExpr? _special(SymExpr e, int depth) {
    if (e case SymPow(base: final base, exponent: final power)
        when !_has(base)) {
      final terms = _quadratic(power);
      if (terms == null || base.key != eulerE.key) return null;
      final (a, b, c) = terms;
      // e^(-a·x² + b·x + c) = e^(c + b²/4a) · e^(-(√a·x - b/2√a)²)
      final size = SymNum(a.abs), root = symSqrt(size);
      final bell = a.sign < 0;
      final shift = symDiv(b, symMul([symInt(2), root]));
      final whole = symAdd([
        c,
        symMul([symInt(bell ? 1 : -1), symPow(shift, symInt(2))])
      ]);
      return _own(e, symMul([
        symRatio(1, 2),
        symSqrt(const SymSym('pi')),
        symPow(root, symInt(-1)),
        symExp(whole),
        symCall(bell ? 'erf' : 'erfi',
            symAdd([symMul([root, _x]), bell ? symNeg(shift) : shift]))
      ]));
    }
    if (e case SymPow(base: SymCall(name: 'ln', args: [final u]), exponent: SymNum(:final value))
        when value == -Rational.one) {
      final a = _slope(u);
      return a == null ? null : _own(e, symDiv(symCall('li', u), a));
    }
    if (e case SymCall(:final name, args: [final u])
        when name == 'sin' || name == 'cos') {
      final terms = _quadratic(u);
      if (terms == null || terms.$1.sign < 0) return null;
      if (terms.$2 case SymNum(isZero: true)) {
      } else {
        return null;
      }
      if (terms.$3 case SymNum(isZero: true)) {
      } else {
        return null;
      }
      const pi = SymSym('pi');
      final twice = symMul([symInt(2), SymNum(terms.$1)]);
      return _own(e, symMul([
        symSqrt(symDiv(pi, twice)),
        symCall(name == 'sin' ? 'fresnels' : 'fresnelc',
            symMul([symSqrt(symDiv(twice, pi)), _x]))
      ]));
    }
    if (e is! SymMul || e.factors.length != 2) return null;
    SymExpr? power;
    for (final f in e.factors) {
      if (f.key == _x.key || f is SymPow && f.base.key == _x.key) power = f;
    }
    if (power == null) return null;
    final other = e.factors.firstWhere((f) => !identical(f, power));
    final n = power is SymPow ? power.exponent : SymNum.one;
    if (n is! SymNum || !n.value.isInteger) return null;
    if (n.value == -Rational.one) {
      final (name, u) = switch (other) {
        SymCall(name: 'sin', args: [final u]) => ('Si', u),
        SymCall(name: 'cos', args: [final u]) => ('Ci', u),
        SymPow(:final base, :final exponent) when base.key == eulerE.key =>
          ('Ei', exponent),
        _ => ('', _x as SymExpr),
      };
      // Only sin(a·x)/x
      return name.isEmpty || _has(symDiv(u, _x))
          ? null
          : _own(e, symCall(name, u));
    }
    // ∫xⁿ·e^(a·x²) = xⁿ⁻¹·e^(a·x²)/2a - (n - 1)/2a · ∫xⁿ⁻²·e^(a·x²)
    if (other case SymPow(:final base, :final exponent)
        when base.key == eulerE.key && n.value.sign > 0) {
      final a = symDiv(exponent, symPow(_x, symInt(2)));
      if (_has(a) || n.value.numerator > BigInt.from(20)) return null;
      final less = n.value - Rational.one;
      final twice = symMul([symInt(2), a]);
      final left = symMul([symPow(_x, SymNum(less - Rational.one)), other]);
      final v = symDiv(other, twice), u = symPow(_x, SymNum(less));
      _tell(
          'Integration by parts',
          e,
          '${SymbolicCalculus.show(symMul([u, v]))} - '
              '${_integral(symDiv(symMul([SymNum(less), left]), twice))}',
          'ibpGeneral',
          {'u': u, 'dv': symMul([_x, other]), 'v': v});
      final rest = of(left, depth + 1);
      if (rest == null) return null;
      return symAdd([
        symDiv(symMul([symPow(_x, SymNum(less)), other]), twice),
        symNeg(symDiv(symMul([SymNum(less), rest]), twice))
      ]);
    }
    return null;
  }

  /// [found], with functions that stand for integrals like [e].
  SymExpr _own(SymExpr e, SymExpr found) {
    _tell('Special function', e, SymbolicCalculus.show(found), 'ownFunction');
    return found;
  }

  /// a, b and c of `a·x² + b·x + c` with a number a.
  (Rational, SymExpr, SymExpr)? _quadratic(SymExpr e) {
    final slope = SymbolicCalculus.derivative(e, x);
    if (slope == null) return null;
    final twice = SymbolicCalculus.derivative(slope, x);
    if (twice == null) return null;
    final a = SymbolicCalculus.expand(twice);
    if (a is! SymNum || a.isZero) return null;
    final half = a.value / Rational.fromInt(2);
    final b = SymbolicCalculus.expand(
        symAdd([slope, symNeg(symMul([a, _x]))]));
    final c = SymbolicCalculus.expand(symAdd([
      e,
      symNeg(symMul([SymNum(half), symPow(_x, symInt(2))])),
      symNeg(symMul([b, _x]))
    ]));
    return _has(b) || _has(c) ? null : (half, b, c);
  }

  /// `a` of `a·x + b`, or null.
  SymExpr? _slope(SymExpr e) {
    if (!_has(e)) return null;
    final a = SymbolicCalculus.derivative(e, x);
    return a == null || _has(a) ? null : a;
  }

  SymExpr? _table(SymExpr e) {
    if (e is SymSym) return symMul([symRatio(1, 2), SymPow(e, symInt(2))]);
    if (e case SymPow(:final base, :final exponent)) {
      if (!_has(exponent)) {
        final a = _slope(base);
        if (a != null) {
          if (exponent is SymNum && exponent.value == -Rational.one) {
            return symDiv(symCall('ln', symCall('abs', base)), a);
          }
          final next = symAdd([exponent, SymNum.one]);
          return symDiv(symPow(base, next), symMul([a, next]));
        }
        final inner = base is SymCall ? _slope(base.args.single) : null;
        if (inner != null && exponent is SymNum) {
          final SymCall(:name, args: [u]) = base as SymCall;
          SymExpr f(String n) => symCall(n, u);
          if (exponent.value == Rational.fromInt(-2)) {
            if (name == 'cos') return symDiv(f('tan'), inner);
            if (name == 'cosh') return symDiv(f('tanh'), inner);
            if (name == 'sin') {
              return symNeg(symDiv(symDiv(f('cos'), f('sin')), inner));
            }
          }
          if (exponent.value == Rational.fromInt(2) && name == 'tan') {
            return symAdd([symDiv(f('tan'), inner), symNeg(_x)]);
          }
          // ∫1/cosⁿ = sin/((n-1)·cosⁿ⁻¹) + (n-2)/(n-1)·∫1/cosⁿ⁻²
          final n = -exponent.value;
          if (n.isInteger && n.numerator > BigInt.two &&
              n.numerator < BigInt.from(12) &&
              (name == 'cos' || name == 'sin')) {
            final less = n - Rational.one;
            final rest = _table(SymPow(base, SymNum(Rational.fromInt(2) - n)));
            if (rest == null) return null;
            final edge = symDiv(
                symMul([f(name == 'cos' ? 'sin' : 'cos'), symPow(base, SymNum(-less))]),
                symMul([SymNum(less), inner]));
            return symAdd([
              name == 'cos' ? edge : symNeg(edge),
              symMul([SymNum((less - Rational.one) / less), rest])
            ]);
          }
          if (exponent.value == -Rational.one &&
              (name == 'cos' || name == 'sin')) {
            // ∫1/cos = ln|1/cos + tan|, ∫1/sin = ln|1/sin - cot|
            final turn = name == 'cos'
                ? SymAdd([SymNum.one, f('sin')])
                : SymAdd([SymNum.one, symNeg(f('cos'))]);
            return symDiv(
                symCall('ln', symCall('abs', symDiv(turn, base))), inner);
          }
        }
        return _root(base, exponent);
      }
      final a = _slope(exponent);
      if (a != null && !_has(base)) {
        return symDiv(e, symMul([a, SymCall('ln', [base])]));
      }
    }
    if (e case SymCall(:final name, args: [final u])) {
      final a = _slope(u);
      if (a == null) return null;
      SymExpr f(String n) => symCall(n, u);
      final outer = switch (name) {
        'sin' => symNeg(f('cos')),
        'cos' => f('sin'),
        'tan' => symNeg(symCall('ln', symCall('abs', f('cos')))),
        'cot' => symCall('ln', symCall('abs', f('sin'))),
        'sinh' => f('cosh'),
        'cosh' => f('sinh'),
        'tanh' => symCall('ln', f('cosh')),
        'ln' => symAdd([symMul([u, e]), symNeg(u)]),
        'abs' => symMul([symRatio(1, 2), u, e]),
        _ => null,
      };
      return outer == null ? null : symDiv(outer, a);
    }
    return null;
  }

  /// `√(a - b·x²)`, `1/√(b·x² ± a)` and their like, for numbers a and b.
  SymExpr? _root(SymExpr base, SymExpr exponent) {
    if (base is! SymAdd || base.terms.length != 2 || exponent is! SymNum) {
      return null;
    }
    Rational? constant, square;
    for (final t in base.terms) {
      if (t is SymNum) constant = t.value;
      final (number, rest) = switch (t) {
        SymMul(factors: [SymNum(:final value), final r]) => (value, r),
        _ => (Rational.one, t),
      };
      if (rest case SymPow(base: SymSym(:final name), exponent: SymNum(:final value))
          when name == x && value == Rational.fromInt(2)) {
        square = number;
      }
    }
    if (constant == null || square == null) return null;
    final inverse = exponent.value == Rational.one / Rational.fromInt(-2);
    if (!inverse && exponent.value != Rational.one / Rational.fromInt(2)) {
      return null;
    }
    final root = symSqrt(base);
    SymExpr one;
    if (square.sign < 0) {
      if (constant.sign < 0) return null;
      final c = symSqrt(SymNum(-square));
      one = symDiv(
          symCall('asin', symMul([symSqrt(SymNum(-square / constant)), _x])), c);
    } else {
      final c = symSqrt(SymNum(square));
      one = symDiv(
          symCall('ln', symCall('abs', symAdd([symMul([c, _x]), root]))), c);
    }
    if (inverse) return one;
    // ∫√q = x·√q/2 + a/2·∫1/√q
    return symAdd([
      symMul([symRatio(1, 2), _x, root]),
      symMul([symRatio(1, 2), SymNum(constant), one])
    ]);
  }

  /// Powers and products of sines and cosines as a sum of single ones.
  SymExpr? _waves(SymExpr e, int depth) {
    final factors = e is SymMul ? e.factors : [e];
    final waves = <(String, SymExpr)>[];
    for (final f in factors) {
      final (base, power) = switch (f) {
        SymPow(:final base, exponent: SymNum(:final value))
            when value.isInteger && value.sign > 0 &&
                value.numerator <= BigInt.from(8) =>
          (base, value.numerator.toInt()),
        _ => (f, 1),
      };
      if (base is! SymCall || base.name != 'sin' && base.name != 'cos') {
        return null;
      }
      if (_slope(base.args.single) == null) return null;
      for (var i = 0; i < power; i++) {
        waves.add((base.name, base.args.single));
      }
    }
    if (waves.length < 2 || waves.length > 8) return null;
    // `sin(u)^n·cos(u)` is shorter by substitution.
    if (factors.length == 2) {
      final short = _try(() => _substitute(e, depth));
      if (short != null) return short;
    }
    var sum = <(SymExpr, String, SymExpr)>[
      (SymNum.one, waves.first.$1, waves.first.$2)
    ];
    for (final (name, u) in waves.skip(1)) {
      sum = [
        for (final (c, other, v) in sum) ...() {
          final half = symMul([c, symRatio(1, 2)]);
          final up = symAdd([v, u]), down = symAdd([v, symNeg(u)]);
          return switch ((other, name)) {
            ('cos', 'cos') => [(half, 'cos', down), (half, 'cos', up)],
            ('sin', 'sin') => [(half, 'cos', down), (symNeg(half), 'cos', up)],
            ('sin', _) => [(half, 'sin', up), (half, 'sin', down)],
            _ => [(half, 'sin', up), (symNeg(half), 'sin', down)],
          };
        }()
      ];
    }
    final plain = symAdd([
      for (final (c, name, u) in sum) symMul([c, symCall(name, _positive(u))])
          .multiplied(name == 'sin' && _isNegative(u) ? -1 : 1)
    ]);
    _tell('Products of sines and cosines as a sum', e, _integral(plain),
        'waveProducts');
    if (!_has(plain)) return symMul([plain, _x]);
    final terms = plain is SymAdd ? plain.terms : [plain];
    final parts = <SymExpr>[];
    for (final t in terms) {
      final (numbers, wave) = t is SymMul
          ? (
              [for (final f in t.factors) if (!_has(f)) f],
              t.factors.where(_has).toList()
            )
          : (<SymExpr>[], _has(t) ? [t] : <SymExpr>[]);
      if (wave.isEmpty) {
        parts.add(symMul([t, _x]));
      } else if (wave.length == 1) {
        final one = _table(wave.single);
        if (one == null) return null;
        parts.add(symMul([...numbers, one]));
      } else {
        return null;
      }
    }
    return symAdd(parts);
  }

  bool _isNegative(SymExpr u) {
    final a = _slope(u);
    return a is SymNum && a.value.sign < 0;
  }

  SymExpr _positive(SymExpr u) => _isNegative(u) ? symNeg(u) : u;

  /// `e^(a·x)·sin(b·x)`
  SymExpr? _expTimesWave(SymExpr e) {
    if (e is! SymMul || e.factors.length != 2) return null;
    final power = e.factors.whereType<SymPow>().firstOrNull;
    final wave = e.factors.whereType<SymCall>().firstOrNull;
    if (power == null || wave == null || _has(power.base)) return null;
    final a0 = _slope(power.exponent), b = _slope(wave.args.first);
    if (a0 == null || b == null) return null;
    final a = symMul([a0, SymCall('ln', [power.base])]);
    final u = wave.args.first;
    final inner = switch (wave.name) {
      'sin' => symAdd([
          symMul([a, symCall('sin', u)]),
          symNeg(symMul([b, symCall('cos', u)]))
        ]),
      'cos' => symAdd([
          symMul([a, symCall('cos', u)]),
          symMul([b, symCall('sin', u)])
        ]),
      _ => null,
    };
    if (inner == null) return null;
    return symMul([
      power,
      inner,
      SymPow(symAdd([symPow(a, symInt(2)), symPow(b, symInt(2))]), symInt(-1))
    ]);
  }

  bool _isPowerSum(SymExpr e) => switch (e) {
        SymAdd(:final terms) => terms.every(_isPowerSum),
        SymMul(:final factors) => factors.every(_isPowerSum),
        SymPow(base: SymSym(), exponent: SymNum()) => true,
        SymPow(:final base, exponent: SymNum(:final value)) =>
          value.isInteger && value.sign > 0 && _isPowerSum(base),
        SymSym() || SymNum() => true,
        _ => false,
      };

  /// ∫u·v' = u·v - ∫u'·v, for a polynomial beside `exp`, `sin` or `cos`, and
  /// for logarithms and inverse functions beside powers of x.
  SymExpr? _parts(SymExpr e, int depth) {
    final factors = e is SymMul ? e.factors : [e];
    final powers = [for (final f in factors) if (_isPowerSum(f)) f];
    final others = [for (final f in factors) if (!_isPowerSum(f)) f];
    if (others.length != 1) return null;
    final other = others.single;
    final p = symMul(powers.isEmpty ? [SymNum.one] : powers);

    final inverse = switch (other) {
      SymCall(:final name) =>
        const {'ln', 'asin', 'acos', 'atan', 'asinh', 'acosh', 'atanh'}
            .contains(name),
      SymPow(base: SymCall(name: 'ln'), exponent: SymNum(:final value)) =>
        value.isInteger && value.sign > 0,
      _ => false,
    };
    if (inverse) {
      final mark = steps?.length ?? 0;
      final outside = of(SymbolicCalculus.expand(p), depth + 1);
      steps?.length = mark;
      final slope = SymbolicCalculus.derivative(other, x);
      if (outside == null || slope == null || partsOf(outside).any((q) => q is SymCall)) {
        return null;
      }
      final left = symMul([outside, slope]);
      _tell(
          'Integration by parts',
          e,
          '${SymbolicCalculus.show(symMul([outside, other]))} - ${_integral(left)}',
          'ibpGeneral',
          {'u': other, 'dv': p, 'v': outside});
      final rest = of(left, depth + 1);
      return rest == null
          ? null
          : symAdd([symMul([outside, other]), symNeg(rest)]);
    }

    if (powers.isEmpty) return null;
    final sum = SymbolicCalculus.expand(p);
    if (partsOf(sum).any((q) =>
        q is SymPow &&
        !(q.exponent is SymNum &&
            (q.exponent as SymNum).value.isInteger &&
            (q.exponent as SymNum).value.sign > 0))) {
      return null;
    }
    final table = other is SymPow && !_has(other.base) ||
        other is SymCall &&
            const {'sin', 'cos', 'sinh', 'cosh'}.contains(other.name);
    if (!table) return null;
    // Down one column, up the other.
    final out = <SymExpr>[];
    SymExpr u = sum;
    SymExpr? v = _table(other);
    for (var i = 0; i < 20 && v != null; i++) {
      final du = SymbolicCalculus.derivative(u, x);
      final dv = SymbolicCalculus.derivative(v, x);
      if (du != null && dv != null) {
        final before = i == 0 ? e : symMul([u, tidyTree(dv)]);
        final done = SymbolicCalculus.show(symMul([u, v]));
        if (_has(u)) {
          _tell(
              'Integration by parts',
              before,
              '$done - ${_integral(symMul([du, v]))}',
              'ibpGeneral',
              {'u': u, 'dv': i == 0 ? other : tidyTree(dv), 'v': v});
        } else {
          _tell('Table of integrals', before, done);
        }
      }
      out.add(i.isEven ? symMul([u, v]) : symNeg(symMul([u, v])));
      final next = SymbolicCalculus.derivative(u, x);
      if (next == null) return null;
      if (next is SymNum && next.isZero) {
        return other is SymPow ? SymbolicCalculus.together(symAdd(out)) : symAdd(out);
      }
      u = next;
      final constant = [for (final f in v is SymMul ? v.factors : [v]) if (!_has(f)) f];
      final wave = symMul([for (final f in v is SymMul ? v.factors : [v]) if (_has(f)) f]);
      final up = _table(wave);
      v = up == null ? null : symMul([...constant, up]);
    }
    return null;
  }

  /// `f(u)·u'`
  SymExpr? _substitute(SymExpr e, int depth) {
    final letter = ['u', 'v', 'w', 'z']
        .firstWhere((l) => l != x && !containsSymbol(e, l), orElse: () => '');
    if (letter.isEmpty) return null;
    final tried = <String>{};
    for (final part in partsOf(e).toList()) {
      final candidates = switch (part) {
        SymCall(:final args) => [part, args.first],
        SymPow(:final base, :final exponent) => [
            if (!_has(base) || _isRootOfLine(part)) part,
            exponent,
            base,
          ],
        _ => const <SymExpr>[],
      };
      for (final u in candidates) {
        if (u is SymSym || !_has(u) || !tried.add(u.key)) continue;
        final slope = SymbolicCalculus.derivative(u, x);
        if (slope == null || slope is SymNum && slope.isZero) continue;
        if (!_has(slope) && u is! SymAdd) continue;
        SymExpr swap(SymExpr node) {
          if (node.key == u.key) return SymSym(letter);
          return switch (node) {
            SymAdd(:final terms) => SymAdd([for (final t in terms) swap(t)]),
            SymMul(:final factors) =>
              SymMul([for (final t in factors) swap(t)]),
            // `x²` beside `u = x²`, `e^(2x)` beside `u = e^x`
            SymPow(:final base, :final exponent)
                when u is SymPow &&
                    base.key == u.base.key &&
                    symDiv(exponent, u.exponent) is SymNum =>
              SymPow(SymSym(letter), symDiv(exponent, u.exponent)),
            SymPow(:final base, :final exponent) =>
              SymPow(swap(base), swap(exponent)),
            SymCall(:final name, :final args) =>
              SymCall(name, [for (final t in args) swap(t)]),
            _ => node,
          };
        }

        var quotient = tidyTree(swap(symDiv(e, slope)));
        if (_has(quotient) && !_has(slope)) {
          // u = a·x + b, so x = (u - b)/a.
          final b = symAdd([u, symNeg(symMul([slope, _x]))]);
          final back = symDiv(symAdd([SymSym(letter), symNeg(b)]), slope);
          quotient = tidyTree(mapTree(quotient,
              (p) => p is SymSym && p.name == x ? back : p));
        }
        if (_has(quotient) && u is SymPow && _isRootOfLine(u)) {
          // u = (a·x + b)^(1/n), so x = (uⁿ - b)/a.
          final a = _slope(u.base)!;
          final b = symAdd([u.base, symNeg(symMul([a, _x]))]);
          final back = symDiv(
              symAdd([
                symPow(SymSym(letter), symDiv(SymNum.one, u.exponent)),
                symNeg(b)
              ]),
              a);
          quotient = tidyTree(mapTree(
              quotient, (p) => p is SymSym && p.name == x ? back : p));
        }
        if (_has(quotient)) continue;
        final mark = steps?.length ?? 0;
        final inner = _Integrator(letter, rational, steps).._work = _work;
        _tell('u-substitution ($letter = ${SymbolicCalculus.show(u)})', e,
            inner._integral(quotient), 'uSubGeneral', {
          'u': SymSym(letter),
          'is': u,
          'du': slope,
        });
        final found = inner.of(quotient, depth + 2);
        _work = inner._work;
        if (found == null) {
          steps?.length = mark;
          continue;
        }
        final back = tidyTree(mapTree(
            found, (p) => p is SymSym && p.name == letter ? u : p));
        steps?.add((
          rule: 'Substitute back',
          before: SymbolicCalculus.show(found),
          after: SymbolicCalculus.show(back),
          note: null,
          values: const {}
        ));
        return back;
      }
    }
    return null;
  }

  /// `√(a·x + b)`, `x^(1/3)`
  bool _isRootOfLine(SymPow e) =>
      e.exponent is SymNum &&
      (e.exponent as SymNum).value.numerator == BigInt.one &&
      !(e.exponent as SymNum).value.isInteger &&
      _slope(e.base) != null;

  SymExpr? _expanded(SymExpr e, int depth) {
    final wide = SymbolicCalculus.expand(e);
    if (wide.key == e.key) return null;
    _tell('Expand', e, _integral(wide));
    return of(wide, depth + 1);
  }
}

extension on SymExpr {
  SymExpr multiplied(int by) => by == 1 ? this : symMul([symInt(by), this]);
}
