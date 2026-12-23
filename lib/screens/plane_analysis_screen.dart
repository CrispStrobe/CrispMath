// lib/screens/plane_analysis_screen.dart
//
// A small 3D-plane analyzer. The user supplies a plane in either parametric
// (point + two direction vectors) or normal/coordinate form (ax + by + cz = d),
// and we report:
//   - both forms (parametric ↔ normal),
//   - the unit normal,
//   - signed distance from the origin,
//   - the Hessian normal form (n̂·x = p),
//   - intercepts with the axes when finite.
//
// All math is plain Dart — no SymEngine dependency. The actual geometry is
// in engine/plane_math.dart so it can be unit tested without a widget tree.

import 'package:flutter/material.dart';

import '../engine/plane_math.dart';
import '../localization/app_localizations.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/module_page.dart';

class PlaneAnalysisScreen extends StatefulWidget {
  const PlaneAnalysisScreen({super.key});

  @override
  State<PlaneAnalysisScreen> createState() => _PlaneAnalysisScreenState();
}

enum _Form { coordinate, parametric }

class _PlaneAnalysisScreenState extends State<PlaneAnalysisScreen> {
  _Form _form = _Form.coordinate;

  // Coordinate form: a x + b y + c z = d
  final _a = TextEditingController(text: '1');
  final _b = TextEditingController(text: '2');
  final _c = TextEditingController(text: '-2');
  final _d = TextEditingController(text: '6');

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
    for (final c in [
      _a,
      _b,
      _c,
      _d,
      _px,
      _py,
      _pz,
      _ux,
      _uy,
      _uz,
      _vx,
      _vy,
      _vz
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Null while a field cannot be read.
  PlaneAnalysis? _analyze() {
    final numbers = [
      for (final c in _form == _Form.coordinate
          ? [_a, _b, _c, _d]
          : [_px, _py, _pz, _ux, _uy, _uz, _vx, _vy, _vz])
        readModuleNumber(c.text),
    ];
    if (numbers.contains(null)) return null;
    final n = numbers.cast<double>();
    return _form == _Form.coordinate
        ? analyzePlaneFromCoordinate(n[0], n[1], n[2], n[3])
        : analyzePlaneFromParametric(Vector3(n[0], n[1], n[2]),
            Vector3(n[3], n[4], n[5]), Vector3(n[6], n[7], n[8]));
  }

  Widget _result(AppLocalizations t, PlaneAnalysis result) {
    if (!result.isValid) {
      return ModuleGroup(children: [ModuleValue(null, text: result.error)]);
    }
    String point(Vector3 v) => '(${_fmt(v.x)}, ${_fmt(v.y)}, ${_fmt(v.z)})';
    final equation = [
      _term(result.a, 'x'),
      _termSigned(result.b, 'y'),
      _termSigned(result.c, 'z'),
    ].where((term) => term.isNotEmpty).join(' ').replaceFirst(
        RegExp(r'^0 \+? ?'), '');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ModuleGroup(children: [
        ModuleValue(t.planeCoordinateFormHeading.replaceFirst(_colon, ''),
            text: '$equation = ${_fmt(result.d)}'),
        ModuleValue.sentence(t.planeNormalVector(
            '(${_fmt(result.a)}, ${_fmt(result.b)}, ${_fmt(result.c)})')),
        ModuleValue.sentence(t.planeUnitNormal(point(result.unitNormal))),
        ModuleValue.sentence(t.planeHessianNormalForm(
            _fmt(-result.signedDistanceFromOrigin))),
        ModuleValue.sentence(
            t.planeSignedDistance(_fmt(result.signedDistanceFromOrigin))),
        ModuleValue.sentence(t.planePointOnPlane(point(result.pointOnPlane))),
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
    ]);
  }

  static final _colon = RegExp(r'\s*:\s*$');

  static String _fmt(double v) {
    if ((v - v.roundToDouble()).abs() < 1e-9) return v.round().toString();
    return v
        .toStringAsPrecision(6)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  static String _term(double coeff, String letter) {
    if (coeff == 0) return '0';
    if (coeff == 1) return letter;
    if (coeff == -1) return '-$letter';
    return '${_fmt(coeff)}$letter';
  }

  static String _termSigned(double coeff, String letter) {
    if (coeff == 0) return '';
    if (coeff > 0) return '+ ${_term(coeff, letter)}';
    return '- ${_term(-coeff, letter)}';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.planeAnalysisTitle),
        actions: const [ModuleHelpButton(kind: ModuleHelpKind.planes)],
      ),
      body: ModulePage(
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
            _buildCoordinateForm()
          else
            _buildParametricForm(),
          if (_analyze() case final result?) _result(t, result),
        ],
      ),
    );
  }

  Widget _buildCoordinateForm() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('a·x + b·y + c·z = d', style: TextStyle(fontSize: 16)),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _num(_a, 'a')),
              const SizedBox(width: 8),
              Expanded(child: _num(_b, 'b')),
              const SizedBox(width: 8),
              Expanded(child: _num(_c, 'c')),
              const SizedBox(width: 8),
              Expanded(child: _num(_d, 'd')),
            ]),
          ],
        ),
      ),
    );
  }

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
