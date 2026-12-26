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
    if (_joined(inequality) case final parts?) {
      return _solveJoined(engine, parts, variable);
    }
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

    return _compose(unique, positive, included, variable);
  }

  /// The set with the intervals between [unique] that are [positive], and the
  /// ends that are [included].
  static String _compose(List<_Root> unique, List<bool> positive,
      List<bool> included, String variable) {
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

    return _render(segments, unique, variable);
  }

  /// `x > 2 and x < 5`, `2 < x + 1 < 7`: what has to hold together, for each
  /// of the cases joined by `or`. Null for anything else, also for a single
  /// inequality.
  static List<List<(String, String, String)>>? _joined(String input) {
    final text = input
        .replaceAll('≤', '<=')
        .replaceAll('≥', '>=')
        .replaceAll('≠', '!=')
        .replaceAll(RegExp(r'<<|>>|<>'), '\n');
    if (text.contains('\n')) return null;
    final cases = <List<(String, String, String)>>[];
    var count = 0;
    for (final one in text.split(RegExp(
        r'\s*(?:∨|\|\|)\s*|(?<=[\s)])(?:or|oder|ou|o)(?=[\s(])',
        caseSensitive: false))) {
      final all = <(String, String, String)>[];
      for (final part in one.split(RegExp(
          r'\s*(?:∧|&&|,)\s*|(?<=[\s)])(?:and|und|et|y)(?=[\s(])',
          caseSensitive: false))) {
        final signs = RegExp('<=|>=|!=|<|>').allMatches(part).toList();
        if (signs.isEmpty) return null;
        var start = 0;
        final sides = <String>[];
        for (final m in signs) {
          sides.add(part.substring(start, m.start).trim());
          start = m.end;
        }
        sides.add(part.substring(start).trim());
        // Neither `(x > 2` nor `f(x, y) > 1` cut in the middle
        if (sides.any((s) =>
            s.isEmpty ||
            s.contains('=') ||
            '('.allMatches(s).length != ')'.allMatches(s).length)) {
          return null;
        }
        // `2 < x < 7` goes one way.
        if (signs.map((m) => m[0]![0]).toSet().length > 1 ||
            signs.length > 1 && signs.any((m) => m[0] == '!=')) {
          return null;
        }
        for (final (i, m) in signs.indexed) {
          all.add((sides[i], m[0]!, sides[i + 1]));
        }
        count += signs.length;
      }
      cases.add(all);
    }
    return count < 2 ? null : cases;
  }

  /// Whether [input] is more than one inequality.
  static bool isJoined(String input) => _joined(input) != null;

  static String _solveJoined(CalculatorEngine engine,
      List<List<(String, String, String)>> cases, String variable) {
    const unknown = 'Error: could not solve the inequality';
    final cuts = <_Root>[];
    final tests = <List<bool Function(double)>>[];
    for (final all in cases) {
      final holds = <bool Function(double)>[];
      for (final (left, op, right) in all) {
        final expr = '($left) - ($right)';
        // `2 < 3` alone has no zeros and holds everywhere or nowhere.
        final zeros = RegExp('(?<![A-Za-z_])$variable(?![A-Za-z_])').hasMatch(expr)
            ? _realRoots(engine, expr, variable)
            : <_Root>[];
        final edges = _cuts(expr, variable);
        if (zeros == null || edges == null) return unknown;
        cuts.addAll([...zeros, ...edges]);
        holds.add((x) {
          bool same(_Root r) => (r.value - x).abs() <= 1e-10;
          if (zeros.any(same) && !edges.any((e) => e.isOpen && same(e))) {
            return op == '<=' || op == '>=';
          }
          if (edges.any((e) => e.isOpen && same(e))) return false;
          final y = NumericFallbackEvaluator.evalNumeric(expr, {variable: x});
          if (y == null || y.isNaN) return false;
          return op == '!=' ? y != 0 : op[0] == '<' ? y < 0 : y > 0;
        });
      }
      tests.add(holds);
    }
    bool holds(double x) => tests.any((all) => all.every((test) => test(x)));
    cuts.sort((a, b) => a.value.compareTo(b.value));
    final unique = <_Root>[];
    for (final r in cuts) {
      if (unique.isEmpty || (r.value - unique.last.value).abs() > 1e-10) {
        unique.add(r);
      }
    }
    final between = [
      if (unique.isEmpty) holds(0) else holds(unique.first.value - 1),
      for (var i = 0; i + 1 < unique.length; i++)
        holds((unique[i].value + unique[i + 1].value) / 2),
      if (unique.isNotEmpty) holds(unique.last.value + 1),
    ];
    // `x > 2 and x < 5` has no end at 1 or 7 that `x < 7` would leave.
    final ends = <_Root>[], inside = [between.first], at = <bool>[];
    for (final (i, r) in unique.indexed) {
      final here = holds(r.value);
      if (between[i] == between[i + 1] && here == between[i]) continue;
      ends.add(r);
      at.add(here);
      inside.add(between[i + 1]);
    }
    return _compose(ends, inside, at, variable);
  }

  /// True if [input] contains an inequality operator (used by the
  /// calculator dispatch to route bare inequalities here).
  static bool looksLikeInequality(String input) =>
      _splitOnOperator(input) != null || isJoined(input);

  /// `x^2 - 4 > 0` asks for all x, unless x is [known] and it is a question
  /// with a yes or no.
  static bool isOpen(String text, {bool Function(String)? known}) =>
      looksLikeInequality(text) &&
      (isJoined(text) ||
          !RegExp(r'&|\||\b(?:and|or)\b', caseSensitive: false)
              .hasMatch(text)) &&
      // `solvewithin(x^2 = 2, x > 0)`: the limits of a question
      !RegExp(r'<<|>>|\b(?:not|xor|if|piecewise|solve|solvewithin|minpoint|maxpoint|extrema|where|mod)\b',
              caseSensitive: false)
          .hasMatch(text) &&
      RegExp(r'(?<![A-Za-z_])(?<![A-Za-z_]\d+)[A-Za-z](?![A-Za-z_\d(])')
          .allMatches(text)
          .any((m) =>
              !const {'e', 'E', 'I'}.contains(m[0]) &&
              !(known?.call(m[0]!) ?? false));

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
      List<_Segment> segments, List<_Root> roots, String v) {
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
