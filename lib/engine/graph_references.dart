// lib/engine/graph_references.dart
//
// One line of the graph in another: with `f(x) = x^2` there are `f(x - 3)`,
// `f'(x)`, `(a, f(a))` and `Y1 + Y2`. They are written out before anything is
// drawn, so that nothing else has to know of them.

import 'graph_expression.dart';
import 'graph_tools.dart' show lineText;
import 'numeric_fallback.dart';
import 'symbolic_calculus.dart';

class GraphReferences {
  /// [functions] by slot, [parameters] with the sliders of each.
  GraphReferences(this.functions, this.parameters) {
    for (final (i, text) in functions.indexed) {
      if (text.trim().isEmpty) continue;
      _slots['Y${i + 1}'] = i;
      final name = nameOf(text);
      if (name != null) _slots.putIfAbsent(name, () => i);
    }
  }

  final List<String> functions;
  final Map<int, Map<String, double>> parameters;
  final _slots = <String, int>{};
  final _bodies = <int, String?>{};

  static final _definition =
      RegExp(r'^\s*([A-Za-z]\w{0,2})\s*\(\s*([xtuszn])\s*\)\s*=(?!=)');
  static final _taken = RegExp(r'^(?:x|y|t|r|e|i|E|pi|Y\d*|theta)$');

  /// `f` of `f(x) = x^2`
  static String? nameOf(String text) {
    final name = _definition.firstMatch(text)?[1];
    return name == null || _taken.hasMatch(name) || GraphExpression.isFunctionName(name)
        ? null
        : name;
  }

  static final _call = RegExp(r"(?<![A-Za-z_.])([A-Za-z]\w*)(['′’]*)");

  /// [text] with the functions it mentions written out. One that is not there,
  /// or that needs itself, is left as it is.
  String expand(String text, {int? slot}) =>
      _expand(text, {if (slot != null) slot});

  /// Names of functions in [expanded] that there are none of.
  static List<String> missing(String expanded) {
    final rest = expanded.substring(_definition.firstMatch(expanded)?.end ?? 0);
    return {
      for (final m in RegExp(r"(?<![A-Za-z_\d])([fgh])['′’]*\s*\(|(?<![A-Za-z_\d])([fgh])['′’]+|(?<![A-Za-z_\d])(Y\d+)(?!\d)")
          .allMatches(rest))
        m[1] ?? m[2] ?? m[3]!
    }.toList();
  }

  String _expand(String text, Set<int> within) {
    final from = _definition.firstMatch(text)?.end ?? 0;
    final rest = text.substring(from);
    final out = StringBuffer(text.substring(0, from));
    var done = 0;
    for (final m in _call.allMatches(rest)) {
      if (m.start < done) continue;
      final slot = _slots[m[1]];
      if (slot == null) continue;
      var end = m.end;
      var argument = 'x';
      final open = RegExp(r'\s*\(').matchAsPrefix(rest, m.end);
      if (open != null) {
        var depth = 1;
        end = open.end;
        while (end < rest.length && depth > 0) {
          if (rest[end] == '(') depth++;
          if (rest[end] == ')') depth--;
          end++;
        }
        if (depth > 0) continue;
        argument = _expand(rest.substring(open.end, end - 1), within);
      }
      final body = within.contains(slot) ? null : _body(slot, {...within, slot});
      if (body == null) continue;
      final slope = _derived(body, m[2]!.length);
      out
        ..write(rest.substring(done, m.start))
        ..write('(${put(slope, argument)})');
      done = end;
    }
    if (done == 0) return text;
    out.write(rest.substring(done));
    return '$out';
  }

  String? _body(int slot, Set<int> within) {
    // What is found on the way around a circle says nothing about others.
    if (within.length == 1 && _bodies.containsKey(slot)) return _bodies[slot];
    final read = GraphExpression.read(_expand(functions[slot], within));
    final body = read.problem != null || !read.isFunction
        ? null
        : read.withValues(parameters[slot] ?? const {}).parts.single;
    if (within.length == 1) _bodies[slot] = body;
    return body;
  }

  static final _x = RegExp(r'(?<![A-Za-z_])x(?![A-Za-z_\d(])');

  /// [body] with [argument] for x
  static String put(String body, String argument) =>
      argument.trim() == 'x' ? body : body.replaceAll(_x, '($argument)');

  static String _derived(String body, int times) {
    for (var i = 0; i < times; i++) {
      final tree = SymbolicCalculus.read(body);
      final slope = tree == null ? null : SymbolicCalculus.derivative(tree, 'x');
      const h = '0.0001';
      body = slope != null
          ? SymbolicCalculus.show(slope)
          : '((${put(body, 'x + $h')}) - (${put(body, 'x - $h')}))/(2*$h)';
    }
    return body;
  }

  static final _tangent = RegExp(
      r'^\s*(?:y\s*=\s*)?(?:the\s+|die\s+|la\s+)?(?:(tangente?)|normale?)(?:\s+line)?\s+(?:to|of|an|von|à|de|a)\s+(?:the\s+)?(.+?)'
      r'\s+(?:at|in|bei|en|when|for|für)\s+(?:x\s*=\s*)?(\S.*?)\s*$',
      caseSensitive: false);

  /// `tangent to f at 1` as `f(1) + f'(1)*(x - 1)`. Everything else stays.
  String readTangent(String typed) {
    final m = _tangent.firstMatch(typed);
    if (m == null) return typed;
    final at = m[3]!;
    final target = m[2]!.replaceFirst(RegExp(r'\s*\(\s*x\s*\)$'), '');
    final String value, slope;
    if (_slots.containsKey(target)) {
      value = '$target($at)';
      slope = "$target'($at)";
    } else {
      final read = GraphExpression.read(expand(m[2]!));
      if (read.problem != null || !read.isFunction) return typed;
      final body = read.parts.single;
      value = '(${put(body, at)})';
      slope = '(${put(_derived(body, 1), at)})';
      final (v, d, x) = (_number(value), _number(slope), _number(at));
      if (v != null && d != null && x != null && (m[1] != null || d != 0)) {
        return lineText(m[1] != null ? d : -1 / d, x, v);
      }
    }
    final from = RegExp(r'^[\w.]+$').hasMatch(at) ? 'x - $at' : 'x - ($at)';
    return m[1] != null
        ? '$value + $slope*($from)'
        : '$value - ($from)/$slope';
  }

  static double? _number(String text) {
    final v = NumericFallbackEvaluator.evalNumeric(GraphExpression.formula(text));
    return v != null && v.isFinite ? v : null;
  }
}
