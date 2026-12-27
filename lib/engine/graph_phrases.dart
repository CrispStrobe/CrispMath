// lib/engine/graph_phrases.dart
//
// What is more than a formula: functions in pieces, slope fields, data as a
// histogram or box plot, lines and parabolas by what they go through, and
// several curves in one line.

part of 'graph_expression.dart';

/// `y = ` or `f(x) = ` before [typed], and the rest
(String, String) _headed(String typed) {
  final m = RegExp(r"^\s*(?:y|Y\d+|[A-Za-z]\w{0,2}\s*\(\s*x\s*\))\s*=(?!=)\s*")
      .firstMatch(typed);
  return m == null ? ('', typed.trim()) : (m[0]!, typed.substring(m.end).trim());
}

final _otherwise = RegExp(r'^(?:else|otherwise|sonst|ansonsten|sinon|si no|autrement)\s*:?\s+(.+)$',
    caseSensitive: false);
final _when = RegExp(r'^(.*\S)\s+(?:for|if|when|für|falls|wenn|pour|si|para)\s+(\S.*)$',
    caseSensitive: false);

/// `{x < 0: -x, x >= 0: x^2}`, `if(x < 0, -x, x^2)`, `-x for x < 0, x^2 for
/// x >= 0` and `-x if x < 0 else x^2`.
GraphExpression? _pieces(String typed) {
  final body = GraphExpression._symbols(_headed(typed).$2);
  final cases = <(String, String)>[];
  String? rest;

  final braces = RegExp(r'^\{([^{}]*:[^{}]*)\}$').firstMatch(body);
  final call = RegExp(r'^(?:if|wenn|si|when)\s*\((.*)\)$', caseSensitive: false).firstMatch(body);
  final python = RegExp(r'^(.*\S)\s+if\s+(\S.*?)\s+else\s+(\S.*)$').firstMatch(body);
  if (braces != null) {
    final items = GraphExpression._split(braces[1]!, RegExp('[,;]'));
    for (final (i, item) in items.indexed) {
      final sides = GraphExpression._split(item, RegExp(':'));
      if (sides.length == 2) {
        cases.add((sides[0], sides[1]));
      } else if (i == items.length - 1 && sides.length == 1) {
        rest = item;
      } else {
        return null;
      }
    }
  } else if (call != null && GraphExpression._depth(call[1]!) == 0) {
    final items = GraphExpression._split(call[1]!, RegExp('[,;]'));
    if (items.length < 2 || items.length > 3) return null;
    cases.add((items[0], items[1]));
    if (items.length == 3) rest = items[2];
  } else if (python != null) {
    cases.add((python[2]!, python[1]!));
    rest = python[3];
  } else {
    final items = GraphExpression._split(body, RegExp('[,;]'));
    if (items.length < 2) return null;
    for (final (i, item) in items.indexed) {
      final last = i == items.length - 1 ? _otherwise.firstMatch(item.trim()) : null;
      final m = last == null ? _when.firstMatch(item.trim()) : null;
      if (last != null) {
        rest = last[1];
      } else if (m != null && m[2]!.contains(RegExp('[<>]'))) {
        cases.add((m[2]!, m[1]!));
      } else {
        return null;
      }
    }
  }

  // Within a piece there can be pieces.
  GraphExpression? value(String text) {
    final read = GraphExpression.read(text);
    return read.problem == null && read.isFunction && read.conditions.isEmpty
        ? read
        : null;
  }

  final formula = <String>[], shown = <String>[];
  for (final (limit, then) in cases) {
    final limits = _limit(limit), read = value(then);
    if (limits == null || read == null) {
      return GraphExpression._wrong(GraphProblem.unreadable);
    }
    formula
      ..add(limits)
      ..add(read.parts.single);
    final plain = limit.trim().replaceAllMapped(
        RegExp(r'\s*(<=|>=|[<>=])\s*'), (m) => ' ${m[1]} ');
    shown.add('$plain: ${then.trim()}');
  }
  if (rest != null) {
    final read = value(rest);
    if (read == null) return GraphExpression._wrong(GraphProblem.unreadable);
    formula.add(read.parts.single);
    shown.add(rest.trim());
  }
  return GraphExpression._(
      GraphKind.function, ['piecewise(${formula.join(', ')})'],
      spelled: '{${shown.join(', ')}}');
}

/// The formula that is 1 where [when] holds, else 0
String? _limit(String when) {
  final parts = GraphExpression._either.hasMatch(when)
      ? [when]
      : when.split(GraphExpression._both);
  final all = <String>[];
  for (final part in parts) {
    final limits = GraphExpression._conditions(part);
    final sides = GraphExpression._split(part, RegExp('=='));
    final same = sides.length == 2 ? sides : GraphExpression._split(part, RegExp('='));
    if (limits != null) {
      all.add(_holds(limits));
    } else if (same.length == 2 && same.every((s) => s.trim().isNotEmpty)) {
      all.add('equal((${GraphExpression.formula(same[0])}) - (${GraphExpression.formula(same[1])}))');
    } else {
      return null;
    }
  }
  return all.length == 1 ? all.single : 'min(${all.join(', ')})';
}

/// 1 where all of [limits] hold, else 0
String _holds(List<GraphCondition> limits) {
  final all = [
    for (final c in limits)
      c.any.isEmpty
          ? '${c.strict ? 'above' : 'least'}(${c.formula})'
          : 'max(${[for (final one in c.any) _holds(one)].join(', ')})'
  ];
  return all.length == 1 ? all.single : 'min(${all.join(', ')})';
}

/// `y' = x - y`, also with a start: `y(0) = 1` or `through (0, 1)`.
GraphExpression? _slopes(String typed) {
  final text = GraphExpression._dotted(GraphExpression._symbols(typed.trim()));
  final m = RegExp(r"^(?:y\s*'(?:\s*\(\s*x\s*\))?|d\s*y\s*/\s*d\s*x)\s*=(?!=)\s*(.+)$").firstMatch(text);
  if (m == null) return null;
  var rest = m[1]!;
  final starts = <(String, String)>[], shown = <String>[];
  final through = RegExp(
          r'^(.*?\S)\s*,?\s+(?:through|durch|par|por|with|mit|avec|con)\s+(\S.*)$',
          caseSensitive: false)
      .firstMatch(rest);
  final items = GraphExpression._split(through?[1] ?? rest, RegExp('[,;]'));
  rest = items.first;
  for (final item in [
    ...items.skip(1),
    if (through != null) ...GraphExpression._split(through[2]!, RegExp('[,;]'))
  ]) {
    final value = RegExp(r'^\s*y\s*\((.+)\)\s*=\s*(.+?)\s*$').firstMatch(item);
    final name = RegExp(r'^\s*((?!Y\d)[A-Z]\d?)\s*$').firstMatch(item)?[1];
    if (value != null) {
      starts.add((GraphExpression.formula(value[1]!), GraphExpression.formula(value[2]!)));
      shown.add('y(${value[1]!.trim()}) = ${value[2]}');
    } else if (name != null) {
      starts.add(('${name}_x', '${name}_y'));
      shown.add('y($name.x) = $name.y');
    } else if (GraphExpression._points(item) case [final (String, String) p]) {
      starts.add((GraphExpression.formula(p.$1), GraphExpression.formula(p.$2)));
      shown.add('y(${p.$1.trim()}) = ${p.$2.trim()}');
    } else {
      return GraphExpression._wrong(GraphProblem.unreadable);
    }
  }
  final strange = unknownWords(readNotation(rest),
      (w) => GraphExpression._known(w) || kKnownFunctions.containsKey(w) || kKnownConstants.contains(w));
  // One word alone is no letter for a number.
  final alone = RegExp(r'^\s*[A-Za-z]{3,}\s*$').hasMatch(rest) && !GraphExpression._known(rest.trim());
  if (strange.isNotEmpty || alone) {
    return GraphExpression._wrong(GraphProblem.unknownWords, alone ? [rest.trim()] : strange);
  }
  if (GraphExpression._depth(rest) != 0 ||
      GraphExpression._gap.hasMatch(rest) ||
      rest.contains(RegExp("[<>='{}]|[-+*/^]\\s*\$")) ||
      starts.any((s) => GraphExpression._uses(s.$1, 'x') || GraphExpression._uses(s.$2, 'x'))) {
    return GraphExpression._wrong(GraphProblem.unreadable);
  }
  return GraphExpression._(GraphKind.slopes, [
    GraphExpression.formula(rest),
    for (final (x, y) in starts) ...[x, y]
  ], spelled: ["y' = ${rest.trim()}", ...shown].join(', '));
}

final _dataWord = RegExp(
    r'^\s*(?:(histogramme?|histograma?)|(box\s?-?plot|box and whisker|boîte à moustaches|diagrama de caja|kasten(?:grafik|diagramm)))\s*(?:of|von|de)?\s*[:=]?\s*(\S.*?)\s*$',
    caseSensitive: false);

/// Whether [typed] is a list, where `3 -4` are two numbers.
bool isGraphData(String typed) => _dataWord.hasMatch(typed);

/// `histogram(1, 2, 2, 3)`, `boxplot 3 5 8`
GraphExpression? _data(String typed) {
  final m = _dataWord.firstMatch(typed);
  if (m == null) return null;
  var list = m[3]!;
  while (RegExp(r'^[(\[{].*[)\]}]$').hasMatch(list)) {
    list = list.substring(1, list.length - 1).trim();
  }
  final items = [
    for (final s in list.split(RegExp(r'\s*[,;]\s*|\s+')))
      if (s.isNotEmpty) GraphExpression._symbols(s)
  ];
  if (items.isEmpty || items.any((s) => double.tryParse(s) == null)) {
    return GraphExpression._wrong(GraphProblem.unreadable);
  }
  final figure = m[1] != null ? GraphFigure.histogram : GraphFigure.boxplot;
  return GraphExpression._(GraphKind.figure, items,
      figure: figure, spelled: '${figure.name}(${items.join(', ')})');
}

const _place = r'\([^()]*(?:\([^()]*\)[^()]*)*\)|(?!Y\d)[A-Z]\d?(?![A-Za-z])';
final _lineBySlope = [
  RegExp('^(?:y\\s*=\\s*)?(?:the\\s+|die\\s+|la\\s+)?(?:straight\\s+)?(?:line|gerade|droite|recta)\\s+(?:through|durch|par|por|que pasa por|passant par)\\s+($_place)\\s*,?\\s*'
      r'(?:(?:with|mit|avec|con|de|and|und)\s+)?(?:the\s+|der\s+|la\s+)?(?:slope|gradient|steigung|pente|pendiente|m)\s*(?:of|von|de|=|:)?\s*(\S.*?)\s*$',
      caseSensitive: false),
  RegExp(r'^(?:(?:straight\s+)?(?:line|gerade|droite|recta)\s+)?(?:(?:with|mit|avec|con|de)\s+)?(?:slope|gradient|steigung|pente|pendiente)\s*(?:of|von|=|:)?\s*(\S.*?)\s*,?\s+(?:and\s+|und\s+)?(?:through|durch|par|por)\s+'
      '($_place)\\s*\$',
      caseSensitive: false),
];
final _parabola = RegExp(
    '^(?:the\\s+|die\\s+|la\\s+)?(?:parabola|parabel|parabole|parábola)\\s+(?:through|durch|par|por)\\s+(.+)\$',
    caseSensitive: false);
final _bell = RegExp(
    r'^(?:(?:y|f\s*\(\s*x\s*\))\s*=\s*)?(?:(?:normal|gauss(?:ian)?|normalverteilung|loi normale|distribución normal|distribucion normal)(?:\s+(?:distribution|curve|kurve))?|bell curve|glockenkurve|N(?=\s*\())\s*(.*?)\s*$',
    caseSensitive: false);

/// A line, a parabola or a bell curve that is given by its properties.
String? _described(String typed) {
  for (final (i, m) in [for (final r in _lineBySlope) r.firstMatch(typed)].indexed) {
    if (m == null) continue;
    final at = _placeOf(m[i == 0 ? 1 : 2]!), slope = m[i == 0 ? 2 : 1]!.trim();
    if (at == null || slope.contains(RegExp(r'[,;=<>]'))) return null;
    final (x, y) = at;
    final numbers = [for (final s in [slope, x, y]) _value(s)];
    String short(String s) => RegExp(r'^[\w.]+$').hasMatch(s) ? s : '($s)';
    return numbers.contains(null)
        ? '${short(slope)}*(x - ${short(x)}) + $y'
        : lineText(numbers[0]!, numbers[1]!, numbers[2]!);
  }
  if (_parabola.firstMatch(typed) case final m?) {
    final places = [
      for (final p in RegExp(_place).allMatches(m[1]!)) _placeOf(p[0]!)
    ];
    if (places.length != 3 || places.contains(null)) return null;
    final v = [for (final p in places) ...[_value(p!.$1), _value(p.$2)]];
    if (v.contains(null)) {
      return [
        for (var i = 0; i < 3; i++)
          () {
            final (x, y) = places[i]!;
            final a = places[(i + 1) % 3]!.$1, b = places[(i + 2) % 3]!.$1;
            return '$y*(x - $a)*(x - $b)/(($x - $a)*($x - $b))';
          }()
      ].join(' + ');
    }
    final [x0, y0, x1, y1, x2, y2] = [for (final n in v) n!];
    if (x0 == x1 || x1 == x2 || x0 == x2) return null;
    final s = (y1 - y0) / (x1 - x0);
    final a = ((y2 - y0) / (x2 - x0) - s) / (x2 - x1);
    final b = s - a * (x0 + x1), c = y0 - a * x0 * x0 - b * x0;
    String n(double v) => shortNumber(v.abs(), 10);
    String times(double v) => (v.abs() - 1).abs() < 1e-12 ? '' : n(v);
    bool gone(double v) => v.abs() < 1e-12;
    final out = StringBuffer();
    void add(double v, String text) {
      if (gone(v)) return;
      out.write(out.isEmpty ? (v < 0 ? '-' : '') : (v < 0 ? ' - ' : ' + '));
      out.write(text);
    }
    add(a, '${times(a)}x^2');
    add(b, '${times(b)}x');
    add(c, n(c));
    return out.isEmpty ? '0' : '$out';
  }
  return null;
}

(String, String)? _placeOf(String text) {
  text = text.trim();
  if (RegExp(r'^[A-Z]\d?$').hasMatch(text)) return ('$text.x', '$text.y');
  return switch (GraphExpression._points(text)) {
    [final (String, String) p] => (p.$1.trim(), p.$2.trim()),
    _ => null,
  };
}

double? _value(String text) {
  final v = NumericFallbackEvaluator.evalNumeric(GraphExpression.formula(text));
  return v != null && v.isFinite ? v : null;
}

/// `normal(0, 1)`, `normal distribution with mean 100 and sd 15`
GraphExpression? _normal(String typed) {
  final m = _bell.firstMatch(typed);
  if (m == null) return null;
  var rest = m[1]!;
  if (RegExp(r'^\(.*\)$').hasMatch(rest) && GraphExpression._enclosed(rest)) {
    rest = rest.substring(1, rest.length - 1);
  }
  rest = rest.replaceAll(
      RegExp(r'(?<!\p{L})(?:with|mit|avec|con|mean|mittelwert|erwartungswert|moyenne|media|mu|μ|und|and|et|y|(?:standard deviation|standardabweichung|écart[- ]type|desviación(?: típica| estándar)?|sd|sigma|σ))(?!\p{L})\s*=?',
          caseSensitive: false, unicode: true),
      ' ');
  final items = [
    for (final s in GraphExpression._split(rest, RegExp(r'[,;]|(?<=\S)\s+(?=\S)')))
      if (s.trim().isNotEmpty) s.trim()
  ];
  if (items.isEmpty && RegExp('N').hasMatch(typed)) return null;
  if (items.isEmpty) items.addAll(['0', '1']);
  if (items.length != 2 ||
      items.any((s) => !RegExp(r'^[\w.+\-*/ ]+$').hasMatch(s) || GraphExpression._uses(s, 'x'))) {
    return null;
  }
  final [mean, wide] = [for (final s in items) GraphExpression.formula(s)];
  return GraphExpression._(
      GraphKind.function, ['exp(-((x - ($mean))/($wide))^2/2)/(($wide)*sqrt(2*pi))'],
      spelled: 'normal(${items.join(', ')})');
}

final _large = RegExp(r'(?<![A-Za-z])(?:sum|integrate|product)\(');

/// Sums, products and integrals as calls, however they were written, and
/// words for what has a sign.
String _calls(String typed) {
  const operand = r'(\([^()]*(?:\([^()]*\)[^()]*)*\)|[\w.]+(?:\^[\w.]+)?)';
  const names = {
    'sinus': 'sin', 'kosinus': 'cos', 'cosinus': 'cos', 'tangens': 'tan', //
    'seno': 'sin', 'coseno': 'cos', 'tangente': 'tan', 'sen': 'sin',
    'wurzel': 'sqrt', 'quadratwurzel': 'sqrt', 'racine': 'sqrt', 'raíz': 'sqrt',
  };
  String call(String name, String argument) =>
      GraphExpression._enclosed(argument) ? '$name$argument' : '$name($argument)';
  typed = typed
      .replaceAllMapped(
          RegExp('(?:the\\s+|der\\s+)?(?:absolute value|absolutbetrag|betrag|valeur absolue|valor absoluto)\\s+(?:of|von|de)\\s+$operand',
              caseSensitive: false),
          (m) => call('abs', m[1]!))
      .replaceAllMapped(
          RegExp('(?<!\\p{L})(${names.keys.join('|')})(?:\\s+(?:aus|von|de|of))?\\s*(?:(?=\\()|\\s$operand)',
              caseSensitive: false, unicode: true),
          (m) => m[2] == null
              ? names[m[1]!.toLowerCase()]!
              : call(names[m[1]!.toLowerCase()]!, m[2]!))
      .replaceAllMapped(RegExp('∛\\s*$operand'), (m) => call('cbrt', m[1]!))
      .replaceAllMapped(RegExp('⌊([^⌊⌋]*)⌋'), (m) => 'floor(${m[1]})')
      .replaceAllMapped(RegExp('⌈([^⌈⌉]*)⌉'), (m) => 'ceil(${m[1]})')
      .replaceAllMapped(RegExp('$operand\\s+mod\\s+$operand'),
          (m) => 'mod(${m[1]}, ${m[2]})');
  // `[(1, 2), (3, 4)]` and `points (1, 2) (3, 4)`
  final points = RegExp(r'^\s*(?:(?:points?|punkte?|puntos?)\s*:?\s*)?\[?\s*(\(.*\))\s*\]?\s*$',
          caseSensitive: false)
      .firstMatch(typed);
  if (points != null) {
    final list = points[1]!.replaceAll(RegExp(r'\)\s*\('), '), (');
    final read = GraphExpression._points(list);
    if (read != null && (read.length > 1 || list != typed.trim())) return list;
  }
  if (!RegExp(r'[∫∑∏]|sum|prod|int|deriv|stamm|primiti|summe|somme|suma|\\', caseSensitive: false)
      .hasMatch(typed)) {
    return typed;
  }
  final (head, body) = _headed(typed);
  final read = readNotation(body);
  if (!_large.hasMatch(read) || GraphExpression._depth(read) != 0) return typed;
  // Without limits it is the antiderivative.
  final open = RegExp(r'^integrate\((.*),\s*([a-z])\)$').firstMatch(read);
  if (open != null && GraphExpression._split(open[1]!, RegExp(',')).length == 1) {
    final f = GraphExpression.formula(open[1]!);
    final whole = SymbolicIntegral.integrate(f, open[2]!);
    final u = open[2] == 'u' ? 't' : 'u';
    return head +
        (whole ??
            'integrate(${f.replaceAll(GraphExpression._only(open[2]!), u)}, $u, 0, ${open[2]})');
  }
  return '$head$read';
}

/// `sin(x), cos(x)`, `y = 2x + 1 and y = x^2`: each curve for itself, or null
/// if [typed] is one thing.
List<String>? severalGraphs(String typed) {
  final whole = GraphExpression.read(typed);
  if (whole.problem == null &&
      !(whole.isFunction &&
          whole.spelled == null &&
          whole.conditions.isEmpty &&
          GraphExpression._split(whole.parts.single, RegExp('[,;]')).length > 1)) {
    return null;
  }
  for (final sign in [
    RegExp(';'),
    RegExp(r'\s+(?:and|und|et|y|&)\s+(?=\S)', caseSensitive: false),
    RegExp(r',\s*(?:and\s+|und\s+|et\s+)?')
  ]) {
    final parts = [
      for (final p in GraphExpression._split(typed, sign))
        if (p.trim().isNotEmpty) p.trim()
    ];
    if (parts.length < 2 || parts.length > 12) continue;
    final read = [for (final p in parts) GraphExpression.read(p)];
    final each = [
      for (final (i, r) in read.indexed)
        r.problem == null && (!r.isFunction || GraphExpression._uses(r.parts.single, 'x') || parts[i].contains('='))
            ? [parts[i]]
            : severalGraphs(parts[i])
    ];
    if (!each.contains(null)) return [for (final e in each) ...e!];
  }
  return null;
}
