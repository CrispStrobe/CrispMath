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
};

const _arguments = {'tangent': 2, 'intersection': 2, 'meanvalue': 3};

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
  if (args.length != (_arguments[m[1]] ?? 1) || args.any((a) => a.isEmpty)) {
    return null;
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
