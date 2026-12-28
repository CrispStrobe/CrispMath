// lib/widgets/triangle_plot.dart
//
// A triangle as it is, with its corners, sides and angles.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/triangle_solver.dart';
import '../utils/number_separators.dart';
import 'module_page.dart' show formatModuleNumber;

class TrianglePlot extends StatelessWidget {
  const TrianglePlot(
      {super.key,
      required this.triangle,
      required this.given,
      required this.label});
  final Triangle triangle;

  /// The names of the values that were typed; the others stand out.
  final Set<String> given;
  final String label;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth;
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
                size: Size(width, (width * .5).clamp(220, 320).toDouble()),
                painter: _TrianglePainter(
                    triangle,
                    given,
                    theme.colorScheme,
                    theme.textTheme.bodyMedium ?? const TextStyle(),
                    MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.6)),
              ),
            ),
          ),
        );
      });
}

class _TrianglePainter extends CustomPainter {
  _TrianglePainter(
      this.triangle, this.given, this.scheme, this.style, this.scaler);

  final Triangle triangle;
  final Set<String> given;
  final ColorScheme scheme;
  final TextStyle style;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final corners = triangle.corners;
    final left = corners.map((p) => p.$1).reduce(math.min);
    final right = corners.map((p) => p.$1).reduce(math.max);
    final top = corners[2].$2;
    // Room for the names around it
    final space = scaler.scale(14);
    final room = Size(size.width - 13 * space, size.height - 5 * space);
    final unit = math.min(room.width / (right - left), room.height / top);
    if (!unit.isFinite || unit <= 0) return;
    final dx = (size.width - (right - left) * unit) / 2;
    final dy = (size.height + top * unit) / 2;
    final points = [
      for (final (x, y) in corners)
        Offset(dx + (x - left) * unit, dy - y * unit)
    ];
    final shape = Path()..addPolygon(points, true);
    canvas.drawPath(
        shape, Paint()..color = scheme.primary.withValues(alpha: .08));
    canvas.drawPath(
        shape,
        Paint()
          ..color = scheme.primary
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2);

    final middle = (points[0] + points[1] + points[2]) / 3;
    final edge = Paint()
      ..color = scheme.onSurfaceVariant
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < 3; i++) {
      final at = points[i], p = points[(i + 1) % 3], q = points[(i + 2) % 3];
      final name = 'ABC'[i], side = 'abc'[i];

      // The angle, a square for 90°
      final u = (p - at) / (p - at).distance, v = (q - at) / (q - at).distance;
      final reach = math.min(
          20.0, .3 * math.min((p - at).distance, (q - at).distance));
      if ((triangle[name] - 90).abs() < 1e-7) {
        final r = reach * .7;
        canvas.drawPath(
            Path()
              ..moveTo((at + u * r).dx, (at + u * r).dy)
              ..lineTo((at + (u + v) * r).dx, (at + (u + v) * r).dy)
              ..lineTo((at + v * r).dx, (at + v * r).dy),
            edge);
      } else {
        final start = u.direction;
        var sweep = v.direction - start;
        if (sweep > math.pi) sweep -= 2 * math.pi;
        if (sweep < -math.pi) sweep += 2 * math.pi;
        canvas.drawArc(Rect.fromCircle(center: at, radius: reach), start,
            sweep, false, edge);
      }
      _write(canvas, size, '$name ${showLocalValues(_number(triangle[name]))}°', at,
          at - middle, name);

      // The side across, away from the corner it belongs to
      final half = (p + q) / 2;
      var out = Offset(-(q - p).dy, (q - p).dx);
      if ((out.dx * (at - half).dx + out.dy * (at - half).dy) > 0) out = -out;
      _write(canvas, size, '$side = ${showLocalValues(_number(triangle[side]))}', half, out, side);
    }
  }

  static String _number(double v) {
    if ((v - v.roundToDouble()).abs() < 1e-9 || v.abs() >= 1e5 || v.abs() < .1) {
      return formatModuleNumber(v);
    }
    return v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  /// [text] beside [at], on the side that [away] points to.
  void _write(Canvas canvas, Size size, String text, Offset at, Offset away,
      String name) {
    final words = TextPainter(
        text: TextSpan(
            text: text,
            style: style.copyWith(
                color: given.contains(name) ? scheme.onSurface : scheme.primary)),
        textScaler: scaler,
        textDirection: TextDirection.ltr)
      ..layout();
    final u = away / away.distance;
    final middle = at +
        Offset(u.dx * (words.width / 2 + 8), u.dy * (words.height / 2 + 8));
    final box = Offset(
        (middle.dx - words.width / 2)
            .clamp(4, math.max(4, size.width - words.width - 4)),
        (middle.dy - words.height / 2)
            .clamp(2, math.max(2, size.height - words.height - 2)));
    words.paint(canvas, box);
    words.dispose();
  }

  @override
  bool shouldRepaint(_TrianglePainter old) =>
      old.triangle != triangle ||
      old.scheme != scheme ||
      old.scaler != scaler ||
      old.given.length != given.length;
}
