// lib/engine/triangle_solver.dart
//
// All of a triangle from three of its sides and angles. Angles are in degrees
// and opposite the side of their letter.

import 'dart:math' as math;

enum TriangleProblem { tooFew, impossible, conflict }

/// `right`, or one of the first two; `equilateral` and `isosceles` as well.
enum TriangleKind { acute, obtuse, right, isosceles, equilateral }

class Triangle {
  final double a, b, c, alpha, beta, gamma;

  const Triangle(this.a, this.b, this.c, this.alpha, this.beta, this.gamma);

  double get perimeter => a + b + c;
  double get area => a * b * math.sin(gamma * _degree) / 2;
  double get inradius => 2 * area / perimeter;
  double get circumradius => a / (2 * math.sin(alpha * _degree));
  double heightOn(double side) => 2 * area / side;

  double operator [](String name) => switch (name) {
        'a' => a, 'b' => b, 'c' => c, 'A' => alpha, 'B' => beta, _ => gamma, //
      };

  List<TriangleKind> get kinds {
    bool same(double p, double q) => (p - q).abs() <= 1e-9 * p.abs();
    final most = math.max(alpha, math.max(beta, gamma));
    final pairs = [same(a, b), same(b, c), same(a, c)].where((e) => e).length;
    return [
      if (pairs == 3)
        TriangleKind.equilateral
      else ...[
        if ((most - 90).abs() < 1e-7)
          TriangleKind.right
        else
          most > 90 ? TriangleKind.obtuse : TriangleKind.acute,
        if (pairs > 0) TriangleKind.isosceles,
      ]
    ];
  }

  /// Where A, B and C are if A is at the origin and B to its right.
  List<(double, double)> get corners => [
        (0, 0),
        (c, 0),
        (b * math.cos(alpha * _degree), b * math.sin(alpha * _degree)),
      ];
}

const triangleNames = ['a', 'b', 'c', 'A', 'B', 'C'];
const _degree = math.pi / 180;

/// Every triangle with the [given] values, `{'a': 3, 'b': 4, 'C': 90}`. Two
/// sides and an angle that is not between them may fit two.
({List<Triangle> found, TriangleProblem? problem}) solveTriangle(
    Map<String, double> given) {
  const none = (found: <Triangle>[], problem: TriangleProblem.impossible);
  final sides = [for (final n in 'abc'.split('')) if (given.containsKey(n)) n];
  final angles = [for (final n in 'ABC'.split('')) if (given.containsKey(n)) n];
  if (given.values.any((v) => !(v > 0) || !v.isFinite) ||
      angles.any((n) => given[n]! >= 180)) {
    return none;
  }
  if (sides.isEmpty || given.length < 3) {
    return (found: const [], problem: TriangleProblem.tooFew);
  }

  final known = {...given};
  if (angles.length == 2) {
    final rest = 180 - known[angles[0]]! - known[angles[1]]!;
    if (rest <= 1e-9) return none;
    known['ABC'.split('').firstWhere((n) => !angles.contains(n))] = rest;
  } else if (angles.length == 3 &&
      (angles.fold(0.0, (s, n) => s + known[n]!) - 180).abs() > .01) {
    return none;
  }

  // Three sides, two with the angle between them, or one with all angles
  // decide everything; an angle beside them may leave a choice.
  final all = <Triangle>[];
  if (sides.length == 3) {
    final t = _fromSides(known['a']!, known['b']!, known['c']!);
    if (t != null) all.add(t);
  } else if (angles.length >= 2) {
    final by = known[sides.first]! / math.sin(known[sides.first.toUpperCase()]! * _degree);
    double side(String n) => by * math.sin(known[n]! * _degree);
    all.add(Triangle(side('A'), side('B'), side('C'), known['A']!, known['B']!,
        known['C']!));
  } else {
    final [p, q] = sides;
    final r = 'abc'.split('').firstWhere((n) => !sides.contains(n));
    final x = known[p]!, y = known[q]!;
    final angle = known[angles.single]! * _degree;
    final thirds = <double>[];
    if (angles.single == r.toUpperCase()) {
      thirds.add(math.sqrt(math.max(0, x * x + y * y - 2 * x * y * math.cos(angle))));
    } else {
      // The side across from the angle, and the one beside it
      final across = angles.single == p.toUpperCase() ? x : y;
      final beside = across == x && angles.single == p.toUpperCase() ? y : x;
      final foot = beside * math.cos(angle), drop = beside * math.sin(angle);
      final square = across * across - drop * drop;
      if (square.abs() <= 1e-12 * across * across) {
        thirds.add(foot);
      } else if (square > 0) {
        thirds.addAll([foot + math.sqrt(square), foot - math.sqrt(square)]);
      }
    }
    for (final z in thirds) {
      if (z <= 1e-12 * (x + y)) continue;
      final s = {p: x, q: y, r: z};
      final t = _fromSides(s['a']!, s['b']!, s['c']!);
      if (t != null) all.add(t);
    }
  }
  if (all.isEmpty) return none;
  // More than three values have to agree; typed ones are rounded.
  final fit = [
    for (final t in all)
      if (given.entries.every((e) => (t[e.key] - e.value).abs() <=
          (e.key.compareTo('a') < 0 ? .06 : 1e-3 * e.value)))
        t
  ];
  return fit.isEmpty
      ? (found: const [], problem: TriangleProblem.conflict)
      : (found: fit, problem: null);
}

Triangle? _fromSides(double a, double b, double c) {
  final most = math.max(a, math.max(b, c));
  if (a + b + c - 2 * most <= 1e-12 * most) return null;
  double angle(double across, double p, double q) =>
      math.acos(((p * p + q * q - across * across) / (2 * p * q)).clamp(-1, 1)) /
      _degree;
  return Triangle(a, b, c, angle(a, b, c), angle(b, a, c), angle(c, a, b));
}
