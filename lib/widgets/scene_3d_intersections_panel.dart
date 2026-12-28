// P9-A4: results panel shown below the object list on the 3D Scene
// screen. Lists every pairwise intersection of visible objects with
// the analytical description.

import 'package:flutter/material.dart';

import '../engine/conic_math.dart';
import '../engine/plane_math.dart' show Vector3;
import '../engine/scene_3d/intersections.dart';
import '../engine/scene_3d/scene_object.dart';
import '../localization/app_localizations.dart';
import '../utils/number_separators.dart';

/// Bundles a [SceneObject] pair with their [Intersection] result so
/// the panel can show "Plane 1 × Plane 2: Line through (0, 0, 0)
/// with direction (1, 0, 0)" alongside the highlighted geometry.
class IntersectionEntry {
  final SceneObject a;
  final SceneObject b;
  final Intersection result;
  const IntersectionEntry({
    required this.a,
    required this.b,
    required this.result,
  });
}

class Scene3DIntersectionsPanel extends StatelessWidget {
  final List<IntersectionEntry> entries;

  const Scene3DIntersectionsPanel({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          t.scene3DIntersectionsEmpty,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            t.scene3DIntersectionsTitle(entries.length),
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        for (final entry in entries)
          ListTile(
            title: Text('${entry.a.label} ∩ ${entry.b.label}'),
            subtitle: SelectableText(
              showLocalValues(_describe(entry.result, t)),
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}

/// Localized description of an intersection result. Kept as a
/// free function so the painter (which only needs to draw, not
/// describe) doesn't pull the localizations dep.
String _describe(Intersection result, AppLocalizations t) {
  switch (result) {
    case NoIntersection r:
      return t.intersectionReason(r.reasonKey);
    case PointIntersection p:
      return '${t.intersectionPoint}: ${_pt(p.point)}';
    case TwoPointsIntersection p:
      return '${t.intersectionTwoPoints}: ${_pt(p.a)}, ${_pt(p.b)}';
    case LineIntersection l:
      return '${t.intersectionLine}: P=${_pt(l.point)}, '
          'D=${_pt(l.direction)}';
    case CircleIntersection c:
      return '${t.intersectionCircle}: C=${_pt(c.center)}, '
          'r=${_fmt(c.radius)}, n=${_pt(c.normal)}';
    case ConicSectionIntersection cs:
      final kind = t.intersectionReason(cs.reasonKey);
      final conic =
          analyzeConic(cs.cA, cs.cB, cs.cC, cs.cD, cs.cE, cs.cF);
      String at(ConicPoint p) => _pt(cs.worldAt(_round(p.x), _round(p.y)));
      final center = conic.center, a = conic.semiMajor, b = conic.semiMinor;
      if (center != null && a != null && b != null) {
        return conic.kind == ConicKind.circle || (a - b).abs() < 1e-9 * a
            ? '$kind: C=${at(center)}, r=${_fmt(a)}'
            : '$kind: C=${at(center)}, a=${_fmt(a)}, b=${_fmt(b)}';
      }
      if (conic.directrix != null) {
        return '$kind: ${t.conicVertex} ${at(conic.vertices.single)}';
      }
      return kind;
    case CoincidentIntersection r:
      return t.intersectionReason(r.reasonKey);
    case ContainedIntersection r:
      return t.intersectionReason(r.reasonKey);
  }
}

double _round(double v) => v.abs() < 1e-12 ? 0 : v;

String _pt(Vector3 v) => '(${_fmt(v.x)}, ${_fmt(v.y)}, ${_fmt(v.z)})';

String _fmt(double v) {
  if ((v - v.roundToDouble()).abs() < 1e-9) return v.round().toString();
  final text = v.toStringAsPrecision(6);
    // The zeros of 100000 are no decimals.
    return text.contains('.') && !text.contains('e')
        ? text.replaceAll(RegExp(r'\.?0+$'), '')
        : text;
}
