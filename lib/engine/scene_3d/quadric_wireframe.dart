// lib/engine/scene_3d/quadric_wireframe.dart
//
// Lines on any surface of second degree, wherever it is and however it is
// turned: its sections with evenly spaced planes across x, y and z, inside a
// box around the origin.

import 'dart:math' as math;

import '../plane_math.dart' show Vector3;
import 'scene_object.dart';

typedef WireSegment = (Vector3, Vector3);

const _slices = 10, _steps = 60;

/// Last ones, as turning the scene asks for the same again and again.
final _known = <String, List<WireSegment>>{};

List<WireSegment> quadricWireframe(QuadricObject q, double range) {
  final key = [
    q.cA, q.cB, q.cC, q.cD, q.cE, q.cF, q.cG, q.cH, q.cI, q.cJ, range //
  ].join('|');
  final known = _known[key];
  if (known != null) return known;

  final slicer = _Slicer(q);
  // Where the surface is, so that a thin pipe has its lines on it too.
  var low = [-range, -range, -range], high = [range, range, range];
  for (var round = 0; round < 2; round++) {
    final from = [range, range, range], to = [-range, -range, -range];
    for (final (a, b) in slicer.lines(low, high, 24)) {
      for (final p in [a, b]) {
        for (final (i, v) in [p.x, p.y, p.z].indexed) {
          from[i] = math.min(from[i], v);
          to[i] = math.max(to[i], v);
        }
      }
    }
    if (from[0] > to[0]) break;
    for (var i = 0; i < 3; i++) {
      final step = (high[i] - low[i]) / 24;
      // An open end is that of the box; the others get what a step may miss.
      from[i] = math.max(low[i], from[i] - step);
      to[i] = math.min(high[i], to[i] + step);
    }
    (low, high) = (from, to);
  }
  final result = slicer.lines(low, high, _slices);
  if (_known.length >= 24) _known.remove(_known.keys.first);
  return _known[key] = result;
}

class _Slicer {
  _Slicer(QuadricObject q)
      : squares = [q.cA, q.cB, q.cC],
        linear = [q.cG, q.cH, q.cI],
        constant = q.cJ,
        cross = [
          [0, q.cD, q.cE],
          [q.cD, 0, q.cF],
          [q.cE, q.cF, 0]
        ];

  final List<double> squares, linear;
  final List<List<double>> cross;
  final double constant;

  List<WireSegment> lines(List<double> low, List<double> high, int slices) {
    final found = <WireSegment>[];
    for (var k = 0; k < 3; k++) {
      final i = (k + 1) % 3, j = (k + 2) % 3;
      for (var s = 0; s <= slices; s++) {
        final at = low[k] + (high[k] - low[k]) * s / slices;
        _scan(k, at, i, j, low, high, found);
        _scan(k, at, j, i, low, high, found);
      }
    }
    return found;
  }

  /// The section at [at] on axis [k], followed along axis [i].
  void _scan(int k, double at, int i, int j, List<double> low,
      List<double> high, List<WireSegment> found) {
    final step = (high[i] - low[i]) / _steps;
    if (step <= 0) return;
    // The other scan follows what is steeper than this.
    final far = 1.5 * math.max(step, (high[j] - low[j]) / _steps);
    Vector3 point(double along, double other) {
      final p = [0.0, 0.0, 0.0];
      p[k] = at;
      p[i] = along;
      p[j] = other;
      return Vector3(p[0], p[1], p[2]);
    }

    (double, double)? before;
    for (var n = 0; n <= _steps; n++) {
      final along = low[i] + n * step;
      final now = _roots(
          squares[j],
          cross[i][j] * along + cross[j][k] * at + linear[j],
          squares[i] * along * along +
              (cross[i][k] * at + linear[i]) * along +
              squares[k] * at * at +
              linear[k] * at +
              constant);
      if (before != null && now != null) {
        for (final (a, b) in [
          (before.$1, now.$1),
          if (now.$1 != now.$2 || before.$1 != before.$2) (before.$2, now.$2)
        ]) {
          if ((a - b).abs() > far ||
              math.min(a, b) < low[j] - 1e-9 ||
              math.max(a, b) > high[j] + 1e-9) {
            continue;
          }
          found.add((point(along - step, a), point(along, b)));
        }
      }
      before = now;
    }
  }

  static (double, double)? _roots(double a, double b, double c) {
    if (a.abs() < 1e-14) {
      return b.abs() < 1e-14 ? null : (-c / b, -c / b);
    }
    final square = b * b - 4 * a * c;
    if (square < -1e-12 * (b * b + (4 * a * c).abs())) return null;
    final root = math.sqrt(math.max(0, square));
    final first = (-b - root) / (2 * a), second = (-b + root) / (2 * a);
    return first <= second ? (first, second) : (second, first);
  }
}
