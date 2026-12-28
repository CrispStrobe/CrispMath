// P9-A2: CustomPainter for the 3D Scene module.
//
// Iterates [Scene3D.objects] and dispatches by kind. A2 implements
// plane rendering only; later rounds add line (A3), sphere (A3),
// quadric (A5), parametric surface / curve (A6).
//
// Projection: view_3d.dart, the same as of the 3D graph.

import '../utils/logarithms.dart';
import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../engine/calculator_engine.dart';
import '../engine/plane_math.dart' show Vector3;
import '../engine/scene_3d/equation_object.dart';
import '../engine/scene_3d/intersections.dart';
import '../engine/scene_3d/quadric_wireframe.dart';
import '../engine/scene_3d/scene_object.dart';
import '../engine/scene_3d/scene_state.dart';
import '../utils/expression_preprocessing_utils.dart';
import 'view_3d.dart';

/// Color used for the intersection highlight overlay. Cyan reads
/// well against every palette color used for objects themselves.
const Color kIntersectionColor = Color(0xFF00E5FF);

class Scene3DPainter extends CustomPainter {
  final Scene3D scene;

  /// Intersection results to draw on top of the regular geometry.
  /// Computed by the screen + handed in so the screen can also feed
  /// the same list into the results panel (single source of truth).
  final List<Intersection> intersections;

  /// Rings around the points, and the colour of everything where two objects
  /// meet.
  final Color ink, highlight;

  /// The names of the axes grow with the text of the app.
  final TextScaler text;

  Scene3DPainter({
    required this.scene,
    this.intersections = const [],
    this.ink = Colors.white,
    this.highlight = kIntersectionColor,
    this.text = TextScaler.noScaling,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final range = scene.range;
    final scale = math.min(w, h) * 0.4 * scene.zoom / range;

    // Back-to-front sorting would be a future enhancement.
    final project = projection3D(
        azimuth: scene.azimuth,
        elevation: scene.elevation,
        center: Offset(cx, cy),
        scale: scale);

    _drawAxes(canvas, project, range);

    for (final obj in scene.objects) {
      if (!obj.visible) continue;
      switch (obj) {
        case PlaneObject p:
          _drawPlane(canvas, p, project, range);
        case LineObject l:
          _drawLine(canvas, l, project, range, scene);
        case SphereObject s:
          _drawSphere(canvas, s, project);
        case QuadricObject q:
          _drawQuadric(canvas, q, project, range);
        case ParametricSurfaceObject ps:
          _drawParametricSurface(canvas, ps, project, range);
        case ParametricCurveObject pc:
          _drawParametricCurve(canvas, pc, project);
      }
    }

    // P9-A4: intersection-highlight overlay. Drawn after the
    // regular geometry so the highlights sit on top.
    for (final result in intersections) {
      switch (result) {
        case PointIntersection pi:
          _drawPoint(canvas, pi.point, project, range);
        case TwoPointsIntersection ti:
          _drawPoint(canvas, ti.a, project, range);
          _drawPoint(canvas, ti.b, project, range);
        case LineIntersection li:
          _drawIntersectionLine(canvas, li, project, range);
        case CircleIntersection ci:
          _drawIntersectionCircle(canvas, ci, project);
        case ConicSectionIntersection cs:
          _drawIntersectionConic(canvas, cs, project, scene.range);
        case NoIntersection _:
        case CoincidentIntersection _:
        case ContainedIntersection _:
          // Nothing extra to highlight — the results panel
          // describes these cases in text form.
          break;
      }
    }
  }

  // ----------------------------------------------------------------
  // Axes
  // ----------------------------------------------------------------

  void _drawAxes(Canvas canvas, Offset Function(double, double, double) project,
      double r) {
    final paint = Paint()..strokeWidth = 1.2;
    paint.color = Colors.red;
    canvas.drawLine(project(-r, 0, 0), project(r, 0, 0), paint);
    paint.color = Colors.green;
    canvas.drawLine(project(0, -r, 0), project(0, r, 0), paint);
    paint.color = Colors.blue;
    canvas.drawLine(project(0, 0, -r), project(0, 0, r), paint);
    final origin = project(0, 0, 0);
    paintAxisName(canvas, 'x', origin, project(r, 0, 0), ink, text);
    paintAxisName(canvas, 'y', origin, project(0, r, 0), ink, text);
    paintAxisName(canvas, 'z', origin, project(0, 0, r), ink, text);
  }

  // ----------------------------------------------------------------
  // Plane rendering — sample a [range × range] patch in the plane's
  // local (u, v) frame around its closest-to-origin point, draw the
  // outline + a few interior cross-lines for depth.
  // ----------------------------------------------------------------

  void _drawPlane(
    Canvas canvas,
    PlaneObject plane,
    Offset Function(double, double, double) project,
    double range,
  ) {
    final normal = plane.normal;
    final nLen2 = normal.dot(normal);
    if (nLen2 == 0) return;
    final nLen = math.sqrt(nLen2);

    // Closest point on the plane to origin = (d / |n|²) · n.
    final t = plane.d / nLen2;
    final center = Vector3(normal.x * t, normal.y * t, normal.z * t);

    // Two orthonormal vectors spanning the plane. Pick any axis
    // that's not (nearly) parallel to the normal to seed the
    // Gram-Schmidt step.
    final seed = (normal.x.abs() < 0.9)
        ? const Vector3(1, 0, 0)
        : const Vector3(0, 1, 0);
    // u = seed − (seed·n / |n|²) · n, then normalise.
    final proj = seed.dot(normal) / nLen2;
    final uRaw = Vector3(
      seed.x - proj * normal.x,
      seed.y - proj * normal.y,
      seed.z - proj * normal.z,
    );
    final uLen = math.sqrt(uRaw.dot(uRaw));
    if (uLen == 0) return;
    final u = Vector3(uRaw.x / uLen, uRaw.y / uLen, uRaw.z / uLen);
    final vRaw = normal.cross(u);
    final v = Vector3(vRaw.x / nLen, vRaw.y / nLen, vRaw.z / nLen);

    // Sample a square patch in (s, t) ∈ [-range, +range]. 4 boundary
    // edges + a couple of interior cross-lines makes the plane
    // legible after rotation without becoming visual noise.
    Offset cornerAt(double s, double tt) {
      final p3 = Vector3(
        center.x + u.x * s + v.x * tt,
        center.y + u.y * s + v.y * tt,
        center.z + u.z * s + v.z * tt,
      );
      return project(p3.x, p3.y, p3.z);
    }

    final color = Color(plane.color);
    final fill = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: 0.12);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    final faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = color.withValues(alpha: 0.4);

    final r = range;
    final c00 = cornerAt(-r, -r);
    final c10 = cornerAt(r, -r);
    final c11 = cornerAt(r, r);
    final c01 = cornerAt(-r, r);

    // Filled quad (translucent) so the plane has visual weight even
    // when seen edge-on.
    final path = Path()
      ..moveTo(c00.dx, c00.dy)
      ..lineTo(c10.dx, c10.dy)
      ..lineTo(c11.dx, c11.dy)
      ..lineTo(c01.dx, c01.dy)
      ..close();
    canvas.drawPath(path, fill);

    // 3 interior cross-lines per axis — drawn first so the outline
    // sits on top.
    for (var i = 1; i < 4; i++) {
      final s = -r + (2 * r) * i / 4;
      canvas.drawLine(cornerAt(s, -r), cornerAt(s, r), faint);
      canvas.drawLine(cornerAt(-r, s), cornerAt(r, s), faint);
    }

    // Outline + light label dot at the centroid so the user can tell
    // which plane is which when several overlap.
    canvas.drawPath(path, edge);
    final cDot = cornerAt(0, 0);
    canvas.drawCircle(cDot, 3.5, Paint()..color = color);
  }

  // ----------------------------------------------------------------
  // Line rendering — clip the infinite line `point + t · direction`
  // to a bounding cube of side 2·range and draw the resulting
  // segment. A small filled circle marks the stored anchor point so
  // the user can see where the parametric origin sits; a tiny arrow
  // glyph at the +direction end indicates orientation.
  // ----------------------------------------------------------------

  void _drawLine(
    Canvas canvas,
    LineObject line,
    Offset Function(double, double, double) project,
    double range,
    Scene3D scene,
  ) {
    final p = line.point;
    final d = line.direction;
    final dLen2 = d.dot(d);
    if (dLen2 == 0) return;

    // Slab clipping against the axis-aligned bounding cube
    // [-range, range]^3. For each axis i, the line enters/exits when
    //   p[i] + t · d[i] ∈ [-range, range].
    // Track the intersection of all three slab intervals.
    double tMin = double.negativeInfinity;
    double tMax = double.infinity;
    bool clipAxis(double pi, double di) {
      if (di.abs() < 1e-12) {
        // Direction is parallel to this slab — line lies inside if
        // the anchor sits in range, otherwise no intersection.
        return pi.abs() <= range;
      }
      final t1 = (-range - pi) / di;
      final t2 = (range - pi) / di;
      final lo = t1 < t2 ? t1 : t2;
      final hi = t1 < t2 ? t2 : t1;
      if (lo > tMin) tMin = lo;
      if (hi < tMax) tMax = hi;
      return tMin <= tMax;
    }

    if (!clipAxis(p.x, d.x) || !clipAxis(p.y, d.y) || !clipAxis(p.z, d.z)) {
      return; // Line misses the view cube entirely.
    }

    final a = Vector3(
      p.x + tMin * d.x,
      p.y + tMin * d.y,
      p.z + tMin * d.z,
    );
    final b = Vector3(
      p.x + tMax * d.x,
      p.y + tMax * d.y,
      p.z + tMax * d.z,
    );

    final color = Color(line.color);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = color;

    canvas.drawLine(project(a.x, a.y, a.z), project(b.x, b.y, b.z), stroke);

    // Anchor dot — only when the anchor is actually inside the view
    // cube; otherwise it'd float at a confusing screen position.
    if (p.x.abs() <= range && p.y.abs() <= range && p.z.abs() <= range) {
      canvas.drawCircle(
        project(p.x, p.y, p.z),
        3.0,
        Paint()..color = color,
      );
    }

    // Arrow glyph at the +direction end of the visible segment.
    // Draw a small triangle perpendicular to the screen-space line
    // direction so the arrow stays legible regardless of viewing
    // angle.
    final endScreen = project(b.x, b.y, b.z);
    final beforeEnd = project(
      p.x + (tMax - 0.1) * d.x,
      p.y + (tMax - 0.1) * d.y,
      p.z + (tMax - 0.1) * d.z,
    );
    final dirScreen = endScreen - beforeEnd;
    final mag =
        math.sqrt(dirScreen.dx * dirScreen.dx + dirScreen.dy * dirScreen.dy);
    if (mag > 1) {
      final ux = dirScreen.dx / mag;
      final uy = dirScreen.dy / mag;
      const size = 8.0;
      final left = endScreen +
          Offset(-ux * size - uy * size * 0.5, -uy * size + ux * size * 0.5);
      final right = endScreen +
          Offset(-ux * size + uy * size * 0.5, -uy * size - ux * size * 0.5);
      final arrow = Path()
        ..moveTo(endScreen.dx, endScreen.dy)
        ..lineTo(left.dx, left.dy)
        ..lineTo(right.dx, right.dy)
        ..close();
      canvas.drawPath(arrow, Paint()..color = color);
    }
  }

  // ----------------------------------------------------------------
  // Sphere rendering — latitude / longitude wireframe. Depth-cued
  // opacity (back hemisphere fades) so the sphere reads as 3D
  // without doing real hidden-line removal.
  // ----------------------------------------------------------------

  void _drawSphere(
    Canvas canvas,
    SphereObject sphere,
    Offset Function(double, double, double) project,
  ) {
    final r = sphere.radius;
    if (r <= 0) return;
    final c = sphere.center;
    final color = Color(sphere.color);

    const int latRings = 8; // horizontal rings (excluding poles)
    const int lonSegments = 16; // vertical "orange-slice" segments
    const int samples = 32; // points per ring/meridian curve

    // Screen-space depth for a world-space point along the camera's
    // forward axis. Same rotation as project()'s but we want the
    // perpendicular-to-screen component to drive opacity.
    final cosA = math.cos(scene.azimuth);
    final sinA = math.sin(scene.azimuth);
    final cosE = math.cos(scene.elevation);
    final sinE = math.sin(scene.elevation);
    double depthAt(double x, double y, double z) {
      // The coordinate that projection3D drops. Positive = farther from the
      // viewer, who is in front (−y) and above.
      final back = x * sinA + y * cosA;
      return back * cosE - z * sinE;
    }

    Paint paintFor(double depth, double maxDepth) {
      // Back hemisphere (depth > 0) fades to ~25% opacity.
      final t = (depth / maxDepth).clamp(-1.0, 1.0); // -1 (front) .. +1 (back)
      final alpha = 1.0 - (t.clamp(0.0, 1.0)) * 0.75;
      return Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = color.withValues(alpha: alpha);
    }

    // Latitude rings (constant φ).
    for (var i = 1; i < latRings; i++) {
      final phi = math.pi * i / latRings - math.pi / 2; // -π/2..+π/2
      final cphi = math.cos(phi);
      final sphi = math.sin(phi);
      Offset? prev;
      double prevDepth = 0;
      for (var j = 0; j <= samples; j++) {
        final theta = 2 * math.pi * j / samples;
        final x = c.x + r * cphi * math.cos(theta);
        final y = c.y + r * cphi * math.sin(theta);
        final z = c.z + r * sphi;
        final screen = project(x, y, z);
        final d = depthAt(x - c.x, y - c.y, z - c.z);
        if (prev != null) {
          final paint = paintFor((prevDepth + d) / 2, r);
          canvas.drawLine(prev, screen, paint);
        }
        prev = screen;
        prevDepth = d;
      }
    }

    // Longitude meridians (constant θ).
    for (var j = 0; j < lonSegments; j++) {
      final theta = 2 * math.pi * j / lonSegments;
      final ct = math.cos(theta);
      final st = math.sin(theta);
      Offset? prev;
      double prevDepth = 0;
      for (var i = 0; i <= samples; i++) {
        final phi = math.pi * i / samples - math.pi / 2;
        final cphi = math.cos(phi);
        final sphi = math.sin(phi);
        final x = c.x + r * cphi * ct;
        final y = c.y + r * cphi * st;
        final z = c.z + r * sphi;
        final screen = project(x, y, z);
        final d = depthAt(x - c.x, y - c.y, z - c.z);
        if (prev != null) {
          final paint = paintFor((prevDepth + d) / 2, r);
          canvas.drawLine(prev, screen, paint);
        }
        prev = screen;
        prevDepth = d;
      }
    }

    // The outline, which the lines above do not have.
    final middle = project(c.x, c.y, c.z);
    canvas.drawCircle(
        middle,
        (project(c.x + r * cosA, c.y - r * sinA, c.z) - middle).distance,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = color);

    // Center dot so coincident / nested spheres remain
    // distinguishable.
    canvas.drawCircle(middle, 3.0, Paint()..color = color);
  }

  // ----------------------------------------------------------------
  // P9-A5: quadrics. An ellipsoid is drawn whole, along its latitudes and
  // longitudes; what has no end by its sections (quadric_wireframe.dart).
  // ----------------------------------------------------------------

  void _drawQuadric(
    Canvas canvas,
    QuadricObject q,
    Offset Function(double, double, double) project,
    double range,
  ) {
    final preset = q.preset;
    final color = Color(q.color);
    if (preset == null || preset.kind != QuadricKind.ellipsoid) {
      // Has no end: what is inside the box of the axes.
      final lines = Paint()
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.7);
      canvas.drawPoints(
          PointMode.lines,
          [
            for (final (a, b) in quadricWireframe(q, range)) ...[
              project(a.x, a.y, a.z),
              project(b.x, b.y, b.z)
            ]
          ],
          lines);
      return;
    }

    // Use enough samples to keep curves smooth at the typical zoom level.
    const int uSteps = 24;
    const int vSteps = 24;
    final pts = List<List<Offset>>.generate(uSteps + 1, (i) {
      final latitude = -math.pi / 2 + math.pi * i / uSteps;
      return List<Offset>.generate(vSteps + 1, (j) {
        final longitude = 2 * math.pi * j / vSteps;
        return project(
          preset.center.x +
              preset.a * math.cos(latitude) * math.cos(longitude),
          preset.center.y +
              preset.b * math.cos(latitude) * math.sin(longitude),
          preset.center.z + preset.c * math.sin(latitude),
        );
      });
    });

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = color.withValues(alpha: 0.75);
    for (var j = 0; j <= vSteps; j++) {
      for (var i = 0; i <= uSteps; i++) {
        if (i < uSteps) canvas.drawLine(pts[i][j], pts[i + 1][j], stroke);
        if (j < vSteps) canvas.drawLine(pts[i][j], pts[i][j + 1], stroke);
      }
    }

    // Center dot for orientation.
    final cp = project(preset.center.x, preset.center.y, preset.center.z);
    canvas.drawCircle(cp, 2.5, Paint()..color = color);
  }

  // ----------------------------------------------------------------
  // P9-A4: intersection highlight overlays
  // ----------------------------------------------------------------

  void _drawPoint(
    Canvas canvas,
    Vector3 p,
    Offset Function(double, double, double) project,
    double range,
  ) {
    // Skip points that sit well outside the view cube — drawing them
    // at the projected screen position would float a bright dot
    // somewhere disconnected from the visible geometry.
    if (p.x.abs() > range * 1.5 ||
        p.y.abs() > range * 1.5 ||
        p.z.abs() > range * 1.5) {
      return;
    }
    final centerScreen = project(p.x, p.y, p.z);
    // Filled cyan dot + a white ring so it pops against any
    // background.
    canvas.drawCircle(
      centerScreen,
      6.0,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = ink,
    );
    canvas.drawCircle(
      centerScreen,
      4.5,
      Paint()..color = highlight,
    );
  }

  void _drawIntersectionLine(
    Canvas canvas,
    LineIntersection li,
    Offset Function(double, double, double) project,
    double range,
  ) {
    // Reuse the slab-clipping logic from _drawLine. Inlined here so
    // the line-of-intersection draws even when no LineObject was
    // created for it.
    final p = li.point;
    final d = li.direction;
    final dLen2 = d.dot(d);
    if (dLen2 == 0) return;
    double tMin = double.negativeInfinity;
    double tMax = double.infinity;
    bool clipAxis(double pi, double di) {
      if (di.abs() < 1e-12) return pi.abs() <= range;
      final t1 = (-range - pi) / di;
      final t2 = (range - pi) / di;
      final lo = t1 < t2 ? t1 : t2;
      final hi = t1 < t2 ? t2 : t1;
      if (lo > tMin) tMin = lo;
      if (hi < tMax) tMax = hi;
      return tMin <= tMax;
    }

    if (!clipAxis(p.x, d.x) || !clipAxis(p.y, d.y) || !clipAxis(p.z, d.z)) {
      return;
    }
    final a = Vector3(p.x + tMin * d.x, p.y + tMin * d.y, p.z + tMin * d.z);
    final b = Vector3(p.x + tMax * d.x, p.y + tMax * d.y, p.z + tMax * d.z);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = highlight;
    canvas.drawLine(project(a.x, a.y, a.z), project(b.x, b.y, b.z), stroke);
  }

  void _drawIntersectionCircle(
    Canvas canvas,
    CircleIntersection ci,
    Offset Function(double, double, double) project,
  ) {
    final n = ci.normal;
    final nLen2 = n.dot(n);
    if (nLen2 < 1e-12 || ci.radius <= 0) return;
    final nLen = math.sqrt(nLen2);
    // Build an orthonormal frame (u, v) in the circle plane.
    final seed =
        (n.x.abs() < 0.9) ? const Vector3(1, 0, 0) : const Vector3(0, 1, 0);
    final proj = seed.dot(n) / nLen2;
    final uRaw = Vector3(
      seed.x - proj * n.x,
      seed.y - proj * n.y,
      seed.z - proj * n.z,
    );
    final uLen = math.sqrt(uRaw.dot(uRaw));
    if (uLen == 0) return;
    final u = Vector3(uRaw.x / uLen, uRaw.y / uLen, uRaw.z / uLen);
    final vRaw = n.cross(u);
    final v = Vector3(vRaw.x / nLen, vRaw.y / nLen, vRaw.z / nLen);

    const samples = 48;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = highlight;

    Offset? prev;
    for (var i = 0; i <= samples; i++) {
      final theta = 2 * math.pi * i / samples;
      final ct = math.cos(theta);
      final st = math.sin(theta);
      final x = ci.center.x + ci.radius * (u.x * ct + v.x * st);
      final y = ci.center.y + ci.radius * (u.y * ct + v.y * st);
      final z = ci.center.z + ci.radius * (u.z * ct + v.z * st);
      final screen = project(x, y, z);
      if (prev != null) canvas.drawLine(prev, screen, stroke);
      prev = screen;
    }
  }

  /// P9-A5b: plane × quadric → 2D conic in the plane's local
  /// frame. Render via marching-squares-style sampling: evaluate
  /// the implicit form `A·s² + B·s·t + C·t² + D·s + E·t + F = 0`
  /// on a grid in (s, t), find zero-crossings between adjacent
  /// cells, and draw line segments approximating the curve. Each
  /// (s, t) gets mapped back to 3D via `worldAt(s, t)` for the
  /// final projection.
  ///
  /// The plane-local sampling extent is `±range` (the scene's
  /// viewport range) so the rendered conic matches what the user
  /// sees of the plane patch + quadric wireframe.
  void _drawIntersectionConic(
    Canvas canvas,
    ConicSectionIntersection cs,
    Offset Function(double, double, double) project,
    double range,
  ) {
    const int n = 64;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = highlight;
    final step = (2 * range) / n;

    // Precompute F at every grid corner.
    final values = List<List<double>>.generate(
      n + 1,
      (i) {
        final s = -range + i * step;
        return List<double>.generate(n + 1, (j) {
          final t = -range + j * step;
          return cs.evaluate(s, t);
        });
      },
    );

    // Linear interpolation along an edge: find where F goes
    // through zero between two corners.
    Offset lerp3D(
        double s1, double t1, double f1, double s2, double t2, double f2) {
      final w = f1 / (f1 - f2);
      final s = s1 + w * (s2 - s1);
      final t = t1 + w * (t2 - t1);
      final p = cs.worldAt(s, t);
      return project(p.x, p.y, p.z);
    }

    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        final s0 = -range + i * step;
        final s1 = s0 + step;
        final t0 = -range + j * step;
        final t1 = t0 + step;
        final f00 = values[i][j];
        final f10 = values[i + 1][j];
        final f11 = values[i + 1][j + 1];
        final f01 = values[i][j + 1];

        // Build the 4-bit case index in standard marching-squares
        // order. Bit i is set when corner i is "outside" (F > 0).
        var idx = 0;
        if (f00 > 0) idx |= 1;
        if (f10 > 0) idx |= 2;
        if (f11 > 0) idx |= 4;
        if (f01 > 0) idx |= 8;

        // Reject all-same cases (no crossing).
        if (idx == 0 || idx == 15) continue;

        // Compute edge intersections only for edges where F
        // actually changes sign. Edges indexed: 0=bottom (s0..s1,
        // t0), 1=right (s1, t0..t1), 2=top (s0..s1, t1), 3=left
        // (s0, t0..t1).
        Offset? edge(int e) {
          switch (e) {
            case 0:
              if (f00 * f10 > 0) return null;
              return lerp3D(s0, t0, f00, s1, t0, f10);
            case 1:
              if (f10 * f11 > 0) return null;
              return lerp3D(s1, t0, f10, s1, t1, f11);
            case 2:
              if (f01 * f11 > 0) return null;
              return lerp3D(s0, t1, f01, s1, t1, f11);
            case 3:
              if (f00 * f01 > 0) return null;
              return lerp3D(s0, t0, f00, s0, t1, f01);
          }
          return null;
        }

        // 15 case mask -> pairs of edges to connect. Saddle
        // cases (5, 10) get two segments; everything else is one.
        // We just collect all valid edge points and pair them
        // sequentially — simple and adequate for V1.
        final pts = <Offset>[];
        for (final e in [0, 1, 2, 3]) {
          final p = edge(e);
          if (p != null) pts.add(p);
        }
        for (var k = 0; k + 1 < pts.length; k += 2) {
          canvas.drawLine(pts[k], pts[k + 1], stroke);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant Scene3DPainter old) =>
      old.scene != scene ||
      old.ink != ink ||
      old.text != text ||
      old.highlight != highlight ||
      old.intersections != intersections ||
      old.scene.azimuth != scene.azimuth ||
      old.scene.elevation != scene.elevation ||
      old.scene.zoom != scene.zoom ||
      old.scene.range != scene.range;
}

// ----------------------------------------------------------------
// P9-A6: parametric surface + curve rendering
// ----------------------------------------------------------------

/// Lightweight per-process cache of evaluated parametric samples
/// so we don't pay SymEngine round-trips on every rotation frame.
/// Keyed by the full geometry hash (expression strings + ranges +
/// steps). FIFO eviction at 32 entries; user edits change the
/// hash, so old entries become unreachable and roll off naturally.
class _ParametricSampleCache {
  static const int _cap = 32;
  static final Map<String, List<List<Vector3>>> _surfaces = {};
  static final Map<String, List<Vector3>> _curves = {};
  static final CalculatorEngine _engine = CalculatorEngine();

  static String _surfaceKey(ParametricSurfaceObject o) =>
      '${o.exprX}|${o.exprY}|${o.exprZ}|'
      '${o.uMin}|${o.uMax}|${o.uSteps}|'
      '${o.vMin}|${o.vMax}|${o.vSteps}';

  static String _curveKey(ParametricCurveObject o) =>
      '${o.exprX}|${o.exprY}|${o.exprZ}|'
      '${o.tMin}|${o.tMax}|${o.steps}';

  static List<List<Vector3>> samplesFor(ParametricSurfaceObject o) {
    final key = _surfaceKey(o);
    final cached = _surfaces[key];
    if (cached != null) return cached;
    final samples = _evalSurface(o);
    _surfaces[key] = samples;
    if (_surfaces.length > _cap) {
      _surfaces.remove(_surfaces.keys.first);
    }
    return samples;
  }

  static List<Vector3> samplesForCurve(ParametricCurveObject o) {
    final key = _curveKey(o);
    final cached = _curves[key];
    if (cached != null) return cached;
    final samples = _evalCurve(o);
    _curves[key] = samples;
    if (_curves.length > _cap) {
      _curves.remove(_curves.keys.first);
    }
    return samples;
  }

  /// Evaluate one expression at the given (u, v) numerically.
  /// Mirrors the Graphing3DScreen `_evaluateAt` pattern:
  /// substitute coordinate values into the expression string, run
  /// through the preprocessor, evaluate via CalculatorEngine's
  /// numeric path. NaN on parse / eval errors so the painter can
  /// skip those samples.
  static double _evalAt2(String expr, double u, double v) {
    try {
      final us = u < 0 ? '($u)' : '$u';
      final vs = v < 0 ? '($v)' : '$v';
      var sub = explicitProducts(expr).replaceAll(RegExp(r'\bu\b'), us);
      sub = sub.replaceAll(RegExp(r'\bv\b'), vs);
      final pre = ExpressionPreprocessingUtils.preprocessNativeExpression(
          readLogarithms(sub));
      final result = _engine.evaluateForGraphing(pre);
      if (result.startsWith('Error') || result.isEmpty) return double.nan;
      return double.tryParse(result) ?? double.nan;
    } catch (_) {
      return double.nan;
    }
  }

  static double _evalAt1(String expr, double t) {
    try {
      final ts = t < 0 ? '($t)' : '$t';
      final sub = explicitProducts(expr).replaceAll(RegExp(r'\bt\b'), ts);
      final pre = ExpressionPreprocessingUtils.preprocessNativeExpression(
          readLogarithms(sub));
      final result = _engine.evaluateForGraphing(pre);
      if (result.startsWith('Error') || result.isEmpty) return double.nan;
      return double.tryParse(result) ?? double.nan;
    } catch (_) {
      return double.nan;
    }
  }

  static List<List<Vector3>> _evalSurface(ParametricSurfaceObject o) {
    final n = o.uSteps;
    final m = o.vSteps;
    final grid = List<List<Vector3>>.generate(
      n + 1,
      (i) {
        final u = o.uMin + (o.uMax - o.uMin) * i / n;
        return List<Vector3>.generate(m + 1, (j) {
          final v = o.vMin + (o.vMax - o.vMin) * j / m;
          return Vector3(
            _evalAt2(o.exprX, u, v),
            _evalAt2(o.exprY, u, v),
            _evalAt2(o.exprZ, u, v),
          );
        });
      },
    );
    return grid;
  }

  static List<Vector3> _evalCurve(ParametricCurveObject o) {
    return List<Vector3>.generate(o.steps + 1, (i) {
      final t = o.tMin + (o.tMax - o.tMin) * i / o.steps;
      return Vector3(
        _evalAt1(o.exprX, t),
        _evalAt1(o.exprY, t),
        _evalAt1(o.exprZ, t),
      );
    });
  }
}

void _drawParametricSurface(
  Canvas canvas,
  ParametricSurfaceObject o,
  Offset Function(double, double, double) project,
  double range,
) {
  final grid = _ParametricSampleCache.samplesFor(o);
  if (grid.isEmpty || grid.first.isEmpty) return;
  final n = grid.length - 1;
  final m = grid.first.length - 1;
  final color = Color(o.color);
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9
    ..color = color.withValues(alpha: 0.75);

  // The graph of a function has no end; it stops at the box of the axes.
  final top = isHeightGraph(o) ? range : double.infinity;
  Vector3? cut(Vector3 p, Vector3 q) {
    if (p.z.abs() <= top) return p;
    final edge = p.z.sign * top;
    if (q.z * p.z.sign >= top) return null;
    final part = (edge - q.z) / (p.z - q.z);
    return Vector3(
        q.x + part * (p.x - q.x), q.y + part * (p.y - q.y), edge);
  }

  void line(Vector3 p, Vector3 q) {
    if (![p.x, p.y, p.z, q.x, q.y, q.z].every((v) => v.isFinite)) return;
    final from = cut(p, q), to = cut(q, p);
    if (from == null || to == null) return;
    canvas.drawLine(project(from.x, from.y, from.z),
        project(to.x, to.y, to.z), stroke);
  }

  for (var i = 0; i <= n; i++) {
    for (var j = 0; j <= m; j++) {
      if (i < n) line(grid[i][j], grid[i + 1][j]);
      if (j < m) line(grid[i][j], grid[i][j + 1]);
    }
  }
}

/// Whether there is anything to draw: the expressions can be calculated
/// somewhere.
bool surfaceHasPoints(ParametricSurfaceObject surface) =>
    _ParametricSampleCache.samplesFor(surface).any((row) => row
        .any((p) => p.x.isFinite && p.y.isFinite && p.z.isFinite));

bool curveHasPoints(ParametricCurveObject curve) =>
    _ParametricSampleCache.samplesForCurve(curve)
        .any((p) => p.x.isFinite && p.y.isFinite && p.z.isFinite);

void _drawParametricCurve(
  Canvas canvas,
  ParametricCurveObject o,
  Offset Function(double, double, double) project,
) {
  final samples = _ParametricSampleCache.samplesForCurve(o);
  if (samples.length < 2) return;
  final color = Color(o.color);
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..color = color;

  Offset? prev;
  for (final p in samples) {
    if (!p.x.isFinite || !p.y.isFinite || !p.z.isFinite) {
      prev = null;
      continue;
    }
    final s = project(p.x, p.y, p.z);
    if (prev != null) canvas.drawLine(prev, s, stroke);
    prev = s;
  }
}
