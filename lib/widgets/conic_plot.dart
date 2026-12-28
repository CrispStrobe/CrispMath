// lib/widgets/conic_plot.dart
//
// A conic section as it looks: the curve with its foci, axes of the plane at
// the same scale, and the lines that belong to it (asymptotes, directrix).

import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../engine/conic_math.dart';
import '../utils/number_separators.dart';
import 'stat_charts.dart' show niceTicks, tickLabel;

/// The part of the plane that shows what matters of [conic], in the
/// proportions of [size]. Null when the conic has no points.
Rect? conicWindow(ConicAnalysis conic, Size size) {
  Rect? area;
  Rect around(ConicPoint p, double dx, [double? dy]) => Rect.fromCenter(
      center: Offset(p.x, p.y), width: 2 * dx, height: 2 * (dy ?? dx));
  final center = conic.center;
  if (conic.lines.isNotEmpty) {
    final feet = [
      if (center != null)
        center
      else
        for (final l in conic.lines)
          (
            x: l.a * l.c / (l.a * l.a + l.b * l.b),
            y: l.b * l.c / (l.a * l.a + l.b * l.b)
          )
    ];
    for (final foot in feet) {
      final far = math.max(3.0, 1.2 * math.max(foot.x.abs(), foot.y.abs()));
      final part = around(foot, far);
      area = area == null ? part : area.expandToInclude(part);
    }
  } else if (conic.directrix != null) {
    final v = conic.vertices.single, f = conic.foci.single;
    final dx = f.x - v.x, dy = f.y - v.y;
    area = around(
        (x: v.x + 5 * dx, y: v.y + 5 * dy), 6 * math.sqrt(dx * dx + dy * dy));
  } else if (conic.kind == ConicKind.hyperbola && center != null) {
    area = around(center, 2.2 * conic.semiMajor! * conic.eccentricity!);
  } else if (center != null && conic.semiMajor != null) {
    final a = conic.semiMajor!, b = conic.semiMinor!;
    final end = conic.vertices.isEmpty ? null : conic.vertices.last;
    final cos = end == null ? 1.0 : (end.x - center.x) / a;
    final sin = end == null ? 0.0 : (end.y - center.y) / a;
    double reach(double u, double v) =>
        1.25 * math.sqrt(a * a * u * u + b * b * v * v);
    area = around(center, reach(cos, sin), reach(sin, cos));
  } else if (center != null) {
    area = around(
        center, math.max(3, 1.2 * math.max(center.x.abs(), center.y.abs())));
  }
  if (area == null) return null;

  // The axes tell where the curve is, if they are not too far away.
  final withOrigin = area.expandToInclude(Rect.fromCenter(
      center: Offset.zero,
      width: area.longestSide * .1,
      height: area.longestSide * .1));
  if (withOrigin.longestSide <= 2.5 * area.longestSide) area = withOrigin;

  final unit = math.max(area.width / size.width, area.height / size.height);
  final window = Rect.fromCenter(
      center: area.center,
      width: size.width * unit,
      height: size.height * unit);
  return window.isFinite && window.width > 0 ? window : null;
}

/// The real solutions of `a t² + b t + c = 0`, the smaller one first. One that
/// counts twice is there twice.
(double, double)? _roots(double a, double b, double c) {
  if (a == 0) {
    if (b == 0) return null;
    return (-c / b, -c / b);
  }
  final square = b * b - 4 * a * c;
  if (square < -1e-12 * (b * b + (4 * a * c).abs())) return null;
  final root = math.sqrt(math.max(0, square));
  final first = (-b - root) / (2 * a), second = (-b + root) / (2 * a);
  return first <= second ? (first, second) : (second, first);
}

class ConicPlot extends StatelessWidget {
  const ConicPlot({super.key, required this.conic, required this.label});
  final ConicAnalysis conic;
  final String label;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
        final size = Size(width, (width * .55).clamp(220, 360).toDouble());
        final window = conicWindow(conic, size);
        if (window == null) return const SizedBox.shrink();
        final theme = Theme.of(context);
        return Semantics(
          image: true,
          container: true,
          label: label,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
              color: theme.colorScheme.surfaceContainerLow,
              child: CustomPaint(
                size: size,
                painter: _ConicPainter(
                    conic,
                    window,
                    theme.colorScheme,
                    theme.textTheme.bodySmall ?? const TextStyle(),
                    MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.6)),
              ),
            ),
          ),
        );
      });
}

class _ConicPainter extends CustomPainter {
  _ConicPainter(this.conic, this.window, this.scheme, this.style, this.scaler);

  final ConicAnalysis conic;
  final Rect window;
  final ColorScheme scheme;
  final TextStyle style;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = window.width / size.width;
    double px(double x) => (x - window.left) / unit;
    // `Rect` counts downwards; y goes up.
    double py(double y) => size.height - (y - window.top) / unit;
    double x(double px) => window.left + px * unit;
    double y(double py) => window.top + (size.height - py) * unit;

    final numbers = _axes(canvas, size, px, py);

    final helper = Paint()
      ..color = scheme.onSurfaceVariant
      ..strokeWidth = 1.2;
    for (final line in [
      ...conic.asymptotes,
      if (conic.directrix != null) conic.directrix!
    ]) {
      final ends = _across(line);
      if (ends == null) continue;
      _dashed(canvas, Offset(px(ends.$1.dx), py(ends.$1.dy)),
          Offset(px(ends.$2.dx), py(ends.$2.dy)), helper);
    }

    // Where the curve runs flat, every column of pixels has its points on it;
    // where it is steep, every row has.
    final ConicAnalysis(:a, :b, :c, :d, :e, :f) = conic;
    final curve = <Offset>[];
    void scan(double length, (double, double)? Function(double at) roots,
        Offset Function(double at, double root) place) {
      List<Offset>? before;
      for (var i = 0.0; i <= length; i++) {
        final found = roots(i);
        final now =
            found == null ? null : [place(i, found.$1), place(i, found.$2)];
        if (before != null && now != null) {
          for (var k = 0; k < 2; k++) {
            if ((now[k] - before[k]).distance <= 2) {
              curve
                ..add(before[k])
                ..add(now[k]);
            }
          }
        }
        before = now;
      }
    }

    scan(size.width, (at) {
      final v = x(at);
      return _roots(c, b * v + e, a * v * v + d * v + f);
    }, (at, root) => Offset(at, py(root)));
    scan(size.height, (at) {
      final v = y(at);
      return _roots(a, b * v + d, c * v * v + e * v + f);
    }, (at, root) => Offset(px(root), at));
    canvas.drawPoints(
        PointMode.lines,
        curve,
        Paint()
          ..color = scheme.primary
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round);

    // The curve does not run through the numbers.
    for (final (text, at) in numbers) {
      _text(text, scheme.surfaceContainerLow, border: true).paint(canvas, at);
      _text(text, scheme.onSurfaceVariant).paint(canvas, at);
    }

    void dot(ConicPoint point, Color color,
        [String? name, Offset side = const Offset(0, 1)]) {
      final at = Offset(px(point.x), py(point.y));
      canvas
        ..drawCircle(at, 5.5, Paint()..color = scheme.surfaceContainerLow)
        ..drawCircle(at, 4, Paint()..color = color);
      if (name != null) {
        final text = _text(name, scheme.onSurface);
        text.paint(
            canvas, at + side * 16 - Offset(text.width, text.height) / 2);
      }
    }

    final center = conic.center;
    if (center != null) dot(center, scheme.onSurfaceVariant);
    for (final (i, focus) in conic.foci.indexed) {
      // The name is where the curve is not: inside a branch, away from its
      // vertex. An ellipse has room below.
      final vertex = conic.kind == ConicKind.ellipse
          ? null
          : conic.vertices.elementAtOrNull(i);
      final way = vertex == null
          ? const Offset(0, 1)
          : Offset(focus.x - vertex.x, vertex.y - focus.y);
      dot(focus, scheme.onSurface,
          conic.foci.length == 1 ? 'F' : ['F₁', 'F₂'][i], way / way.distance);
    }
    if (conic.directrix != null) dot(conic.vertices.single, scheme.primary);
  }

  /// Draws the grid and gives the numbers that belong to it.
  List<(String, Offset)> _axes(Canvas canvas, Size size,
      double Function(double) px, double Function(double) py) {
    final numbers = <(String, Offset)>[];
    final grid = Paint()
      ..color = scheme.outlineVariant.withValues(alpha: .4)
      ..strokeWidth = 1;
    final axis = Paint()
      ..color = scheme.outline
      ..strokeWidth = 1;
    final ticks = niceTicks(
        window.left, window.right, (size.width / 70).round().clamp(3, 10));
    final step = ticks.length > 1 ? ticks[1] - ticks[0] : window.width;
    // The labels stay in the picture when the axes are not in it.
    final x0 = px(0).clamp(0.0, size.width);
    final y0 = py(0).clamp(0.0, size.height);
    for (final tick in ticks) {
      canvas.drawLine(Offset(px(tick), 0), Offset(px(tick), size.height),
          tick == 0 ? axis : grid);
      if (tick == 0) continue;
      final text = _text(tickLabel(tick, step), scheme.onSurfaceVariant);
      final left = px(tick) - text.width / 2;
      if (left < 2 || left + text.width > size.width - 2) continue;
      numbers.add((
        tickLabel(tick, step),
        Offset(left, math.min(y0 + 3, size.height - text.height - 2))
      ));
    }
    final first = (window.top / step).ceil(),
        last = (window.bottom / step).floor();
    for (var i = first; i <= last; i++) {
      final y = py(i * step);
      canvas.drawLine(
          Offset(0, y), Offset(size.width, y), i == 0 ? axis : grid);
      if (i == 0) continue;
      final text = _text(tickLabel(i * step, step), scheme.onSurfaceVariant);
      final top = y - text.height / 2;
      if (top < 2 || top + text.height > size.height - 2) continue;
      numbers.add((
        tickLabel(i * step, step),
        Offset(math.max(x0 - text.width - 5, 4), top)
      ));
    }
    return numbers;
  }

  /// Where [line] enters and leaves the window.
  (Offset, Offset)? _across(ConicLine line) {
    final points = <Offset>[
      if (line.b != 0)
        for (final x in [window.left, window.right])
          Offset(x, (line.c - line.a * x) / line.b),
      if (line.a != 0)
        for (final y in [window.top, window.bottom])
          Offset((line.c - line.b * y) / line.a, y),
    ];
    final edge = window.inflate(window.width * 1e-9);
    final inside = points.where(edge.contains).toList();
    if (inside.length < 2) return null;
    final from = inside.first;
    final to = inside
        .reduce((p, q) => (p - from).distance > (q - from).distance ? p : q);
    return (from, to);
  }

  void _dashed(Canvas canvas, Offset from, Offset to, Paint paint) {
    final length = (to - from).distance;
    if (length == 0) return;
    final way = (to - from) / length;
    for (var at = 0.0; at < length; at += 10) {
      canvas.drawLine(
          from + way * at, from + way * math.min(at + 6, length), paint);
    }
  }

  TextPainter _text(String text, Color color, {bool border = false}) =>
      TextPainter(
        text: TextSpan(
            text: showLocalValues(text),
            style: border
                // A style has a colour or a paint.
                ? style.merge(TextStyle(
                    foreground: Paint()
                      ..color = color
                      ..style = PaintingStyle.stroke
                      ..strokeJoin = StrokeJoin.round
                      ..strokeWidth = 4))
                : style.copyWith(color: color)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();

  @override
  bool shouldRepaint(_ConicPainter old) =>
      old.conic != conic || old.window != window || old.scheme != scheme;
}
