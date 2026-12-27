// lib/engine/graph_figures.dart
//
// Geometry in the graph: `A = (1, 2)` is a point with a name, and
// `segment(A, B)`, `triangle ABC` or `circle(A, 3)` are drawn with it. When
// the point moves, so does everything that uses it.

import 'dart:math' as math;

import '../utils/logarithms.dart';
import 'graph_expression.dart';
import 'graph_shapes.dart';
import 'numeric_fallback.dart';
import 'statistics.dart';

/// The numbers in [e], or null if one of them has no value.
List<double>? figureValues(GraphExpression e) {
  final out = <double>[];
  for (final part in e.parts) {
    final v = NumericFallbackEvaluator.compile(readLogarithms(part))
        ?.evaluate(const {});
    if (v == null || !v.isFinite) return null;
    out.add(v);
  }
  return out;
}

/// `A_x` and `A_y` for every point with a name in [functions], also for one
/// that depends on others. [parameters] holds the sliders by slot.
Map<String, double> pointValues(
    List<String> functions, Map<int, Map<String, double>> parameters) {
  final open = <(GraphExpression, Map<String, double>)>[
    for (final (i, text) in functions.indexed)
      if (text.isNotEmpty)
        if (GraphExpression.read(text) case final read
            when read.problem == null &&
                read.kind == GraphKind.points &&
                read.name != null)
          (read, parameters[i] ?? const {})
  ];
  final out = <String, double>{};
  for (var found = true; found && open.isNotEmpty;) {
    found = false;
    for (final item in open.toList()) {
      final (read, own) = item;
      if (!read.coordinates.every(out.containsKey)) continue;
      open.remove(item);
      found = true;
      final v = figureValues(read.withValues({...own, ...out}));
      if (v == null || out.containsKey('${read.name}_x')) continue;
      out['${read.name}_x'] = v[0];
      out['${read.name}_y'] = v[1];
    }
  }
  return out;
}

/// The centre and the radius of a circle; null for three points on a line.
({GraphPoint at, double r})? circleOf(List<double> v) {
  if (v.length == 3) return (at: (x: v[0], y: v[1]), r: v[2].abs());
  if (v.length == 4) {
    return (at: (x: v[0], y: v[1]), r: _length(v[2] - v[0], v[3] - v[1]));
  }
  final bx = v[2] - v[0], by = v[3] - v[1], cx = v[4] - v[0], cy = v[5] - v[1];
  final d = 2 * (bx * cy - by * cx);
  if (d.abs() < 1e-12 * (_length(bx, by) * _length(cx, cy) + 1e-300)) return null;
  final b = bx * bx + by * by, c = cx * cx + cy * cy;
  final x = (cy * b - by * c) / d, y = (bx * c - cx * b) / d;
  return (at: (x: v[0] + x, y: v[1] + y), r: _length(x, y));
}

double _length(double x, double y) => math.sqrt(x * x + y * y);

List<GraphPoint> _pairs(List<double> v) =>
    [for (var i = 0; i + 1 < v.length; i += 2) (x: v[i], y: v[i + 1])];

/// Length of a segment or vector, area of a polygon, radius of a circle.
double? figureMeasure(GraphFigure figure, List<double> v) {
  switch (figure) {
    case GraphFigure.segment || GraphFigure.vector:
      return _length(v[2] - v[0], v[3] - v[1]);
    case GraphFigure.polygon:
      final p = _pairs(v);
      var twice = 0.0;
      for (final (i, a) in p.indexed) {
        final b = p[(i + 1) % p.length];
        twice += (a.x - p[0].x) * (b.y - p[0].y) - (b.x - p[0].x) * (a.y - p[0].y);
      }
      return twice.abs() / 2;
    case GraphFigure.circle:
      return circleOf(v)?.r;
    case GraphFigure.line ||
          GraphFigure.ray ||
          GraphFigure.histogram ||
          GraphFigure.boxplot:
      return null;
  }
}

/// Zero on a line or circle, for the points where a curve meets it.
double? Function(double x, double y)? figureSide(GraphFigure figure, List<double> v) {
  switch (figure) {
    case GraphFigure.line:
      final dx = v[2] - v[0], dy = v[3] - v[1];
      return (x, y) => (x - v[0]) * dy - (y - v[1]) * dx;
    case GraphFigure.circle:
      final c = circleOf(v);
      if (c == null) return null;
      return (x, y) => _length(x - c.at.x, y - c.at.y) - c.r;
    case _:
      return null;
  }
}

/// The part of the line from [a] to [b] that is in view. It goes on beyond
/// [a] if [before], and beyond [b] if [after].
(GraphPoint, GraphPoint)? _clipped(GraphPoint a, GraphPoint b, double xMin,
    double xMax, double yMin, double yMax,
    {bool before = false, bool after = false}) {
  final dx = b.x - a.x, dy = b.y - a.y;
  if (dx == 0 && dy == 0) return null;
  var from = before ? double.negativeInfinity : 0.0;
  var to = after ? double.infinity : 1.0;
  for (final (d, low, high) in [
    (dx, xMin - a.x, xMax - a.x),
    (dy, yMin - a.y, yMax - a.y)
  ]) {
    if (d == 0) {
      if (low > 0 || high < 0) return null;
      continue;
    }
    final s = low / d, t = high / d;
    from = math.max(from, math.min(s, t));
    to = math.min(to, math.max(s, t));
  }
  if (from > to) return null;
  return (
    (x: a.x + from * dx, y: a.y + from * dy),
    (x: a.x + to * dx, y: a.y + to * dy)
  );
}

/// What is to be drawn of [e], nothing if it is out of view.
GraphShape figureShape(GraphExpression e,
    {required double xMin,
    required double xMax,
    required double yMin,
    required double yMax}) {
  const nothing = GraphShape();
  final v = figureValues(e), figure = e.figure;
  if (v == null || figure == null) return nothing;
  bool seen(List<GraphPoint> line) {
    for (var i = 1; i < line.length; i++) {
      if (_clipped(line[i - 1], line[i], xMin, xMax, yMin, yMax) != null) {
        return true;
      }
    }
    return false;
  }

  switch (figure) {
    case GraphFigure.segment || GraphFigure.vector:
      final line = _pairs(v);
      return seen(line)
          ? GraphShape(lines: [line], arrow: figure == GraphFigure.vector)
          : nothing;
    case GraphFigure.line || GraphFigure.ray:
      final [a, b] = _pairs(v);
      final part = _clipped(a, b, xMin, xMax, yMin, yMax,
          before: figure == GraphFigure.line, after: true);
      return part == null
          ? nothing
          : GraphShape(lines: [
              [part.$1, part.$2]
            ]);
    case GraphFigure.polygon:
      final corners = _pairs(v);
      final edge = [...corners, corners.first];
      // From far inside no edge is in view.
      var inside = false;
      final x = (xMin + xMax) / 2, y = (yMin + yMax) / 2;
      for (var i = 1; i < edge.length; i++) {
        final a = edge[i - 1], b = edge[i];
        if ((a.y > y) != (b.y > y) &&
            x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x) {
          inside = !inside;
        }
      }
      return inside || seen(edge)
          ? GraphShape(lines: [edge], areas: [corners])
          : nothing;
    case GraphFigure.circle:
      final c = circleOf(v);
      if (c == null || c.r == 0) return nothing;
      final line = [
        for (var i = 0; i <= 360; i++)
          (
            x: c.at.x + c.r * math.cos(i * math.pi / 180),
            y: c.at.y + c.r * math.sin(i * math.pi / 180)
          )
      ];
      return seen(line) ? GraphShape(lines: [line]) : nothing;
    case GraphFigure.histogram:
      final bars = [
        for (final (:from, :to, :count) in histogramBars(v))
          if (count > 0)
            [
              (x: from, y: 0.0), (x: from, y: count.toDouble()), //
              (x: to, y: count.toDouble()), (x: to, y: 0.0)
            ]
      ];
      return bars.any((b) => seen([...b, b.first]))
          ? GraphShape(lines: [for (final b in bars) [...b, b.first]], areas: bars)
          : nothing;
    case GraphFigure.boxplot:
      final s = Statistics.describe(v);
      // Whiskers reach as far as 1.5 times the box, points beyond are alone.
      final near = [
        for (final x in v)
          if (x >= s.q1 - 1.5 * s.iqr && x <= s.q3 + 1.5 * s.iqr) x
      ];
      final b = (
        q1: s.q1, q3: s.q3, median: s.median, //
        lowerWhisker: near.reduce(math.min), upperWhisker: near.reduce(math.max),
        outliers: [for (final x in v) if (!near.contains(x)) x]
      );
      const low = 0.5, high = 1.5, middle = 1.0;
      final box = [
        (x: b.q1, y: low), (x: b.q1, y: high), //
        (x: b.q3, y: high), (x: b.q3, y: low)
      ];
      List<GraphPoint> upright(double x, [double half = 0.5]) =>
          [(x: x, y: middle - half), (x: x, y: middle + half)];
      final lines = [
        [...box, box.first], upright(b.median), //
        upright(b.lowerWhisker, 0.25), upright(b.upperWhisker, 0.25),
        [(x: b.lowerWhisker, y: middle), (x: b.q1, y: middle)],
        [(x: b.q3, y: middle), (x: b.upperWhisker, y: middle)],
        // A small cross for what lies far out
        for (final x in b.outliers) ...[
          [(x: x - 0.1, y: middle - 0.1), (x: x + 0.1, y: middle + 0.1)],
          [(x: x - 0.1, y: middle + 0.1), (x: x + 0.1, y: middle - 0.1)],
        ]
      ];
      return lines.any(seen) ? GraphShape(lines: lines, areas: [box]) : nothing;
  }
}

/// How many of [values] there are in which range. Few whole numbers have a bar
/// each, with the number in its middle.
List<({double from, double to, int count})> histogramBars(List<double> values) {
  if (values.isEmpty) return const [];
  final low = values.reduce(math.min), high = values.reduce(math.max);
  double from, width;
  int n;
  if (values.every((v) => v == v.roundToDouble()) && high - low < 25) {
    (from, width, n) = (low - 0.5, 1, (high - low).round() + 1);
  } else if (high == low) {
    (from, width, n) = (low - 0.5, 1, 1);
  } else {
    // Sturges, with a width that is a round number
    final rough = (high - low) / (math.log(values.length) / math.ln2 + 1).ceil();
    final power = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
    width = power * [1, 2, 5, 10].firstWhere((f) => f * power >= rough * 0.999);
    from = (low / width).floorToDouble() * width;
    n = ((high - from) / width).floor() + 1;
  }
  final counts = List.filled(n, 0);
  for (final v in values) {
    counts[((v - from) / width).floor().clamp(0, n - 1)]++;
  }
  return [
    for (var i = 0; i < n; i++)
      (from: from + i * width, to: from + (i + 1) * width, count: counts[i])
  ];
}

/// [text], points, with the one at [index] at ([x], [y]). Only plain numbers
/// change; the letters that have to are in `sliders`. Null if nothing can.
({String text, Map<String, double> sliders})? movePoint(
    String text, int index, double x, double y) {
  final read = GraphExpression.read(text);
  if (read.problem != null ||
      read.kind != GraphKind.points ||
      read.conditions.isNotEmpty ||
      2 * index + 1 >= read.parts.length) {
    return null;
  }
  final parts = [...read.parts];
  final sliders = <String, double>{};
  var moves = false;
  for (final (i, to) in [(2 * index, x), (2 * index + 1, y)]) {
    final bare = parts[i].replaceAll(RegExp(r'[()\s]'), '');
    if (double.tryParse(bare) != null) {
      parts[i] = _number(to);
      moves = true;
    } else if (read.parameters.contains(bare)) {
      sliders[bare] = to;
      moves = true;
    }
  }
  if (!moves) return null;
  final pairs = [
    for (var i = 0; i < parts.length; i += 2) '(${parts[i]}, ${parts[i + 1]})'
  ].join(', ');
  return (
    text: read.name == null ? pairs : '${read.name} = $pairs',
    sliders: sliders
  );
}

String _number(double v) {
  if (v == 0) return '0';
  final text = v.toStringAsPrecision(12);
  if (!text.contains('e')) {
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }
  final [body, power] = text.split('e');
  return '${body.replaceFirst(RegExp(r'\.?0+$'), '')}*10^(${int.parse(power)})';
}
