// lib/engine/conic_math.dart
//
// Pure-math helpers for classifying conic sections of the form
//   A x² + B x y + C y² + D x + E y + F = 0
//
// Uses the discriminant Δ = B² − 4AC and the matrix
//   M = [ A   B/2 ]
//       [ B/2  C  ]
// to derive type, center, rotation, and semi-axes.

import 'dart:math' as math;

enum ConicKind {
  circle,
  ellipse,
  parabola,
  hyperbola,
  degenerate,
  notAConic,
}

typedef ConicPoint = ({double x, double y});

/// The line `a x + b y = c`.
typedef ConicLine = ({double a, double b, double c});

class ConicAnalysis {
  /// Coefficients of `A x² + B x y + C y² + D x + E y + F = 0`.
  final double a, b, c, d, e, f;

  final double discriminant;
  final ConicKind kind;

  /// Center (only meaningful for central conics, i.e. discriminant != 0).
  final ({double x, double y})? center;

  /// Rotation angle of the principal axes, in radians. Only set when B != 0.
  final double? rotationRadians;

  /// Semi-axes when the shape is non-degenerate (ellipse / hyperbola).
  /// `major` is the longer one. `minor` is the shorter (or conjugate for
  /// hyperbolas).
  final double? semiMajor;
  final double? semiMinor;

  /// Eccentricity, when defined.
  final double? eccentricity;

  /// The two foci of an ellipse or hyperbola, the one of a parabola. A circle
  /// has its centre instead.
  final List<ConicPoint> foci;

  /// Ends of the major or transverse axis, or the vertex of a parabola.
  final List<ConicPoint> vertices;

  /// Of a parabola.
  final ConicLine? directrix;

  /// Of a hyperbola.
  final List<ConicLine> asymptotes;

  /// What a degenerate conic, or an equation without squares, consists of.
  /// With neither lines nor a [center], it has no real points.
  final List<ConicLine> lines;

  /// Notes when the shape is degenerate (point / pair of lines / imaginary).
  final String? notes;

  const ConicAnalysis({
    required this.a,
    required this.b,
    required this.c,
    required this.d,
    required this.e,
    required this.f,
    required this.discriminant,
    required this.kind,
    this.center,
    this.rotationRadians,
    this.semiMajor,
    this.semiMinor,
    this.eccentricity,
    this.foci = const [],
    this.vertices = const [],
    this.directrix,
    this.asymptotes = const [],
    this.lines = const [],
    this.notes,
  });
}

ConicAnalysis analyzeConic(
    double a, double b, double c, double d, double e, double f) {
  if (a == 0 && b == 0 && c == 0) {
    return ConicAnalysis(
      a: a,
      b: b,
      c: c,
      d: d,
      e: e,
      f: f,
      discriminant: 0,
      kind: ConicKind.notAConic,
      lines: [if (d != 0 || e != 0) (a: d, b: e, c: -f)],
      notes: 'No quadratic terms — this is a line, not a conic.',
    );
  }

  final disc = b * b - 4 * a * c;
  // Rounding is measured against the numbers that went in: x²/160000 +
  // y²/160000 = 1 is a circle like any other.
  final straight = disc.abs() <= 1e-12 * (b * b + 4 * (a * c).abs());

  // P9-A5c.1: classify the full 3×3 form first to catch
  // degenerate cases the 2-variable discriminant alone can't
  // distinguish from a true parabola/ellipse/hyperbola.
  //
  // The matrix of the homogeneous form
  //   A x² + B xy + C y² + D x + E y + F = 0
  // is
  //   M3 = [[  A    B/2  D/2 ]
  //         [ B/2    C   E/2 ]
  //         [ D/2  E/2    F  ]]
  // and the conic is degenerate iff det(M3) == 0 (pair of lines,
  // a single point, or an imaginary set with no real points).
  // The discriminant Δ = B² − 4AC then tells the residual shape:
  // Δ < 0 → point / imaginary, Δ > 0 → pair of intersecting
  // lines, Δ = 0 → pair of parallel lines (the cylinder-axis
  // case from A5b's relaxed test).
  final m11 = a;
  final m22 = c;
  final m33 = f;
  final m12 = b / 2;
  final m13 = d / 2;
  final m23 = e / 2;
  final products = [
    m11 * m22 * m33,
    -m11 * m23 * m23,
    -m12 * m12 * m33,
    2 * m12 * m23 * m13,
    -m22 * m13 * m13,
  ];
  final det3 = products.reduce((sum, p) => sum + p);
  final det3Size = products.fold(0.0, (sum, p) => sum + p.abs());

  // Classify by discriminant.
  ConicKind kind;
  final largest =
      [m11, m22, m33, m12, m13, m23].fold(0.0, (m, v) => math.max(m, v.abs()));
  if (det3.abs() <= 1e-12 * det3Size ||
      det3.abs() <= 1e-15 * largest * largest * largest) {
    kind = ConicKind.degenerate;
  } else if (straight) {
    kind = ConicKind.parabola;
  } else if (disc < 0) {
    kind = (a == c && b == 0) ? ConicKind.circle : ConicKind.ellipse;
  } else {
    kind = ConicKind.hyperbola;
  }

  // Rotation: only meaningful when there's an xy term.
  double? rotation;
  if (b.abs() > 1e-12 * (a.abs() + c.abs())) {
    rotation = 0.5 * math.atan2(b, a - c);
  }

  // Central conics — compute center and semi-axes.
  ({double x, double y})? center;
  double? semiMajor;
  double? semiMinor;
  double? eccentricity;
  String? notes;
  var foci = <ConicPoint>[], vertices = <ConicPoint>[];
  var asymptotes = <ConicLine>[], lines = <ConicLine>[];
  ConicLine? directrix;

  // Eigenvalues of [A B/2; B/2 C]; the larger one belongs to the direction θ.
  final half = math.sqrt((a - c) * (a - c) + b * b) / 2;
  final lam1 = (a + c) / 2 + half;
  final lam2 = (a + c) / 2 - half;
  final theta = .5 * math.atan2(b, a - c);

  if (!straight) {
    // Solve [ 2A  B ; B  2C ] [x;y] = [-D;-E].
    final det = 4 * a * c - b * b;
    final cx = (-2 * c * d + b * e) / det;
    final cy = (-2 * a * e + b * d) / det;
    center = (x: cx, y: cy);

    final valueAtCenter = [
      a * cx * cx,
      b * cx * cy,
      c * cy * cy,
      d * cx,
      e * cy,
      f
    ];
    final atCenter = valueAtCenter.reduce((sum, v) => sum + v);
    final size = valueAtCenter.fold(0.0, (sum, v) => sum + v.abs());

    /// The points [distance] away from the centre in the direction [angle],
    /// from left to right.
    List<ConicPoint> along(double angle, double distance) => [
          for (final way in [-distance, distance])
            (x: cx + way * math.cos(angle), y: cy + way * math.sin(angle))
        ]..sort((p, q) => (p.x - q.x).abs() > 1e-9 * distance
            ? p.x.compareTo(q.x)
            : p.y.compareTo(q.y));
    ConicLine through(double angle) {
      final nx = _clean(math.sin(angle)), ny = _clean(-math.cos(angle));
      return (a: nx, b: ny, c: nx * cx + ny * cy);
    }

    if (atCenter.abs() <= 1e-12 * size) {
      kind = ConicKind.degenerate;
      if (disc > 0) {
        final open = math.atan(math.sqrt(-lam1 / lam2));
        lines = _steepestFirst(
            through(theta - open), through(theta + open));
      }
      notes = 'Degenerate at the center (single point or pair of lines).';
    } else {
      if (kind == ConicKind.ellipse || kind == ConicKind.circle) {
        final aSq = -atCenter / lam1;
        final bSq = -atCenter / lam2;
        if (aSq > 0 && bSq > 0) {
          final ax = math.sqrt(aSq);
          final bx = math.sqrt(bSq);
          semiMajor = math.max(ax, bx);
          semiMinor = math.min(ax, bx);
          eccentricity =
              math.sqrt(1 - (semiMinor * semiMinor) / (semiMajor * semiMajor));
          if (kind == ConicKind.ellipse) {
            final long = ax >= bx ? theta : theta + math.pi / 2;
            foci = along(long, semiMajor * eccentricity);
            vertices = along(long, semiMajor);
          }
        } else {
          kind = ConicKind.degenerate;
          center = null;
          notes = 'Imaginary conic — no real points.';
        }
      } else if (kind == ConicKind.hyperbola) {
        // It opens along the axis on which the curve is met.
        final first = -atCenter / lam1 > 0;
        final ax = math.sqrt((atCenter / (first ? lam1 : lam2)).abs());
        final bx = math.sqrt((atCenter / (first ? lam2 : lam1)).abs());
        final axis = first ? theta : theta + math.pi / 2;
        semiMajor = ax;
        semiMinor = bx;
        eccentricity = math.sqrt(1 + (bx * bx) / (ax * ax));
        foci = along(axis, ax * eccentricity);
        vertices = along(axis, ax);
        final open = math.atan2(bx, ax);
        asymptotes =
            _steepestFirst(through(axis - open), through(axis + open));
      }
    }
  } else {
    // One square, along s; the other direction t is that of the axis.
    final first = lam1.abs() >= lam2.abs();
    final lam = first ? lam1 : lam2;
    final angle = first ? theta : theta + math.pi / 2;
    final sx = _clean(math.cos(angle)), sy = _clean(math.sin(angle));
    final p = d * sx + e * sy, q = -d * sy + e * sx;
    final s0 = -p / (2 * lam);
    if (kind == ConicKind.parabola) {
      final t0 = (p * p / (4 * lam) - f) / q;
      final focal = -q / (4 * lam);
      ConicPoint at(double t) => (x: s0 * sx - t * sy, y: s0 * sy + t * sx);
      vertices = [at(t0)];
      foci = [at(t0 + focal)];
      directrix = (a: -sy, b: sx, c: t0 - focal);
    } else {
      final square = s0 * s0 - f / lam;
      if (square.abs() <= 1e-12 * (s0 * s0 + (f / lam).abs())) {
        lines = [(a: sx, b: sy, c: s0)];
      } else if (square > 0) {
        final off = math.sqrt(square);
        lines = [(a: sx, b: sy, c: s0 - off), (a: sx, b: sy, c: s0 + off)];
      }
    }
  }

  return ConicAnalysis(
    a: a,
    b: b,
    c: c,
    d: d,
    e: e,
    f: f,
    discriminant: disc,
    kind: kind,
    center: center,
    rotationRadians: rotation,
    semiMajor: semiMajor,
    semiMinor: semiMinor,
    eccentricity: eccentricity,
    foci: foci,
    vertices: vertices,
    directrix: directrix,
    asymptotes: asymptotes,
    lines: lines,
    notes: notes,
  );
}

/// A cosine that is zero but for rounding.
double _clean(double v) => v.abs() < 1e-15 ? 0 : v;

/// The one that rises more, or is vertical, first.
List<ConicLine> _steepestFirst(ConicLine p, ConicLine q) {
  double slope(ConicLine l) =>
      l.b.abs() < 1e-12 * l.a.abs() ? double.infinity : -l.a / l.b;
  return slope(p) >= slope(q) ? [p, q] : [q, p];
}
