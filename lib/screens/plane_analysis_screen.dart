// lib/screens/plane_analysis_screen.dart
//
// A small 3D-plane analyzer. The user supplies a plane as an equation, typed as
// it is written (x + 2y − 2z = 6), or by a point and two directions. We show it
// in space and report:
//   - both forms (parametric ↔ normal),
//   - the unit normal,
//   - signed distance from the origin,
//   - the Hessian normal form (n₀·x = p),
//   - intercepts with the axes when finite.
//
// All math is plain Dart — no SymEngine dependency. The actual geometry is
// in engine/plane_math.dart so it can be unit tested without a widget tree.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../engine/plane_math.dart';
import '../engine/polynomial_equation.dart';
import '../engine/scene_3d/intersections.dart';
import '../engine/scene_3d/scene_object.dart';
import '../engine/scene_3d/scene_state.dart';
import '../localization/app_localizations.dart';
import '../widgets/math_key_row.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/module_page.dart';
import '../widgets/scene_3d_object_dialogs.dart' show nextSceneColor;
import '../widgets/scene_3d_painter.dart';
import '../widgets/start_examples.dart';
import '../widgets/view_3d.dart';
import 'scene_3d_screen.dart';

class PlaneAnalysisScreen extends StatefulWidget {
  const PlaneAnalysisScreen({super.key});

  @override
  State<PlaneAnalysisScreen> createState() => _PlaneAnalysisScreenState();
}

enum _Form { coordinate, parametric }

class _PlaneAnalysisScreenState extends State<PlaneAnalysisScreen> {
  _Form _form = _Form.coordinate;

  static const _examples = [
    'x + 2y - 2z = 6',
    'z = 1 - x - y/2',
    'x + y = 3',
  ];

  final _equation = TextEditingController(text: _examples.first);

  // Parametric form: P + s*U + t*V
  final _px = TextEditingController(text: '1');
  final _py = TextEditingController(text: '0');
  final _pz = TextEditingController(text: '0');
  final _ux = TextEditingController(text: '0');
  final _uy = TextEditingController(text: '1');
  final _uz = TextEditingController(text: '0');
  final _vx = TextEditingController(text: '0');
  final _vy = TextEditingController(text: '0');
  final _vz = TextEditingController(text: '1');

  @override
  void dispose() {
    for (final c in [_equation, _px, _py, _pz, _ux, _uy, _uz, _vx, _vy, _vz]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Null while the equation or a field cannot be read.
  PlaneAnalysis? _analyze() {
    if (_form == _Form.coordinate) {
      final read = parsePolynomialEquation(_equation.text);
      if (read == null || read.degree != 1) return null;
      final d = read.constant;
      return analyzePlaneFromCoordinate(
          read.at(1, 0), read.at(0, 1), read.at(0, 0, 1), d == 0 ? 0 : -d);
    }
    final numbers = [
      for (final c in [_px, _py, _pz, _ux, _uy, _uz, _vx, _vy, _vz])
        readModuleNumber(c.text),
    ];
    if (numbers.contains(null)) return null;
    final n = numbers.cast<double>();
    return analyzePlaneFromParametric(Vector3(n[0], n[1], n[2]),
        Vector3(n[3], n[4], n[5]), Vector3(n[6], n[7], n[8]));
  }

  static PlaneObject _object(PlaneAnalysis plane, String label) => PlaneObject(
        id: generateSceneObjectId(),
        label: label,
        color: nextSceneColor(const []),
        a: plane.a,
        b: plane.b,
        c: plane.c,
        d: plane.d,
      );

  static String _equationOf(PlaneAnalysis plane) => '${formatModuleTerms([
            (plane.a, 'x'),
            (plane.b, 'y'),
            (plane.c, 'z')
          ])} = ${_fmt(plane.d)}';

  void _openIn3DScene(PlaneAnalysis plane) {
    AppState().addOrUpdateSceneObject(_object(plane, _equationOf(plane)));
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const Scene3DScreen()));
  }

  Widget _result(AppLocalizations t, PlaneAnalysis result) {
    if (!result.isValid) {
      return ModuleGroup(
          children: [ModuleValue(null, text: t.planeParallelDirections)]);
    }
    String point(Vector3 v) => '(${_fmt(v.x)}, ${_fmt(v.y)}, ${_fmt(v.z)})';
    final (u, v) = planeDirections(result);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 16),
      _PlaneView(
          plane: _object(result, ''),
          intercepts: [result.xIntercept, result.yIntercept, result.zIntercept]
              .nonNulls
              .toList(),
          label: t.planeViewLabel),
      ModuleGroup(children: [
        ModuleValue(t.planeCoordinateFormHeading.replaceFirst(_colon, ''),
            text: _equationOf(result)),
        if (_form == _Form.coordinate)
          ModuleValue(t.planeParametricForm,
              text: '${point(result.pointOnPlane)} + s·${point(u)} '
                  '+ t·${point(v)}'),
        ModuleValue.sentence(t.planeNormalVector(
            '(${_fmt(result.a)}, ${_fmt(result.b)}, ${_fmt(result.c)})')),
        ModuleValue.sentence(t.planeUnitNormal(point(result.unitNormal))),
        ModuleValue.sentence(
            t.planeHessianNormalForm(_fmt(-result.signedDistanceFromOrigin))),
        ModuleValue.sentence(
            t.planeSignedDistance(_fmt(result.signedDistanceFromOrigin))),
      ]),
      ModuleGroup(
          title: t.planeAxisIntercepts.replaceFirst(_colon, ''),
          children: [
            for (final (axis, at) in [
              ('x', result.xIntercept),
              ('y', result.yIntercept),
              ('z', result.zIntercept),
            ])
              ModuleValue.sentence(at == null
                  ? t.planeAxisParallel(axis)
                  : t.planeAxisIntercept(axis, point(at))),
          ]),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: TextButton.icon(
            icon: const Icon(Icons.view_in_ar, size: 20),
            label: Text(t.conicOpenIn3DScene),
            onPressed: () => _openIn3DScene(result),
          ),
        ),
      ),
    ]);
  }

  static final _colon = RegExp(r'\s*:\s*$');

  static String _fmt(double v) => formatModuleNumber(v);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final result = _analyze();
    return Scaffold(
      appBar: AppBar(
        title: Text(t.planeAnalysisTitle),
        actions: const [ModuleHelpButton(kind: ModuleHelpKind.planes)],
      ),
      body: MathKeys(equation: true, child: ModulePage(
        children: [
          Center(
            child: SegmentedButton<_Form>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: _Form.coordinate, label: Text(t.planeRepCoordinate)),
                ButtonSegment(
                    value: _Form.parametric, label: Text(t.planeRepParametric)),
              ],
              selected: {_form},
              onSelectionChanged: (s) => setState(() => _form = s.first),
            ),
          ),
          const SizedBox(height: 16),
          if (_form == _Form.coordinate)
            ..._equationForm(t, result != null)
          else
            _buildParametricForm(),
          if (result != null) _result(t, result),
        ],
      )),
    );
  }

  List<Widget> _equationForm(AppLocalizations t, bool readable) => [
        const SizedBox(height: 4),
        ModuleEquationField(
          _equation,
          label: t.conicEquationHeading.replaceFirst(_colon, ''),
          hint: t.planeHint,
          readable: readable,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 12),
        StartExamples(
          examples: _examples,
          onExample: (example) => setState(() => _equation.text = example),
        ),
      ];

  Widget _buildParametricForm() {
    final t = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('x = P + s·U + t·V', style: TextStyle(fontSize: 16)),
            ),
            const SizedBox(height: 12),
            _vecRow(t.planePointP, _px, _py, _pz),
            const SizedBox(height: 8),
            _vecRow(t.planeDirectionU, _ux, _uy, _uz),
            const SizedBox(height: 8),
            _vecRow(t.planeDirectionV, _vx, _vy, _vz),
          ],
        ),
      ),
    );
  }

  Widget _vecRow(String label, TextEditingController x, TextEditingController y,
      TextEditingController z) {
    return Row(
      children: [
        SizedBox(width: 100, child: Text(label)),
        Expanded(child: _num(x, 'x')),
        const SizedBox(width: 8),
        Expanded(child: _num(y, 'y')),
        const SizedBox(width: 8),
        Expanded(child: _num(z, 'z')),
      ],
    );
  }

  Widget _num(TextEditingController c, String label) =>
      ModuleNumberField(c, label, onChanged: () => setState(() {}));
}

/// The plane in space, which can be turned, with its points on the axes.
class _PlaneView extends StatefulWidget {
  const _PlaneView(
      {required this.plane, required this.intercepts, required this.label});
  final PlaneObject plane;
  final List<Vector3> intercepts;
  final String label;

  @override
  State<_PlaneView> createState() => _PlaneViewState();
}

class _PlaneViewState extends State<_PlaneView> {
  double _azimuth = kDefaultSceneAzimuth;
  double _elevation = kDefaultSceneElevation;

  /// So that the points on the axes are in the picture, unless one of them is
  /// so far away that the others would be one.
  double get _range {
    final away = [
      for (final p in widget.intercepts)
        if (p.length > 1e-12) p.length
    ]..sort();
    return away.isEmpty
        ? kDefaultSceneRange
        : 1.25 * math.min(away.last, 4 * away.first);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      image: true,
      container: true,
      label: widget.label,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: scheme.surfaceContainerLow,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) => setState(() {
              _azimuth = draggedAzimuth(_azimuth, d.delta);
              _elevation = draggedElevation(_elevation, d.delta);
            }),
            child: SizedBox(
              height: 280,
              child: CustomPaint(
                size: Size.infinite,
                painter: Scene3DPainter(
                  scene: Scene3D(
                      id: '',
                      name: '',
                      objects: [widget.plane],
                      azimuth: _azimuth,
                      elevation: _elevation,
                      range: _range),
                  intersections: [
                    for (final p in widget.intercepts) PointIntersection(p)
                  ],
                  text: MediaQuery.textScalerOf(context),
                  ink: scheme.onSurface,
                  highlight: scheme.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
