// lib/engine/curve_questions.dart
//
// Single answers about a function that the curve analysis has as well:
// `extrema(x^3 - 3x)`, `domain(sqrt(x - 2))`, `tangent(x^2, 3)`.

import 'analysis_engine.dart';
import 'calculator_engine.dart';
import 'inequality_solver.dart';
import 'numeric_fallback.dart';
import 'scene_3d/equation_object.dart' show explicitProducts;

/// What can be asked, as the calculator writes it.
const curveFunctions = {
  'extrema', 'minpoint', 'maxpoint', 'inflection', 'domain', 'tangent', //
  'inversefunction', 'vertexform', 'intersection', 'meanvalue',
  'valuerange', 'asymptotes', 'period', 'symmetry', 'iseven', 'isodd',
  'solvewithin',
};

const _arguments = {'solvewithin': 2, 'tangent': 2, 'intersection': 2, 'meanvalue': 3};

/// These can be asked for a part of the curve: `maxpoint(sin(x), 0 <= x <= 2)`.
const _onPart = {'minpoint', 'maxpoint', 'extrema', 'valuerange'};

/// The parts of `tangent(x^2, 3)`, or null if [call] is no such question.
({String what, String function, String variable, String? at})? readCurveCall(
    String call, String Function(String) variableOf) {
  final m = RegExp(r'^(\w+)\((.*)\)$').firstMatch(call.trim());
  if (m == null || !curveFunctions.contains(m[1])) return null;
  final args = <String>[];
  var depth = 0, from = 0;
  final body = m[2]!;
  for (var i = 0; i < body.length; i++) {
    if ('([{'.contains(body[i])) depth++;
    if (')]}'.contains(body[i]) && --depth < 0) return null;
    if (body[i] == ',' && depth == 0) {
      args.add(body.substring(from, i).trim());
      from = i + 1;
    }
  }
  args.add(body.substring(from).trim());
  final part = args.length == 2 && _onPart.contains(m[1]);
  if (!part && args.length != (_arguments[m[1]] ?? 1) || args.any((a) => a.isEmpty)) {
    return null;
  }
  if (_onPart.contains(m[1]) && args.length == 2) {
    final x = _limits(args[1])?.name;
    return x == null
        ? null
        : (what: m[1]!, function: args[0], variable: x, at: args[1]);
  }
  if (m[1] == 'solvewithin') {
    final x = _limits(args[1])?.name;
    final sides = args[0].split('=');
    if (x == null || sides.length > 2 || sides.any((s) => s.trim().isEmpty)) {
      return null;
    }
    return (
      what: m[1]!,
      function: sides.length == 1 ? args[0] : '(${sides[0].trim()}) - (${sides[1].trim()})',
      variable: x,
      at: args[1]
    );
  }
  return (
    what: m[1]!,
    function: args[0],
    variable: m[1] == 'intersection' ? 'x' : variableOf(args[0]),
    at: args.length > 1 ? args.sublist(1).join(';') : null
  );
}

/// The answer to one of [curveFunctions] about [function] of [variable].
String curveAnswer(CalculatorEngine engine, String function, String what,
    String variable, [String? at]) {
  function = explicitProducts(function);
  if (what == 'domain') return InequalitySolver.domain(function, variable);
  if (what == 'inversefunction') return _inverse(engine, function, variable);
  // The analysis is about functions of x.
  final f = variable == 'x' ? function : _renamed(function, variable, 'x');
  final analysis = AnalysisEngine(engine);
  // Without a value for a, `a*x^2` has no curve; the others work with letters.
  if (!const {'inversefunction', 'vertexform', 'tangent', 'meanvalue'}.contains(what) &&
      RegExp(r'(?<![A-Za-z_])(?![xei](?!\w)|pi(?!\w))[A-Za-z]\w*(?![\w(])').hasMatch(f)) {
    return 'Error: could not be determined';
  }
  if (at != null && _onPart.contains(what)) {
    return _part(analysis, f, what, variable, at);
  }
  if (const {'valuerange', 'asymptotes', 'period', 'symmetry', 'iseven', 'isodd'}
      .contains(what)) {
    return _shape(analysis.shape(f), what, variable);
  }
  if (what == 'solvewithin') return _within(analysis, f, variable, at!);
  if (what == 'meanvalue') return _average(engine, f, at!);
  if (what == 'vertexform') return _square(engine, analysis.analyze(f), variable);
  if (what == 'intersection') {
    // The points where the difference is zero, with the height of one of them
    final met = analysis.analyze('($f) - ($at)').roots;
    if (met.coverage == CurveCoverage.unknown) {
      return 'Error: could not be determined';
    }
    if (met.points.isEmpty) return 'Error: there is no such point';
    return met.points
        .take(6)
        .map((p) => '(${p.x}, ${analysis.valueAt(f, p) ?? '?'})')
        .join(', ');
  }
  if (what == 'tangent') {
    final t = analysis.tangent(f, at!);
    if (t == null) return 'Error: could not be determined';
    return _line(engine, t, at, variable);
  }
  final result = analysis.analyze(f);
  final asked =
      what == 'inflection' ? result.inflectionPoints : result.criticalPoints;
  if (!result.isValid || asked.coverage == CurveCoverage.unknown) {
    return 'Error: could not be determined';
  }
  final kinds = switch (what) {
    'minpoint' => {CurvePointKind.minimum},
    'maxpoint' => {CurvePointKind.maximum},
    'inflection' => {CurvePointKind.inflection},
    _ => {CurvePointKind.minimum, CurvePointKind.maximum},
  };
  final all = [
    for (final p in asked.points)
      if (kinds.contains(p.kind) && p.y != null) p
  ];
  if (all.isEmpty) return 'Error: there is no such point';
  // sin(x) has no end of them: those around zero will do.
  const most = 4;
  final shown = all.length <= most
      ? all
      : ((([...all]..sort((a, b) => a.value.abs().compareTo(b.value.abs())))
              .take(most)
              .toList())
            ..sort((a, b) => a.value.compareTo(b.value)));
  final dots = shown.length < all.length ? ', …' : '';
  if (what == 'extrema') {
    return '${shown.map((p) => '${p.kind == CurvePointKind.minimum ? 'min' : 'max'} (${p.x}, ${p.y})').join(', ')}$dots';
  }
  return shown.length == 1
      ? '$variable = ${shown.single.x}, y = ${shown.single.y}'
      : '($variable, y) = {${shown.map((p) => '(${p.x}, ${p.y})').join(', ')}$dots}';
}

/// `0 <= x < 2pi`, `x > 0`
({String name, String? low, String? high, bool lowIn, bool highIn})? _limits(
    String text) {
  final m = RegExp(r'^(?:([^<>=≤≥]+?)\s*(<=?|≤|>=?|≥)\s*)?([A-Za-z])\s*'
          r'(?:(<=?|≤|>=?|≥)\s*([^<>=≤≥]+))?$')
      .firstMatch(text.trim());
  if (m == null || m[1] == null && m[5] == null) return null;
  String? low, high;
  var lowIn = false, highIn = false;
  for (final (value, sign, before) in [(m[1], m[2], true), (m[5], m[4], false)]) {
    if (value == null) continue;
    final equal = '=≤≥'.contains(sign![sign.length - 1]);
    if ('<≤'.contains(sign[0]) == before) {
      if (low != null) return null;
      (low, lowIn) = (value, equal);
    } else {
      if (high != null) return null;
      (high, highIn) = (value, equal);
    }
  }
  return (name: m[3]!, low: low, high: high, lowIn: lowIn, highIn: highIn);
}

/// The highest and lowest points of a part of the curve.
String _part(AnalysisEngine analysis, String f, String what, String x,
    String condition) {
  const unknown = 'Error: could not be determined';
  final limits = _limits(condition)!;
  final (low, high) = (limits.low, limits.high);
  if (low == null || high == null) return unknown;
  final all = analysis.candidates(f, low, high);
  if (all == null) return unknown;
  bool same(double a, double b) => (a - b).abs() <= 1e-9 * (1 + b.abs());
  // The ends are the last two, and only there if they belong to the part.
  bool there(int i) => i < all.length - 2 ||
      (i == all.length - 2 ? limits.lowIn : limits.highIn);
  ({List<CurvePoint> at, String text}) far(int side) {
    final y = all
        .map((p) => p.yValue!)
        .reduce((a, b) => (a - b) * side > 0 ? a : b);
    return (
      at: [
        for (final (i, p) in all.indexed)
          if (there(i) && same(p.yValue!, y)) p
      ]..sort((a, b) => a.value.compareTo(b.value)),
      text: all.firstWhere((p) => same(p.yValue!, y)).y!
    );
  }

  final (least, most) = (far(-1), far(1));
  switch (what) {
    case 'valuerange':
      return least.text == most.text
          ? 'y = ${least.text}'
          : '${least.text} ${least.at.isEmpty ? '<' : '≤'} y '
              '${most.at.isEmpty ? '<' : '≤'} ${most.text}';
    case 'extrema':
      final parts = [
        for (final p in least.at.take(4)) 'min (${p.x}, ${p.y})',
        for (final p in most.at.take(4)) 'max (${p.x}, ${p.y})',
      ];
      return parts.isEmpty ? 'Error: there is no such point' : parts.join(', ');
    default:
      final points = (what == 'minpoint' ? least : most).at.take(4).toList();
      return switch (points) {
        [] => 'Error: there is no such point',
        [final p] => '$x = ${p.x}, y = ${p.y}',
        _ => '($x, y) = {${points.map((p) => '(${p.x}, ${p.y})').join(', ')}}',
      };
  }
}

String _within(AnalysisEngine analysis, String f, String x, String condition) {
  const unknown = 'Error: could not be determined';
  final limits = _limits(condition)!;
  double? value(String? text, double otherwise) => text == null
      ? otherwise
      : NumericFallbackEvaluator.evalNumeric(explicitProducts(text));
  final low = value(limits.low, double.negativeInfinity);
  final high = value(limits.high, double.infinity);
  if (low == null || high == null) return unknown;
  if (low > high) return 'Error: the lower limit is above the upper one';
  final all = analysis.zerosBetween(f, low, high);
  if (all == null) {
    final endless = (low.isInfinite || high.isInfinite) &&
        (InequalitySolver.solutions(f, 'x')?.any((s) => s.contains('*n')) ??
            false);
    return endless ? 'Error: there is no end of solutions' : unknown;
  }
  bool at(double a, double b) => b.isFinite && (a - b).abs() <= 1e-9 * (1 + b.abs());
  final found = [
    for (final z in all)
      if ((limits.lowIn || !at(z.value, low)) &&
          (limits.highIn || !at(z.value, high)))
        z.text
  ];
  return switch (found) {
    [] => '$x = (no solutions)',
    [final one] => '$x = $one',
    _ => '$x = {${found.join(', ')}}',
  };
}

String _shape(CurveShape shape, String what, String x) {
  const unknown = 'Error: could not be determined';
  final symmetry = shape.symmetry;
  switch (what) {
    case 'valuerange':
      return shape.range ?? unknown;
    case 'asymptotes':
      final lines = shape.asymptotes;
      if (lines == null) return unknown;
      if (lines.isEmpty) return 'Error: there are no asymptotes';
      return x == 'x' ? lines.join(', ') : _renamed(lines.join(', '), 'x', x);
    case 'period':
      return shape.period ?? 'Error: nothing repeats';
    case 'iseven' || 'isodd':
      return symmetry == null
          ? unknown
          : '${symmetry == (what == 'iseven' ? CurveSymmetry.even : CurveSymmetry.odd)}';
    default:
      // Said in formulas, which need no translation
      return switch (symmetry) {
        null => unknown,
        CurveSymmetry.even => 'f(-$x) = f($x)',
        CurveSymmetry.odd => 'f(-$x) = -f($x)',
        CurveSymmetry.none => 'f(-$x) ≠ ±f($x)',
      };
  }
}

/// The mean height of [f] over a range, `0;3`
String _average(CalculatorEngine engine, String f, String range) {
  final [from, to] = range.split(';');
  final area = engine.integrate(f, 'x', from, to);
  if (area.startsWith('Error')) return area;
  return engine.evaluate('($area)/(($to) - ($from))');
}

/// `(x + 3)^2 - 7` for `x^2 + 6x + 2`
String _square(CalculatorEngine engine, AnalysisResult f, String x) {
  final bend = f.secondDerivative, points = f.criticalPoints.points;
  final twice = bend == null ? null : NumericFallbackEvaluator.evalNumeric(bend);
  if (twice == null || twice == 0 || points.length != 1) {
    return 'Error: could not be determined';
  }
  final lead = engine.evaluate('($bend)/2');
  final h = points.single.x, k = points.single.y ?? '0';
  String signed(String value, {bool turned = false}) {
    if (value == '0') return '';
    final negative = value.startsWith('-');
    final size = negative ? value.substring(1) : value;
    final sum = size.contains(RegExp('[-+]'));
    if (sum) return turned ? ' - ($value)' : ' + ($value)';
    return negative == turned ? ' + $size' : ' - $size';
  }

  final shift = signed(h, turned: true);
  final square = shift.isEmpty ? '$x^2' : '($x$shift)^2';
  final factor = switch (lead) { '1' => '', '-1' => '-', _ => '$lead*' };
  return '$factor$square${signed(k)}';
}

String _renamed(String source, String from, String to) => source.replaceAll(
    RegExp('(?<![A-Za-z_])$from(?![A-Za-z_0-9(])'), to);

/// `y = (x - 1)/2` for `2x + 1`
String _inverse(CalculatorEngine engine, String function, String x) {
  final y = x == 'y' ? 'x' : 'y';
  if (RegExp('(?<![A-Za-z_])$y(?![A-Za-z_0-9(])').hasMatch(function)) {
    return 'Error: could not be determined';
  }
  final solved = engine.solve('($function) - $y', x);
  if (!solved.startsWith('$x = ')) {
    return solved.startsWith('Error') ? solved : 'Error: could not be determined';
  }
  // The axes change places.
  return solved.replaceAllMapped(RegExp('(?<![A-Za-z_])[$x$y](?![A-Za-z_0-9(])'),
      (m) => m[0] == x ? y : x);
}

/// `y = 6*x - 9`
String _line(
    CalculatorEngine engine,
    ({String y, String slope, double yValue, double slopeValue}) t,
    String at,
    String variable) {
  final slope = t.slope, m = t.slopeValue;
  final x = NumericFallbackEvaluator.evalNumeric(at);
  if (x == null) return 'Error: could not be determined';
  final wanted = t.yValue - m * x;
  // Exact, unless a part of it was rounded.
  var start = engine.evaluate('(${t.y}) - ($slope)*($at)');
  final exact = start.startsWith('Error')
      ? null
      : NumericFallbackEvaluator.evalNumeric(start.replaceAll('**', '^'));
  if (exact == null || (exact - wanted).abs() > 1e-12 * (1 + wanted.abs())) {
    start = AnalysisEngine.rounded(wanted);
  }
  if (m == 0) return 'y = $start';
  final plain = RegExp(r'^-?[\d.]+$').hasMatch(slope);
  final lead = m == 1
      ? variable
      : m == -1
          ? '-$variable'
          : plain
              ? '$slope*$variable'
              : '($slope)*$variable';
  if (wanted.abs() < 1e-12) return 'y = $lead';
  final below = start.startsWith('-') && !start.contains(RegExp(r'.[-+]'));
  return 'y = $lead ${below ? '- ${start.substring(1)}' : '+ $start'}';
}
