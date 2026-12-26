// Polynomial inequality solver (roadmap C3).
//
// solve(x^2 - 4 > 0)  ->  x < -2 ∨ x > 2
// solve(x^2 - 4 <= 0) ->  -2 ≤ x ≤ 2
//
// Strategy: move everything to the left-hand side (f(x) ⋚ 0), find the
// real roots exactly (native SymEngine solve when available, pure-Dart
// SymbolicWeb otherwise — so this works on every platform including the
// pre-WASM web fallback), then decide each interval's sign by numeric
// sampling. Endpoints keep their exact root strings ("sqrt(2)", "-3/2")
// in the rendered answer; the numeric values are only used for ordering
// and sampling.
//
// Output is language-neutral mathematical notation: ∨ for union,
// ≤ / ≥ / ≠ / ∈ ℝ / ∈ ∅ as appropriate.

import 'calculator_engine.dart';
import 'equation_isolation.dart';
import 'numeric_fallback.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';
import 'symbolic_web.dart';

class InequalitySolver {
  /// Solve a univariate inequality like "x^2 - 4 > 0" or "2x + 3 <= x".
  /// Returns a rendered solution set, or an Error string.
  static String solve(
      CalculatorEngine engine, String inequality, String variable) {
    final parsed = _splitOnOperator(inequality);
    if (parsed == null) {
      return 'Error: no inequality operator found (<, >, ≤, ≥)';
    }
    final (lhs, op, rhs) = parsed;
    final expr = (rhs.trim() == '0' || rhs.trim().isEmpty)
        ? lhs.trim()
        : '(${lhs.trim()}) - (${rhs.trim()})';

    // `f(x) < 0` is `-f(x) > 0`; normalize to > / >= so the sign logic
    // below only ever looks for POSITIVE intervals.
    final flipped = op == '<' || op == '<=';
    final normalizedExpr = flipped ? '-($expr)' : expr;
    final strict = op == '<' || op == '>';

    // --- Exact real roots of f(x) = 0 ---
    final roots = _realRoots(engine, expr, variable);
    if (roots == null) {
      return 'Error: could not solve the inequality';
    }
    final cuts = _cuts(expr, variable);
    if (cuts == null) return 'Error: could not solve the inequality';
    roots.addAll(cuts);
    // Of two at the same place, the zero counts.
    roots.sort((a, b) => (a.value - b.value).abs() > 1e-10
        ? a.value.compareTo(b.value)
        : (a.isZero ? 0 : a.isOpen ? 1 : 2)
            .compareTo(b.isZero ? 0 : b.isOpen ? 1 : 2));
    // --- Sign sampling on each interval ---
    double f(double x) =>
        NumericFallbackEvaluator.evalNumeric(normalizedExpr, {variable: x}) ??
        double.nan;
    return _where(f, roots, variable, strict, hasEdges: cuts.isNotEmpty);
  }

  /// Where [expr] has a real value, as `x ≥ 2`, or an Error string.
  static String domain(String expr, String variable) {
    const unknown = 'Error: could not be determined';
    bool defined(double x) =>
        NumericFallbackEvaluator.evalNumeric(expr, {variable: x})?.isNaN ==
        false;
    if (periodicGaps(expr, variable) case final gaps? when gaps.isNotEmpty) {
      // Other gaps as well would need both kinds in one answer.
      return const [.137, 1.93, -2.71, 5.31, -7.77, 11.9].every(defined)
          ? gaps.map((g) => '$variable ≠ $g').join(' ∧ ')
          : unknown;
    }
    final edges = _cuts(expr, variable);
    if (edges == null) return unknown;
    final cuts = [...edges];
    cuts.sort((a, b) => (a.value - b.value).abs() > 1e-10
        ? a.value.compareTo(b.value)
        : (a.isOpen ? 0 : 1).compareTo(b.isOpen ? 0 : 1));
    double f(double x) {
      final y = NumericFallbackEvaluator.evalNumeric(expr, {variable: x});
      // Beyond the range of doubles is a value as well.
      return y == null || y.isNaN ? double.nan : 1;
    }

    // `x/x` has lost its gap in the reading: the answer has to agree with the
    // values.
    for (var x = -12.0; x <= 12; x += .5) {
      if (cuts.any((c) => (c.value - x).abs() < 1e-9)) continue;
      final near = f(x + 1e-4), before = f(x - 1e-4);
      if (near.isNaN == before.isNaN && f(x).isNaN != near.isNaN) return unknown;
    }
    return _where(f, cuts, variable, true, hasEdges: true);
  }

  /// Where [f] is positive, given its zeros and the edges of its domain in
  /// order.
  static String _where(double Function(double) f, List<_Root> roots,
      String variable, bool strict,
      {required bool hasEdges}) {
    // Merge numerically-equal roots (double roots reported twice).
    final unique = <_Root>[];
    for (final r in roots) {
      if (unique.isEmpty || (r.value - unique.last.value).abs() > 1e-10) {
        unique.add(r);
      }
    }

    final samplePoints = <double>[];
    if (unique.isEmpty) {
      samplePoints.add(0);
    } else {
      samplePoints.add(unique.first.value - 1);
      for (var i = 0; i + 1 < unique.length; i++) {
        samplePoints.add((unique[i].value + unique[i + 1].value) / 2);
      }
      samplePoints.add(unique.last.value + 1);
    }
    final positive = <bool>[];
    for (final p in samplePoints) {
      final v = f(p);
      if (v.isNaN && !hasEdges) {
        return 'Error: could not evaluate the inequality';
      }
      positive.add(v > 0);
    }

    // A zero belongs to `≥`. At the edge of the domain the value decides:
    // `√x + 1 > 0` holds for 0, `ln(x) < 0` does not.
    final included = [
      for (final r in unique)
        if (r.isZero)
          !strict
        else if (r.isOpen)
          false
        else
          [f(r.value), f(r.value + 1e-13), f(r.value - 1e-13)].any((v) =>
              v.isFinite && v.abs() < 1e6 && (strict ? v > 0 : v >= 0))
    ];

    // --- Compose the solution set ---
    // Intervals are (root[i-1], root[i]) with ±∞ at the ends. A root
    // itself satisfies the inequality iff it is non-strict (f(root)=0).
    final n = unique.length;
    final segments = <_Segment>[];
    for (var i = 0; i <= n; i++) {
      if (!positive[i]) continue;
      final lo = i == 0 ? null : unique[i - 1];
      final hi = i == n ? null : unique[i];
      segments.add(_Segment(lo, hi, lo != null && included[i - 1],
          hi != null && included[i]));
    }
    if (included.contains(true)) {
      // Isolated solutions: roots whose neighbours are both negative
      // (e.g. (x-1)^2 <= 0 -> x = 1).
      for (var i = 0; i < n; i++) {
        if (included[i] && !positive[i] && !positive[i + 1]) {
          segments.add(_Segment(unique[i], unique[i], true, true));
        }
      }
      segments.sort((a, b) => (a.lo?.value ?? double.negativeInfinity)
          .compareTo(b.lo?.value ?? double.negativeInfinity));
      // Merge segments sharing an endpoint ([a,b] ∪ [b,c] -> [a,c]).
      for (var i = 0; i + 1 < segments.length;) {
        final cur = segments[i], next = segments[i + 1];
        if (cur.hi != null &&
            identical(cur.hi, next.lo) &&
            cur.hiIncl &&
            next.loIncl) {
          segments[i] = _Segment(cur.lo, next.hi, cur.loIncl, next.hiIncl);
          segments.removeAt(i + 1);
        } else {
          i++;
        }
      }
    }

    return _render(segments, unique, variable, strict);
  }

  /// True if [input] contains an inequality operator (used by the
  /// calculator dispatch to route bare inequalities here).
  static bool looksLikeInequality(String input) =>
      _splitOnOperator(input) != null;

  // --- helpers -----------------------------------------------------------

  static (String, String, String)? _splitOnOperator(String s) {
    // Normalize unicode operators, longest first so <= wins over <.
    final norm = s.replaceAll('≤', '<=').replaceAll('≥', '>=');
    for (final op in const ['<=', '>=', '<', '>']) {
      final i = norm.indexOf(op);
      if (i > 0) {
        // Reject `=` fragments of `==`/`!=` and multiple operators.
        final rest = norm.substring(i + op.length);
        if (rest.contains('<') || rest.contains('>')) return null;
        return (norm.substring(0, i), op, rest);
      }
    }
    return null;
  }

  /// Real roots of expr = 0: exact strings + numeric values.
  /// Native SymEngine solve when available, SymbolicWeb otherwise.
  /// Returns null when no solver can handle the expression.
  static List<_Root>? _realRoots(
      CalculatorEngine engine, String expr, String variable) {
    List<String>? rootStrings;
    if (engine.isNativeAvailable) {
      final out = engine.solve(expr, variable);
      if (!out.startsWith('Error')) rootStrings = _parseSolveOutput(out);
    }
    rootStrings ??= SymbolicWeb.solveList(expr, variable) ??
        EquationIsolation.solve(expr, variable);
    if (rootStrings == null) return null;

    final roots = <_Root>[];
    for (final s in rootStrings) {
      // Skip non-real roots (SymEngine prints I, SymbolicWeb prints i).
      if (RegExp(r'(?<![a-zA-Z])[iI](?![a-zA-Z])').hasMatch(s)) continue;
      final v = NumericFallbackEvaluator.evalNumeric(
          s.replaceAll(' ', '').replaceAll('**', '^'), const {});
      if (v == null || !v.isFinite) return null; // can't order — bail
      roots.add(_Root(s.trim(), v));
    }
    return roots;
  }

  /// Where the function begins, ends or has a pole; null if that cannot be
  /// told exactly.
  static List<_Root>? _cuts(String expr, String variable) {
    if (SymbolicWeb.expand(expr) != null) return const [];
    final tree = SymbolicCalculus.read(expr);
    if (tree == null) return null;
    // Whether the function has a value at the edge itself.
    final edges = <(SymExpr, bool)>[];
    for (final part in partsOf(tree)) {
      if (!containsSymbol(part, variable)) continue;
      switch (part) {
        case SymPow(:final base, exponent: SymNum(:final value))
            when value.sign < 0 || value.denominator.isEven:
          edges.add((base, value.sign > 0));
        case SymPow(exponent: SymNum()):
          break;
        case SymPow(:final base) when containsSymbol(base, variable):
          edges.add((base, false));
        case SymCall(name: 'ln', args: [final u]):
          edges.add((u, false));
        case SymCall(
              name: ('asin' || 'acos' || 'atanh') && final name,
              args: [final u]
            ):
          for (final end in [1, -1]) {
            edges.add((symAdd([u, symInt(end)]), name != 'atanh'));
          }
        case SymCall(name: 'acosh', args: [final u]):
          edges.add((symAdd([u, symInt(-1)]), true));
        case SymCall(
              name: 'sin' || 'cos' || 'sinh' || 'cosh' || 'tanh' || 'atan' ||
                  'abs' || 'cbrt' || 'asinh'
            ):
          break;
        case SymCall():
          return null;
        default:
          break;
      }
    }
    final out = <_Root>[];
    for (final (edge, closed) in edges) {
      if (!containsSymbol(edge, variable)) continue;
      final text = SymbolicCalculus.show(edge);
      final at = SymbolicWeb.solveList(text, variable) ??
          EquationIsolation.solve(text, variable);
      if (at == null) return null;
      for (final s in at) {
        if (RegExp(r'(?<![a-zA-Z])[iI](?![a-zA-Z])').hasMatch(s)) continue;
        final v = NumericFallbackEvaluator.evalNumeric(s.replaceAll(' ', ''));
        if (v == null || !v.isFinite) return null;
        out.add(_Root(s.trim(), v, isZero: false, isOpen: !closed));
      }
    }
    return out;
  }

  /// The zeros of [expr], as `pi*n` if they never end; null if unknown.
  static List<String>? solutions(String expr, String variable) =>
      EquationIsolation.solve(expr, variable) ??
      _parseSolveOutput(CalculatorEngine().solve(expr, variable));

  /// Edges and poles of [expr] for a further look at its curve, in order; null
  /// if they cannot be told.
  static List<({String text, double value, bool open})>? edges(
      String expr, String variable) {
    final cuts = _cuts(expr, variable);
    if (cuts == null) return null;
    final out = <({String text, double value, bool open})>[];
    for (final c in [...cuts]..sort((a, b) => a.value.compareTo(b.value))) {
      if (out.isNotEmpty && (c.value - out.last.value).abs() < 1e-10) {
        if (c.isOpen) out.removeLast();
        if (!c.isOpen) continue;
      }
      out.add((text: c.text, value: c.value, open: c.isOpen));
    }
    return out;
  }

  /// Where a function like tan(x) or 1/sin(x) has its endless row of poles, as
  /// `pi/2 + pi*n`. Empty if it has none, null if that cannot be told.
  static List<String>? periodicGaps(String expr, String variable) {
    final tree = SymbolicCalculus.read(expr);
    if (tree == null) return null;
    final gaps = <String>{};
    for (final part in partsOf(tree)) {
      final zeros = switch (part) {
        SymCall(name: 'tan' || 'sec', args: [final u]) => SymCall('cos', [u]),
        SymCall(name: 'cot' || 'csc', args: [final u]) => SymCall('sin', [u]),
        SymPow(:final base, exponent: SymNum(:final value))
            when value.sign < 0 &&
                partsOf(base).any((p) =>
                    p is SymCall && const {'sin', 'cos'}.contains(p.name)) =>
          base,
        _ => null,
      };
      if (zeros == null || !containsSymbol(zeros, variable)) continue;
      final text = SymbolicCalculus.show(zeros);
      final solved = EquationIsolation.solve(text, variable) ??
          _parseSolveOutput(CalculatorEngine().solve(text, variable));
      if (solved == null) return null;
      if (solved.any((s) => !s.endsWith('*n'))) return null;
      gaps.addAll(solved);
    }
    return gaps.toList();
  }

  static List<String>? _parseSolveOutput(String out) {
    final eq = out.indexOf('=');
    if (eq < 0) return null;
    var rhs = out.substring(eq + 1).trim();
    if (rhs == '(no solutions)' || rhs == '(no real solutions)') return [];
    if (rhs.startsWith('{') && rhs.endsWith('}')) {
      rhs = rhs.substring(1, rhs.length - 1);
      final parts = <String>[];
      var depth = 0, start = 0;
      for (var i = 0; i < rhs.length; i++) {
        final ch = rhs[i];
        if (ch == '(') depth++;
        if (ch == ')') depth--;
        if (ch == ',' && depth == 0) {
          parts.add(rhs.substring(start, i));
          start = i + 1;
        }
      }
      parts.add(rhs.substring(start));
      return parts.map((s) => s.trim()).toList();
    }
    return [rhs];
  }

  static String _render(
      List<_Segment> segments, List<_Root> roots, String v, bool strict) {
    if (segments.isEmpty) return '$v ∈ ∅';
    if (segments.length == 1 &&
        segments.first.lo == null &&
        segments.first.hi == null) {
      return '$v ∈ ℝ';
    }
    // Full line minus isolated points: (-∞,a) ∪ (a,b) ∪ (b,∞) -> x ≠ a ∧ x ≠ b
    if (segments.first.lo == null &&
        segments.last.hi == null &&
        segments.length == roots.length + 1 &&
        !segments.any((s) => s.loIncl || s.hiIncl)) {
      var chain = true;
      for (var i = 0; i + 1 < segments.length; i++) {
        if (!identical(segments[i].hi, segments[i + 1].lo)) chain = false;
      }
      if (chain) {
        return roots.map((r) => '$v ≠ ${r.text}').join(' ∧ ');
      }
    }
    return segments.map((s) => s.render(v)).join(' ∨ ');
  }
}

class _Root {
  final String text;
  final double value;

  /// Not a zero of the function, but an edge of its domain or a pole.
  final bool isZero;

  /// Without a value there.
  final bool isOpen;
  _Root(this.text, this.value, {this.isZero = true, this.isOpen = false});
}

class _Segment {
  final _Root? lo; // null = -∞
  final _Root? hi; // null = +∞
  final bool loIncl;
  final bool hiIncl;
  _Segment(this.lo, this.hi, this.loIncl, this.hiIncl);

  String render(String v) {
    if (lo != null && hi != null && identical(lo, hi)) {
      return '$v = ${lo!.text}';
    }
    if (lo == null && hi == null) return '$v ∈ ℝ';
    if (lo == null) return hiIncl ? '$v ≤ ${hi!.text}' : '$v < ${hi!.text}';
    if (hi == null) return loIncl ? '$v ≥ ${lo!.text}' : '$v > ${lo!.text}';
    final l = loIncl ? '≤' : '<';
    final r = hiIncl ? '≤' : '<';
    return '${lo!.text} $l $v $r ${hi!.text}';
  }
}
