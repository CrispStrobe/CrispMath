// lib/screens/graphing_3d_screen.dart
//
// V1 of 3D surface graphing — z = f(x, y) over a rectangular x/y
// range, rendered as a rotated wireframe. Hand-rolled rotation matrix
// (no vector_math dep) and orthographic projection. Function input
// runs through the same SymEngine evaluator the 2D screen uses,
// substituting both variables.
//
// The expensive part — evaluating f at every grid point — is cached.
// Only the rotation/projection is re-run on a drag gesture, so the
// surface stays responsive even with a 40×40 sample grid.
//
// V2 territory (deferred): perspective projection, hidden-line
// removal, contour lines, multiple surfaces, parametric 3D curves.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';

import '../widgets/field_border.dart';
import '../services/graph_sampling_service.dart';
import '../localization/app_localizations.dart';
import '../utils/expression_preprocessing_utils.dart';
import '../widgets/math_key_row.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/view_3d.dart';
import '../utils/number_separators.dart';

class Graphing3DScreen extends StatefulWidget {
  const Graphing3DScreen({super.key});

  @override
  State<Graphing3DScreen> createState() => _Graphing3DScreenState();
}

class _Graphing3DScreenState extends State<Graphing3DScreen> {
  int _sampleGeneration = 0;
  bool _sampling = false;
  final _functionController = TextEditingController(text: 'sin(x) * cos(y)');

  // x/y sampling range.
  double _range = 5.0;
  final int _grid = 32;

  // View angles (radians). Azimuth = rotation around vertical axis,
  // elevation = tilt above the x-y plane.
  double _azimuth = kDefaultAzimuth;
  double _elevation = kDefaultElevation;
  double _zoom = 1.0;

  /// Cached samples — a (grid+1) × (grid+1) array of z values.
  /// Null until the user submits a function or we re-sample.
  List<List<double>>? _zs;
  double? _sampledRange;
  String? _error;

  Timer? _timer;

  /// The scale at the start of a pinch; its own scale counts from there.
  double _zoomBefore = 1.0;

  @override
  void initState() {
    super.initState();
    _sample();
  }

  void _typed(String _) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 450), _sample);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sampleGeneration++;
    _functionController.dispose();
    super.dispose();
  }

  Future<void> _sample() async {
    _timer?.cancel();
    final raw = _functionController.text.trim();
    if (raw.isEmpty) return;
    final generation = ++_sampleGeneration;
    final range = _range;
    setState(() => _sampling = true);
    try {
      final zs = await GraphSamplingService.surface({
        'expression': ExpressionPreprocessingUtils.preprocessNativeExpression(
          raw,
        ),
        'range': range,
        'grid': _grid,
      });
      if (!mounted || generation != _sampleGeneration) return;
      setState(() {
        _zs = zs;
        _sampledRange = range;
        _error = zs.any((row) => row.any((z) => z.isFinite))
            ? null
            : AppLocalizations.of(context).graph3DNoFiniteValues;
      });
    } catch (_) {
      if (mounted && generation == _sampleGeneration) {
        setState(
            () => _error = AppLocalizations.of(context).graphSamplingFailed);
      }
    } finally {
      if (mounted && generation == _sampleGeneration) {
        setState(() => _sampling = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.module3DTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.center_focus_strong),
            tooltip: t.resetView,
            onPressed: () => setState(() {
              _azimuth = kDefaultAzimuth;
              _elevation = kDefaultElevation;
              _zoom = 1.0;
            }),
          ),
          const ModuleHelpButton(kind: ModuleHelpKind.graphing3D),
        ],
      ),
      body: MathKeys(child: Column(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(children: [
                  TextField(
                    controller: _functionController,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: _typed,
                    onSubmitted: (_) => _sample(),
                    decoration: InputDecoration(
                      prefixText: 'z = ',
                      labelText: t.module3DFunctionLabel,
                      hintText: 'sin(x) * cos(y)',
                      border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
                    ),
                  ),
                  Row(
                    children: [
                      Text(t.module3DRangeLabel),
                      Expanded(
                        child: Slider(
                          value: _range,
                          min: 1.0,
                          max: 20.0,
                          divisions: 19,
                          label: '±${_range.toStringAsFixed(0)}',
                          onChanged: (v) => setState(() => _range = v),
                          onChangeEnd: (_) => _sample(),
                        ),
                      ),
                      Text('±${_range.toStringAsFixed(0)}'),
                    ],
                  ),
                ]),
              ),
            ),
          ),
          SizedBox(
              height: 2,
              child: _sampling
                  ? Semantics(
                      container: true, child: const LinearProgressIndicator())
                  : null),
          Expanded(child: _surface(t)),
        ],
      )),
    );
  }

  Widget _surface(AppLocalizations t) {
    final theme = Theme.of(context);
    if (_error case final error?) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(error,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        ),
      );
    }
    final zs = _zs;
    if (zs == null) return const SizedBox.expand();
    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          setState(() => _zoom =
              (_zoom * math.exp(-event.scrollDelta.dy / 500)).clamp(0.2, 5.0));
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (_) => _zoomBefore = _zoom,
        onScaleUpdate: (d) => setState(() {
          // One finger turns, two zoom.
          _azimuth = draggedAzimuth(_azimuth, d.focalPointDelta);
          _elevation = draggedElevation(_elevation, d.focalPointDelta);
          if (d.scale != 1.0) {
            _zoom = (_zoomBefore * d.scale).clamp(0.2, 5.0);
          }
        }),
        child: ClipRect(
          child: CustomPaint(
            painter: _Surface3DPainter(
              zs: zs,
              range: _sampledRange ?? _range,
              azimuth: _azimuth,
              elevation: _elevation,
              zoom: _zoom,
              dark: theme.brightness == Brightness.dark,
              text: MediaQuery.textScalerOf(context),
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _Surface3DPainter extends CustomPainter {
  final List<List<double>> zs;
  final double range;
  final double azimuth;
  final double elevation;
  final double zoom;
  final bool dark;
  final TextScaler text;

  _Surface3DPainter({
    required this.zs,
    required this.range,
    required this.azimuth,
    required this.elevation,
    required this.zoom,
    required this.dark,
    required this.text,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final grid = zs.length - 1;
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    // Find finite z range for color gradient + scaling.
    double zMin = double.infinity;
    double zMax = double.negativeInfinity;
    for (final row in zs) {
      for (final z in row) {
        if (!z.isFinite) continue;
        if (z < zMin) zMin = z;
        if (z > zMax) zMax = z;
      }
    }
    if (!zMin.isFinite || zMin == zMax) {
      zMin = -1;
      zMax = 1;
    }
    // Scale z so the surface fits nicely vertically alongside x/y.
    final zScale = range / (zMax - zMin) * 0.5;

    // The corners reach √2 times as far as the sides, and turn: on a narrow
    // screen they stay on it.
    final scale = math.min(w * 0.34, h * 0.4) * zoom / range;
    final space = projection3D(
        azimuth: azimuth,
        elevation: elevation,
        center: Offset(cx, cy),
        scale: scale);
    // Center z around its midpoint so the surface tilts symmetrically.
    final middle = (zMin + zMax) / 2;
    Offset project(double x, double y, double z) =>
        space(x, y, (z - middle) * zScale);

    // Axes — three colored lines to orient the user. Those of x and y are at
    // height 0, or as near to it as the surface gets.
    final ink = dark ? Colors.white : Colors.black;
    final level = 0.0.clamp(zMin, zMax);
    final far = range * 1.05, high = range * .45 / zScale;
    final origin = project(0, 0, level);
    for (final (name, color, from, to) in [
      ('x', Colors.red, project(-far, 0, level), project(far, 0, level)),
      ('y', Colors.green, project(0, -far, level), project(0, far, level)),
      (
        'z',
        Colors.blue,
        project(0, 0, middle - high),
        project(0, 0, middle + high)
      ),
    ]) {
      canvas.drawLine(
          from,
          to,
          Paint()
            ..strokeWidth = 1.2
            ..color = color);
      paintAxisName(canvas, name, origin, to, ink, text);
    }

    // Pre-project all grid points to screen coordinates.
    final pts = List<List<Offset>>.generate(grid + 1, (i) {
      final x = -range + (2 * range) * i / grid;
      return List<Offset>.generate(grid + 1, (j) {
        final y = -range + (2 * range) * j / grid;
        return project(x, y, zs[i][j]);
      });
    });

    // Height-tinted line segments — color from blue (low) to red (high).
    Color colorFor(double z1, double z2) {
      final mid = (z1 + z2) / 2;
      final t = ((mid - zMin) / (zMax - zMin)).clamp(0.0, 1.0);
      // HSV: 240° (blue) → 0° (red) as t goes 0 → 1.
      return HSVColor.fromAHSV(1.0, (1 - t) * 240, 0.8, dark ? 1.0 : 0.75)
          .toColor();
    }

    final lp = Paint()..strokeWidth = 1.0;

    // Draw the wireframe — connect (i,j) to (i+1,j) and (i,j+1).
    for (var i = 0; i <= grid; i++) {
      for (var j = 0; j <= grid; j++) {
        final z = zs[i][j];
        if (!z.isFinite) continue;
        if (i < grid) {
          final z2 = zs[i + 1][j];
          if (z2.isFinite) {
            lp.color = colorFor(z, z2);
            canvas.drawLine(pts[i][j], pts[i + 1][j], lp);
          }
        }
        if (j < grid) {
          final z2 = zs[i][j + 1];
          if (z2.isFinite) {
            lp.color = colorFor(z, z2);
            canvas.drawLine(pts[i][j], pts[i][j + 1], lp);
          }
        }
      }
    }

    // Tiny legend in the corner.
    final tp = TextPainter(
      textScaler: text,
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: showLocalValues(
            'z: ${zMin.toStringAsFixed(2)} … ${zMax.toStringAsFixed(2)}'),
        style: TextStyle(
            color: dark ? Colors.white70 : Colors.black87, fontSize: 12),
      ),
    );
    tp.layout();
    tp.paint(canvas, const Offset(16, 8));
  }

  @override
  bool shouldRepaint(covariant _Surface3DPainter old) =>
      old.azimuth != azimuth ||
      old.elevation != elevation ||
      old.zoom != zoom ||
      old.dark != dark ||
      old.text != text ||
      !identical(old.zs, zs);
}
