// lib/engine/comparison_evaluator.dart
//
// Truth values of comparisons between numbers, `Lt(2, 5)` or
// `And(Lt(2, 5), Not(Eq(1, 2)))`. The bridge of the web build knows none of
// these names.

import 'exact_constant.dart';
import 'numeric_fallback.dart';

abstract final class ComparisonEvaluator {
  static const _comparisons = {'Eq', 'Ne', 'Lt', 'Le', 'Gt', 'Ge'};
  static const _connectives = {'And', 'Or', 'Xor', 'Not'};

  /// Null for what is no comparison, or one that depends on a free variable.
  static bool? evaluate(String source) {
    var text = source.trim();
    if (text.length > 2000) return null;
    if (text == 'true' || text == 'True') return true;
    if (text == 'false' || text == 'False') return false;
    if (text.startsWith('(') && _closing(text, 0) == text.length - 1) {
      return evaluate(text.substring(1, text.length - 1));
    }
    final open = text.indexOf('(');
    if (open < 1 || _closing(text, open) != text.length - 1) return null;
    final name = text.substring(0, open).trim();
    final args = _arguments(text.substring(open + 1, text.length - 1));
    if (_comparisons.contains(name) && args.length == 2) {
      final order = _compare(args[0], args[1]);
      return switch ((name, order)) {
        (_, null) => null,
        ('Eq', final o?) => o == 0,
        ('Ne', final o?) => o != 0,
        ('Lt', final o?) => o < 0,
        ('Le', final o?) => o <= 0,
        ('Gt', final o?) => o > 0,
        (_, final o?) => o >= 0,
      };
    }
    if (!_connectives.contains(name)) return null;
    final values = [for (final a in args) evaluate(a)];
    if (values.contains(null)) return null;
    final known = values.cast<bool>();
    return switch (name) {
      'And' => known.every((v) => v),
      'Or' => known.any((v) => v),
      'Xor' => known.where((v) => v).length.isOdd,
      _ => known.length == 1 ? !known.single : null,
    };
  }

  /// The sign of `a - b`: exact for fractions and decimals, so that
  /// `0.1 + 0.2 == 0.3` holds. Rounded values count as equal in the last digits.
  static int? _compare(String a, String b) {
    final exact =
        ExactConstantEvaluator.evaluate('($a) - ($b)', decimalInput: true);
    if (exact != null && RegExp(r'^-?\d+(?:/\d+)?$').hasMatch(exact)) {
      return exact == '0' ? 0 : (exact.startsWith('-') ? -1 : 1);
    }
    final x = NumericFallbackEvaluator.evalNumeric(a, const {});
    final y = NumericFallbackEvaluator.evalNumeric(b, const {});
    if (x == null || y == null || x.isNaN || y.isNaN) return null;
    if (x == y) return 0;
    if (x.isInfinite || y.isInfinite) return x < y ? -1 : 1;
    final size = x.abs() > y.abs() ? x.abs() : y.abs();
    if ((x - y).abs() <= 1e-14 * size) return 0;
    return x < y ? -1 : 1;
  }

  static int _closing(String s, int open) {
    var depth = 0;
    for (var i = open; i < s.length; i++) {
      if (s[i] == '(') depth++;
      if (s[i] == ')' && --depth == 0) return i;
    }
    return -1;
  }

  static List<String> _arguments(String s) {
    final out = <String>[];
    var depth = 0, from = 0;
    for (var i = 0; i < s.length; i++) {
      if ('([{'.contains(s[i])) depth++;
      if (')]}'.contains(s[i])) depth--;
      if (s[i] == ',' && depth == 0) {
        out.add(s.substring(from, i).trim());
        from = i + 1;
      }
    }
    return out..add(s.substring(from).trim());
  }
}
