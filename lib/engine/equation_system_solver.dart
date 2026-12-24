// lib/engine/equation_system_solver.dart
//
// Systems of equations that are not linear, `x^2 + y^2 = 25, x + y = 7`, by
// substitution: one equation gives one unknown, which leaves a smaller system.

import 'cas_result_format.dart';
import 'exact_constant.dart';
import 'numeric_fallback.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';

abstract final class EquationSystemSolver {
  /// All real solutions, each with a value for every one of [symbols], and
  /// whether they are exact. Null if no equation can be solved for an unknown.
  ///
  /// [solve] is the solver of one equation, which answers `x = {1, 2}`.
  static ({List<List<String>> solutions, bool exact})? solve(
      List<String> equations,
      List<String> symbols,
      String Function(String equation, String symbol) solve) {
    if (symbols.length < 2 ||
        symbols.length > 4 ||
        equations.length < symbols.length ||
        equations.length > 6) {
      return null;
    }
    final sides = <SymExpr>[];
    for (final equation in equations) {
      final parts = equation.split('=');
      if (parts.length > 2) return null;
      final tree = SymbolicCalculus.read(
          parts.length == 1 ? equation : '(${parts[0]}) - (${parts[1]})');
      if (tree == null) return null;
      sides.add(tree);
    }
    final search = _Search(solve);
    final found = search.run(sides, symbols);
    if (found == null) return null;

    // Substitution can bring in values that solve no equation, such as those
    // of a squared root. Each one is tried in the original equations.
    final solutions = <List<String>>[];
    for (final values in found) {
      final at = {
        for (final s in symbols)
          s: NumericFallbackEvaluator.evalNumeric(values[s]!)
      };
      if (at.values.any((v) => v == null || !v.isFinite)) return null;
      final point = at.cast<String, double>();
      final holds = sides.every((side) {
        final terms = side is SymAdd ? side.terms : [side];
        var sum = 0.0, size = 1.0;
        for (final term in terms) {
          final v = NumericFallbackEvaluator.evalNumeric(
              SymbolicCalculus.show(term), point);
          if (v == null || !v.isFinite) return false;
          sum += v;
          size += v.abs();
        }
        return sum.abs() <= 1e-8 * size;
      });
      if (!holds) continue;
      final row = [for (final s in symbols) values[s]!];
      if (!solutions.any((r) => r.join('|') == row.join('|'))) {
        solutions.add(row);
      }
    }
    double at(String v) => NumericFallbackEvaluator.evalNumeric(v)!;
    solutions.sort((a, b) {
      for (var i = 0; i < a.length; i++) {
        final difference = at(a[i]) - at(b[i]);
        if (difference.abs() > 1e-9) return difference.sign.toInt();
      }
      return 0;
    });
    return (solutions: solutions, exact: search.exact);
  }
}

class _Search {
  final String Function(String equation, String symbol) solveOne;
  _Search(this.solveOne);
  bool exact = true;

  List<Map<String, String>>? run(List<SymExpr> sides, List<String> symbols) {
    if (symbols.length == 1) {
      final values = _values(sides.first, symbols.single);
      return values == null
          ? null
          : [
              for (final v in values) {symbols.single: v}
            ];
    }
    for (final symbol in symbols.reversed) {
      for (final side in sides) {
        final value = _isolated(side, symbol);
        if (value == null) continue;
        final others = [
          for (final other in sides)
            if (!identical(other, side))
              SymbolicCalculus.expand(symAdd([_put(other, symbol, value)]))
        ];
        final rest = [for (final s in symbols) if (s != symbol) s];
        // Each equation left has to say something about what is left.
        if (others.any((o) => !rest.any((s) => containsSymbol(o, s)))) continue;
        final found = run(others, rest);
        if (found == null) continue;
        final out = <Map<String, String>>[];
        for (final values in found) {
          final own = _at(value, values);
          if (own != null) out.add({...values, symbol: own});
        }
        return out;
      }
    }
    return null;
  }

  /// `y` in `x + 2·y - 7`: `(7 - x)/2`. Null unless [symbol] occurs once, to
  /// the first power and with a number before it.
  static SymExpr? _isolated(SymExpr side, String symbol) {
    final terms = SymbolicCalculus.expand(side);
    final all = terms is SymAdd ? terms.terms : [terms];
    final own = [for (final t in all) if (containsSymbol(t, symbol)) t];
    if (own.length != 1) return null;
    final factor = switch (own.single) {
      SymSym() => SymNum.one,
      SymMul(factors: [final SymNum n, SymSym()]) => n,
      _ => null,
    };
    if (factor == null) return null;
    return symDiv(
        symNeg(symAdd([for (final t in all) if (!identical(t, own.single)) t])),
        factor);
  }

  static SymExpr _put(SymExpr e, String symbol, SymExpr value) =>
      mapTree(e, (p) => p is SymSym && p.name == symbol ? value : p);

  /// [value] with numbers for the unknowns.
  String? _at(SymExpr value, Map<String, String> values) {
    var tree = value;
    for (final MapEntry(:key, value: text) in values.entries) {
      final v = SymbolicCalculus.read(text);
      if (v == null) return null;
      tree = _put(tree, key, v);
    }
    final rational = ExactConstantEvaluator.evaluate(SymbolicCalculus.show(tree));
    final shown = rational != null &&
            RegExp(r'^-?\d+(?:/\d+)?$').hasMatch(rational)
        ? rational
        : canonicalizeCasResult(SymbolicCalculus.show(
            SymbolicCalculus.expand(tidyTree(tree))));
    if (exact) return shown;
    final number = NumericFallbackEvaluator.evalNumeric(shown);
    return number == null ? null : _digits(number);
  }

  static String _digits(double x) {
    final text = (x.abs() < 1e-13 ? 0.0 : x).toStringAsPrecision(12);
    return text.contains('e') || !text.contains('.')
        ? text
        : text
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
  }

  List<String>? _values(SymExpr side, String symbol) {
    final result = solveOne(SymbolicCalculus.show(side), symbol);
    if (result.startsWith('Error') || result.endsWith('…}')) return null;
    if (result.contains('(no ')) return const [];
    final m = RegExp(r'^\w+ (=|≈) (.+)$').firstMatch(result);
    if (m == null) return null;
    if (m[1] == '≈') exact = false;
    var list = m[2]!;
    if (list.startsWith('{')) list = list.substring(1, list.length - 1);
    final out = <String>[];
    var depth = 0, from = 0;
    for (var i = 0; i <= list.length; i++) {
      final c = i == list.length ? ',' : list[i];
      if (c == '(') depth++;
      if (c == ')') depth--;
      if (c != ',' || depth != 0) continue;
      final value = list.substring(from, i).trim();
      from = i + 1;
      // Only real solutions; `pi*n` stands for many.
      if (RegExp(r'\b[Ii]\b|\d[Ii]\b').hasMatch(value)) continue;
      if (NumericFallbackEvaluator.evalNumeric(value) == null) return null;
      out.add(canonicalizeCasResult(value));
    }
    return out;
  }
}
