import 'dart:math' as math;

import 'package:crisp_math/engine/conic_math.dart';
import 'package:flutter_test/flutter_test.dart';

const _eps = 1e-6;

void main() {
  group('analyzeConic — classification', () {
    test('unit circle x² + y² = 1', () {
      final r = analyzeConic(1, 0, 1, 0, 0, -1);
      expect(r.kind, ConicKind.circle);
      expect(r.center?.x, closeTo(0, _eps));
      expect(r.center?.y, closeTo(0, _eps));
      expect(r.semiMajor, closeTo(1, _eps));
      expect(r.semiMinor, closeTo(1, _eps));
      expect(r.eccentricity, closeTo(0, _eps));
    });

    test('axis-aligned ellipse x²/4 + y² = 1  ⇔  x² + 4y² = 4', () {
      final r = analyzeConic(1, 0, 4, 0, 0, -4);
      expect(r.kind, ConicKind.ellipse);
      expect(r.semiMajor, closeTo(2, _eps));
      expect(r.semiMinor, closeTo(1, _eps));
      // e = sqrt(1 - b²/a²) = sqrt(1 - 1/4) = sqrt(3)/2
      expect(r.eccentricity, closeTo(math.sqrt(3) / 2, _eps));
    });

    test('parabola y² = 4x ⇔  y² - 4x = 0', () {
      final r = analyzeConic(0, 0, 1, -4, 0, 0);
      expect(r.kind, ConicKind.parabola);
      expect(r.discriminant.abs(), lessThan(_eps));
      // No center for parabolas in this representation.
      expect(r.center, isNull);
    });

    test('hyperbola x²/4 - y² = 1  ⇔  x² - 4y² = 4', () {
      final r = analyzeConic(1, 0, -4, 0, 0, -4);
      expect(r.kind, ConicKind.hyperbola);
      // Semi-transverse axis along x is 2.
      expect(r.semiMajor, closeTo(2, _eps));
      expect(r.semiMinor, closeTo(1, _eps));
      // e = sqrt(1 + b²/a²) = sqrt(1 + 1/4) = sqrt(5)/2
      expect(r.eccentricity, closeTo(math.sqrt(5) / 2, _eps));
    });

    test('linear (no quadratic) reports notAConic', () {
      final r = analyzeConic(0, 0, 0, 1, 1, -1);
      expect(r.kind, ConicKind.notAConic);
    });

    test('translated circle (x-1)² + (y+2)² = 9', () {
      // x² - 2x + 1 + y² + 4y + 4 = 9 → x² + y² - 2x + 4y - 4 = 0
      final r = analyzeConic(1, 0, 1, -2, 4, -4);
      expect(r.kind, ConicKind.circle);
      expect(r.center?.x, closeTo(1, _eps));
      expect(r.center?.y, closeTo(-2, _eps));
      expect(r.semiMajor, closeTo(3, _eps));
      expect(r.semiMinor, closeTo(3, _eps));
    });

    test('point (degenerate ellipse): x² + y² = 0', () {
      final r = analyzeConic(1, 0, 1, 0, 0, 0);
      expect(r.kind, ConicKind.degenerate);
    });

    // P9-A5c.1: the 3×3 determinant check now catches the
    // pair-of-parallel-lines case that the 2-variable
    // discriminant alone misclassifies as a parabola.
    test('pair of parallel lines x² = 1 reports degenerate', () {
      // A=1, B=0, C=0, D=0, E=0, F=-1 → curve is x = ±1.
      // det3 = 1·(0·-1 − 0) − 0·(0·-1 − 0) + 0·(0·0 − 0·0) = 0.
      final r = analyzeConic(1, 0, 0, 0, 0, -1);
      expect(r.kind, ConicKind.degenerate);
    });

    test('two intersecting lines x² − y² = 0 reports degenerate', () {
      // A=1, B=0, C=-1, all other 0.
      // det3 = 1·((−1)·0 − 0) − 0·(0 − 0) + 0 = 0.
      final r = analyzeConic(1, 0, -1, 0, 0, 0);
      expect(r.kind, ConicKind.degenerate);
    });
  });

  group('analyzeConic — rotation', () {
    test('xy = 1 (rotated hyperbola) has 45° rotation', () {
      // xy = 1 → 0·x² + 1·xy + 0·y² + 0·x + 0·y - 1 = 0
      final r = analyzeConic(0, 1, 0, 0, 0, -1);
      expect(r.kind, ConicKind.hyperbola);
      expect(r.rotationRadians, isNotNull);
      // atan2(B=1, A-C=0) = π/2; half of that = π/4 = 45°.
      expect(r.rotationRadians!, closeTo(math.pi / 4, _eps));
    });

    test('no xy term means no rotation', () {
      final r = analyzeConic(1, 0, 4, 0, 0, -4);
      expect(r.rotationRadians, isNull);
    });
  });

  group('analyzeConic — discriminant sign', () {
    test('ellipse has Δ < 0', () {
      expect(analyzeConic(1, 0, 4, 0, 0, -4).discriminant, lessThan(0));
    });
    test('parabola has Δ ≈ 0', () {
      expect(
          analyzeConic(0, 0, 1, -4, 0, 0).discriminant.abs(), lessThan(_eps));
    });
    test('hyperbola has Δ > 0', () {
      expect(analyzeConic(1, 0, -4, 0, 0, -4).discriminant, greaterThan(0));
    });
  });

  group('analyzeConic — what belongs to the curve', () {
    double distance(ConicPoint p, ConicPoint q) =>
        math.sqrt(math.pow(p.x - q.x, 2) + math.pow(p.y - q.y, 2));
    double toLine(ConicPoint p, ConicLine l) =>
        (l.a * p.x + l.b * p.y - l.c).abs() /
        math.sqrt(l.a * l.a + l.b * l.b);

    /// Points of the curve, found without the analysis: along vertical lines.
    List<ConicPoint> points(ConicAnalysis r) => [
          for (var x = -40.0; x <= 40; x += .37)
            for (final sign in [-1, 1])
              if (r.c != 0)
                if (math.pow(r.b * x + r.e, 2) -
                        4 * r.c * (r.a * x * x + r.d * x + r.f)
                    case final num square when square >= 0)
                  (
                    x: x,
                    y: (-(r.b * x + r.e) + sign * math.sqrt(square)) /
                        (2 * r.c)
                  )
        ];

    test('ellipses: the distances to the foci add up to the major axis', () {
      for (final r in [
        analyzeConic(1 / 9, 0, 1 / 4, 0, 0, -1),
        analyzeConic(1 / 4, 0, 1 / 9, 0, 0, -1),
        analyzeConic(5, 4, 8, -6, 3, -36),
        analyzeConic(-5, 4, -8, 6, 3, 36),
      ]) {
        expect(r.kind, ConicKind.ellipse);
        final on = points(r);
        expect(on.length, greaterThan(8));
        for (final p in on) {
          expect(distance(p, r.foci[0]) + distance(p, r.foci[1]),
              closeTo(2 * r.semiMajor!, 1e-6));
        }
        for (final v in r.vertices) {
          expect(distance(v, r.center!), closeTo(r.semiMajor!, 1e-9));
        }
      }
    });

    test('hyperbolas: the distances to the foci differ by the axis', () {
      for (final r in [
        analyzeConic(1 / 4, 0, -1, 0, 0, -1),
        // Opens upwards; its axes are not those of x² − y²/4 = 1.
        analyzeConic(-1, 0, 1 / 4, 0, 0, -1),
        analyzeConic(1, 6, 1, -2, 4, 7),
        analyzeConic(1, 6, 1, -2, 4, -30),
      ]) {
        expect(r.kind, ConicKind.hyperbola);
        final on = points(r);
        expect(on.length, greaterThan(20));
        for (final p in on) {
          expect((distance(p, r.foci[0]) - distance(p, r.foci[1])).abs(),
              closeTo(2 * r.semiMajor!, 1e-6));
        }
        // Far out, the curve is next to an asymptote.
        final far = on.last;
        expect(r.asymptotes, hasLength(2));
        expect(
            math.min(toLine(far, r.asymptotes[0]), toLine(far, r.asymptotes[1])),
            lessThan(.5));
      }
      expect(analyzeConic(-1, 0, 1 / 4, 0, 0, -1).semiMajor, closeTo(2, 1e-9));
    });

    test('parabolas: as far from the focus as from the directrix', () {
      for (final r in [
        analyzeConic(1, 0, 0, 0, -1, 0),
        analyzeConic(0, 0, 1, -4, 2, 3),
        analyzeConic(1, 2, 1, 3, -5, 2),
        analyzeConic(-4, 4, -1, 1, 1, 0),
      ]) {
        expect(r.kind, ConicKind.parabola);
        final on = r.c != 0
            ? points(r)
            : [for (var x = -9.0; x < 9; x++) (x: x, y: x * x)];
        expect(on.length, greaterThan(8));
        for (final p in [...on, r.vertices.single]) {
          expect(distance(p, r.foci.single), closeTo(toLine(p, r.directrix!), 1e-6));
        }
      }
      final simple = analyzeConic(1, 0, 0, 0, -1, 0);
      expect(simple.foci.single.y, closeTo(.25, 1e-12));
      expect(simple.vertices.single.y, closeTo(0, 1e-12));
    });

    test('lines, a point, and nothing', () {
      double value(ConicAnalysis r, double x, double y) =>
          r.a * x * x + r.b * x * y + r.c * y * y + r.d * x + r.e * y + r.f;
      for (final (r, count) in [
        (analyzeConic(1, 0, 0, 0, 0, -1), 2), // x² = 1
        (analyzeConic(1, 0, 0, -2, 0, 1), 1), // (x − 1)² = 0
        (analyzeConic(1, 0, -1, 0, 0, 0), 2), // x² = y²
        (analyzeConic(0, 1, 0, -2, -1, 2), 2), // (x − 1)(y − 2) = 0
        (analyzeConic(1, 2, 1, 1, 1, -2), 2), // (x + y)² + (x + y) = 2
        (analyzeConic(0, 0, 0, 2, 1, -4), 1), // 2x + y = 4
      ]) {
        expect(r.lines, hasLength(count));
        for (final l in r.lines) {
          final size = l.a * l.a + l.b * l.b;
          for (final along in [-7.0, 0.0, 3.0]) {
            expect(
                value(r, l.a * l.c / size - l.b * along,
                    l.b * l.c / size + l.a * along),
                closeTo(0, 1e-9));
          }
        }
      }
      final point = analyzeConic(1, 0, 1, -2, 0, 1);
      expect(point.kind, ConicKind.degenerate);
      expect(point.center!.x, closeTo(1, 1e-12));
      for (final nothing in [
        analyzeConic(1, 0, 1, 0, 0, 1),
        analyzeConic(1, 0, 0, 0, 0, 1)
      ]) {
        expect(nothing.kind, ConicKind.degenerate);
        expect(nothing.lines, isEmpty);
        expect(nothing.center, isNull);
      }
    });

    test('large and small ones are what they are', () {
      final large = analyzeConic(1 / 160000, 0, 1 / 160000, 0, 0, -1);
      expect(large.kind, ConicKind.circle);
      expect(large.semiMajor, closeTo(400, 1e-6));
      final flat = analyzeConic(1e-6, 0, 0, 0, -1, 0);
      expect(flat.kind, ConicKind.parabola);
      final small = analyzeConic(1, 0, 1, 0, 0, -1e-12);
      expect(small.kind, ConicKind.circle);
      expect(small.semiMajor, closeTo(1e-6, 1e-12));
    });
  });
}
