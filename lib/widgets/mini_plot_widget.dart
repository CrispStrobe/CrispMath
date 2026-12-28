// Compact, live worksheet plots. Sampling uses the same worker as full graphs;
// rebuilding a row never evaluates an expression on the UI thread.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../engine/calculator_engine.dart';
import '../engine/graph_sampling.dart';
import '../engine/graph_viewport.dart';
import '../engine/notepad_plot.dart';
import '../engine/plot_types.dart';
import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';
import '../services/graph_sampling_service.dart';
import '../utils/number_separators.dart';

export '../engine/notepad_plot.dart' show PlotSpec;

class MiniPlotWidget extends StatefulWidget {
  final PlotSpec spec;

  // Kept for existing callers. Evaluation belongs to GraphSamplingService,
  // whose worker/isolate has its own engine.
  final CalculatorEngine engine;
  final VoidCallback? onOpenGraph;
  final double height;

  /// Points of the curve to be marked with a dot.
  final List<Offset> marks;

  /// Allows deterministic worker completions in widget tests.
  final Future<GraphSamples> Function(Map<String, dynamic>)? sampler;

  const MiniPlotWidget({
    super.key,
    required this.spec,
    required this.engine,
    this.onOpenGraph,
    this.height = 96,
    this.marks = const [],
    this.sampler,
  });

  @override
  State<MiniPlotWidget> createState() => _MiniPlotWidgetState();
}

class _MiniPlotWidgetState extends State<MiniPlotWidget> {
  int _generation = 0;
  bool _enabled = false;
  bool _needsSample = true;
  bool _busy = true;
  bool _failed = false;
  bool _outsideRange = false;
  List<List<PlotPt>> _curves = const [];
  GraphBounds? _bounds;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled;
    if (!enabled) {
      if (_busy && _enabled) {
        // Keep completed geometry, but do not publish a result from a request
        // that was superseded while this worksheet was hidden.
        _generation++;
        _needsSample = true;
      }
      _busy = false;
    }
    _enabled = enabled;
    if (_enabled && _needsSample) unawaited(_sample());
  }

  @override
  void didUpdateWidget(covariant MiniPlotWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.spec;
    final after = widget.spec;
    if (before.expression != after.expression ||
        before.variable != after.variable ||
        before.lo != after.lo ||
        before.hi != after.hi ||
        oldWidget.sampler != widget.sampler) {
      _generation++;
      _needsSample = true;
      _busy = false;
      _failed = false;
      _outsideRange = false;
      _curves = const [];
      _bounds = null;
      // A tab change and source update can arrive in the same frame, before
      // didChangeDependencies has refreshed the cached visibility.
      _enabled = TickerMode.valuesOf(context).enabled;
      if (_enabled) unawaited(_sample());
    }
  }

  Future<void> _sample() async {
    if (!_enabled) {
      _needsSample = true;
      return;
    }
    final generation = ++_generation;
    final spec = widget.spec;
    _needsSample = false;
    _busy = true;
    _failed = false;
    _outsideRange = false;
    _curves = const [];
    _bounds = null;
    try {
      if (!spec.isValid) throw const FormatException('Invalid plot interval.');
      final samples = await (widget.sampler ?? GraphSamplingService.graph)({
        'functions': spec.curves,
        'xMin': spec.lo,
        'xMax': spec.hi,
        'yMin': -10.0,
        'yMax': 10.0,
        'width': 160.0,
        'scale': 1.0,
        'mode': 'cartesian',
        'annotations': false,
      });
      if (!mounted || generation != _generation) return;
      final finite = samples.curves
          .expand((curve) => curve)
          .where((point) => point.ok && point.y.isFinite)
          .map((point) => point.y)
          .toList();
      final displayable = finite.where((value) => value.abs() <= 1e12).toList();
      final bounds = displayable.isEmpty
          ? null
          : _aroundMarks(fittedGraphBounds(spec.lo, spec.hi, displayable));
      setState(() {
        _curves = samples.curves;
        _bounds = bounds;
        _busy = false;
        _outsideRange = finite.isNotEmpty && displayable.isEmpty;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  /// Next to where `x³ - 3x` ends at ±110 its extrema at ±2 would lie on the
  /// axis. The marked points get most of the height; the curve may leave it.
  GraphBounds _aroundMarks(GraphBounds all) {
    final heights = [for (final m in widget.marks) m.dy];
    if (heights.isEmpty) return all;
    final low = heights.reduce(math.min), high = heights.reduce(math.max);
    final room = 0.6 * (high - low);
    if (!(room > 0)) return all;
    return GraphBounds(all.xMin, all.xMax, math.max(all.yMin, low - room),
        math.min(all.yMax, high + room));
  }

  void _retry() => setState(() => unawaited(_sample()));

  String _number(double value) =>
      value == value.truncateToDouble() ? value.toStringAsFixed(0) : '$value';

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final range = showLocalValues(
        '${_number(widget.spec.lo)} ≤ ${widget.spec.variable} ≤ ${_number(widget.spec.hi)}');
    final openLabel = WorkflowLocalizations.of(context)
        .text(WorkflowLabel.worksheetGraph);
    // The colours of the graph, as far as they stand out here
    final colors = [scheme.primary, Colors.red, Colors.green, Colors.purple];
    final names = widget.spec.curves;
    Widget body;
    if (_busy) {
      body = Semantics(
        container: true,
        liveRegion: true,
        label: t.graphSampling,
        child: Stack(children: [
          const LinearProgressIndicator(minHeight: 2),
          Center(child: Text(t.graphSampling, style: const TextStyle(fontSize: 12))),
        ]),
      );
    } else if (_bounds == null) {
      body = Semantics(
        container: true,
        liveRegion: true,
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  _failed
                      ? t.graphSamplingFailed
                      : _outsideRange
                          ? WorkflowLocalizations.of(context)
                              .text(WorkflowLabel.plotOutsideRange)
                          : t.graphNoRealValues,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
                if (_failed)
                  TextButton(onPressed: _retry, child: Text(t.graphRetry)),
              ]),
            ),
          ),
        ),
      );
    } else {
      body = Semantics(
        key: const ValueKey('notepad-mini-plot-semantics'),
        // The chart needs its own bounded image node. Otherwise its label can
        // merge into the surrounding row/range and lose a usable image target
        // in the browser accessibility tree.
        container: true,
        explicitChildNodes: true,
        image: true,
        label: '${t.navGraphing}: ${widget.spec.expression}; $range',
        child: RepaintBoundary(
          key: const ValueKey('notepad-mini-plot-canvas'),
          child: CustomPaint(
            painter: _MiniPlotPainter(
              curves: _curves,
              bounds: _bounds!,
              colors: colors,
              axisColor: scheme.onSurface.withValues(alpha: 0.2),
              marks: widget.marks,
            ),
            size: Size.infinite,
          ),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: widget.height,
          child: Material(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(6),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              // The labelled button below is the keyboard/assistive entry point.
              canRequestFocus: false,
              excludeFromSemantics: true,
              onTap: widget.onOpenGraph,
              child: body,
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            if (names.length > 1)
              for (final (i, name) in names.indexed)
                Text.rich(TextSpan(children: [
                  TextSpan(text: '● ', style: TextStyle(color: colors[i % colors.length])),
                  TextSpan(text: showLocalValues(withoutIdleBrackets(name))),
                ], style: const TextStyle(fontSize: 11))),
            Text(range, style: const TextStyle(fontSize: 11)),
            if (widget.onOpenGraph != null)
              TextButton.icon(
                key: const ValueKey('notepad-mini-plot-open'),
                onPressed: widget.onOpenGraph,
                icon: const Icon(Icons.open_in_full, size: 14),
                label: Text(openLabel, style: const TextStyle(fontSize: 11)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MiniPlotPainter extends CustomPainter {
  final List<List<PlotPt>> curves;
  final GraphBounds bounds;
  final List<Color> colors;
  final Color axisColor;
  final List<Offset> marks;

  _MiniPlotPainter({
    required this.curves,
    required this.bounds,
    required this.colors,
    required this.axisColor,
    this.marks = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    double tx(double x) => (x - bounds.xMin) * bounds.unitX(size.width);
    double ty(double y) => (bounds.yMax - y) * bounds.unitY(size.height);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final axes = Paint()
      ..color = axisColor
      ..strokeWidth = 0.5;
    if (bounds.yMin <= 0 && bounds.yMax >= 0) {
      canvas.drawLine(Offset(0, ty(0)), Offset(size.width, ty(0)), axes);
    }
    if (bounds.xMin <= 0 && bounds.xMax >= 0) {
      canvas.drawLine(Offset(tx(0), 0), Offset(tx(0), size.height), axes);
    }

    for (final (i, curve) in curves.indexed) {
      final path = Path();
      var pen = false;
      double? previousY;
      for (final point in curve) {
        final sy = ty(point.y);
        if (!point.ok ||
            !point.x.isFinite ||
            !sy.isFinite ||
            sy < -size.height * 2 ||
            sy > size.height * 3) {
          pen = false;
          previousY = null;
          continue;
        }
        // A large jump near a pole must not become a vertical stroke. Undefined
        // samples remain in the sequence and always lift the pen, just as in the
        // full graph painter.
        if (previousY != null && (sy - previousY).abs() > size.height * 2) {
          pen = false;
        }
        final sx = tx(point.x);
        if (pen) {
          path.lineTo(sx, sy);
        } else {
          path.moveTo(sx, sy);
        }
        pen = true;
        previousY = sy;
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = colors[i % colors.length]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final mark in marks) {
      canvas.drawCircle(
          Offset(tx(mark.dx), ty(mark.dy)), 3.5, Paint()..color = colors.first);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MiniPlotPainter old) =>
      old.curves != curves ||
      old.bounds != bounds ||
      !listEquals(old.colors, colors) ||
      old.axisColor != axisColor ||
      !listEquals(old.marks, marks);
}
