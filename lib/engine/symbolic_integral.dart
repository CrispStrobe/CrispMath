// lib/engine/symbolic_integral.dart
//
// Antiderivatives by the rules of a textbook: table, substitution, parts,
// products of sines and cosines. Every answer is differentiated again and
// compared with the integrand before it is returned.

import 'polynomial.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';

abstract final class SymbolicIntegral {
  /// An antiderivative of [source] without `+ C`, or null. [rational] answers
  /// for quotients of polynomials.
  static String? integrate(String source, String variable,
      {String? Function(String source, String variable)? rational}) {
    final tree = SymbolicCalculus.read(source);
    if (tree == null || !containsSymbol(tree, variable)) return null;
    try {
      final raw = _Integrator(variable, rational).of(tree, 0);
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
}

class _Integrator {
  _Integrator(this.x, this.rational) : _x = SymSym(x);
  final String? Function(String, String)? rational;
  final String x;
  final SymSym _x;
  int _work = 0;

  bool _has(SymExpr e) => containsSymbol(e, x);

  SymExpr? of(SymExpr e, int depth) {
    if (depth > 8 || ++_work > 400) return null;
    if (!_has(e)) return symMul([e, _x]);
    if (e is SymAdd) {
      final parts = [for (final t in e.terms) of(t, depth + 1)];
      return parts.contains(null) ? null : symAdd(parts.cast());
    }
    if (e is SymMul) {
      final constant = [for (final f in e.factors) if (!_has(f)) f];
      if (constant.isNotEmpty) {
        final rest = symMul([for (final f in e.factors) if (_has(f)) f]);
        final inner = of(rest, depth + 1);
        return inner == null ? null : symMul([...constant, inner]);
      }
    }
    return _table(e) ??
        _quotient(e) ??
        _waves(e, depth) ??
        _expTimesWave(e) ??
        _parts(e, depth) ??
        _substitute(e, depth) ??
        _expanded(e, depth);
  }

  /// A quotient of polynomials.
  SymExpr? _quotient(SymExpr e) {
    if (rational == null || !_isQuotient(e)) return null;
    final found = rational!(SymbolicCalculus.show(e), x);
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
      final short = _substitute(e, depth);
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
      final outside = of(SymbolicCalculus.expand(p), depth + 1);
      final slope = SymbolicCalculus.derivative(other, x);
      if (outside == null || slope == null || partsOf(outside).any((q) => q is SymCall)) {
        return null;
      }
      final rest = of(symMul([outside, slope]), depth + 1);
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
            if (!_has(base)) part,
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
        if (_has(quotient)) continue;
        final inner = _Integrator(letter, rational).._work = _work;
        final found = inner.of(quotient, depth + 2);
        _work = inner._work;
        if (found == null) continue;
        return tidyTree(mapTree(
            found, (p) => p is SymSym && p.name == letter ? u : p));
      }
    }
    return null;
  }

  SymExpr? _expanded(SymExpr e, int depth) {
    final wide = SymbolicCalculus.expand(e);
    return wide.key == e.key ? null : of(wide, depth + 1);
  }
}

extension on SymExpr {
  SymExpr multiplied(int by) => by == 1 ? this : symMul([symInt(by), this]);
}
