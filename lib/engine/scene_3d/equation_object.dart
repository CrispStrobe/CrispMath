// lib/engine/scene_3d/equation_object.dart
//
// The object that an equation describes: a plane, a sphere, any surface of
// second degree, or the graph of z = f(x, y).

import 'dart:math' as math;

import '../plane_math.dart' show Vector3;
import '../polynomial_equation.dart';
import 'scene_object.dart';

/// Null when [text] is not an equation of a surface that can be drawn.
SceneObject? sceneObjectFromEquation(String text,
    {required String id,
    required String label,
    required int color,
    bool visible = true}) {
  // `x^2 + y^2` alone is meant as a height, as in every function plotter.
  final whole =
      text.contains('=') || RegExp('z').hasMatch(text) ? text : 'z = $text';
  final read = parsePolynomialEquation(whole);
  if (read == null || read.degree > 2) {
    return _graph(whole, id, label, color, visible);
  }
  if (read.degree == 1) {
    final d = read.constant;
    return PlaneObject(
        id: id,
        label: label,
        color: color,
        visible: visible,
        a: read.at(1, 0),
        b: read.at(0, 1),
        c: read.at(0, 0, 1),
        d: d == 0 ? 0 : -d);
  }
  if (read.degree < 1) return null;
  final cross = [read.at(1, 1), read.at(1, 0, 1), read.at(0, 1, 1)];
  final squares = [read.at(2, 0), read.at(0, 2), read.at(0, 0, 2)];
  final linear = [read.at(1, 0), read.at(0, 1), read.at(0, 0, 1)];
  QuadricPreset? preset;
  if (cross.every((c) => c == 0)) {
    final form = _axisForm(squares, linear, read.constant);
    if (form == null) return null;
    preset = form.preset;
    if (preset != null &&
        preset.kind == QuadricKind.ellipsoid &&
        (preset.a - preset.b).abs() <= 1e-12 * preset.a &&
        (preset.a - preset.c).abs() <= 1e-12 * preset.a) {
      return SphereObject(
          id: id,
          label: label,
          color: color,
          visible: visible,
          center: preset.center,
          radius: preset.a);
    }
  }
  return QuadricObject(
      id: id,
      label: label,
      color: color,
      visible: visible,
      cA: squares[0],
      cB: squares[1],
      cC: squares[2],
      cD: cross[0],
      cE: cross[1],
      cF: cross[2],
      cG: linear[0],
      cH: linear[1],
      cI: linear[2],
      cJ: read.constant,
      preset: preset);
}

/// What `squares·p² + linear·p + constant = 0` is; null when it is no surface
/// (no points, a point or a line), without a preset when none describes it.
({QuadricPreset? preset})? _axisForm(
    List<double> squares, List<double> linear, double constant) {
  final center = [0.0, 0.0, 0.0];
  var level = -constant;
  for (var i = 0; i < 3; i++) {
    if (squares[i] == 0) continue;
    center[i] = 0 - linear[i] / (2 * squares[i]);
    level += squares[i] * center[i] * center[i];
  }
  final size = constant.abs() +
      [for (var i = 0; i < 3; i++) (squares[i] * center[i] * center[i]).abs()]
          .fold(0.0, math.max);
  if (level.abs() <= 1e-12 * size) level = 0;
  final slope = [
    for (var i = 0; i < 3; i++)
      if (squares[i] == 0 && linear[i] != 0) i
  ];
  ({QuadricPreset? preset}) preset(
          QuadricKind kind, double a, double b, double c,
          [List<double>? at]) =>
      (
        preset: QuadricPreset(
            kind: kind,
            center: Vector3(center[0], center[1], at?[2] ?? center[2]),
            a: a,
            b: b,
            c: c)
      );
  double axis(double v) => 1 / math.sqrt(v.abs());

  if (slope.isNotEmpty) {
    // A paraboloid along z, or a surface without a name here.
    if (slope.length == 1 && slope.single == 2 && squares[0] * squares[1] > 0) {
      final sign = squares[0].sign;
      return preset(
          QuadricKind.ellipticParaboloid,
          axis(squares[0]),
          axis(squares[1]),
          -sign / linear[2],
          [center[0], center[1], level / linear[2]]);
    }
    return (preset: null);
  }
  final used = [
    for (var i = 0; i < 3; i++)
      if (squares[i] != 0) i
  ];
  if (level == 0) {
    final signs = {for (final i in used) squares[i].sign};
    // All alike: only the centre, or the line or plane through it.
    if (signs.length == 1) return used.length == 1 ? (preset: null) : null;
    if (used.length == 3 && squares[0].sign == squares[1].sign) {
      return preset(QuadricKind.ellipticCone, axis(squares[0]),
          axis(squares[1]), axis(squares[2]));
    }
    return (preset: null);
  }
  final unit = [for (final s in squares) s / level];
  final positive = [
    for (final i in used)
      if (unit[i] > 0) i
  ];
  if (positive.isEmpty) return null;
  final [a, b, c] = [for (final u in unit) u == 0 ? 1.0 : axis(u)];
  if (used.length == 3) {
    if (positive.length == 3) return preset(QuadricKind.ellipsoid, a, b, c);
    if (positive.length == 2 && unit[2] < 0) {
      return preset(QuadricKind.hyperboloid1Sheet, a, b, c);
    }
    if (positive.length == 1 && unit[2] > 0) {
      return preset(QuadricKind.hyperboloid2Sheets, a, b, c);
    }
  } else if (positive.length == 2 && unit[2] == 0) {
    return preset(QuadricKind.ellipticCylinder, a, b, c);
  }
  return (preset: null);
}

ParametricSurfaceObject? _graph(
    String equation, String id, String label, int color, bool visible) {
  final sides = [
    for (final side in normalizeEquation(equation).split('=')) side.trim()
  ];
  if (sides.length != 2) return null;
  final height = sides[0] == 'z' ? sides[1] : (sides[1] == 'z' ? sides[0] : '');
  if (height.isEmpty) return null;
  // The parameters of a surface are u and v; `xy` and `2x` are products.
  final expression = height.replaceAllMapped(
      RegExp(r'(\d\s*|\)\s*)?(?<![a-zA-Z])([xy]+)(?![a-zA-Z])(\s*\()?'), (m) {
    final letters = m[2]!.split('').map((c) => c == 'x' ? 'u' : 'v').join('*');
    return '${m[1] == null ? '' : '${m[1]}*'}$letters'
        '${m[3] == null ? '' : '*('}';
  });
  if (RegExp(r'(?<![a-zA-Z])z(?![a-zA-Z])').hasMatch(expression)) return null;
  return ParametricSurfaceObject(
      id: id,
      label: label,
      color: color,
      visible: visible,
      exprX: 'u',
      exprY: 'v',
      exprZ: expression,
      uMin: -5,
      uMax: 5,
      vMin: -5,
      vMax: 5,
      uSteps: 24,
      vSteps: 24);
}

/// [expression] with the products that people leave out: `2cos(t)` is
/// `2*cos(t)`, `(1 + u)v` is `(1 + u)*v`. `log10(u)` and `2e-3` stay.
String explicitProducts(String expression) => expression
    .replaceAllMapped(
        RegExp(r'(?<![a-zA-Z0-9_.])(\d+(?:\.\d*)?|\.\d+)\s*'
            r'(?![eE][+-]?\d)(?=[a-zA-Z(])'),
        (m) => '${m[1]}*')
    .replaceAllMapped(RegExp(r'\)\s*(?=[a-zA-Z0-9(])'), (_) => ')*');

/// Whether [surface] is the graph of a function of x and y.
bool isHeightGraph(ParametricSurfaceObject surface) =>
    surface.exprX == 'u' && surface.exprY == 'v';

/// An equation that [sceneObjectFromEquation] turns into the same geometry, or
/// null when the object is no such one.
String? equationOfSceneObject(SceneObject object) {
  switch (object) {
    case PlaneObject(:final a, :final b, :final c, :final d):
      return '${_terms([(a, 'x'), (b, 'y'), (c, 'z')])} = ${_exact(d)}';
    case QuadricObject q:
      return '${_terms([
            (q.cA, 'x^2'),
            (q.cB, 'y^2'),
            (q.cC, 'z^2'),
            (q.cD, 'x*y'),
            (q.cE, 'x*z'),
            (q.cF, 'y*z'),
            (q.cG, 'x'),
            (q.cH, 'y'),
            (q.cI, 'z')
          ])} = ${_exact(q.cJ == 0 ? 0 : -q.cJ)}';
    case ParametricSurfaceObject s when isHeightGraph(s):
      return 'z = ${s.exprZ.replaceAllMapped(RegExp(r'\b[uv]\b'), (m) => m[0] == 'u' ? 'x' : 'y')}';
    default:
      return null;
  }
}

String _exact(double v) => v == v.roundToDouble() && v.abs() < 1e15
    ? v.round().toString()
    : '$v'.replaceFirstMapped(RegExp(r'^(.*)e([+-]\d+)$'),
        (m) => '${m[1]}*10^(${m[2]!.replaceFirst('+', '')})');

String _terms(List<(double, String)> terms) {
  final text = StringBuffer();
  for (final (value, name) in terms) {
    if (value == 0) continue;
    text.write(
        text.isEmpty ? (value < 0 ? '-' : '') : (value < 0 ? ' - ' : ' + '));
    final size = _exact(value.abs());
    text.write(size == '1' ? name : '$size*$name');
  }
  return text.isEmpty ? '0' : '$text';
}
