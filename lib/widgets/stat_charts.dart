// lib/widgets/stat_charts.dart
//
// The charts of the statistics module: a histogram with its box plot, a
// scatter plot with its fitted curve, and a distribution with the shaded
// probability. One colour carries the data; everything else stays quiet. A
// pointer reads values off, and where the chart can change an input, dragging
// in it does.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/number_separators.dart';

/// Round numbers from [min] to [max], about [count] steps apart.
List<double> niceTicks(double min, double max, int count) {
  final step = niceStep((max - min) / math.max(1, count));
  if (!step.isFinite || step <= 0) return [min];
  final first = (min / step - 1e-9).ceil();
  final last = (max / step + 1e-9).floor();
  return [for (var i = first; i <= last; i++) i == 0 ? 0 : i * step];
}

/// The next larger one of 1, 2, 5, 10, 20, 50, ...
double niceStep(double raw) {
  if (!raw.isFinite || raw <= 0) return double.nan;
  final power = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final factor = raw / power;
  final nice = factor <= 1.0000001
      ? 1
      : factor <= 2.0000001
          ? 2
          : factor <= 5.0000001
              ? 5
              : 10;
  return nice * power;
}

/// [value] with just the digits that tell it from its neighbours [step] away.
String tickLabel(double value, double step) {
  if (value == 0) return '0';
  final size = math.max(value.abs(), step.abs());
  if (size >= 1e7 || size < 1e-4) {
    final digits = (math.log(size / step) / math.ln10).ceil().clamp(0, 12);
    return value
        .toStringAsExponential(digits)
        .replaceFirst(RegExp(r'\.?0+(?=e)'), '')
        .replaceFirst('e+', 'e');
  }
  final decimals = (-(math.log(step) / math.ln10)).ceil().clamp(0, 10);
  final text = value.toStringAsFixed(decimals);
  return decimals == 0
      ? text
      : text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

/// Whether numbers from [min] to [max] can be laid out along an axis.
bool canChart(double min, double max) {
  final span = max - min;
  final size = math.max(min.abs(), max.abs());
  return span.isFinite && span > 1e-150 && size < 1e150 && span / size > 1e-9;
}

/// The bars of a histogram.
class HistogramBins {
  HistogramBins._(this.start, this.width, this.counts, this.wholeNumbers);

  final double start, width;
  final List<int> counts;

  /// Every bar stands for one whole number and is centred on it.
  final bool wholeNumbers;

  double get end => start + width * counts.length;

  /// Freedman-Diaconis width, rounded to a number that reads well. Null when
  /// the values are all the same or cannot be charted.
  static HistogramBins? of(List<double> data, {required double iqr}) {
    if (data.length < 2) return null;
    final min = data.reduce(math.min), max = data.reduce(math.max);
    if (!canChart(min, max)) return null;
    final span = max - min;
    final whole = data.every((v) => v == v.roundToDouble()) && max.abs() < 1e9;
    final sturges = span / (math.log(data.length) / math.ln2 + 1);
    var raw = iqr > 0 ? 2 * iqr / math.pow(data.length, 1 / 3) : sturges;
    raw = raw.clamp(span / 24, span / 4);
    // The nearest number that reads well, not the next larger one.
    var width = niceStep(raw / 1.5);
    if (whole && (span <= 12 || width < 1)) width = 1;
    final single = whole && width == 1;
    final start = single ? min - .5 : (min / width + 1e-9).floor() * width;
    final counts = <int>[];
    for (final v in data) {
      final i = math.max(0, ((v - start) / width + 1e-9).floor());
      while (counts.length <= i) {
        counts.add(0);
      }
      counts[i]++;
    }
    return HistogramBins._(start, width, counts, single);
  }

  String label(int i) {
    final from = start + i * width;
    return wholeNumbers
        ? tickLabel(from + .5, 1)
        : '${tickLabel(from, width)} – ${tickLabel(from + width, width)}';
  }
}

/// Histogram of a sample, with its box plot on the same axis below.
class HistogramChart extends StatelessWidget {
  const HistogramChart({
    super.key,
    required this.bins,
    required this.quartiles,
    required this.countLabel,
    required this.semanticLabel,
  });

  final HistogramBins bins;

  /// Minimum, lower quartile, median, upper quartile, maximum.
  final List<double> quartiles;
  final String Function(int count) countLabel;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => _ChartSurface(
        semanticLabel: semanticLabel,
        painter: (look, pointer) => _HistogramPainter(this, look, pointer),
      );
}

/// Points and the curve fitted to them.
class ScatterChart extends StatelessWidget {
  const ScatterChart({
    super.key,
    required this.xs,
    required this.ys,
    required this.fit,
    required this.format,
    required this.semanticLabel,
    this.predictAt,
  });

  final List<double> xs, ys;
  final double Function(double x)? fit;
  final String Function(double value) format;
  final String semanticLabel;

  /// Where the curve is read off; the chart reaches at least this far.
  final double? predictAt;

  @override
  Widget build(BuildContext context) => _ChartSurface(
        semanticLabel: semanticLabel,
        painter: (look, pointer) => _ScatterPainter(this, look, pointer),
      );
}

/// A density curve with the area from [shadeFrom] to [shadeTo] filled.
class DensityChart extends StatelessWidget {
  const DensityChart({
    super.key,
    required this.density,
    required this.min,
    required this.max,
    required this.shadeFrom,
    required this.shadeTo,
    required this.semanticLabel,
    this.caption,
    this.onDrag,
  });

  final double Function(double x) density;
  final double min, max;
  final double? shadeFrom, shadeTo;
  final String semanticLabel;
  final String? caption;

  /// Called with the place that was touched, rounded to a readable number.
  final void Function(double x, bool start)? onDrag;

  @override
  Widget build(BuildContext context) => _ChartSurface(
        semanticLabel: semanticLabel,
        painter: (look, pointer) => _DensityPainter(this, look, pointer),
        onDrag: onDrag == null
            ? null
            : (share, start) {
                final step = niceStep((max - min) / 200);
                final x = ((min + share * (max - min)) / step).round() * step;
                onDrag!(double.parse(tickLabel(x, step)), start);
              },
      );
}

/// The probabilities of whole numbers, filled up to and including [upTo].
class ProbabilityBarChart extends StatelessWidget {
  const ProbabilityBarChart({
    super.key,
    required this.probability,
    required this.first,
    required this.last,
    required this.upTo,
    required this.format,
    required this.semanticLabel,
    this.caption,
    this.onPick,
  });

  final double Function(int k) probability;
  final int first, last;
  final int? upTo;
  final String Function(double value) format;
  final String semanticLabel;
  final String? caption;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) => _ChartSurface(
        semanticLabel: semanticLabel,
        painter: (look, pointer) => _ProbabilityPainter(this, look, pointer),
        onDrag: onPick == null
            ? null
            : (share, _) => onPick!(
                math.min(last, first + (share * (last - first + 1)).floor())),
      );
}

const double _side = 12;

class _Look {
  _Look(BuildContext context)
      : scheme = Theme.of(context).colorScheme,
        scaler = MediaQuery.textScalerOf(context)
            .clamp(minScaleFactor: 1, maxScaleFactor: 1.6),
        style = Theme.of(context).textTheme.bodySmall ?? const TextStyle();

  final ColorScheme scheme;
  final TextScaler scaler;
  final TextStyle style;

  Color get data => scheme.primary;
  Color get quiet => scheme.onSurfaceVariant.withValues(alpha: .35);
  Color get grid => scheme.outlineVariant.withValues(alpha: .6);
  Color get surface => scheme.surfaceContainerLow;

  TextPainter text(String text, {bool strong = false}) => TextPainter(
        text: TextSpan(
            text: showLocalValues(text),
            style: style.copyWith(
                color: strong ? scheme.onSurface : scheme.onSurfaceVariant,
                fontWeight: strong ? FontWeight.w600 : null)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
}

class _ChartSurface extends StatefulWidget {
  const _ChartSurface({
    required this.semanticLabel,
    required this.painter,
    this.onDrag,
  });

  final String semanticLabel;
  final _ChartPainter Function(_Look look, Offset? pointer) painter;

  /// Where along the plot it was touched, from 0 to 1, and whether the touch
  /// began there.
  final void Function(double share, bool start)? onDrag;

  @override
  State<_ChartSurface> createState() => _ChartSurfaceState();
}

class _ChartSurfaceState extends State<_ChartSurface> {
  Offset? _pointer;

  void _point(Offset? at) => setState(() => _pointer = at);

  void _drag(Offset at, double width, bool start) => widget.onDrag
      ?.call(((at.dx - _side) / (width - 2 * _side)).clamp(0, 1), start);

  @override
  Widget build(BuildContext context) {
    final look = _Look(context);
    final drags = widget.onDrag != null;
    return Semantics(
      container: true,
      image: true,
      label: widget.semanticLabel,
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth;
          return MouseRegion(
            cursor:
                drags ? SystemMouseCursors.resizeLeftRight : MouseCursor.defer,
            onHover: (e) => _point(e.localPosition),
            onExit: (_) => _point(null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) {
                if (!drags) _point(e.localPosition);
              },
              onTapUp: (e) => _drag(e.localPosition, width, true),
              onHorizontalDragStart: (e) {
                _point(drags ? null : e.localPosition);
                _drag(e.localPosition, width, true);
              },
              onHorizontalDragUpdate: (e) {
                if (!drags) _point(e.localPosition);
                _drag(e.localPosition, width, false);
              },
              child: CustomPaint(
                size: Size(width, (width * .6).clamp(220, 320)),
                painter: widget.painter(look, _pointer),
              ),
            ),
          );
        }),
      ),
    );
  }
}

abstract class _ChartPainter extends CustomPainter {
  _ChartPainter(this.look, this.pointer);

  final _Look look;
  final Offset? pointer;

  double get _line => look.text('0').height;

  Paint get _hairline => Paint()
    ..color = look.grid
    ..strokeWidth = 1;

  double _px(double x, double min, double max, Rect plot) =>
      plot.left + (x - min) / (max - min) * plot.width;

  /// Labels below [y], leaving out those that would run into each other.
  void _xAxis(Canvas canvas, Rect plot, double y, double min, double max) {
    final ticks = niceTicks(min, max, (plot.width / 55).floor().clamp(2, 9));
    final step = ticks.length > 1 ? ticks[1] - ticks[0] : max - min;
    var free = plot.left - _side;
    for (final tick in ticks) {
      final text = look.text(tickLabel(tick, step));
      final x = _px(tick, min, max, plot);
      final left = (x - text.width / 2)
          .clamp(plot.left - _side, plot.right + _side - text.width);
      if (left < free) continue;
      free = left + text.width + 8;
      canvas.drawLine(Offset(x, y), Offset(x, y + 4), _hairline);
      text.paint(canvas, Offset(left, y + 6));
    }
  }

  void _caption(Canvas canvas, Size size, String? caption) {
    if (caption == null) return;
    look.text(caption, strong: true).paint(canvas, const Offset(_side, 6));
  }

  void _tooltip(Canvas canvas, Size size, Offset at, String label) {
    final text = look.text(label, strong: true);
    final width = text.width + 16, height = text.height + 10;
    var top = at.dy - height - 10;
    if (top < 0) top = math.min(at.dy + 14, size.height - height);
    final left = (at.dx - width / 2)
        .clamp(0.0, math.max(0.0, size.width - width))
        .toDouble();
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(left, top, width, height), const Radius.circular(6)),
        Paint()..color = look.scheme.surfaceContainerHighest);
    text.paint(canvas, Offset(left + 8, top + 5));
  }

  void _bar(Canvas canvas, double left, double right, double top, double bottom,
      Color color) {
    final gap = right - left > 5 ? 1.0 : 0.0;
    final radius = Radius.circular(math.min(4, (right - left) / 4));
    canvas.drawRRect(
        RRect.fromRectAndCorners(
            Rect.fromLTRB(
                left + gap, math.min(top, bottom - 1), right - gap, bottom),
            topLeft: radius,
            topRight: radius),
        Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => true;
}

class _HistogramPainter extends _ChartPainter {
  _HistogramPainter(this.chart, super.look, super.pointer);
  final HistogramChart chart;

  @override
  void paint(Canvas canvas, Size size) {
    final bins = chart.bins;
    final top = bins.counts.reduce(math.max);
    const box = 34.0;
    final counts = [
      for (final t in niceTicks(0, top.toDouble(), 4))
        if (t == t.roundToDouble() && t > 0) t
    ];
    final gutter =
        counts.isEmpty ? 0.0 : look.text(tickLabel(counts.last, 1)).width + 8;
    final plot = Rect.fromLTRB(
        _side + gutter, 14, size.width - _side, size.height - _line - 10 - box);
    double y(double count) => plot.bottom - count / top * plot.height;
    double x(double v) => _px(v, bins.start, bins.end, plot);

    for (final tick in counts) {
      canvas.drawLine(
          Offset(plot.left, y(tick)), Offset(plot.right, y(tick)), _hairline);
      final text = look.text(tickLabel(tick, 1));
      text.paint(canvas,
          Offset(plot.left - 8 - text.width, y(tick) - text.height / 2));
    }

    final at = pointer;
    final hit = at == null || at.dx < plot.left || at.dx > plot.right
        ? null
        : math.min(bins.counts.length - 1,
            ((at.dx - plot.left) / plot.width * bins.counts.length).floor());
    for (var i = 0; i < bins.counts.length; i++) {
      if (bins.counts[i] == 0) continue;
      _bar(
          canvas,
          x(bins.start + i * bins.width),
          x(bins.start + (i + 1) * bins.width),
          y(bins.counts[i].toDouble()),
          plot.bottom,
          hit == null || hit == i
              ? look.data
              : look.data.withValues(alpha: .5));
    }
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, _hairline);

    // Box plot: whiskers to the extremes, box between the quartiles.
    final q = chart.quartiles.map(x).toList();
    final middle = plot.bottom + box / 2;
    final stroke = Paint()
      ..color = look.scheme.onSurfaceVariant
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas
      ..drawLine(Offset(q[0], middle), Offset(q[1], middle), stroke)
      ..drawLine(Offset(q[3], middle), Offset(q[4], middle), stroke)
      ..drawLine(Offset(q[0], middle - 4), Offset(q[0], middle + 4), stroke)
      ..drawLine(Offset(q[4], middle - 4), Offset(q[4], middle + 4), stroke);
    final body = RRect.fromRectAndRadius(
        Rect.fromLTRB(q[1], middle - 8, math.max(q[3], q[1] + 1), middle + 8),
        const Radius.circular(3));
    canvas
      ..drawRRect(body, Paint()..color = look.data.withValues(alpha: .15))
      ..drawRRect(body, stroke)
      ..drawLine(
          Offset(q[2], middle - 8),
          Offset(q[2], middle + 8),
          Paint()
            ..color = look.data
            ..strokeWidth = 3);

    _xAxis(canvas, plot, plot.bottom + box, bins.start, bins.end);
    if (hit != null) {
      _tooltip(
          canvas,
          size,
          Offset(plot.left + (hit + .5) * plot.width / bins.counts.length,
              y(bins.counts[hit].toDouble())),
          '${bins.label(hit)}: ${chart.countLabel(bins.counts[hit])}');
    }
  }
}

class _ScatterPainter extends _ChartPainter {
  _ScatterPainter(this.chart, super.look, super.pointer);
  final ScatterChart chart;

  @override
  void paint(Canvas canvas, Size size) {
    final xs = chart.xs, ys = chart.ys;
    final predictAt = chart.predictAt;
    final predicted = predictAt == null ? null : chart.fit?.call(predictAt);
    final shown = predicted != null && predicted.isFinite;
    (double, double) reach(Iterable<double> values) {
      final low = values.reduce(math.min), high = values.reduce(math.max);
      final pad = (high - low) * .06;
      return pad > 0 ? (low - pad, high + pad) : (low - 1, high + 1);
    }

    final (x0, x1) = reach([...xs, if (shown) predictAt!]);
    final (y0, y1) = reach([...ys, if (shown) predicted]);
    if (!canChart(x0, x1) || !canChart(y0, y1)) return;

    final bottom = size.height - _line - 10;
    final ticks = niceTicks(y0, y1, 5);
    final step = ticks.length > 1 ? ticks[1] - ticks[0] : y1 - y0;
    final labels = [for (final t in ticks) look.text(tickLabel(t, step))];
    final gutter = labels.map((l) => l.width).reduce(math.max) + 8;
    final plot = Rect.fromLTRB(_side + gutter, 14, size.width - _side, bottom);
    double px(double x) => _px(x, x0, x1, plot);
    double py(double y) => plot.bottom - (y - y0) / (y1 - y0) * plot.height;

    for (var i = 0; i < ticks.length; i++) {
      final y = py(ticks[i]);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), _hairline);
      labels[i].paint(canvas,
          Offset(plot.left - 8 - labels[i].width, y - labels[i].height / 2));
    }
    _xAxis(canvas, plot, plot.bottom, x0, x1);

    final fit = chart.fit;
    if (fit != null) {
      final path = Path();
      var open = false;
      for (var i = 0; i <= 160; i++) {
        final x = x0 + (x1 - x0) * i / 160, y = fit(x);
        if (!y.isFinite || (y - y0).abs() > (y1 - y0) * 20) {
          open = false;
          continue;
        }
        open ? path.lineTo(px(x), py(y)) : path.moveTo(px(x), py(y));
        open = true;
      }
      canvas
        ..save()
        ..clipRect(plot)
        ..drawPath(
            path,
            Paint()
              ..color = look.data
              ..strokeWidth = 2
              ..strokeJoin = StrokeJoin.round
              ..style = PaintingStyle.stroke)
        ..restore();
    }

    final ring = Paint()..color = look.surface;
    void dot(Offset at, Color color, [double r = 4]) => canvas
      ..drawCircle(at, r + 2, ring)
      ..drawCircle(at, r, Paint()..color = color);
    int? hit;
    final at = pointer;
    var nearest = 24.0;
    for (var i = 0; i < xs.length; i++) {
      final point = Offset(px(xs[i]), py(ys[i]));
      dot(point, look.scheme.onSurface);
      if (at != null && (at - point).distance < nearest) {
        nearest = (at - point).distance;
        hit = i;
      }
    }
    if (shown) {
      final point = Offset(px(predictAt!), py(predicted));
      canvas.drawLine(
          point,
          Offset(point.dx, plot.bottom),
          Paint()
            ..color = look.data
            ..strokeWidth = 1);
      dot(point, look.data, 5);
    }
    if (hit != null) {
      final point = Offset(px(xs[hit]), py(ys[hit]));
      dot(point, look.scheme.onSurface, 6);
      _tooltip(canvas, size, point,
          '(${chart.format(xs[hit])}; ${chart.format(ys[hit])})');
    }
  }
}

class _DensityPainter extends _ChartPainter {
  _DensityPainter(this.chart, super.look, super.pointer);
  final DensityChart chart;

  @override
  void paint(Canvas canvas, Size size) {
    final min = chart.min, max = chart.max;
    final plot = Rect.fromLTRB(
        _side, _line + 22, size.width - _side, size.height - _line - 10);
    _caption(canvas, size, chart.caption);
    final from = chart.shadeFrom, to = chart.shadeTo;
    double x(double v) => _px(v, min, max, plot);

    // The ends of the shaded area belong to the curve, so that its edge
    // stands exactly where the bound is.
    final places = <double>{
      for (var i = 0; i <= 200; i++) min + (max - min) * i / 200,
      if (from != null && from > min && from < max) from,
      if (to != null && to > min && to < max) to,
    }.toList()
      ..sort();
    final heights = places.map(chart.density).toList();
    final top = heights.reduce(math.max);
    if (!top.isFinite || top <= 0) return;
    double y(double d) => plot.bottom - d / top * plot.height;

    if (from != null && to != null && from <= to) {
      final area = Path();
      var last = plot.left, open = false;
      for (var i = 0; i < places.length; i++) {
        if (places[i] < from || places[i] > to) continue;
        if (!open) area.moveTo(x(places[i]), plot.bottom);
        open = true;
        last = x(places[i]);
        area.lineTo(last, y(heights[i]));
      }
      area
        ..lineTo(last, plot.bottom)
        ..close();
      if (open) {
        canvas.drawPath(
            area, Paint()..color = look.data.withValues(alpha: .28));
      }
    }
    final line = Path()..moveTo(x(places[0]), y(heights[0]));
    for (var i = 1; i < places.length; i++) {
      line.lineTo(x(places[i]), y(heights[i]));
    }
    canvas
      ..drawLine(plot.bottomLeft, plot.bottomRight, _hairline)
      ..drawPath(
          line,
          Paint()
            ..color = look.data
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke);
    for (final bound in [from, to]) {
      if (bound == null || bound < min || bound > max) continue;
      final foot = Offset(x(bound), plot.bottom);
      canvas
        ..drawLine(
            foot,
            Offset(foot.dx, y(chart.density(bound))),
            Paint()
              ..color = look.scheme.onSurface
              ..strokeWidth = 1.5)
        ..drawCircle(foot, 7, Paint()..color = look.surface)
        ..drawCircle(foot, 5, Paint()..color = look.scheme.onSurface);
    }
    _xAxis(canvas, plot, plot.bottom, min, max);
  }
}

class _ProbabilityPainter extends _ChartPainter {
  _ProbabilityPainter(this.chart, super.look, super.pointer);
  final ProbabilityBarChart chart;

  @override
  void paint(Canvas canvas, Size size) {
    final first = chart.first, last = chart.last;
    final plot = Rect.fromLTRB(
        _side, _line + 22, size.width - _side, size.height - _line - 10);
    _caption(canvas, size, chart.caption);
    final slots = last - first + 1;
    // More bars than pixels would only cost time.
    final stride = math.max(1, (slots / plot.width).ceil());
    final bars = <int, double>{
      for (var k = first; k <= last; k += stride) k: chart.probability(k)
    };
    final top = bars.values.reduce(math.max);
    if (!top.isFinite || top <= 0) return;
    final slot = plot.width / slots;
    // Few outcomes make few bars, not wide ones.
    final width = math.min(slot * stride, 36.0);
    double centre(int k) => plot.left + (k - first + .5) * slot;
    double y(double p) => plot.bottom - p / top * plot.height;
    bars.forEach((k, p) {
      final filled = chart.upTo != null && k <= chart.upTo!;
      _bar(canvas, centre(k) - width / 2, centre(k) + width / 2, y(p),
          plot.bottom, filled ? look.data : look.quiet);
    });
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, _hairline);

    var free = 0.0;
    final step = math.max(1, niceStep(slots / (plot.width / 48)).round());
    for (var k = (first / step).ceil() * step; k <= last; k += step) {
      final text = look.text('$k');
      final left = centre(k) - text.width / 2;
      if (left < free || left + text.width > size.width) continue;
      free = left + text.width + 6;
      text.paint(canvas, Offset(left, plot.bottom + 6));
    }
    final at = pointer;
    if (at != null && at.dx >= plot.left && at.dx < plot.right) {
      final k = math.min(last, first + ((at.dx - plot.left) / slot).floor());
      final p = chart.probability(k);
      _tooltip(canvas, size, Offset(centre(k), y(p)),
          'P(X = $k) = ${chart.format(p)}');
    }
  }
}
