// lib/engine/equation_isolation.dart
//
// Real solutions of equations that are no polynomials: `exp(x) = 3`,
// `sin(x) = 1/2`, `exp(2x) - 3exp(x) + 2 = 0`. The unknown is isolated step by
// step, a repeated part is replaced by one letter, and what stays unsolved is
// searched for numerically, which the result says with `≈`.

import 'dart:math' as math;

import 'exact_constant.dart';
import 'numeric_fallback.dart';
import 'polynomial.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';
import 'symbolic_web.dart';

abstract final class EquationIsolation {
  /// The integer in the solutions of a periodic equation.
  static const _integers = ['n', 'k', 'm'];

  /// All real solutions of `source = 0`, or null if no exact way was found.
  /// Polynomials are left to the solvers made for them.
  static List<String>? solve(String source, String variable) {
    final tree = _zeroForm(source);
    if (tree == null || !containsSymbol(tree, variable)) return null;
    if (_isPolynomial(tree, variable)) return null;
    final n = _integers.firstWhere(
        (name) => name != variable && !containsSymbol(tree, name),
        orElse: () => '');
    if (n.isEmpty) return null;
    try {
      final found = _Solver(variable, n).roots(tree, 0);
      if (found == null) return null;
      final compiled = NumericFallbackEvaluator.compile(
          SymbolicCalculus.show(tree));
      final kept = <String, SymExpr>{};
      for (final root in found) {
        // A rule that led to a wrong value must not be shown; one outside the
        // domain of the equation is no solution.
        var holds = 0, turns = 1;
        final others = {
          for (final part in [...partsOf(tree), ...partsOf(root)])
            if (part is SymSym && part.name != variable) part.name
        }.difference({'e', 'pi', n});
        if (others.isEmpty) {
          final all = containsSymbol(root, n) ? [0, 1, -2] : [0];
          turns = all.length;
          for (final turn in all) {
            final x = SymbolicCalculus.value(root, {n: turn.toDouble()});
            if (x == null) return null;
            final value = compiled?.evaluate({variable: x});
            final near = compiled?.evaluate({variable: x + 1e-6 * (1 + x.abs())});
            if (value == null || !value.isFinite) continue;
            if (value.abs() > 1e-7 * math.max(1, (near ?? 0).abs() * 1e3)) {
              return null;
            }
            holds++;
          }
        } else {
          holds = 1;
        }
        // `n*pi` without n = 0 cannot be written here.
        if (holds > 0 && holds < turns) return null;
        if (holds > 0) kept[root.key] = root;
      }
      final roots = kept.values.toList();
      double place(SymExpr e) =>
          SymbolicCalculus.value(e, {n: 0}) ?? double.infinity;
      roots.sort((a, b) => place(a).compareTo(place(b)));
      return [for (final root in roots) _written(root, n)];
    } on SymbolicException {
      return null;
    }
  }

  /// The solution of a sine written in degrees as a number, null for others.
  static String? inDegrees(String root) {
    final m = RegExp(r'^(.*180\*a(?:sin|cos|tan)\(.*?)( \+ \d+\*n)?$').firstMatch(root);
    if (m == null) return null;
    final tree = SymbolicCalculus.read(m[1]!);
    final value = tree == null ? null : SymbolicCalculus.value(tree, const {});
    return value == null || !value.isFinite
        ? null
        : '${double.parse(value.toStringAsPrecision(10))}${m[2] ?? ''}';
  }

  /// `pi/6 + 2*pi*n`: where it starts, then the turns.
  static String _written(SymExpr root, String n) {
    if (!containsSymbol(root, n)) return SymbolicCalculus.show(root);
    final turn = SymbolicCalculus.derivative(root, n)!;
    final start = symAdd([
      root,
      SymMul([symInt(-1), turn, SymSym(n)])
    ]);
    final turns = turn == SymNum.one ? n : '${SymbolicCalculus.show(turn)}*$n';
    return start is SymNum && start.isZero
        ? turns
        : '${SymbolicCalculus.show(start)} + $turns';
  }

  static SymExpr? _zeroForm(String source) {
    final sides = source.split('=');
    if (sides.length > 2) return null;
    final trees = [for (final side in sides) SymbolicCalculus.read(side)];
    if (trees.contains(null)) return null;
    return trees.length == 1
        ? trees.single
        : symAdd([trees[0]!, symNeg(trees[1]!)]);
  }

  static bool _isPolynomial(SymExpr e, String x) => !partsOf(e).any((p) =>
        p is SymCall ||
        p is SymSym && p.name != x ||
        p is SymPow &&
            !(p.exponent is SymNum &&
                (p.exponent as SymNum).value.isInteger &&
                (p.exponent as SymNum).value.sign > 0));

  /// Zeros of `source` between -1000 and 1000 by looking for changes of sign,
  /// nearest to 0 first, and whether there are more than are listed. Null if
  /// it cannot be computed as a function of [variable] alone.
  static ({List<String> roots, bool exact, bool more})? search(
      String source, String variable) {
    final tree = _zeroForm(source);
    if (tree == null || !containsSymbol(tree, variable)) return null;
    final compiled =
        NumericFallbackEvaluator.compile(SymbolicCalculus.show(tree));
    if (compiled == null) return null;
    double f(double x) => compiled.evaluate({variable: x}) ?? double.nan;

    // Fine around 0, coarser further out. The offset keeps zeros at round
    // numbers off the grid, where they would not change the sign.
    final grid = <double>[];
    for (var x = 0.00137; x < 1000; x += x < 20 ? 0.02 : (x < 100 ? 0.05 : 1)) {
      grid.add(x);
    }
    final points = [for (final x in grid.reversed) -x, ...grid];
    final values = [for (final x in points) f(x)];
    if (!values.any((v) => v.isFinite)) return null;

    final roots = <double>[];
    void add(double x) {
      x = _snap(f, x);
      if (!roots.any((r) => (r - x).abs() <= 1e-7 * (1 + x.abs()))) roots.add(x);
    }

    for (var i = 1; i < points.length; i++) {
      final a = values[i - 1], b = values[i];
      if (a.isFinite && b.isFinite && a.sign != b.sign) {
        final x = _between(f, points[i - 1], points[i]);
        if (x != null) add(x);
      } else if (a.isFinite != b.isFinite) {
        // The domain ends in between, perhaps in a zero as in √x·(x - 2).
        final x = _edge(f, points[i - 1], points[i]);
        if (f(x).abs() < 1e-7 && f(_snap(f, x)).abs() < 1e-14) add(x);
      }
      // It touches the axis without crossing it.
      if (i > 1 && values[i - 2].isFinite && a.isFinite && b.isFinite) {
        final before = values[i - 2].abs();
        if (a.abs() <= before && a.abs() <= b.abs() && a.sign == b.sign &&
            values[i - 2].sign == a.sign) {
          final x = _lowest((x) => f(x).abs(), points[i - 2], points[i]);
          if (f(x).abs() < 1e-13 * math.max(1, before)) add(x);
        }
      }
    }
    roots.sort((a, b) => a.abs().compareTo(b.abs()));
    final more = roots.length > 8;
    final listed = roots.take(more ? 6 : 8).toList()..sort();
    final shown = [for (final x in listed) _digits(x)];
    return (
      roots: shown,
      exact: !more && listed.isNotEmpty && listed.every((x) => _proven(tree, variable, x)),
      more: more
    );
  }

  static double? _between(double Function(double) f, double a, double b) {
    final fa = f(a), size = math.max(fa.abs(), f(b).abs());
    var low = a, high = b;
    for (var i = 0; i < 200 && low < high; i++) {
      final mid = (low + high) / 2;
      if (mid == low || mid == high) break;
      final value = f(mid);
      if (value == 0) return mid;
      if (!value.isFinite) return null;
      value.sign == fa.sign ? low = mid : high = mid;
    }
    // At a pole the sign changes too, but the values grow.
    final least = f(low).abs() < f(high).abs() ? low : high;
    return f(least).abs() <= 1e-6 * math.max(size, 1e-300) ? least : null;
  }

  static double _edge(double Function(double) f, double a, double b) {
    final inside = f(a).isFinite;
    for (var i = 0; i < 100; i++) {
      final mid = (a + b) / 2;
      f(mid).isFinite == inside ? a = mid : b = mid;
    }
    return inside ? a : b;
  }

  static double _lowest(double Function(double) f, double a, double b) {
    for (var i = 0; i < 120; i++) {
      final p = a + (b - a) / 3, q = b - (b - a) / 3;
      f(p) < f(q) ? b = q : a = p;
    }
    return (a + b) / 2;
  }

  /// A round number next to [x] if the function is as small there.
  static double _snap(double Function(double) f, double x) {
    for (final d in [1, 2, 3, 4, 5, 6, 8, 10, 12, 100, 12 / math.pi]) {
      final round = (x * d).roundToDouble() / d;
      if ((round - x).abs() < 1e-7 * (1 + x.abs())) {
        final value = f(round);
        if (value.isFinite && value.abs() <= f(x).abs() + 1e-14) {
          return round == 0 ? 0 : round;
        }
      }
    }
    return x;
  }

  static String _digits(double x) {
    if (x == x.roundToDouble()) return x.round().toString();
    final text = x.toStringAsPrecision(12);
    return text.contains('e')
        ? text
        : text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }

  /// Whether `x` solves the equation exactly, by rational arithmetic.
  static bool _proven(SymExpr tree, String variable, double x) {
    if (x != x.roundToDouble() || x.abs() > 1e9) return false;
    final value = mapTree(tree,
        (p) => p is SymSym && p.name == variable ? symInt(x.round()) : p);
    try {
      final result = tidyTree(value);
      return result is SymNum && result.isZero ||
          ExactConstantEvaluator.evaluate(SymbolicCalculus.show(result)) == '0';
    } on SymbolicException {
      return false;
    }
  }
}

class _Solver {
  _Solver(this.x, this.n);
  final String x;

  /// Any integer.
  final String n;

  /// The solutions of `e = 0`.
  List<SymExpr>? roots(SymExpr e, int depth) {
    if (depth > 6) return null;
    if (!containsSymbol(e, x)) {
      return e is SymNum && e.isZero ? null : const [];
    }
    final polynomial = _polynomialRoots(e);
    if (polynomial != null) return polynomial;
    if (e is SymMul) {
      final all = <SymExpr>[];
      for (final factor in e.factors) {
        if (!containsSymbol(factor, x)) continue;
        // A denominator has no zeros to offer; the caller checks the domain.
        if (factor case SymPow(exponent: SymNum(:final value))
            when value.sign < 0) {
          continue;
        }
        final part = roots(factor, depth + 1);
        if (part == null) return null;
        all.addAll(part);
      }
      return all;
    }
    if (partsOf(e).where((p) => p is SymSym && p.name == x).length == 1) {
      return isolate(e, SymNum.zero);
    }
    final logarithms = _logarithms(e, depth);
    if (logarithms != null) return logarithms;
    final wave = _oneWave(e);
    if (wave != null) return wave;
    final single = _singleAngles(e);
    if (single.key != e.key) return roots(single, depth + 1);
    final replaced = _replace(e, depth);
    if (replaced != null) return replaced;
    final joined = SymbolicCalculus.together(e);
    return joined is SymMul ? roots(joined, depth + 1) : null;
  }

  /// `ln(x) + ln(x - 3) = ln(10)` as `x*(x - 3) = 10`. The caller drops what
  /// lies outside the domain.
  List<SymExpr>? _logarithms(SymExpr e, int depth) {
    if (e is! SymAdd) return null;
    bool isLog(SymExpr f) => f is SymCall && f.name == 'ln' && containsSymbol(f, x);
    SymExpr? scale;
    final over = <SymExpr>[], under = <SymExpr>[], rest = <SymExpr>[];
    var logs = 0;
    for (final term in e.terms) {
      if (!containsSymbol(term, x)) {
        rest.add(term);
        continue;
      }
      final factors = term is SymMul ? term.factors : [term];
      final log = factors.where(isLog).toList();
      final others = [for (final f in factors) if (!isLog(f)) f];
      if (log.length != 1 || others.any((f) => containsSymbol(f, x))) return null;
      final factor = symMul([SymNum.one, ...others]);
      scale ??= factor;
      final times = symDiv(factor, scale);
      if (times is! SymNum || !times.value.isInteger) return null;
      final count = times.value.numerator.toInt();
      if (count == 0 || count.abs() > 6) return null;
      (count > 0 ? over : under)
          .add(symPow((log.single as SymCall).args.single, symInt(count.abs())));
      logs++;
    }
    if (logs < 2) return null;
    final right = symExp(SymbolicCalculus.expand(
        symDiv(symNeg(symAdd([SymNum.zero, ...rest])), scale!)));
    return roots(
        SymbolicCalculus.expand(symAdd([
          symMul([SymNum.one, ...over]),
          symNeg(symMul([right, ...under]))
        ])),
        depth + 1);
  }

  /// Real zeros of a polynomial of low degree.
  List<SymExpr>? _polynomialRoots(SymExpr e) {
    if (partsOf(e).any((p) => p is SymCall)) return null;
    final list = SymbolicWeb.solveList(SymbolicCalculus.show(e), x);
    if (list == null) return null;
    return [
      for (final root in list)
        if (!RegExp(r'\bI\b').hasMatch(root))
          if (SymbolicCalculus.read(root) case final tree?) tree
    ];
  }

  double? _value(SymExpr e) =>
      containsSymbol(e, n) ? null : SymbolicCalculus.value(e);

  bool _isPlain(SymExpr e) => !partsOf(e)
      .any((p) => p is SymSym && p.name != 'e' && p.name != 'pi');

  /// The solutions of `e = right`, where the unknown stands once in [e].
  List<SymExpr>? isolate(SymExpr e, SymExpr right) {
    if (e is SymSym) return [right];
    final value = _isPlain(right) ? _value(right) : null;
    if (_isPlain(right) && (value == null || !value.isFinite)) return null;
    switch (e) {
      case SymAdd(:final terms):
        final inner = terms.firstWhere((t) => containsSymbol(t, x));
        return isolate(
            inner,
            symAdd([
              right,
              for (final t in terms)
                if (t != inner) SymMul([symInt(-1), t])
            ]));
      case SymMul(:final factors):
        final inner = factors.firstWhere((t) => containsSymbol(t, x));
        return isolate(
            inner,
            SymbolicCalculus.expand(symMul([
              right,
              for (final t in factors)
                if (t != inner) SymPow(t, symInt(-1))
            ])));
    }
    // Behind the first periodic step only sums and products are certain.
    if (containsSymbol(right, n)) return null;
    List<SymExpr>? both(SymExpr inner, SymExpr v) {
      if (v is SymNum && v.isZero) return isolate(inner, v);
      final low = isolate(inner, symNeg(v)), high = isolate(inner, v);
      return low == null || high == null ? null : [...low, ...high];
    }

    switch (e) {
      case SymPow(:final base, exponent: SymNum(value: final p))
          when containsSymbol(base, x):
        final inverse = SymNum(Rational.one / p);
        if (value == 0) {
          return p.sign > 0 ? isolate(base, SymNum.zero) : const [];
        }
        final even = p.numerator.isEven, root = p.denominator > BigInt.one;
        if (value != null && value < 0) {
          if (even || root) return const [];
          final positive = symPow(symNeg(right), inverse);
          return isolate(base, symNeg(positive));
        }
        if (even && root) return null;
        final result = symPow(right, inverse);
        return even ? both(base, result) : isolate(base, result);
      case SymPow(:final base, :final exponent) when !containsSymbol(base, x):
        final b = _isPlain(base) ? _value(base) : null;
        if (b != null && (b <= 0 || b == 1)) return null;
        if (value != null && value <= 0) return const [];
        return isolate(exponent, _logarithm(right, base));
      case SymCall(:final name, args: [final u]):
        const pi = SymSym('pi');
        SymExpr turn(int times) =>
            SymMul([symInt(times), pi, SymSym(n)]);
        SymExpr inverse(String f) => _knownAngle(f, right) ?? symCall(f, right);
        List<SymExpr>? family(List<SymExpr> starts, int times) {
          final all = <SymExpr>[];
          for (final start in starts) {
            final part = isolate(u, symAdd([start, turn(times)]));
            if (part == null) return null;
            all.addAll(part);
          }
          return all;
        }

        final outside = value != null && value.abs() > 1;
        switch (name) {
          case 'ln':
            return isolate(u, symExp(right));
          case 'abs':
            if (value != null && value < 0) return const [];
            return both(u, right);
          case 'cbrt':
            return isolate(u, symPow(right, symInt(3)));
          case 'sin':
            if (outside) return const [];
            final a = inverse('asin');
            if (value == 0) return family([SymNum.zero], 1);
            if (value?.abs() == 1) return family([a], 2);
            return family([a, SymAdd([pi, symNeg(a)])], 2);
          case 'cos':
            if (outside) return const [];
            final a = inverse('acos');
            if (value == 0) return family([a], 1);
            if (value?.abs() == 1) return family([a], 2);
            return family([symNeg(a), a], 2);
          case 'tan':
            return family([inverse('atan')], 1);
          case 'asin' || 'atan':
            if (value == null || value.abs() >= math.pi / 2 + (name == 'asin' ? 1e-15 : 0)) {
              return value == null ? null : const [];
            }
            return isolate(u, symCall(name.substring(1), right));
          case 'acos':
            if (value == null) return null;
            if (value < 0 || value > math.pi) return const [];
            return isolate(u, symCall('cos', right));
          case 'sinh':
            return isolate(u, symCall('asinh', right));
          case 'tanh':
            if (value != null && value.abs() >= 1) return const [];
            return isolate(u, symCall('atanh', right));
          case 'cosh':
            if (value != null && value < 1) return const [];
            return both(u, symCall('acosh', right));
        }
    }
    return null;
  }

  /// `ln(v)/ln(base)`, as a fraction if it is one.
  SymExpr _logarithm(SymExpr v, SymExpr base) {
    if (v is SymNum && base is SymNum) {
      final exact = math.log(v.value.numerator.toDouble() /
              v.value.denominator.toDouble()) /
          math.log(base.value.numerator.toDouble() /
              base.value.denominator.toDouble());
      for (var q = 1; q <= 6; q++) {
        final p = (exact * q).round();
        if ((exact * q - p).abs() > 1e-9 || p.abs() > 200) continue;
        if (SymPow(base, symInt(p)).simplify().key ==
            SymPow(v, symInt(q)).simplify().key) {
          return symRatio(p, q);
        }
      }
    }
    return symDiv(SymCall('ln', [v]), SymCall('ln', [base]));
  }

  /// The angle behind a value of the usual table, as a part of π.
  static SymExpr? _knownAngle(String f, SymExpr v) {
    SymExpr root(int a, int b) => symDiv(symSqrt(symInt(a)), symInt(b));
    SymExpr part(int p, int q) => symMul([symRatio(p, q), const SymSym('pi')]);
    final table = f == 'atan'
        ? [
            (SymNum.zero, 0, 1),
            (root(3, 3), 1, 6),
            (SymNum.one, 1, 4),
            (root(3, 1), 1, 3)
          ]
        : [
            (SymNum.zero, 0, 1),
            (symRatio(1, 2), 1, 6),
            (root(2, 2), 1, 4),
            (root(3, 2), 1, 3),
            (SymNum.one, 1, 2)
          ];
    for (final (value, p, q) in table) {
      for (final sign in [1, -1]) {
        if (symMul([symInt(sign), value]).key != v.key) continue;
        final angle = part(sign * p, q);
        return f == 'acos' ? symAdd([part(1, 2), symNeg(angle)]) : angle;
      }
    }
    return null;
  }

  /// Solves for a part that stands in [e] more than once.
  List<SymExpr>? _replace(SymExpr e, int depth) {
    final letter = ['u', 'v', 'w']
        .firstWhere((l) => l != x && !containsSymbol(e, l), orElse: () => '');
    if (letter.isEmpty) return null;
    final seen = <String>{};
    for (final part in partsOf(e)) {
      if (part is! SymCall && part is! SymPow ||
          !containsSymbol(part, x) ||
          !seen.add(part.key)) {
        continue;
      }
      final replaced = _inTermsOf(part, e, SymSym(letter));
      if (replaced == null || containsSymbol(replaced, x)) continue;
      final found = _Solver(letter, n).roots(replaced, depth + 1);
      if (found == null) continue;
      final all = <SymExpr>[];
      var solved = true;
      for (final value in found) {
        final roots = isolate(part, value);
        if (roots == null) {
          solved = false;
          break;
        }
        all.addAll(roots);
      }
      if (solved) return all;
    }
    return null;
  }

  /// [e] with [part] written as [letter], also inside its powers.
  SymExpr? _inTermsOf(SymExpr part, SymExpr e, SymExpr letter) {
    final (base, power) =
        part is SymPow ? (part.base, part.exponent) : (part, SymNum.one);
    if (part is SymPow && power is SymNum && power.value.isInteger) {
      if (base is! SymSym) return null;
    }
    SymExpr change(SymExpr node) {
      if (node.key == part.key) return letter;
      // cos² = 1 - sin²
      if (part is SymCall && node is SymPow && node.exponent is SymNum) {
        final other = switch (part.name) { 'sin' => 'cos', 'cos' => 'sin', _ => '' };
        final value = (node.exponent as SymNum).value;
        if (node.base case SymCall(:final name, :final args)
            when name == other &&
                args.single.key == part.args.single.key &&
                value.isInteger &&
                value.numerator.isEven &&
                value.sign > 0) {
          return SymPow(
              SymAdd([
                SymNum.one,
                SymMul([symInt(-1), SymPow(letter, symInt(2))])
              ]),
              SymNum(value / Rational.fromInt(2)));
        }
      }
      // `x` beside `sqrt(x)`
      if (node.key == base.key && power is SymNum && !power.value.isInteger) {
        return SymPow(letter, SymNum(Rational.one / power.value));
      }
      if (node is! SymPow || node.base.key != base.key || part is SymCall) {
        return node;
      }
      // b^(k·p + c) = b^c · (b^p)^k
      final rest = <SymExpr>[];
      Rational? times;
      for (final term in node.exponent is SymAdd
          ? (node.exponent as SymAdd).terms
          : [node.exponent]) {
        final ratio = symDiv(term, power);
        if (ratio is SymNum && times == null) {
          times = ratio.value;
        } else {
          rest.add(term);
        }
      }
      if (times == null || !times.isInteger) return node;
      return SymMul([
        SymPow(letter, SymNum(times)),
        if (rest.isNotEmpty) SymPow(base, SymAdd(rest))
      ]);
    }

    // From the outside in, so that `exp(x)` is seen before its `x`.
    SymExpr go(SymExpr node) {
      final changed = change(node);
      if (!identical(changed, node)) return changed;
      return switch (node) {
        SymAdd(:final terms) => SymAdd([for (final t in terms) go(t)]),
        SymMul(:final factors) => SymMul([for (final t in factors) go(t)]),
        SymPow(:final base, :final exponent) => SymPow(go(base), go(exponent)),
        SymCall(:final name, :final args) =>
          SymCall(name, [for (final t in args) go(t)]),
        _ => node,
      };
    }

    return tidyTree(go(e));
  }

  /// `a·sin(w) + b·cos(w) + c = 0` as `sin(w + φ) = -c/√(a² + b²)`.
  List<SymExpr>? _oneWave(SymExpr e) {
    if (e is! SymAdd) return null;
    final size = <String, Rational>{};
    final rest = <SymExpr>[];
    SymExpr? angle;
    for (final term in e.terms) {
      if (!containsSymbol(term, x)) {
        rest.add(term);
        continue;
      }
      final factors = term is SymMul ? term.factors : [term];
      final waves = factors.whereType<SymCall>().toList();
      final numbers = factors.whereType<SymNum>().toList();
      if (waves.length != 1 || waves.length + numbers.length != factors.length) {
        return null;
      }
      final SymCall(:name, :args) = waves.single;
      if (name != 'sin' && name != 'cos' || size.containsKey(name)) return null;
      angle ??= args.single;
      if (args.single.key != angle.key) return null;
      size[name] = numbers.isEmpty ? Rational.one : numbers.single.value;
    }
    var a = size['sin'], b = size['cos'];
    if (a == null || b == null || angle == null) return null;
    var right = symNeg(symAdd(rest.isEmpty ? [SymNum.zero] : rest));
    if (a.sign < 0) {
      (a, b, right) = (-a, -b, symNeg(right));
    }
    final lead = SymNum(b / a);
    final shift = _knownAngle('atan', lead) ?? symCall('atan', lead);
    return isolate(
        SymCall('sin', [
          symAdd([angle, shift])
        ]),
        symDiv(right, symSqrt(SymNum(a * a + b * b))));
  }

  /// `sin(2w)` as `2·sin(w)·cos(w)` where `w` has a sine or cosine as well.
  static SymExpr _singleAngles(SymExpr e) {
    bool wave(SymExpr p) =>
        p is SymCall && (p.name == 'sin' || p.name == 'cos');
    final angles = {
      for (final p in partsOf(e))
        if (wave(p)) (p as SymCall).args.single.key
    };
    return tidyTree(mapTree(e, (p) {
      if (!wave(p)) return p;
      final SymCall(:name, :args) = p as SymCall;
      final half = symDiv(args.single, symInt(2));
      if (!angles.contains(half.key)) return p;
      return name == 'sin'
          ? SymMul([
              symInt(2),
              SymCall('sin', [half]),
              SymCall('cos', [half])
            ])
          : SymAdd([
              SymNum.one,
              SymMul([
                symInt(-2),
                SymPow(SymCall('sin', [half]), symInt(2))
              ])
            ]);
    }));
  }
}
