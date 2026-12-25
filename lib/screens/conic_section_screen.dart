// lib/screens/conic_section_screen.dart
//
// Classifies a conic section from its equation, typed as it is written:
//   x²/9 + y²/4 = 1, y = x², (x − 2)² + (y − 3)² = 9, …
// and shows its curve with centre, axes, foci, vertices, directrix and
// asymptotes. The math lives in engine/conic_math.dart so it can be unit
// tested without spinning up a widget tree.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../engine/conic_math.dart';
import '../engine/plane_math.dart' show Vector3;
import '../engine/polynomial_equation.dart';
import '../engine/scene_3d/scene_object.dart';
import '../localization/app_localizations.dart';
import '../widgets/math_key_row.dart';
import '../widgets/conic_plot.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/module_page.dart';
import '../widgets/start_examples.dart';
import 'scene_3d_screen.dart';

class ConicSectionScreen extends StatefulWidget {
  const ConicSectionScreen({super.key});

  @override
  State<ConicSectionScreen> createState() => _ConicSectionScreenState();
}

class _ConicSectionScreenState extends State<ConicSectionScreen> {
  static const _examples = [
    '(x - 2)^2 + (y - 3)^2 = 9',
    'x^2/9 + y^2/4 = 1',
    'y = x^2',
    'x^2/4 - y^2 = 1',
    'x*y = 1',
  ];

  final _equation = TextEditingController(text: _examples.first);

  @override
  void dispose() {
    _equation.dispose();
    super.dispose();
  }

  /// Null while the equation is not one of a conic.
  ConicAnalysis? _analyze() {
    final read = parsePolynomialEquation(_equation.text);
    if (read == null ||
        read.degree > 2 ||
        read.isConstant ||
        read.terms.keys.any((p) => p.$3 > 0)) {
      return null;
    }
    // `y = x²` is x² − y = 0, not −x² + y = 0.
    final leading = [read.at(2, 0), read.at(1, 1), read.at(0, 2)]
        .firstWhere((c) => c != 0, orElse: () => 1);
    final form = leading < 0 ? read.scaled(-1) : read;
    return analyzeConic(form.at(2, 0), form.at(1, 1), form.at(0, 2),
        form.at(1, 0), form.at(0, 1), form.at(0, 0));
  }

  static String _point(ConicPoint p) => '(${_fmt(p.x)}, ${_fmt(p.y)})';

  /// `y = 2x + 1`, or `x = 3` for a line that is no function of x.
  static String _line(ConicLine line) => line.b.abs() < 1e-12
      ? 'x = ${_fmt(line.c / line.a)}'
      : 'y = ${formatModuleTerms([
              (_tidy(-line.a / line.b), 'x'),
              (_tidy(line.c / line.b), '')
            ])}';

  static double _tidy(double v) => v.abs() < 1e-9 ? 0 : v;

  Widget _result(AppLocalizations t, ConicAnalysis result) {
    final hyperbola = result.kind == ConicKind.hyperbola;
    final degenerate = result.kind == ConicKind.degenerate;
    final center = result.center, rotation = result.rotationRadians;
    final major = result.semiMajor, minor = result.semiMinor;
    final circle = result.kind == ConicKind.circle;
    final general = formatModuleTerms([
      (result.a, 'x²'),
      (result.b, 'xy'),
      (result.c, 'y²'),
      (result.d, 'x'),
      (result.e, 'y'),
      (result.f, ''),
    ]);
    ModuleValue several(String one, String many, List<String> values) =>
        ModuleValue(values.length == 1 ? one : many, text: values.join(',  '));
    return ModuleGroup(children: [
      if (result.kind == ConicKind.notAConic)
        ModuleValue(null, text: t.conicNotAConicSentence)
      else
        ModuleValue.sentence(t.conicType(_kindLabel(t, result.kind))),
      if (result.lines.isNotEmpty)
        ModuleValue(t.conicLines, text: result.lines.map(_line).join(',  '))
      else if (degenerate)
        center == null
            ? ModuleValue(null, text: t.conicNoPoints)
            : ModuleValue(t.conicSinglePoint, text: _point(center)),
      if (center != null && !degenerate)
        ModuleValue.sentence(t.conicCenter(_fmt(center.x), _fmt(center.y))),
      if (major != null && minor != null)
        if (circle)
          ModuleValue(t.scene3DSphereRadius, text: _fmt(major))
        else ...[
          ModuleValue.sentence(hyperbola
              ? t.conicSemiTransverseAxis(_fmt(major))
              : t.conicSemiMajorAxis(_fmt(major))),
          ModuleValue.sentence(hyperbola
              ? t.conicSemiConjugateAxis(_fmt(minor))
              : t.conicSemiMinorAxis(_fmt(minor))),
        ],
      if (result.vertices.isNotEmpty)
        several(t.conicVertex, t.conicVertices,
            result.vertices.map(_point).toList()),
      if (result.foci.isNotEmpty)
        several(t.conicFocus, t.conicFoci, result.foci.map(_point).toList()),
      if (result.directrix != null)
        ModuleValue(t.conicDirectrix, text: _line(result.directrix!)),
      if (result.asymptotes.isNotEmpty)
        ModuleValue(t.conicAsymptotes,
            text: result.asymptotes.map(_line).join(',  ')),
      if (result.eccentricity != null)
        ModuleValue.sentence(t.conicEccentricity(_fmt(result.eccentricity!))),
      if (rotation != null && !degenerate)
        ModuleValue.sentence(t.conicRotationAngle(
            _fmt(rotation), _fmt(rotation * 180 / math.pi))),
      if (result.kind != ConicKind.notAConic) ...[
        ModuleValue(t.conicGeneralForm, text: '$general = 0'),
        ModuleValue('Δ = B² − 4AC', text: _fmt(result.discriminant)),
      ],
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

  static String _fmt(double v) => formatModuleNumber(v);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final result = _analyze();
    return Scaffold(
      appBar: AppBar(
        title: Text(t.moduleConics),
        actions: const [ModuleHelpButton(kind: ModuleHelpKind.conicSections)],
      ),
      body: MathKeys(equation: true, child: ModulePage(
        children: [
          const SizedBox(height: 8),
          ModuleEquationField(
            _equation,
            label: t.conicEquationHeading.replaceFirst(RegExp(r'\s*:\s*$'), ''),
            hint: t.conicHint,
            readable: result != null,
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 12),
          StartExamples(
            examples: _examples,
            onExample: (example) => setState(() => _equation.text = example),
          ),
          if (result != null) ...[
            const SizedBox(height: 16),
            ConicPlot(conic: result, label: t.conicPlotLabel),
            _result(t, result),
            if (_hasSphereLike(result))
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
      )),
    );
  }

  /// Whether an ellipsoid along the axes has this conic as its section with
  /// z = 0. The scene has no surface with that property for the others.
  static bool _hasSphereLike(ConicAnalysis result) =>
      result.rotationRadians == null &&
      (result.kind == ConicKind.circle || result.kind == ConicKind.ellipse);

  /// P9-A5c.3: shows the conic in space, as the highlighted intersection of an
  /// ellipsoid with the plane z = 0.
  Future<void> _openIn3DScene(ConicAnalysis result) async {
    final t = AppLocalizations.of(context);
    final center = result.center!;
    final major = result.semiMajor!, minor = result.semiMinor!;
    final upright = result.vertices.isNotEmpty &&
        (result.vertices.last.x - center.x).abs() < major / 2;
    AppState()
      ..addOrUpdateSceneObject(QuadricObject.fromPreset(
        id: generateSceneObjectId(),
        label: t.quadricKindEllipsoid,
        color: 0xFF8E24AA, // purple
        preset: QuadricPreset(
          kind: QuadricKind.ellipsoid,
          center: Vector3(center.x, center.y, 0),
          a: upright ? minor : major,
          b: upright ? major : minor,
          c: math.sqrt(major * minor),
        ),
      ))
      ..addOrUpdateSceneObject(PlaneObject(
        id: generateSceneObjectId(),
        label: 'z = 0',
        color: 0xFF1E88E5,
        a: 0,
        b: 0,
        c: 1,
        d: 0,
      ));

    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const Scene3DScreen(),
    ));
  }
}
