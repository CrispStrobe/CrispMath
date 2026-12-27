import '../utils/logarithms.dart';
import 'dart:math' as math;

import 'graph_expression.dart';
import 'graph_figures.dart';
import 'graph_shapes.dart';
import 'graph_tools.dart';
import 'numeric_fallback.dart';
import 'plot_types.dart';

typedef GraphMarker = ({double x, double y, String kind});
typedef GraphFallback = double? Function(String, Map<String, double>);

/// Geometry in mathematical coordinates. No UI objects cross worker boundaries.
class GraphSamples {
  final List<List<PlotPt>> curves;
  final List<List<GraphMarker>> markers;
  final List<PlotPt> special;
  final List<PlotSeg> segments;

  /// By slot as well: what a function of x cannot show.
  final List<GraphShape> shapes;

  GraphSamples withMarkers(List<List<GraphMarker>> markers) => GraphSamples(
      curves: curves,
      markers: markers,
      special: special,
      segments: segments,
      shapes: shapes);

  const GraphSamples({
    this.curves = const [],
    this.markers = const [],
    this.special = const [],
    this.segments = const [],
    this.shapes = const [],
  });

  Map<String, dynamic> toJson() => {
        'curves':
            curves.map((c) => c.map((p) => [p.x, p.y, p.ok]).toList()).toList(),
        'markers': markers
            .map((c) => c.map((p) => [p.x, p.y, p.kind]).toList())
            .toList(),
        'special': special.map((p) => [p.x, p.y, p.ok]).toList(),
        'segments': segments.map((s) => [s.x1, s.y1, s.x2, s.y2]).toList(),
        'shapes': [for (final s in shapes) s.toJson()],
      };

  factory GraphSamples.fromJson(Map<String, dynamic> json) {
    List<PlotPt> points(dynamic list) => (list as List)
        .map(
          (p) => (
            x: (p[0] as num).toDouble(),
            y: (p[1] as num).toDouble(),
            ok: p[2] as bool,
          ),
        )
        .toList();
    return GraphSamples(
      curves: (json['curves'] as List).map(points).toList(),
      markers: (json['markers'] as List)
          .map(
            (c) => (c as List)
                .map(
                  (p) => (
                    x: (p[0] as num).toDouble(),
                    y: (p[1] as num).toDouble(),
                    kind: p[2] as String,
                  ),
                )
                .toList(),
          )
          .toList(),
      special: points(json['special']),
      segments: (json['segments'] as List)
          .map(
            (s) => (
              x1: (s[0] as num).toDouble(),
              y1: (s[1] as num).toDouble(),
              x2: (s[2] as num).toDouble(),
              y2: (s[3] as num).toDouble(),
            ),
          )
          .toList(),
      shapes: [
        for (final s in json['shapes'] as List? ?? const [])
          GraphShape.fromJson((s as Map).cast<String, dynamic>())
      ],
    );
  }

  /// Whether the slot at [index] has nothing to show.
  bool isBlank(int index) =>
      !(index < curves.length && curves[index].any((p) => p.ok)) &&
      (index >= shapes.length || shapes[index].isEmpty);
}

/// The value of a function, null outside of its limits.
double? Function(double x) graphFunction(GraphExpression function,
    {GraphFallback? fallback}) {
  GraphFunctionOf compile(String formula) {
    final expression = readLogarithms(formula);
    final compiled = NumericFallbackEvaluator.compile(expression);
    if (compiled != null) return compiled.evaluate;
    return (vars) => fallback?.call(expression, vars);
  }

  final f = compile(function.parts.single);
  final limits = [for (final c in function.conditions) c.compile(compile)];
  return (x) {
    final y = f({'x': x});
    if (limits.isEmpty || y == null) return y;
    final at = {'x': x, 'y': y};
    return limits.every((l) => (l(at) ?? -1) >= 0) ? y : null;
  };
}

GraphSamples sampleGraph(
  Map<String, dynamic> request, {
  GraphFallback? fallback,
}) {
  final xMin = (request['xMin'] as num).toDouble();
  final xMax = (request['xMax'] as num).toDouble();
  final yMin = (request['yMin'] as num).toDouble();
  final yMax = (request['yMax'] as num).toDouble();
  final coarse = request['coarse'] == true;
  final steps = ((request['width'] as num) / (coarse ? 4 : 1)).ceil().clamp(
        80,
        2400,
      );
  final pixels = 25 * ((request['scale'] ?? 1) as num) * ((request['yRatio'] ?? 1) as num);
  final curves = <List<PlotPt>>[];
  final markers = <List<GraphMarker>>[];
  final shapes = <GraphShape>[];
  final values = request['parameters'] as List?;
  final functions = <int, double? Function(double)>{};
  final equations = <int, double? Function(double, double)>{};
  for (final (i, typed)
      in (request['functions'] as List).cast<String>().indexed) {
    final read = GraphExpression.read(typed).withValues({
      for (final e in ((values?[i] ?? const {}) as Map).entries)
        e.key as String: (e.value as num).toDouble()
    });
    if (read.problem != null || !read.isFunction) {
      curves.add(const []);
      markers.add([]);
      if (read.problem == null &&
          read.kind == GraphKind.equation &&
          read.conditions.isEmpty) {
        final side = NumericFallbackEvaluator.compile(
            readLogarithms(read.parts.single));
        if (side != null) {
          equations[i] = (x, y) => side.evaluate({'x': x, 'y': y});
        }
      }
      if (read.problem == null && read.figure != null) {
        final numbers = figureValues(read);
        final side = numbers == null ? null : figureSide(read.figure!, numbers);
        if (side != null) equations[i] = side;
      }
      shapes.add(read.problem != null
          ? const GraphShape()
          : graphShape(read,
              xMin: xMin,
              xMax: xMax,
              yMin: yMin,
              yMax: yMax,
              coarse: coarse,
              yRatio: (request['yRatio'] as num? ?? 1).toDouble(),
              compile: fallback == null
                  ? null
                  : (formula) => (vars) => fallback(formula, vars)));
      continue;
    }
    shapes.add(const GraphShape());
    final eval = graphFunction(read, fallback: fallback);
    functions[i] = eval;
    final points = <PlotPt>[];
    for (var i = 0; i <= steps; i++) {
      final x = xMin + (xMax - xMin) * i / steps;
      final y = eval(x);
      if (y != null && y.isFinite && points.isNotEmpty && points.last.ok) {
        final last = points.last;
        if ((y - last.y).abs() > 2 / pixels && _jumps(eval, last, x, y)) {
          points.add((x: (last.x + x) / 2, y: 0, ok: false));
        }
      }
      points.add((
        x: x,
        y: y != null && y.isFinite ? y : 0,
        ok: y != null && y.isFinite
      ));
    }
    curves.add(points);
    markers.add(
      request['annotations'] == true && !coarse
          ? _markers(points, eval, (request['scale'] as num).toDouble())
          : [],
    );
  }
  if (request['annotations'] == true && !coarse) {
    _crossings(request, functions, equations, markers);
  }
  var special = <PlotPt>[];
  var segments = <PlotSeg>[];
  switch (request['mode']) {
    case 'parametric':
      special = PlotTypes.parametric(
        request['parametricX'],
        request['parametricY'],
        tMin: request['tMin'],
        tMax: request['tMax'],
        steps: coarse ? 100 : 400,
      );
    case 'polar':
      special = PlotTypes.polar(
        request['polarR'],
        thMax: request['thetaMax'],
        steps: coarse ? 180 : 720,
      );
    case 'implicit':
      segments = PlotTypes.implicit(
        request['implicitF'],
        xMin: xMin,
        xMax: xMax,
        yMin: yMin,
        yMax: yMax,
        grid: coarse ? 35 : 110,
      );
    case 'vectorField':
      segments = PlotTypes.vectorField(
        request['vfU'],
        request['vfV'],
        xMin: xMin,
        xMax: xMax,
        yMin: yMin,
        yMax: yMax,
        grid: coarse ? 10 : 20,
      );
  }
  return GraphSamples(
    curves: curves,
    markers: markers,
    special: special,
    segments: segments,
    shapes: shapes,
  );
}

/// Whether [f] leaps between two neighbours, as `floor(x)` does, and is not
/// only steep: then the difference would shrink with the distance.
bool _jumps(double? Function(double) f, PlotPt from, double x, double y) {
  var (a, ya, b, yb) = (from.x, from.y, x, y);
  final whole = (yb - ya).abs();
  for (var n = 0; n < 30; n++) {
    final m = (a + b) / 2, ym = f(m);
    if (ym == null || !ym.isFinite) return true;
    if ((ym - ya).abs() > (yb - ym).abs()) {
      (b, yb) = (m, ym);
    } else {
      (a, ya) = (m, ym);
    }
    if ((yb - ya).abs() < whole * 0.4) return false;
  }
  return true;
}

/// Where a function meets another one, or a circle or line of an equation.
void _crossings(
    Map<String, dynamic> request,
    Map<int, double? Function(double)> functions,
    Map<int, double? Function(double, double)> equations,
    List<List<GraphMarker>> markers) {
  final xMin = (request['xMin'] as num).toDouble();
  final xMax = (request['xMax'] as num).toDouble();
  final xs = [for (var i = 0; i <= 600; i++) xMin + (xMax - xMin) * i / 600];
  // Every pair looks at the same places, so each curve is computed there once.
  final values = {
    if (functions.length > 1)
      for (final MapEntry(:key, value: f) in functions.entries)
        key: [
          for (final x in xs)
            switch (f(x)) { final y? when y.isFinite => y, _ => double.nan }
        ]
  };
  for (final MapEntry(key: i, value: f) in functions.entries) {
    void add(double? Function(double) difference, [List<double>? values]) {
      final found = zerosAlong(difference, xs, values: values);
      if (found.length > 40) return;
      for (final x in found) {
        final y = f(x);
        if (y != null && y.isFinite) {
          markers[i].add((x: x, y: y, kind: 'cross'));
        }
      }
    }

    for (final MapEntry(key: j, value: g) in functions.entries) {
      if (j <= i) continue;
      final a = values[i]!, b = values[j]!;
      add((x) {
        final a = f(x), b = g(x);
        return a == null || b == null ? null : a - b;
      }, [for (var k = 0; k < xs.length; k++) a[k] - b[k]]);
    }
    for (final side in equations.values) {
      add((x) {
        final y = f(x);
        return y == null ? null : side(x, y);
      });
    }
  }
}

List<GraphMarker> _markers(
  List<PlotPt> points,
  double? Function(double) eval,
  double scale,
) {
  final result = <GraphMarker>[];
  final tolerance =
      (points.last.x - points.first.x).abs() / points.length / 100;
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1], b = points[i];
    if (!a.ok || !b.ok || (a.y - b.y).abs() > 50 / scale) continue;
    // `floor(x)` lies on the axis from 0 to 1 and does not cross it there.
    if ((a.y == 0 || a.y.sign != b.y.sign) &&
        !(a.y == 0 && b.y == 0) &&
        !(a.y == 0 && i > 1 && points[i - 2].ok && points[i - 2].y == 0)) {
      var lo = a.x, hi = b.x, yl = a.y;
      double? root;
      if (a.y == 0) {
        root = a.x;
      } else if (b.y == 0) {
        root = b.x;
      } else {
        for (var n = 0; n < 40; n++) {
          final mid = (lo + hi) / 2;
          final ym = eval(mid);
          if (ym == null || !ym.isFinite) break;
          if (ym.abs() < 1e-8) {
            root = mid;
            break;
          }
          if ((hi - lo).abs() < tolerance) {
            // A sign change across a pole must never become a root marker.
            if (ym.abs() < math.max(a.y.abs(), b.y.abs()) * 0.01) root = mid;
            break;
          }
          if (ym.sign == yl.sign) {
            lo = mid;
            yl = ym;
          } else {
            hi = mid;
          }
        }
      }
      if (root != null &&
          (result.isEmpty || (result.last.x - root).abs() > tolerance)) {
        result.add((x: root, y: 0, kind: 'root'));
      }
    }
    if (i + 1 >= points.length) continue;
    final c = points[i + 1];
    if (!c.ok || (c.y - b.y).abs() > 50 / scale) continue;
    final left = b.y - a.y, right = c.y - b.y;
    if (left == 0 || right == 0 || left.sign == right.sign) continue;
    final denominator = a.y - 2 * b.y + c.y;
    final x = b.x + 0.5 * (a.y - c.y) / denominator * (b.x - a.x);
    final y = eval(x);
    if (y != null && y.isFinite && x >= a.x && x <= c.x) {
      result.add((x: x, y: y, kind: denominator > 0 ? 'min' : 'max'));
    }
  }
  if (points.last.ok &&
      points.last.y == 0 &&
      !(points.length > 1 && points[points.length - 2].y == 0)) {
    result.add((x: points.last.x, y: 0, kind: 'root'));
  }
  final start = points.first.x < 0 && points.last.x > 0 ? eval(0) : null;
  if (start != null &&
      start.isFinite &&
      result.every((m) => m.x.abs() > tolerance)) {
    result.add((x: 0, y: start, kind: 'axis'));
  }
  return result;
}

List<List<double>> sampleSurface(
  Map<String, dynamic> request, {
  GraphFallback? fallback,
}) {
  final expression = readLogarithms(request['expression'] as String);
  final range = (request['range'] as num).toDouble();
  final grid = request['grid'] as int;
  final compiled = NumericFallbackEvaluator.compile(expression);
  return List.generate(
    grid + 1,
    (i) => List.generate(grid + 1, (j) {
      final vars = {
        'x': -range + 2 * range * i / grid,
        'y': -range + 2 * range * j / grid,
      };
      return (compiled != null
              ? compiled.evaluate(vars)
              : fallback?.call(expression, vars)) ??
          double.nan;
    }),
  );
}
