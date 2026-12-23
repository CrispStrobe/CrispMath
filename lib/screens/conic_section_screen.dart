// lib/screens/conic_section_screen.dart
//
// Classifies a conic section given as
//   A x² + B x y + C y² + D x + E y + F = 0
// using the discriminant Δ = B² - 4AC and the standard reductions:
//   - Δ <  0 → ellipse (circle when A == C and B == 0; degenerate point if no
//     real solutions)
//   - Δ == 0 → parabola (or degenerate line)
//   - Δ >  0 → hyperbola (or degenerate pair of lines)
//
// We also recover the center for central conics (Δ != 0), and the
// rotation angle when B != 0. The math lives in engine/conic_math.dart so
// it can be unit tested without spinning up a widget tree.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../engine/conic_math.dart';
import '../engine/plane_math.dart' show Vector3;
import '../engine/scene_3d/scene_object.dart';
import '../localization/app_localizations.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/module_page.dart';
import 'scene_3d_screen.dart';

class ConicSectionScreen extends StatefulWidget {
  const ConicSectionScreen({super.key});

  @override
  State<ConicSectionScreen> createState() => _ConicSectionScreenState();
}

class _ConicSectionScreenState extends State<ConicSectionScreen> {
  final _a = TextEditingController(text: '1');
  final _b = TextEditingController(text: '0');
  final _c = TextEditingController(text: '1');
  final _d = TextEditingController(text: '-4');
  final _e = TextEditingController(text: '-6');
  final _f = TextEditingController(text: '4');

  @override
  void dispose() {
    for (final c in [_a, _b, _c, _d, _e, _f]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Null while a field cannot be read.
  ConicAnalysis? _analyze() {
    final numbers = [
      for (final c in [_a, _b, _c, _d, _e, _f]) readModuleNumber(c.text)
    ];
    if (numbers.contains(null)) return null;
    final n = numbers.cast<double>();
    return analyzeConic(n[0], n[1], n[2], n[3], n[4], n[5]);
  }

  Widget _result(AppLocalizations t, ConicAnalysis result) {
    if (result.kind == ConicKind.notAConic) {
      return ModuleGroup(children: [
        ModuleValue(null, text: result.notes ?? t.conicNotAConicSentence)
      ]);
    }
    final hyperbola = result.kind == ConicKind.hyperbola;
    final center = result.center, rotation = result.rotationRadians;
    final major = result.semiMajor, minor = result.semiMinor;
    return ModuleGroup(children: [
      ModuleValue.sentence(t.conicType(_kindLabel(t, result.kind))),
      ModuleValue(t.conicEquationHeading.replaceFirst(RegExp(r'\s*:\s*$'), ''),
          text:
              '${_fmtConic(result.a, result.b, result.c, result.d, result.e, result.f)} = 0'),
      if (center != null)
        ModuleValue.sentence(t.conicCenter(_fmt(center.x), _fmt(center.y))),
      if (major != null && minor != null) ...[
        ModuleValue.sentence(hyperbola
            ? t.conicSemiTransverseAxis(_fmt(major))
            : t.conicSemiMajorAxis(_fmt(major))),
        ModuleValue.sentence(hyperbola
            ? t.conicSemiConjugateAxis(_fmt(minor))
            : t.conicSemiMinorAxis(_fmt(minor))),
      ],
      if (result.eccentricity != null)
        ModuleValue.sentence(t.conicEccentricity(_fmt(result.eccentricity!))),
      if (rotation != null)
        ModuleValue.sentence(t.conicRotationAngle(
            _fmt(rotation), _fmt(rotation * 180 / math.pi))),
      ModuleValue('Δ = B² − 4AC', text: _fmt(result.discriminant)),
      if (center == null && result.kind == ConicKind.parabola)
        ModuleValue(null, text: t.conicParabolaAxisNote),
      if (result.notes != null) ModuleValue(null, text: result.notes),
    ]);
  }

  static String _kindLabel(AppLocalizations t, ConicKind k) {
    switch (k) {
      case ConicKind.circle:
        return t.conicKindCircle;
      case ConicKind.ellipse:
        return t.conicKindEllipse;
      case ConicKind.parabola:
        return t.conicKindParabola;
      case ConicKind.hyperbola:
        return t.conicKindHyperbola;
      case ConicKind.degenerate:
        return t.conicKindDegenerate;
      case ConicKind.notAConic:
        return t.conicKindNotAConic;
    }
  }

  static String _fmt(double v) {
    if ((v - v.roundToDouble()).abs() < 1e-9) return v.round().toString();
    return v
        .toStringAsPrecision(6)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  String _fmtConic(double A, double B, double C, double D, double E, double F) {
    final parts = <String>[];
    void add(double v, String label) {
      if (v == 0) return;
      final signed =
          parts.isEmpty ? (v < 0 ? '-' : '') : (v < 0 ? ' - ' : ' + ');
      final abs = v.abs();
      final coef = (abs == 1 && label.isNotEmpty) ? '' : _fmt(abs);
      parts.add('$signed$coef$label');
    }

    add(A, 'x²');
    add(B, 'xy');
    add(C, 'y²');
    add(D, 'x');
    add(E, 'y');
    add(F, '');
    return parts.isEmpty ? '0' : parts.join('');
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final result = _analyze();
    return Scaffold(
      appBar: AppBar(
        title: Text(t.moduleConics),
        actions: const [ModuleHelpButton(kind: ModuleHelpKind.conicSections)],
      ),
      body: ModulePage(
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('A·x² + B·xy + C·y² + D·x + E·y + F = 0',
                      style: TextStyle(fontSize: 16)),
                  const SizedBox(height: 12),
                  for (final row in [
                    [(_a, 'A'), (_b, 'B'), (_c, 'C')],
                    [(_d, 'D'), (_e, 'E'), (_f, 'F')],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(children: [
                        for (final (i, (field, name)) in row.indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                              child: ModuleNumberField(field, name,
                                  onChanged: () => setState(() {}))),
                        ],
                      ]),
                    ),
                ],
              ),
            ),
          ),
          if (result != null) ...[
            _result(t, result),
            if (result.kind != ConicKind.notAConic)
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
          ],
        ],
      ),
    );
  }

  /// P9-A5c.3: lift the user's 2D conic into a 3D quadric that
  /// — when intersected with `z = 0` in the new 3D Scene module —
  /// reproduces a 3D analogue of the conic. The mapping classifies
  /// the user's conic and picks a matching quadric preset:
  ///
  /// - Circle      → Sphere
  /// - Ellipse     → Ellipsoid with the analyzer's semi-axes
  /// - Parabola    → Elliptic Paraboloid
  /// - Hyperbola   → Hyperboloid (1 sheet)
  /// - Degenerate / notAConic → fall back to an ellipsoid placeholder
  ///   the user can edit in the scene.
  ///
  /// The lift isn't a 1:1 reproduction (a 2D ellipse can be the
  /// equator of an ellipsoid, the boundary of a cylinder, or many
  /// other 3D shapes); it's a useful "starting scene" the user can
  /// rotate, edit, and explore. The z = 0 plane is added alongside
  /// so the original conic shows up as the highlighted intersection.
  Future<void> _openIn3DScene(ConicAnalysis result) async {
    final t = AppLocalizations.of(context);
    final preset = _liftToQuadricPreset(result);
    final quadric = QuadricObject.fromPreset(
      id: generateSceneObjectId(),
      label: _quadricLabelFor(result.kind, t),
      color: 0xFF8E24AA, // purple
      preset: preset,
    );
    const planeColor = 0xFF1E88E5;
    final plane = PlaneObject(
      id: generateSceneObjectId(),
      label: 'z = 0',
      color: planeColor,
      a: 0,
      b: 0,
      c: 1,
      d: 0,
    );
    AppState()
      ..addOrUpdateSceneObject(quadric)
      ..addOrUpdateSceneObject(plane);

    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const Scene3DScreen(),
    ));
  }

  String _quadricLabelFor(ConicKind k, AppLocalizations t) {
    switch (k) {
      case ConicKind.circle:
      case ConicKind.ellipse:
        return t.quadricKindEllipsoid;
      case ConicKind.parabola:
        return t.quadricKindParaboloid;
      case ConicKind.hyperbola:
        return t.quadricKindHyperboloid1;
      case ConicKind.degenerate:
      case ConicKind.notAConic:
        return t.quadricKindEllipsoid;
    }
  }

  QuadricPreset _liftToQuadricPreset(ConicAnalysis a) {
    // Use the analyzer's center when available (central conics).
    final cx = a.center?.x ?? 0.0;
    final cy = a.center?.y ?? 0.0;
    final center = Vector3(cx, cy, 0);
    // Semi-axes: use major/minor from the analyzer when set; pick
    // sensible defaults otherwise. The third axis is the geometric
    // mean of the two so the lifted 3D shape has roughly the same
    // visual scale on each side.
    final sa = a.semiMajor ?? 2.0;
    final sb = a.semiMinor ?? sa;
    final sc = math.sqrt(sa * sb);

    switch (a.kind) {
      case ConicKind.circle:
      case ConicKind.ellipse:
        return QuadricPreset(
          kind: QuadricKind.ellipsoid,
          center: center,
          a: sa,
          b: sb,
          c: sc,
        );
      case ConicKind.parabola:
        return QuadricPreset(
          kind: QuadricKind.ellipticParaboloid,
          center: center,
          a: sa,
          b: sb,
          c: 1.0,
          tExtent: math.max(sa, sb) * 2,
        );
      case ConicKind.hyperbola:
        return QuadricPreset(
          kind: QuadricKind.hyperboloid1Sheet,
          center: center,
          a: sa,
          b: sb,
          c: sc,
        );
      case ConicKind.degenerate:
      case ConicKind.notAConic:
        return const QuadricPreset(
          kind: QuadricKind.ellipsoid,
          center: Vector3(0, 0, 0),
          a: 2,
          b: 2,
          c: 2,
        );
    }
  }
}
