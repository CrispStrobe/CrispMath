// lib/engine/graph_shapes.dart
//
// The geometry of what is no function of x: the line of an equation, the area
// of an inequality, curves with a parameter and points. In mathematical
// coordinates; the painter puts them on the screen.

import 'dart:math' as math;

import '../utils/logarithms.dart';
import 'graph_expression.dart';
import 'graph_figures.dart';
import 'numeric_fallback.dart';

typedef GraphPoint = ({double x, double y});
typedef GraphFunctionOf = double? Function(Map<String, double> variables);

class GraphShape {
  const GraphShape(
      {this.lines = const [],
      this.areas = const [],
      this.points = const [],
      this.dashed = false,
      this.arrow = false,
      this.ticks = const []});

  final List<List<GraphPoint>> lines;
  final List<List<GraphPoint>> areas;
  final List<GraphPoint> points;

  /// An edge that does not belong to its area.
  final bool dashed;

  /// Whether there is a head at the end of each line.
  final bool arrow;

  /// Short thin lines: the directions of a slope field.
  final List<List<GraphPoint>> ticks;

  bool get isEmpty =>
      lines.isEmpty && areas.isEmpty && points.isEmpty && ticks.isEmpty;

  static List<double> _flat(List<GraphPoint> points) =>
      [for (final p in points) ...[p.x, p.y]];
  static List<GraphPoint> _pairs(dynamic flat) => [
        for (var i = 0; i + 1 < (flat as List).length; i += 2)
          (x: (flat[i] as num).toDouble(), y: (flat[i + 1] as num).toDouble())
      ];

  Map<String, dynamic> toJson() => {
        'lines': [for (final l in lines) _flat(l)],
        'areas': [for (final a in areas) _flat(a)],
        'points': _flat(points),
        'dashed': dashed,
        'arrow': arrow,
        'ticks': [for (final t in ticks) _flat(t)],
      };

  factory GraphShape.fromJson(Map<String, dynamic> json) => GraphShape(
        lines: [for (final l in json['lines'] as List) _pairs(l)],
        areas: [for (final a in json['areas'] as List) _pairs(a)],
        points: _pairs(json['points']),
        dashed: json['dashed'] == true,
        arrow: json['arrow'] == true,
        ticks: [for (final t in json['ticks'] as List? ?? const []) _pairs(t)],
      );
}

/// What can be seen between the given bounds. [compile] turns a formula into
/// a function, or null if it cannot.
GraphShape graphShape(
  GraphExpression expression, {
  required double xMin,
  required double xMax,
  required double yMin,
  required double yMax,
  bool coarse = false,
  double yRatio = 1,
  GraphFunctionOf? Function(String formula)? compile,
}) {
  GraphFunctionOf function(String formula) {
    final read = readLogarithms(formula);
    final own = NumericFallbackEvaluator.compile(read);
    final other = own == null ? compile?.call(read) : null;
    if (own != null) return own.evaluate;
    return other ?? (_) => null;
  }

  double? at(GraphFunctionOf f, double x, double y) {
    final v = f({'x': x, 'y': y});
    return v != null && v.isFinite ? v : null;
  }

  final limits = [for (final c in expression.conditions) c.compile(function)];
  bool inside(Iterable<GraphFunctionOf> limits, double x, double y) =>
      limits.every((f) => (at(f, x, y) ?? -1) >= 0);

  switch (expression.kind) {
    case GraphKind.function:
      return const GraphShape();

    case GraphKind.figure:
      return figureShape(expression,
          xMin: xMin, xMax: xMax, yMin: yMin, yMax: yMax);

    case GraphKind.points:
      final values = [
        for (final p in expression.parts) function(p)(const {})
      ];
      final points = [
        for (var i = 0; i + 1 < values.length; i += 2)
          if (values[i] != null &&
              values[i + 1] != null &&
              values[i]!.isFinite &&
              values[i + 1]!.isFinite)
            (x: values[i]!, y: values[i + 1]!)
      ];
      return GraphShape(points: [
        for (final p in points)
          if (p.x >= xMin && p.x <= xMax && p.y >= yMin && p.y <= yMax) p
      ]);

    case GraphKind.polar || GraphKind.parametric:
      final polar = expression.kind == GraphKind.polar;
      final f = [for (final p in expression.parts) function(p)];
      var (from, to) = _parameterRange(expression);
      for (final c in expression.conditions) {
        final low = function(c.low)(const {}), high = function(c.high)(const {});
        const names = {'t', 'theta'};
        if (names.contains(c.high.trim()) && low != null) from = low;
        if (names.contains(c.low.trim()) && high != null) to = high;
      }
      if (!(to > from) || !(to - from).isFinite) return const GraphShape();
      final steps = (coarse ? 300 : 1500) *
          (polar ? ((to - from) / (2 * math.pi)).ceil().clamp(1, 6) : 1);
      final lines = <List<GraphPoint>>[];
      var line = <GraphPoint>[];
      void lift() {
        final seen = line.length > 1 &&
            line.any((p) => p.x >= xMin) &&
            line.any((p) => p.x <= xMax) &&
            line.any((p) => p.y >= yMin) &&
            line.any((p) => p.y <= yMax);
        if (seen) lines.add(line);
        line = [];
      }

      final far = 20 * math.max(xMax - xMin, yMax - yMin);
      for (var i = 0; i <= steps; i++) {
        final t = from + (to - from) * i / steps;
        final variables = {'t': t, 'theta': t};
        final values = [for (final g in f) g(variables)];
        if (values.any((v) => v == null || !v.isFinite)) {
          lift();
          continue;
        }
        final x = polar ? values[0]! * math.cos(t) : values[0]!;
        final y = polar ? values[0]! * math.sin(t) : values[1]!;
        final p = (x: x, y: y);
        // From one end of a pole to the other is no line.
        if (line.isNotEmpty &&
            math.max((x - line.last.x).abs(), (y - line.last.y).abs()) > far) {
          lift();
        }
        line.add(p);
      }
      lift();
      return GraphShape(lines: lines);

    case GraphKind.equation:
      final f = function(expression.parts.single);
      final segments = _contour((x, y) => at(f, x, y), xMin, xMax, yMin, yMax,
          coarse: coarse);
      return GraphShape(
          lines: _chained(segments.where((s) => inside(
              limits, (s.$1.x + s.$2.x) / 2, (s.$1.y + s.$2.y) / 2))));

    case GraphKind.slopes:
      final f = function(expression.parts.first);
      double? slope(double x, double y) => at(f, x, y);
      final wide = (xMax - xMin) / (coarse ? 16 : 26), tall = wide / yRatio;
      final ticks = <List<GraphPoint>>[];
      // On multiples of the distance, so that they stay while the view moves.
      for (var i = (xMin / wide).floor(); i * wide <= xMax; i++) {
        for (var j = (yMin / tall).floor(); j * tall <= yMax; j++) {
          final x = i * wide, y = j * tall, m = slope(x, y);
          if (m == null) continue;
          // As steep on the screen as it is there
          final seen = m * yRatio, half = 0.32 * wide / math.sqrt(1 + seen * seen);
          ticks.add([
            (x: x - half, y: y - half * m), (x: x + half, y: y + half * m) //
          ]);
        }
      }
      final values = [
        for (final p in expression.parts.skip(1)) function(p)(const {})
      ];
      final lines = <List<GraphPoint>>[];
      for (var i = 0; i + 1 < values.length; i += 2) {
        final x = values[i], y = values[i + 1];
        if (x == null || y == null || !x.isFinite || !y.isFinite) continue;
        final line = [
          ..._followed(slope, x, y, xMin, xMax, yMin, yMax, -1, coarse: coarse).reversed,
          (x: x, y: y),
          ..._followed(slope, x, y, xMin, xMax, yMin, yMax, 1, coarse: coarse),
        ];
        if (line.length > 1) lines.add(line);
      }
      return GraphShape(ticks: ticks, lines: lines);

    case GraphKind.area:
      final edges = <(GraphPoint, GraphPoint)>[];
      for (final f in limits) {
        final others = [for (final g in limits) if (g != f) g];
        edges.addAll(_contour((x, y) => at(f, x, y), xMin, xMax, yMin, yMax,
                coarse: coarse)
            .where((s) => inside(
                others, (s.$1.x + s.$2.x) / 2, (s.$1.y + s.$2.y) / 2)));
      }
      return GraphShape(
          lines: _chained(edges),
          areas: _filled([for (final f in limits) (x, y) => at(f, x, y)], xMin,
              xMax, yMin, yMax,
              coarse: coarse),
          dashed: expression.strict);
  }
}

/// The solution of y' = [slope] from a point to one side, by Runge and Kutta.
List<GraphPoint> _followed(double? Function(double x, double y) slope, double x,
    double y, double xMin, double xMax, double yMin, double yMax, int way,
    {required bool coarse}) {
  final span = math.max(xMax - xMin, 1e-300), tall = yMax - yMin;
  final h = way * span / (coarse ? 200 : 1000);
  final end = way > 0 ? math.max(xMax, x) : math.min(xMin, x);
  final out = <GraphPoint>[];
  final steep = 3 * tall / span;
  var before = double.infinity;
  final count = ((end - x) / h).ceil().clamp(0, 20000);
  for (var i = 0; i < count; i++) {
    // Steep parts in small steps
    const parts = 4;
    for (var k = 0; k < parts; k++) {
      final d = h / parts;
      final a = slope(x, y);
      if (a == null) return out;
      final b = slope(x + d / 2, y + d / 2 * a);
      if (b == null) return out;
      final c = slope(x + d / 2, y + d / 2 * b);
      if (c == null) return out;
      final e = slope(x + d, y + d * c);
      if (e == null) return out;
      final next = y + d / 6 * (a + 2 * b + 2 * c + e);
      // Upright, as at the end of a circle: ever steeper, then the other way.
      // Or gone to infinity.
      if (a * e < 0 && a.abs() > steep && a.abs() > before ||
          !next.isFinite ||
          (next - y).abs() > tall) {
        return out;
      }
      before = a.abs();
      x += d;
      y = next;
    }
    out.add((x: x, y: y));
    if (y > yMax + 2 * tall || y < yMin - 2 * tall) return out;
  }
  return out;
}

/// Once around, or far enough for what does not come back.
(double, double) _parameterRange(GraphExpression e) {
  final turns = RegExp(r'\b(?:sin|cos|tan)\(').hasMatch(e.parts.join(' '));
  if (e.kind == GraphKind.polar) return (0, 12 * math.pi);
  return turns &&
          // The ray of `theta = pi/4` has fixed angles
          RegExp(r'\b(?:sin|cos|tan)\([^()]*(?:t|theta)\b').hasMatch(e.parts.join(' '))
      ? (0, 2 * math.pi)
      : (-10, 10);
}

typedef _Field = double? Function(double x, double y);

/// Where [f] changes its sign. Cells with a change are looked at more closely.
List<(GraphPoint, GraphPoint)> _contour(
    _Field f, double xMin, double xMax, double yMin, double yMax,
    {required bool coarse}) {
  final grid = _Grid(xMin, xMax, yMin, yMax, coarse: coarse), n = grid.n;
  final values = grid.large(f);
  final out = <(GraphPoint, GraphPoint)>[];
  for (var i = 0; i < grid.nx; i++) {
    for (var j = 0; j < grid.ny; j++) {
      final corners = [
        values[i][j], values[i + 1][j], //
        values[i + 1][j + 1], values[i][j + 1]
      ];
      // An edge of the domain, as of sqrt(x), can hide a change as well.
      final some = corners.whereType<double>();
      if (some.isEmpty) continue;
      if (some.length == 4 &&
          (some.every((v) => v > 0) || some.every((v) => v < 0))) {
        continue;
      }
      final near = n == 1 ? null : grid.small(f, i, j);
      for (var a = 0; a < n; a++) {
        for (var b = 0; b < n; b++) {
          _cell(
              f,
              near == null
                  ? corners
                  : [
                      near[a][b], near[a + 1][b], //
                      near[a + 1][b + 1], near[a][b + 1]
                    ],
              grid,
              i * n + a,
              j * n + b,
              out);
        }
      }
    }
  }
  return out;
}

/// The corners of all cells, large and small. Neighbours have to agree on the
/// ones they share to the last digit, or a line that runs along them is in
/// neither.
class _Grid {
  _Grid(this.xMin, double xMax, this.yMin, double yMax, {required bool coarse})
      : nx = coarse ? 48 : 120,
        ny = coarse ? 36 : 90,
        n = coarse ? 1 : 4,
        _width = xMax - xMin,
        _height = yMax - yMin;

  final double xMin, yMin, _width, _height;
  final int nx, ny;

  /// Small cells along the side of a large one.
  final int n;

  double x(int i) => xMin + _width * i / (nx * n);
  double y(int j) => yMin + _height * j / (ny * n);

  List<List<double?>> large(_Field f) => List.generate(nx + 1,
      (i) => List.generate(ny + 1, (j) => f(x(i * n), y(j * n))));

  /// Within the large cell at [i], [j].
  List<List<double?>> small(_Field f, int i, int j) => List.generate(n + 1,
      (a) => List.generate(n + 1, (b) => f(x(i * n + a), y(j * n + b))));
}

/// The rectangle from one corner of the grid to another.
List<GraphPoint> _corners(_Grid grid, int i, int j, int right, int up) {
  final a = grid.x(i), b = grid.x(right), c = grid.y(j), d = grid.y(up);
  return [(x: a, y: c), (x: b, y: c), (x: b, y: d), (x: a, y: d)];
}

void _cell(_Field f, List<double?> v, _Grid grid, int i, int j,
    List<(GraphPoint, GraphPoint)> out) {
  if (v.any((c) => c == null)) return;
  final at = _corners(grid, i, j, i + 1, j + 1);
  final cuts = <GraphPoint>[];
  for (var k = 0; k < 4; k++) {
    final a = v[k]!, b = v[(k + 1) % 4]!;
    if ((a >= 0) == (b >= 0)) continue;
    final p = _between(at[k], at[(k + 1) % 4], a / (a - b));
    // The sign also changes where 1/x jumps; there the value is not small.
    final value = f(p.x, p.y);
    if (value == null || value.abs() > 0.5 * math.max(a.abs(), b.abs())) return;
    cuts.add(p);
  }
  if (cuts.length < 2) return;
  // Through a corner both cuts are the same.
  if (cuts[0] != cuts[1]) out.add((cuts[0], cuts[1]));
  if (cuts.length == 4 && cuts[2] != cuts[3]) out.add((cuts[2], cuts[3]));
}

GraphPoint _between(GraphPoint a, GraphPoint b, double t) =>
    (x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t);

/// The polygons in which no field is negative.
List<List<GraphPoint>> _filled(
    List<_Field> fields, double xMin, double xMax, double yMin, double yMax,
    {required bool coarse}) {
  final grid = _Grid(xMin, xMax, yMin, yMax, coarse: coarse), n = grid.n;
  final values = [for (final f in fields) grid.large(f)];
  final out = <List<GraphPoint>>[];

  void part(List<List<double?>> corners, int i, int j) {
    final at = _corners(grid, i, j, i + 1, j + 1);
    var polygon = [
      for (var k = 0; k < 4; k++)
        (p: at[k], v: [for (final c in corners) c[k]])
    ];
    if (polygon.any((c) => c.v.any((v) => v == null))) return;
    for (var n = 0; n < fields.length && polygon.isNotEmpty; n++) {
      final next = <({GraphPoint p, List<double?> v})>[];
      for (var k = 0; k < polygon.length; k++) {
        final a = polygon[k], b = polygon[(k + 1) % polygon.length];
        final va = a.v[n]!, vb = b.v[n]!;
        if (va >= 0) next.add(a);
        if ((va >= 0) != (vb >= 0)) {
          final t = va / (va - vb);
          next.add((
            p: _between(a.p, b.p, t),
            v: [
              for (var m = 0; m < fields.length; m++)
                a.v[m]! + (b.v[m]! - a.v[m]!) * t
            ]
          ));
        }
      }
      polygon = next;
    }
    if (polygon.length > 2) out.add([for (final c in polygon) c.p]);
  }

  for (var j = 0; j < grid.ny; j++) {
    // Whole cells side by side are one rectangle.
    int? start;
    void close(int end) {
      if (start == null) return;
      out.add(_corners(grid, start! * n, j * n, end * n, (j + 1) * n));
      start = null;
    }

    for (var i = 0; i < grid.nx; i++) {
      final corners = [
        for (final v in values)
          [v[i][j], v[i + 1][j], v[i + 1][j + 1], v[i][j + 1]]
      ];
      if (corners.every((c) => c.every((v) => v != null && v >= 0))) {
        start ??= i;
        continue;
      }
      close(i);
      // Outside of one condition is outside.
      if (corners.any((c) => c.every((v) => v == null || v < 0))) continue;
      if (n == 1) {
        part(corners, i, j);
        continue;
      }
      final near = [for (final f in fields) grid.small(f, i, j)];
      for (var a = 0; a < n; a++) {
        for (var b = 0; b < n; b++) {
          part([
            for (final v in near)
              [v[a][b], v[a + 1][b], v[a + 1][b + 1], v[a][b + 1]]
          ], i * n + a, j * n + b);
        }
      }
    }
    close(grid.nx);
  }
  return out;
}

/// Pieces that touch each other as one line, which can be dashed.
List<List<GraphPoint>> _chained(Iterable<(GraphPoint, GraphPoint)> segments) {
  final pieces = segments.toList();
  if (pieces.isEmpty) return const [];
  var size = 0.0;
  for (final (a, b) in pieces) {
    size = math.max(size, math.max((a.x - b.x).abs(), (a.y - b.y).abs()));
  }
  if (size == 0) return const [];
  final unit = size * 1e-6;
  (int, int) key(GraphPoint p) => ((p.x / unit).round(), (p.y / unit).round());
  final ends = <(int, int), List<int>>{};
  for (final (i, (a, b)) in pieces.indexed) {
    (ends[key(a)] ??= []).add(i);
    (ends[key(b)] ??= []).add(i);
  }
  final used = List.filled(pieces.length, false);
  List<GraphPoint> follow(GraphPoint from) {
    final out = <GraphPoint>[];
    var at = from;
    while (true) {
      final next = ends[key(at)]?.where((i) => !used[i]).firstOrNull;
      if (next == null) return out;
      used[next] = true;
      final (a, b) = pieces[next];
      at = key(a) == key(at) ? b : a;
      out.add(at);
    }
  }

  return [
    for (final (i, (a, b)) in pieces.indexed)
      if (!used[i])
        () {
          used[i] = true;
          return [...follow(a).reversed, a, b, ...follow(b)];
        }()
  ];
}
