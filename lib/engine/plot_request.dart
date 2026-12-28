// lib/engine/plot_request.dart
//
// `plot x^2` in the calculator: what is drawn, and from where to where.

import 'graph_expression.dart';
import 'symbolic_expr.dart' show kKnownFunctions;

typedef PlotRequest = ({List<String> plots, double? from, double? to});

final _verb = RegExp(
    r'^\s*(?:plot|graph|draw|sketch|zeichne|plotte|skizziere|trace|tracer|'
    r'dessine|dessiner|grafica|graficar|dibuja|dibujar)\b\s*',
    caseSensitive: false);
final _filler = RegExp(
    r'^(?:the|a|den|die|das|le|la|el|una?|une)?\s*'
    r'(?:graph|graphs|graphe|graphen|graphique|gráfica|function|funktion|'
    r'fonction|función|curve|kurve|courbe|curva)?\s*'
    r'(?:of|von|der|de|des)?\s+',
    caseSensitive: false);
const _number = r'[-−]?\s*(?:\d+(?:\.\d+)?|\.\d+)?\s*\*?\s*(?:pi|π)?';
// The pretty input writes `from-2 to 2`.
const _gap = r'(?:\s+|(?=[-−]))';
final _range = RegExp(
    '\\s+(?:from|for\\s+x\\s+from|between|von|zwischen|de|entre|desde)$_gap'
    '($_number)\\s+(?:to|and|bis|und|à|a|et|y|hasta)$_gap($_number)\\s*\$',
    caseSensitive: false);

double? _value(String text) {
  var s = text.replaceAll(RegExp(r'\s|\*'), '').replaceAll('−', '-');
  final pi = s.contains(RegExp('pi|π', caseSensitive: false));
  s = s.replaceAll(RegExp('pi|π', caseSensitive: false), '');
  if (pi && (s.isEmpty || s == '-')) s += '1';
  final n = double.tryParse(s);
  return n == null ? null : n * (pi ? 3.141592653589793 : 1);
}

/// Null unless [typed] asks for a graph.
///
/// [body] gives the formula behind `f(x)`, for functions of the calculator.
PlotRequest? readPlotRequest(String typed, {String? Function(String)? body}) {
  final verb = _verb.firstMatch(typed);
  if (verb == null) return null;
  var text = typed.substring(verb.end).trim();
  // `trace = 5`, `plot + 1`: a name as any other.
  if (text.isEmpty || RegExp(r'^[=+*/^,)]').hasMatch(text)) return null;
  // The sum of the diagonal, `trace([[1, 2], [3, 4]])`.
  if (verb[0]!.trim().toLowerCase() == 'trace' &&
      (text.startsWith('(') || !RegExp(r'(?<![A-Za-z])x').hasMatch(text))) {
    return null;
  }
  final filler = _filler.firstMatch(text);
  if (filler != null && filler[0]!.trim().isNotEmpty) {
    text = text.substring(filler.end);
  }
  double? from, to;
  final range = _range.firstMatch(text);
  if (range != null) {
    (from, to) = (_value(range[1]!), _value(range[2]!));
    if (from != null && to != null && from < to) {
      text = text.substring(0, range.start);
    } else {
      from = to = null;
    }
  }
  // `plot(x^2, x, -5, 5)`, `plot(x^2, -5, 5)`
  if (text.startsWith('(') && _closes(text)) {
    final inner = text.substring(1, text.length - 1);
    final parts = _split(inner);
    final last = parts.length >= 3
        ? (_value(parts[parts.length - 2]), _value(parts.last))
        : (null, null);
    if (last case (final double a, final double b) when a < b) {
      (from, to) = (a, b);
      final rest = parts.sublist(0, parts.length - 2);
      if (rest.length > 1 && RegExp(r'^\s*[a-z]\s*$').hasMatch(rest.last)) {
        rest.removeLast();
      }
      text = rest.join(',');
    } else if (GraphExpression.read(text).kind != GraphKind.points &&
        GraphExpression.read(text).kind != GraphKind.figure &&
        GraphExpression.read(text).kind != GraphKind.parametric) {
      text = inner;
    }
  }
  final whole = GraphExpression.read(text);
  final plots = whole.problem == null &&
          (whole.kind == GraphKind.points ||
              whole.kind == GraphKind.figure || whole.conditions.isNotEmpty)
      ? [text]
      : [
          for (final part in _split(text))
            for (final p in part.split(RegExp(
                r'\s+(?:and|und|et|y)\s+(?=\S)',
                caseSensitive: false)))
              if (p.trim().isNotEmpty) p.trim()
        ];
  return plots.isEmpty
      ? null
      : (
          plots: [
            for (final p in plots)
              switch (RegExp(r'^([A-Za-z]\w*)\s*(?:\(\s*x\s*\))?$')
                  .firstMatch(p)) {
                final m? => body?.call(m[1]!) ?? p,
                null => p,
              }
          ],
          from: from,
          to: to
        );
}

bool _closes(String s) {
  var depth = 0;
  for (var i = 0; i < s.length; i++) {
    if (s[i] == '(') depth++;
    if (s[i] == ')' && --depth == 0) return i == s.length - 1;
  }
  return false;
}

List<String> _split(String s) {
  final out = <String>[];
  var depth = 0, from = 0;
  for (var i = 0; i < s.length; i++) {
    if ('([{'.contains(s[i])) depth++;
    if (')]}'.contains(s[i])) depth--;
    if (depth == 0 && (s[i] == ',' || s[i] == ';')) {
      out.add(s.substring(from, i));
      from = i + 1;
    }
  }
  return out..add(s.substring(from));
}

final _x = RegExp(r'(?<![A-Za-z_])x(?![A-Za-z_(])');

final _constant = RegExp(r'^(?:[\d\s.+\-−*/^()π]|pi|sqrt)*\d(?:[\d\s.+\-−*/^()π]|pi|sqrt)*$');

/// Whether [text] is a formula in x, such as `sin(x)/x`, and with [letters]
/// also `a*x + b`
bool isCurve(String text, {bool letters = false}) {
  if (!_x.hasMatch(text) || text.contains(RegExp(r'[=<>≤≥{"\[;:]'))) return false;
  final read = GraphExpression.read(text);
  return read.problem == null && read.isFunction && (letters || read.parameters.isEmpty);
}

/// What a graph says about a calculation: the formula that was typed, both
/// sides of an equation, which meet at its solutions, or a formula that came
/// out. Empty if there is nothing to see.
List<String> curvesOf(String typed, String result) {
  final text = typed.trim();
  final defined = RegExp(r'^([A-Za-z]\w*)\s*\(\s*x\s*\)\s*:?=\s*([^=]+)$').firstMatch(text);
  // `sin(x) = 1/2` is an equation.
  if (defined != null && !kKnownFunctions.containsKey(defined[1])) {
    return [if (isCurve(defined[2]!)) defined[2]!.trim()];
  }
  final sides = text
      .replaceFirst(
          RegExp(r'^(?:solve|löse|résoudre|résous|resolver|resuelve)\s+(?!for\b)',
              caseSensitive: false),
          '')
      .split('=');
  if (sides.length == 2 && !text.contains(RegExp('[<>;:!]'))) {
    final both = [for (final side in sides) side.trim()];
    bool flat(String s) => _constant.hasMatch(s);
    if (!both.any((s) => s != 'x' && isCurve(s)) ||
        !both.every((s) => isCurve(s) || flat(s))) {
      return const [];
    }
    return [
      for (final side in both)
        if (!flat(side)) side else if (double.tryParse(side) != 0) 'y = $side',
    ];
  }
  // A number came out: x had a value.
  if (!_x.hasMatch(result)) return const [];
  if (isCurve(text)) return [text];
  final out = result.replaceFirst(RegExp(r'\s*\+\s*C$'), '');
  return [if (isCurve(out)) out];
}
