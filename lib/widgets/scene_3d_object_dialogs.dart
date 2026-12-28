// Dialogs for adding and changing the objects of a 3D scene. They look alike:
// what the object will be on top, then what defines it, then colour and name.

import 'dart:async';

import 'package:flutter/material.dart';

import 'field_border.dart';
import '../engine/plane_math.dart' show Vector3;
import '../engine/scene_3d/equation_object.dart';
import '../engine/scene_3d/scene_object.dart';
import '../engine/scene_3d/scene_state.dart';
import '../localization/app_localizations.dart';
import 'module_page.dart';
import 'scene_3d_painter.dart';
import 'math_key_row.dart';

/// Curated palette of distinguishable colors used by the scene
/// object pickers.
const List<int> kSceneObjectPalette = [
  0xFFE53935, // red
  0xFF1E88E5, // blue
  0xFF43A047, // green
  0xFFFB8C00, // orange
  0xFF8E24AA, // purple
  0xFFFDD835, // amber
  0xFF00897B, // teal
  0xFF6D4C41, // brown
];

/// The first colour that no object has, so that new ones can be told apart.
/// Those of the axes come last.
int nextSceneColor(Iterable<SceneObject> objects) {
  final used = {for (final o in objects) o.color};
  const order = [3, 4, 6, 5, 1, 2, 0, 7];
  return kSceneObjectPalette[order.firstWhere(
      (i) => !used.contains(kSceneObjectPalette[i]),
      orElse: () => order[objects.length % order.length])];
}

/// What every object has apart from its geometry.
typedef _Common = ({String id, String label, int color, bool visible});

/// What was read from the fields: an object, or what is wrong with them.
typedef _Read<T> = ({T? object, String? problem});

String _text(double v) => v == v.roundToDouble() && v.abs() < 1e15
    ? v.round().toString()
    : v.toString();

/// Changes [existing], or adds a surface from its equation.
Future<SceneObject?> showEquationEditorDialog(BuildContext context,
    {SceneObject? existing, required int color}) {
  final t = AppLocalizations.of(context);
  final equation = TextEditingController(
      text: existing == null ? '' : equationOfSceneObject(existing));
  return showDialog<SceneObject>(
    context: context,
    builder: (_) => _ObjectEditor<SceneObject>(
      title:
          existing is PlaneObject ? t.scene3DEditPlane : t.scene3DEditSurface,
      existing: existing,
      name: () => equation.text.trim(),
      // A name that is the equation goes with it.
      label: existing == null || existing.label == equation.text
          ? ''
          : existing.label,
      color: color,
      fields: (context, changed) => [
        ModuleEquationField(
          equation,
          label: t.scene3DEquation,
          hint: t.scene3DEquationHint,
          readable: true,
          onChanged: changed,
        ),
      ],
      read: (common) {
        final object = readSceneEquation(equation.text,
            id: common.id,
            label: common.label,
            color: common.color,
            visible: common.visible);
        return (
          object: object,
          problem: object == null && equation.text.trim().isNotEmpty
              ? t.scene3DEquationHint
              : null
        );
      },
    ),
  );
}

/// [sceneObjectFromEquation], if there is something to be seen of it.
SceneObject? readSceneEquation(String text,
    {required String id,
    required String label,
    required int color,
    bool visible = true}) {
  if (text.trim().isEmpty) return null;
  final object = sceneObjectFromEquation(text,
      id: id, label: label, color: color, visible: visible);
  return object is ParametricSurfaceObject && !surfaceHasPoints(object)
      ? null
      : object;
}

enum _LineInputMode { pointDirection, twoPoints }

/// The user can pick between point + direction and two points; what is kept is
/// always point + direction.
Future<LineObject?> showLineEditorDialog(BuildContext context,
    {LineObject? existing, required int color}) {
  final t = AppLocalizations.of(context);
  final point = _Triple(existing?.point ?? const Vector3(0, 0, 0));
  final second = _Triple(existing?.direction ?? const Vector3(1, 0, 0));
  var mode = _LineInputMode.pointDirection;
  return showDialog<LineObject>(
    context: context,
    builder: (_) => _ObjectEditor<LineObject>(
      title: existing == null ? t.scene3DAddLine : t.scene3DEditLine,
      existing: existing,
      name: () => t.scene3DLine,
      color: color,
      fields: (context, changed) => [
        SegmentedButton<_LineInputMode>(
          segments: [
            ButtonSegment(
              value: _LineInputMode.pointDirection,
              label: Text(t.scene3DLinePointDir),
            ),
            ButtonSegment(
              value: _LineInputMode.twoPoints,
              label: Text(t.scene3DLineTwoPoints),
            ),
          ],
          selected: {mode},
          showSelectedIcon: false,
          onSelectionChanged: (s) {
            // The line stays; only what describes it is another point.
            final p = point.read(), q = second.read();
            mode = s.first;
            if (p != null && q != null) {
              final sign = mode == _LineInputMode.twoPoints ? 1 : -1;
              second.write(Vector3(
                  q.x + sign * p.x, q.y + sign * p.y, q.z + sign * p.z));
            }
            changed();
          },
        ),
        point.fields(
            mode == _LineInputMode.pointDirection
                ? t.scene3DLinePoint
                : t.scene3DLineFirstPoint,
            changed),
        second.fields(
            mode == _LineInputMode.pointDirection
                ? t.scene3DLineDirection
                : t.scene3DLineSecondPoint,
            changed),
      ],
      read: (common) {
        final p = point.read(), q = second.read();
        if (p == null || q == null) return (object: null, problem: null);
        final way = mode == _LineInputMode.pointDirection
            ? q
            : Vector3(q.x - p.x, q.y - p.y, q.z - p.z);
        if (way.length == 0) {
          return (object: null, problem: t.scene3DLineZeroDirection);
        }
        return (
          object: LineObject(
              id: common.id,
              label: common.label,
              color: common.color,
              visible: common.visible,
              point: p,
              direction: way),
          problem: null
        );
      },
    ),
  );
}

Future<SphereObject?> showSphereEditorDialog(BuildContext context,
    {SphereObject? existing, required int color}) {
  final t = AppLocalizations.of(context);
  final center = _Triple(existing?.center ?? const Vector3(0, 0, 0));
  final radius = TextEditingController(text: _text(existing?.radius ?? 2));
  return showDialog<SphereObject>(
    context: context,
    builder: (_) => _ObjectEditor<SphereObject>(
      title: existing == null ? t.scene3DAddSphere : t.scene3DEditSphere,
      existing: existing,
      name: () => t.scene3DSphere,
      color: color,
      fields: (context, changed) => [
        center.fields(t.scene3DSphereCenter, changed),
        ModuleNumberField(radius, t.scene3DSphereRadius, onChanged: changed),
      ],
      read: (common) {
        final c = center.read(), r = readModuleNumber(radius.text);
        if (c == null || r == null) return (object: null, problem: null);
        if (r <= 0) {
          return (object: null, problem: t.scene3DSpherePositiveRadius);
        }
        return (
          object: SphereObject(
              id: common.id,
              label: common.label,
              color: common.color,
              visible: common.visible,
              center: c,
              radius: r),
          problem: null
        );
      },
    ),
  );
}

/// The surfaces of second degree along the z axis, by their kind, centre and
/// semi-axes. Any other one is an equation.
Future<QuadricObject?> showQuadricEditorDialog(BuildContext context,
    {QuadricObject? existing, required int color}) {
  final t = AppLocalizations.of(context);
  final before = existing?.preset;
  final center = _Triple(before?.center ?? const Vector3(0, 0, 0));
  final axes = _Triple(
      before == null
          ? const Vector3(2, 2, 2)
          : Vector3(before.a, before.b, before.c),
      names: const ['a', 'b', 'c']);
  var kind = before?.kind ?? QuadricKind.ellipsoid;
  return showDialog<QuadricObject>(
    context: context,
    builder: (_) => _ObjectEditor<QuadricObject>(
      title: existing == null ? t.scene3DAddQuadric : t.scene3DEditQuadric,
      existing: existing,
      name: () => _quadricKindLabel(kind, t),
      color: color,
      fields: (context, changed) => [
        DropdownButtonFormField<QuadricKind>(
          initialValue: kind,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: t.scene3DQuadricKind,
            border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
            isDense: true,
          ),
          items: [
            for (final k in QuadricKind.values)
              DropdownMenuItem(
                  value: k,
                  child: Text(_quadricKindLabel(k, t),
                      softWrap: false, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (k) {
            if (k == null) return;
            kind = k;
            changed();
          },
        ),
        center.fields(t.scene3DSphereCenter, changed),
        axes.fields(t.scene3DQuadricSemiAxes, changed),
      ],
      read: (common) {
        final c = center.read(), s = axes.read();
        if (c == null || s == null) return (object: null, problem: null);
        // A paraboloid may open downwards.
        final depth = kind == QuadricKind.ellipticParaboloid ? s.z.abs() : s.z;
        if (s.x <= 0 || s.y <= 0 || depth <= 0) {
          return (object: null, problem: t.scene3DQuadricPositiveSemiAxes);
        }
        return (
          object: QuadricObject.fromPreset(
              id: common.id,
              label: common.label,
              color: common.color,
              visible: common.visible,
              preset:
                  QuadricPreset(kind: kind, center: c, a: s.x, b: s.y, c: s.z)),
          problem: null
        );
      },
    ),
  );
}

String _quadricKindLabel(QuadricKind k, AppLocalizations t) => switch (k) {
      QuadricKind.ellipsoid => t.quadricKindEllipsoid,
      QuadricKind.ellipticCone => t.quadricKindCone,
      QuadricKind.ellipticCylinder => t.quadricKindCylinder,
      QuadricKind.ellipticParaboloid => t.quadricKindParaboloid,
      QuadricKind.hyperboloid1Sheet => t.quadricKindHyperboloid1,
      QuadricKind.hyperboloid2Sheets => t.quadricKindHyperboloid2,
    };

/// `r(u, v) = (x(u, v), y(u, v), z(u, v))`. A new one is a torus.
Future<ParametricSurfaceObject?> showParametricSurfaceEditorDialog(
    BuildContext context,
    {ParametricSurfaceObject? existing,
    required int color}) {
  final t = AppLocalizations.of(context);
  final x =
      TextEditingController(text: existing?.exprX ?? '(2 + cos(v)) * cos(u)');
  final y =
      TextEditingController(text: existing?.exprY ?? '(2 + cos(v)) * sin(u)');
  final z = TextEditingController(text: existing?.exprZ ?? 'sin(v)');
  final u = _Range(existing?.uMin, existing?.uMax, '2*pi');
  final v = _Range(existing?.vMin, existing?.vMax, '2*pi');
  final uSteps = existing?.uSteps ?? 24, vSteps = existing?.vSteps ?? 18;
  return showDialog<ParametricSurfaceObject>(
    context: context,
    builder: (_) => _ObjectEditor<ParametricSurfaceObject>(
      title: existing == null
          ? t.scene3DAddParametricSurface
          : t.scene3DEditParametricSurface,
      existing: existing,
      name: () => t.scene3DParametricSurface,
      color: color,
      slow: true,
      fields: (context, changed) => [
        _formula(x, 'x(u, v)', changed),
        _formula(y, 'y(u, v)', changed),
        _formula(z, 'z(u, v)', changed),
        u.fields('u', changed),
        v.fields('v', changed),
      ],
      read: (common) {
        final (u0, u1) = u.read();
        final (v0, v1) = v.read();
        if (u0 == null || u1 == null || v0 == null || v1 == null) {
          return (object: null, problem: null);
        }
        final object = ParametricSurfaceObject(
            id: common.id,
            label: common.label,
            color: common.color,
            visible: common.visible,
            exprX: x.text.trim(),
            exprY: y.text.trim(),
            exprZ: z.text.trim(),
            uMin: u0,
            uMax: u1,
            vMin: v0,
            vMax: v1,
            uSteps: uSteps,
            vSteps: vSteps);
        return surfaceHasPoints(object)
            ? (object: object, problem: null)
            : (object: null, problem: t.scene3DNoPoints('u, v'));
      },
    ),
  );
}

/// `r(t) = (x(t), y(t), z(t))`. A new one is a helix.
Future<ParametricCurveObject?> showParametricCurveEditorDialog(
    BuildContext context,
    {ParametricCurveObject? existing,
    required int color}) {
  final t = AppLocalizations.of(context);
  final x = TextEditingController(text: existing?.exprX ?? '2cos(t)');
  final y = TextEditingController(text: existing?.exprY ?? '2sin(t)');
  final z = TextEditingController(text: existing?.exprZ ?? 't/5');
  final range = _Range(existing?.tMin, existing?.tMax, '6*pi');
  final steps = existing?.steps ?? 200;
  return showDialog<ParametricCurveObject>(
    context: context,
    builder: (_) => _ObjectEditor<ParametricCurveObject>(
      title: existing == null
          ? t.scene3DAddParametricCurve
          : t.scene3DEditParametricCurve,
      existing: existing,
      name: () => t.scene3DParametricCurve,
      color: color,
      slow: true,
      fields: (context, changed) => [
        _formula(x, 'x(t)', changed),
        _formula(y, 'y(t)', changed),
        _formula(z, 'z(t)', changed),
        range.fields('t', changed),
      ],
      read: (common) {
        final (from, to) = range.read();
        if (from == null || to == null) return (object: null, problem: null);
        final object = ParametricCurveObject(
            id: common.id,
            label: common.label,
            color: common.color,
            visible: common.visible,
            exprX: x.text.trim(),
            exprY: y.text.trim(),
            exprZ: z.text.trim(),
            tMin: from,
            tMax: to,
            steps: steps);
        return curveHasPoints(object)
            ? (object: object, problem: null)
            : (object: null, problem: t.scene3DNoPoints('t'));
      },
    ),
  );
}

/// Three numbers next to each other.
class _Triple {
  _Triple(Vector3 at, {this.names = const ['x', 'y', 'z']})
      : controllers = [
          for (final v in [at.x, at.y, at.z])
            TextEditingController(text: _text(v))
        ];
  final List<TextEditingController> controllers;
  final List<String> names;

  Vector3? read() {
    final [x, y, z] = [for (final c in controllers) readModuleNumber(c.text)];
    return x == null || y == null || z == null ? null : Vector3(x, y, z);
  }

  void write(Vector3 at) {
    for (final (i, v) in [at.x, at.y, at.z].indexed) {
      controllers[i].text = _text(v);
    }
  }

  Widget fields(String title, VoidCallback changed) => _Fields(title, [
        for (final (i, c) in controllers.indexed)
          ModuleNumberField(c, names[i], onChanged: changed)
      ]);
}

/// From … to of a parameter.
class _Range {
  _Range(double? from, double? to, String end)
      : from = TextEditingController(text: _text(from ?? 0)),
        to = TextEditingController(text: to == null ? end : _text(to));
  final TextEditingController from, to;

  (double?, double?) read() =>
      (readModuleNumber(from.text), readModuleNumber(to.text));

  Widget fields(String name, VoidCallback changed) => Row(children: [
        Expanded(
            child: ModuleNumberField(from, '$name min', onChanged: changed)),
        const SizedBox(width: 8),
        Expanded(child: ModuleNumberField(to, '$name max', onChanged: changed)),
      ]);
}

Widget _formula(
        TextEditingController controller, String label, VoidCallback changed) =>
    Builder(
      builder: (context) => TextField(
        controller: controller,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: (_) => changed(),
        decoration: InputDecoration(
          labelText: label,
          border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
          isDense: true,
        ),
      ),
    );

class _Fields extends StatelessWidget {
  const _Fields(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Row(children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: child),
            ]
          ]),
        ],
      );
}

class _ObjectEditor<T extends SceneObject> extends StatefulWidget {
  const _ObjectEditor({
    super.key,
    required this.title,
    required this.existing,
    required this.name,
    this.label,
    required this.color,
    required this.fields,
    required this.read,
    this.slow = false,
  });

  final String title;
  final T? existing;

  /// What the object is called when nobody names it.
  final String Function() name;

  /// Its own name, if not that of [existing].
  final String? label;
  final int color;
  final List<Widget> Function(BuildContext context, VoidCallback changed)
      fields;
  final _Read<T> Function(_Common common) read;

  /// Whether reading takes so long that it waits for a pause in typing.
  final bool slow;

  @override
  State<_ObjectEditor<T>> createState() => _ObjectEditorState<T>();
}

class _ObjectEditorState<T extends SceneObject>
    extends State<_ObjectEditor<T>> {
  late final _label = TextEditingController(
      text: widget.label ??
          (widget.existing?.label == widget.name()
              ? ''
              : widget.existing?.label ?? ''));
  late int _color = widget.existing?.color ?? widget.color;
  late _Read<T> _now = _read();
  Timer? _pause;

  _Read<T> _read() {
    final label = _label.text.trim();
    return widget.read((
      id: widget.existing?.id ?? generateSceneObjectId(),
      label: label.isEmpty ? widget.name() : label,
      color: _color,
      visible: widget.existing?.visible ?? true,
    ));
  }

  void _changed() {
    _pause?.cancel();
    if (widget.slow) {
      _pause = Timer(const Duration(milliseconds: 300),
          () => setState(() => _now = _read()));
      setState(() {});
    } else {
      setState(() => _now = _read());
    }
  }

  void _save() {
    _pause?.cancel();
    final read = _read();
    if (read.object == null) {
      setState(() => _now = read);
    } else {
      Navigator.of(context).pop(read.object);
    }
  }

  @override
  void dispose() {
    _pause?.cancel();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final object = _now.object;
    return MathKeys.dialog(child: AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      scrollable: true,
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ColoredBox(
                  color: scheme.surfaceContainerLow,
                  child: CustomPaint(
                    size: const Size(400, 190),
                    painter: Scene3DPainter(
                        scene: Scene3D(
                            id: '',
                            name: '',
                            zoom: 1.15,
                            objects: [if (object != null) object]),
                        ink: scheme.onSurface),
                  ),
                ),
              ),
            ),
            for (final field in widget.fields(context, _changed)) ...[
              const SizedBox(height: 16),
              field,
            ],
            if (_now.problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child:
                    Text(_now.problem!, style: TextStyle(color: scheme.error)),
              ),
            const SizedBox(height: 16),
            Wrap(
              children: [
                for (final (i, swatch) in kSceneObjectPalette.indexed)
                  _ColorSwatch(
                    label: '${t.scene3DColor} ${i + 1}',
                    color: Color(swatch),
                    selected: _color == swatch,
                    onTap: () => setState(() {
                      _color = swatch;
                      _now = _read();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _label,
              decoration: InputDecoration(
                labelText: t.scene3DName,
                hintText: widget.name(),
                floatingLabelBehavior: FloatingLabelBehavior.always,
                border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
                isDense: true,
              ),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.cancel),
        ),
        FilledButton(
          onPressed: object == null ? null : _save,
          child: Text(widget.existing == null ? t.scene3DAdd : t.scene3DSave),
        ),
      ],
    ));
  }
}

class _ColorSwatch extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _ColorSwatch({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkResponse(
          onTap: onTap,
          radius: 22,
          child: SizedBox(
            width: 44,
            height: 40,
            child: Center(
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: selected
                    ? Icon(Icons.check,
                        size: 18,
                        color: color.computeLuminance() > .4
                            ? Colors.black
                            : Colors.white)
                    : null,
              ),
            ),
          ),
        ),
      );
}
