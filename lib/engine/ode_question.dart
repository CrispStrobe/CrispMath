// lib/engine/ode_question.dart
//
// Differential equations the way they are written down: `x'' = -9x`,
// `dy/dt = -k·y`, `y' = 2y, y(0) = 3`. The solver behind it knows y and x
// with rational coefficients; here letters are fitted to it, equations with
// letters as coefficients are solved, and starting values fix the constants.

import 'dart:math' as math;

import 'calculator_engine.dart';
import 'ode_solver.dart';
import 'polynomial.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';
import 'symbolic_integral.dart';

class OdeQuestion {
  /// The contents of `dsolve(…)`: an equation, then starting values.
  static String solve(CalculatorEngine engine, String content) {
    final parts = _split(content);
    final equation = _plainTicks(parts.first);
    final letters = _letters(equation);
    if (letters == null) return OdeSolver.solve(engine, content);
    final (f, x) = letters;
    if (equation.contains("'''")) {
      return 'Error: dsolve knows equations of first and second order';
    }
    final fitted = _rename(equation, {f: 'y', x: 'x'})
        .replaceAll(RegExp(r'\by\s*\(\s*x\s*\)'), 'y')
        .replaceAllMapped(RegExp(r"(y'+)\s*\(\s*x\s*\)"), (m) => m[1]!);
    var answer = OdeSolver.solve(engine, fitted);
    if (!_isSimple(answer, fitted)) {
      answer = _letterCoefficients(engine, fitted) ?? answer;
    }
    if (answer.startsWith('Error')) return answer;
    // The number of constants is that of the starting values it takes.
    if (parts.length > 1) {
      final values = <(int, SymExpr, SymExpr)>[];
      for (final part in parts.skip(1)) {
        final value = _startingValue(_plainTicks(part), f);
        if (value == null) {
          return 'Error: not a starting value: ${part.trim()}';
        }
        values.add(value);
      }
      answer = _withValues(answer, values) ??
          'Error: the starting values do not fit the solution $answer';
    }
    if (RegExp(r'\d\.\d').hasMatch(content)) answer = _decimals(answer);
    return _rename(answer, {'y': f, 'x': x});
  }

  /// An equation with decimals is answered with decimals.
  static String _decimals(String answer) {
    if (!answer.startsWith('y = ')) return answer;
    final tree = SymbolicCalculus.read(answer.substring(4));
    if (tree == null) return answer;
    SymExpr decimal(SymExpr e) {
      if (e is! SymNum || e.value.isInteger) return e;
      final size = e.value.abs;
      final text = (size.numerator.toDouble() / size.denominator.toDouble())
          .toStringAsPrecision(12)
          .replaceFirst(RegExp(r'0+$'), '');
      if (text.contains('e')) return e;
      final number = SymSym(text);
      return e.value.sign < 0 ? SymMul([symInt(-1), number]) : number;
    }

    SymExpr walk(SymExpr e) => switch (e) {
          SymAdd(:final terms) => SymAdd([for (final t in terms) walk(t)]),
          SymMul(:final factors) => SymMul([for (final f in factors) walk(f)]),
          SymPow(:final base, :final exponent) => SymPow(
              walk(base), exponent is SymNum ? exponent : walk(exponent)),
          SymCall(:final name, :final args) =>
            SymCall(name, [for (final a in args) walk(a)]),
          _ => decimal(e),
        };
    return 'y = ${SymbolicCalculus.show(walk(tree).simplify())}';
  }

  /// The equation and the starting values of [content] in y and x, or null
  /// where it is written with other letters.
  static (String, List<String>)? inPlainLetters(String content) {
    final parts = _split(content);
    final letters = _letters(_plainTicks(parts.first));
    return letters != ('y', 'x')
        ? null
        : (_plainTicks(parts.first), parts.sublist(1));
  }

  /// [answer] with `x²/2` for `1/2·x²`.
  static String tidy(String answer) {
    if (RegExp(r'\d\.\d').hasMatch(answer)) return answer;
    final m = RegExp(r'^([A-Za-z]) = (.+)$').firstMatch(answer);
    final tree = m == null ? null : SymbolicCalculus.read(m[2]!);
    return tree == null ? answer : '${m![1]} = ${SymbolicCalculus.show(tree)}';
  }

  /// Whether [text] is a differential equation without `dsolve(…)`.
  static bool looksLikeOne(String text) {
    final equation = _plainTicks(_split(text).first);
    return RegExp(r"^[^=<>]+=[^=<>]+$").hasMatch(equation) &&
        // `y'(0) = 2` is a value, no equation.
        !RegExp(r"'\s*\(\s*-?[\d.]").hasMatch(equation) &&
        _letters(equation) != null;
  }

  /// Whether [answer] can stay: no logarithm left to resolve for y, and no
  /// letters but x and y in the equation, which the solver takes as text.
  static bool _isSimple(String answer, String equation) =>
      !answer.startsWith('Error') &&
      !answer.contains('exp(-log(') &&
      (answer.startsWith('y = ') || !RegExp(r'log\(|atan\(').hasMatch(answer)) &&
      !RegExp(r'(?<![A-Za-z])[A-Zabcdf-wz](?![A-Za-z(])').hasMatch(equation);

  /// `dy/dx` and `d^2y/dx^2` as `y'` and `y''`; typographic ticks as plain.
  static String _plainTicks(String text) => text
      .replaceAll('″', "''")
      .replaceAll('"', "''")
      .replaceAll(RegExp('[’′´`]'), "'")
      .replaceAll('²', '^2')
      .replaceAll('³', '^3')
      .replaceAll('·', '*')
      .replaceAllMapped(
          RegExp(r'd\s*\^\s*\(?2\)?\s*([A-Za-z])\s*/\s*\(?\s*d\s*([A-Za-z])\s*\^\s*\(?2\)?\s*\)?'),
          (m) => "${m[1]}''(${m[2]})")
      .replaceAllMapped(
          RegExp(r'(?<![A-Za-z])d\s*([A-Za-z])\s*/\s*d\s*([A-Za-z])(?![A-Za-z(])'),
          (m) => "${m[1]}'(${m[2]})");

  /// The function and what it depends on.
  static (String, String)? _letters(String equation) {
    final ticked = RegExp(r"(?<![A-Za-z])([A-Za-z])'+(?:\s*\(\s*([A-Za-z])\s*\))?")
        .allMatches(equation)
        .toList();
    if (ticked.isEmpty) return null;
    final f = ticked.first[1]!;
    if (ticked.any((m) => m[1] != f)) return null;
    final named = ticked.map((m) => m[2]).whereType<String>().toSet();
    if (named.length > 1) return null;
    if (named.isNotEmpty) return (f, named.single);
    final called = RegExp('(?<![A-Za-z])$f\\s*\\(\\s*([a-z])\\s*\\)')
        .firstMatch(equation);
    if (called != null) return (f, called[1]!);
    final free = RegExp(r'(?<![A-Za-z])[a-z](?![A-Za-z])')
        .allMatches(equation)
        .map((m) => m[0]!)
        .toSet();
    if (f != 'x' && free.contains('x')) return (f, 'x');
    if (f != 't' && free.contains('t')) return (f, 't');
    return (f, f == 'x' ? 't' : 'x');
  }

  static String _rename(String text, Map<String, String> letters) {
    if (letters.entries.every((e) => e.key == e.value)) return text;
    // A letter in the way gets a name of its own.
    final all = {...letters};
    for (final target in letters.values) {
      all.putIfAbsent(target, () => letters.keys.firstWhere(
          (k) => !letters.containsValue(k),
          orElse: () => 'q'));
    }
    return text.replaceAllMapped(RegExp(r'(?<![A-Za-z])[A-Za-z](?![A-Za-z0-9])'),
        (m) => all[m[0]] ?? m[0]!);
  }

  static List<String> _split(String text) {
    final parts = <String>[];
    var depth = 0, start = 0;
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (c == '(' || c == '[') depth++;
      if (c == ')' || c == ']') depth--;
      if (depth == 0 && (c == ',' || c == ';')) {
        parts.add(text.substring(start, i));
        start = i + 1;
      }
    }
    parts.add(text.substring(start));
    final out = [
      for (final p in parts)
        ...p.split(RegExp(r"\s+(?:and|with|und|mit|et|avec|y|con)\s+(?=[A-Za-z]'*\s*\()"))
    ].where((p) => p.trim().isNotEmpty).toList();
    return out.isEmpty ? [text] : out;
  }

  /// `y'(0) = 3` as (1, 0, 3)
  static (int, SymExpr, SymExpr)? _startingValue(String text, String f) {
    final m = RegExp("^\\s*$f('{0,2})\\s*\\(([^()=]+(?:\\([^()=]*\\))?)\\)\\s*=([^=]+)\$")
        .firstMatch(text);
    if (m == null) return null;
    final at = SymbolicCalculus.read(m[2]!), value = SymbolicCalculus.read(m[3]!);
    return at == null || value == null ? null : (m[1]!.length, at, value);
  }

  // === Starting values =====================================================

  static const _names = ['C1', 'C2'];

  static SymExpr _put(SymExpr e, String name, SymExpr value) =>
      exact(mapTree(e, (p) => p is SymSym && p.name == name ? value : p));

  /// [e] with `sin(π/2)`, `cos(0)` and their like as numbers.
  static SymExpr exact(SymExpr e) => tidyTree(mapTree(tidyTree(e), (p) {
        if (p is! SymCall || p.args.length != 1) return p;
        final v = SymbolicCalculus.value(p.args.single);
        if (v == null) return p;
        if (const {'sin', 'cos', 'tan'}.contains(p.name)) {
          final turns = v / (math.pi / 2);
          if ((turns - turns.round()).abs() > 1e-12 || turns.abs() > 1e6) return p;
          final quarter = turns.round() % 4;
          return switch (p.name) {
            'sin' => symInt(const [0, 1, 0, -1][quarter]),
            'cos' => symInt(const [1, 0, -1, 0][quarter]),
            _ => quarter.isEven ? SymNum.zero : p,
          };
        }
        if (v.abs() < 1e-15) {
          if (const {'asin', 'atan', 'sinh', 'tanh'}.contains(p.name)) {
            return SymNum.zero;
          }
          if (p.name == 'cosh') return SymNum.one;
        }
        if (p.name == 'ln' && (v - 1).abs() < 1e-15) return SymNum.zero;
        return p;
      }));

  static String? _withValues(String answer, List<(int, SymExpr, SymExpr)> values) {
    final sides = answer.split(' = ');
    if (sides.length != 2) return null;
    final left = SymbolicCalculus.read(sides[0]);
    final right = SymbolicCalculus.read(sides[1]);
    if (left == null || right == null) return null;
    final constants = [
      for (final c in _names)
        if (containsSymbol(right, c) || containsSymbol(left, c)) c
    ];
    if (constants.length != values.length) return null;
    try {
      final fixed = left is SymSym
          ? _explicit(right, constants, values)
          : _implicit(left, right, constants, values);
      return fixed;
    } on SymbolicException {
      return null;
    }
  }

  static String? _explicit(SymExpr right, List<String> constants,
      List<(int, SymExpr, SymExpr)> values) {
    // Every condition as `… = 0` in the constants
    final rows = <SymExpr>[];
    for (final (order, at, value) in values) {
      var e = right;
      for (var i = 0; i < order; i++) {
        final next = SymbolicCalculus.derivative(e, 'x');
        if (next == null) return null;
        e = next;
      }
      rows.add(symAdd([_put(e, 'x', at), symNeg(value)]));
    }
    final found = constants.length == 1
        ? _single(rows.single, constants.single)
        : _pair(rows, constants);
    if (found == null) return null;
    for (final candidate in found) {
      var solution = right;
      for (var i = 0; i < constants.length; i++) {
        solution = _put(solution, constants[i], candidate[i]);
      }
      if (_fits(solution, values)) {
        return 'y = ${SymbolicCalculus.show(SymbolicCalculus.shortest([
              solution,
              SymbolicCalculus.expand(solution)
            ]))}';
      }
    }
    return null;
  }

  /// Whether [solution] takes the given values.
  static bool _fits(SymExpr solution, List<(int, SymExpr, SymExpr)> values) {
    final others = _letterValues([solution, for (final v in values) v.$3]);
    double? y(double x) =>
        SymbolicCalculus.value(solution, {...others, 'x': x});
    for (final (order, at, value) in values) {
      final x = SymbolicCalculus.value(at, others);
      final wanted = SymbolicCalculus.value(value, others);
      if (x == null || wanted == null) return false;
      const h = 1e-4;
      double? got;
      if (order == 0) {
        got = y(x);
      } else {
        final up = y(x + h), down = y(x - h);
        got = up == null || down == null ? null : (up - down) / (2 * h);
      }
      if (got == null || !got.isFinite) return false;
      if ((got - wanted).abs() >
          (order == 0 ? 1e-9 : 1e-4) * math.max(1, wanted.abs())) {
        return false;
      }
    }
    return true;
  }

  static List<List<SymExpr>>? _single(SymExpr row, String c) {
    final slope = SymbolicCalculus.derivative(row, c);
    if (slope != null && !containsSymbol(tidyTree(slope), c)) {
      final s = tidyTree(slope);
      if (s is SymNum && s.isZero) return null;
      return [
        [exact(symDiv(symNeg(_put(row, c, SymNum.zero)), s))]
      ];
    }
    return [
      for (final e in _isolate(row, SymNum.zero, c)) [exact(e)]
    ];
  }

  static List<List<SymExpr>>? _pair(List<SymExpr> rows, List<String> names) {
    final m = <List<SymExpr>>[];
    for (final row in rows) {
      final line = <SymExpr>[];
      for (final c in names) {
        final d = SymbolicCalculus.derivative(row, c);
        final t = d == null ? null : tidyTree(SymbolicCalculus.expand(d));
        if (t == null || names.any((n) => containsSymbol(t, n))) return null;
        line.add(exact(t));
      }
      line.add(exact(symNeg(
          _put(_put(row, names[0], SymNum.zero), names[1], SymNum.zero))));
      m.add(line);
    }
    SymExpr det(int i, int j) => exact(SymbolicCalculus.expand(symAdd([
          symMul([m[0][i], m[1][j]]),
          symNeg(symMul([m[0][j], m[1][i]]))
        ])));
    final d = det(0, 1);
    if (d is SymNum && d.isZero) return null;
    return [
      [exact(symDiv(det(2, 1), d)), exact(symDiv(det(0, 2), d))]
    ];
  }

  /// What [c] is where [e] is [target], if it stands in one place only.
  static Iterable<SymExpr> _isolate(SymExpr e, SymExpr target, String c) sync* {
    switch (e) {
      case SymSym(:final name):
        if (name == c) yield target;
      case SymAdd(:final terms):
        final own = terms.where((t) => containsSymbol(t, c)).toList();
        if (own.length != 1) return;
        yield* _isolate(
            own.single,
            symAdd([target, for (final t in terms) if (t != own.single) symNeg(t)]),
            c);
      case SymMul(:final factors):
        final own = factors.where((t) => containsSymbol(t, c)).toList();
        if (own.length != 1) return;
        yield* _isolate(
            own.single,
            symMul([
              target,
              for (final t in factors)
                if (t != own.single) symPow(t, symInt(-1))
            ]),
            c);
      case SymPow(:final base, :final exponent):
        if (containsSymbol(exponent, c)) {
          if (containsSymbol(base, c)) return;
          yield* _isolate(exponent,
              symDiv(symCall('ln', target), symCall('ln', base)), c);
        } else {
          final root = symPow(target, symPow(exponent, symInt(-1)));
          yield* _isolate(base, root, c);
          yield* _isolate(base, symNeg(root), c);
        }
      case SymCall(:final name, args: [final u]):
        final back = const {
          'tan': 'atan', 'sin': 'asin', 'cos': 'acos', 'atan': 'tan', //
          'asin': 'sin', 'sinh': 'asinh', 'tanh': 'atanh',
        }[name];
        if (name == 'ln') {
          yield* _isolate(u, symExp(target), c);
        } else if (back != null) {
          yield* _isolate(u, symCall(back, target), c);
        }
      default:
        return;
    }
  }

  static String? _implicit(SymExpr left, SymExpr right, List<String> constants,
      List<(int, SymExpr, SymExpr)> values) {
    if (constants.length != 1 || values.single.$1 != 0) return null;
    final (_, at, value) = values.single;
    final c = constants.single;
    final difference = symAdd([right, symNeg(left)]);
    final there = _put(_put(difference, 'x', at), 'y', value);
    final found = _single(there, c);
    if (found == null || found.isEmpty) return null;
    final l = _put(left, c, found.first.single);
    final r = _put(right, c, found.first.single);
    // y² = … gives the root on the side of the starting value.
    if (l case SymPow(base: SymSym(name: 'y'), exponent: SymNum(:final value))
        when value == Rational.fromInt(2)) {
      for (final sign in [1, -1]) {
        final root = symMul([symInt(sign), symSqrt(r)]);
        if (_fits(root, values)) return 'y = ${SymbolicCalculus.show(root)}';
      }
    }
    return '${SymbolicCalculus.show(l)} = ${SymbolicCalculus.show(r)}';
  }

  static Map<String, double> _letterValues(Iterable<SymExpr> trees) {
    final names = {
      for (final t in trees)
        for (final p in partsOf(t))
          if (p is SymSym && !const {'x', 'y', 'e', 'pi', 'E'}.contains(p.name))
            p.name
    }.toList()
      ..sort();
    return {for (final (i, n) in names.indexed) n: 0.7 + 0.31 * i};
  }

  // === Letters as coefficients =============================================

  static String? _letterCoefficients(CalculatorEngine engine, String equation) {
    final sides = equation.split('=');
    if (sides.length > 2) return null;
    String slots(String s) =>
        s.replaceAll("y''", '(Dtwo)').replaceAll("y'", '(Done)');
    // Product signs where a slot or bracket stands beside a letter
    String products(String s) => slots(s).replaceAllMapped(
        RegExp(r'(?<=[0-9)])\s*(?=[A-Za-z(])|(?<=(?<![A-Za-z])[a-z])\s*(?=\()'),
        (_) => '*');
    final left = SymbolicCalculus.read(products(sides[0]));
    final right = sides.length == 1
        ? SymNum.zero as SymExpr
        : SymbolicCalculus.read(products(sides[1]));
    if (left == null || right == null) return null;
    try {
      final whole = symAdd([left, symNeg(right)]);
      final answer = containsSymbol(whole, 'Dtwo')
          ? _second(engine, whole)
          : _first(engine, whole);
      return answer != null && _solves(answer, whole)
          ? 'y = ${SymbolicCalculus.show(answer)}'
          : null;
    } on SymbolicException {
      return null;
    }
  }

  /// Whether y = [answer] fulfils [equation], tried in numbers.
  static bool _solves(SymExpr answer, SymExpr equation) {
    final first = SymbolicCalculus.derivative(answer, 'x');
    final second = first == null ? null : SymbolicCalculus.derivative(first, 'x');
    if (first == null || second == null) return false;
    final letters = _letterValues([answer, equation])
      ..remove('Done')
      ..remove('Dtwo');
    var agreed = 0;
    for (final c in [0.4, 1.7]) {
      for (final x in [0.23, 0.61, 1.37, 2.19]) {
        final at = {...letters, 'x': x, 'C1': c, 'C2': 0.9 * c};
        final y = SymbolicCalculus.value(answer, at);
        final d1 = SymbolicCalculus.value(first, at);
        final d2 = SymbolicCalculus.value(second, at);
        if ([y, d1, d2].any((v) => v == null || !v.isFinite)) continue;
        final rest = SymbolicCalculus.value(
            equation, {...at, 'y': y!, 'Done': d1!, 'Dtwo': d2!});
        if (rest == null || !rest.isFinite) continue;
        final size = [1.0, y.abs(), d1.abs(), d2.abs()].reduce(math.max);
        if (rest.abs() > 1e-7 * size * size) return false;
        agreed++;
      }
    }
    return agreed > 2;
  }

  static SymExpr? _coefficient(SymExpr whole, String name) {
    final d = SymbolicCalculus.derivative(whole, name);
    return d == null ? null : tidyTree(SymbolicCalculus.expand(d));
  }

  static bool _free(SymExpr e, List<String> names) =>
      !names.any((n) => containsSymbol(e, n));

  /// a·y'' + b·y' + c·y = 0 for letters, and resonance with a sine.
  static SymExpr? _second(CalculatorEngine engine, SymExpr whole) {
    final a = _coefficient(whole, 'Dtwo'), b = _coefficient(whole, 'Done');
    final c = _coefficient(whole, 'y');
    const all = ['x', 'y', 'Done', 'Dtwo'];
    if (a == null || b == null || c == null) return null;
    if (![a, b, c].every((e) => _free(e, all))) return null;
    var rest = whole;
    for (final n in ['Dtwo', 'Done', 'y']) {
      rest = _put(rest, n, SymNum.zero);
    }
    const x = SymSym('x');
    const c1 = SymSym('C1'), c2 = SymSym('C2');
    final p = symDiv(b, a), q = symDiv(c, a);
    SymExpr wave(String f, SymExpr w) => symCall(f, symMul([w, x]));
    SymExpr? homogeneous;
    SymExpr? frequency;
    if (p is SymNum && p.isZero) {
      final negative = _isNegative(q);
      // √(w²) is w: with -w the constants change their signs.
      final w = tidyTree(mapTree(symSqrt(negative ? symNeg(q) : q), (p) {
        if (p case SymPow(base: SymPow(:final base, exponent: SymNum(:final value)),
            exponent: SymNum(value: final outer))) {
          return SymPow(base, SymNum(value * outer));
        }
        return p;
      }));
      frequency = negative ? null : w;
      homogeneous = negative
          ? symAdd([
              symMul([c1, symExp(symMul([w, x]))]),
              symMul([c2, symExp(symNeg(symMul([w, x])))])
            ])
          : symAdd([
              symMul([c1, wave('cos', w)]),
              symMul([c2, wave('sin', w)])
            ]);
    }
    if (p is SymNum && p.isZero && q is SymNum && q.isZero) {
      // y'' = f(x)
      final once = _integral(engine, symNeg(symDiv(rest, a)));
      final twice = once == null ? null : _integral(engine, once);
      return twice == null ? null : symAdd([twice, symMul([c2, x]), c1]);
    }
    if (homogeneous == null) return null;
    if (rest is SymNum && rest.isZero) return homogeneous;
    if (frequency == null) return null;
    // y'' + w²·y = k·sin(w·x) has -k·x·cos(w·x)/2w, and k·cos(w·x) has
    // k·x·sin(w·x)/2w.
    final extra = <SymExpr>[];
    for (final t in rest is SymAdd ? rest.terms : [rest]) {
      final force = symNeg(symDiv(t, a));
      final call = partsOf(force).whereType<SymCall>().firstOrNull;
      if (call == null || call.name != 'sin' && call.name != 'cos') return null;
      final k = symDiv(force, call);
      final w = symDiv(call.args.single, x);
      if (!_free(k, all) || symAdd([w, symNeg(frequency)]).key != SymNum.zero.key) {
        return null;
      }
      final size = symDiv(symMul([k, x]), symMul([symInt(2), w]));
      extra.add(call.name == 'sin'
          ? symNeg(symMul([size, wave('cos', w)]))
          : symMul([size, wave('sin', w)]));
    }
    return symAdd([homogeneous, ...extra]);
  }

  static bool _isNegative(SymExpr e) => switch (e) {
        SymNum(:final value) => value.sign < 0,
        SymMul(:final factors) =>
          factors.any((f) => f is SymNum && f.value.sign < 0),
        _ => false,
      };

  static SymExpr? _integral(CalculatorEngine engine, SymExpr e) {
    if (e is SymNum && e.isZero) return e;
    if (!containsSymbol(e, 'x')) return symMul([e, const SymSym('x')]);
    final source = SymbolicCalculus.show(e);
    final found = SymbolicIntegral.integrate(source, 'x');
    if (found != null) return SymbolicCalculus.read(found);
    final own = engine.integrateForOde(source, 'x');
    return own.startsWith('Error')
        ? null
        : SymbolicCalculus.read(own.replaceFirst(RegExp(r' \+ C$'), ''));
  }

  /// `e^u` with `e^(n·ln|v|)` as `vⁿ`: the constant in front takes the sign.
  static SymExpr _exp(SymExpr u) => tidyTree(symMul([
        for (final t in u is SymAdd ? u.terms : [u])
          tidyTree(SymPow(
              eulerE,
              mapTree(
                  t,
                  (p) => switch (p) {
                        SymCall(name: 'ln', args: [SymCall(name: 'abs', :final args)]) =>
                          SymCall('ln', args),
                        _ => p,
                      })))
      ]));

  static SymExpr? _first(CalculatorEngine engine, SymExpr whole) {
    final p = _coefficient(whole, 'Done');
    if (p == null || !_free(p, ['Done']) || p is SymNum && p.isZero) return null;
    final g = tidyTree(
        symDiv(symNeg(_put(whole, 'Done', SymNum.zero)), p)); // y' = g
    const c1 = SymSym('C1'), y = SymSym('y');

    // y' = a·y + b
    final a = _coefficient(g, 'y');
    if (a != null && _free(a, ['y'])) {
      final b = _put(g, 'y', SymNum.zero);
      final inner = _integral(engine, a);
      if (inner == null) return null;
      final growth = _exp(inner);
      if (b is SymNum && b.isZero) return symMul([c1, growth]);
      if (!containsSymbol(a, 'x') && !containsSymbol(b, 'x')) {
        return symAdd([symMul([c1, growth]), symNeg(symDiv(b, a))]);
      }
      final forced = _integral(
          engine, SymbolicCalculus.expand(symMul([b, _exp(symNeg(inner))])));
      if (forced == null) return null;
      return symAdd([
        symMul([c1, growth]),
        SymbolicCalculus.expand(symMul([growth, forced]))
      ]);
    }

    // y' = f(x)·h(y)
    final flat = g is SymAdd ? SymbolicCalculus.together(g) : g;
    final outer = <SymExpr>[], inner = <SymExpr>[];
    for (final f in _factors(flat)) {
      if (!containsSymbol(f, 'y')) {
        outer.add(f);
      } else if (!containsSymbol(f, 'x')) {
        inner.add(f);
      } else {
        return null;
      }
    }
    final h = symMul(inner.isEmpty ? [SymNum.one] : inner);
    final time = _integral(engine, symMul(outer.isEmpty ? [SymNum.one] : outer));
    if (time == null) return null;

    // h = a·y + b·y²: y = 1/(C1·e^(-a·t) - b/a)
    // h = c + b·y²:   y = √(c/b)·tan(√(b·c)·(t + C1))
    final wide = SymbolicCalculus.expand(h);
    final slope = _coefficient(wide, 'y');
    final bend = slope == null ? null : _coefficient(slope, 'y');
    if (slope != null && bend != null && _free(bend, ['y'])) {
      final square = symDiv(bend, symInt(2));
      final line = _put(slope, 'y', SymNum.zero);
      final rest = _put(wide, 'y', SymNum.zero);
      if (rest is SymNum && rest.isZero && !(line is SymNum && line.isZero)) {
        return symPow(
            symAdd([
              symMul([c1, _exp(symNeg(symMul([line, time])))]),
              symNeg(symDiv(square, line))
            ]),
            symInt(-1));
      }
      if (line is SymNum && line.isZero && !_isNegative(symDiv(rest, square))) {
        return symMul([
          symSqrt(symDiv(rest, square)),
          symCall(
              'tan',
              symAdd([
                symMul([symSqrt(symMul([rest, square])), time]),
                c1
              ]))
        ]);
      }
    }
    // Anything else whose ∫dy/h can be turned round
    final over = _put(symPow(h, symInt(-1)), 'y', const SymSym('x'));
    final sum = _integral(engine, tidyTree(over));
    if (sum == null) return null;
    final side = tidyTree(mapTree(
        sum, (p) => p is SymSym && p.name == 'x' ? y : p));
    for (final candidate in _isolate(side, symAdd([time, c1]), 'y')) {
      final answer = tidyTree(candidate);
      if (_solves(answer, whole)) return answer;
    }
    return null;
  }

  static List<SymExpr> _factors(SymExpr e) => [
        for (final f in e is SymMul ? e.factors : [e])
          // e^(x - y) = e^x·e^(-y)
          if (f case SymPow(:final base, exponent: SymAdd(:final terms)))
            for (final t in terms) symPow(base, t)
          else
            f
      ];
}
