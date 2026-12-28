// P9-A2: the 3D Scene module screen.
//
// User-facing entry point for the new 3D Scene module described in
// PLAN P9. V1 shows the (single global) [Scene3D] from AppState in
// a rotatable viewport, with an object-list panel for editing.
// Surfaces are typed as equations; lines, spheres and the like can be put
// together in dialogs as well.

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../widgets/field_border.dart';
import '../engine/app_state.dart';
import '../engine/plane_math.dart' show Vector3;
import '../engine/scene_3d/equation_object.dart';
import '../engine/scene_3d/intersections.dart';
import '../engine/scene_3d/scene_object.dart';
import '../localization/app_localizations.dart';
import '../widgets/math_key_row.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/module_page.dart';
import '../widgets/scene_3d_intersections_panel.dart';
import '../widgets/scene_3d_object_dialogs.dart';
import '../widgets/scene_3d_painter.dart';
import '../widgets/start_examples.dart';
import '../widgets/view_3d.dart';
import '../utils/number_separators.dart';

class Scene3DScreen extends StatefulWidget {
  const Scene3DScreen({super.key});

  @override
  State<Scene3DScreen> createState() => _Scene3DScreenState();
}

class _Scene3DScreenState extends State<Scene3DScreen> {
  final AppState _appState = AppState();
  final _equation = TextEditingController();

  /// Whether what is typed was to be added and is no surface.
  bool _unreadable = false;

  int get _color => nextSceneColor(_appState.scene3D.objects);

  @override
  void initState() {
    super.initState();
    _appState.sceneChanges.addListener(_onStateChange);
  }

  @override
  void dispose() {
    _appState.sceneChanges.removeListener(_onStateChange);
    _equation.dispose();
    super.dispose();
  }

  void _onStateChange() {
    if (mounted) setState(() {});
  }

  /// Adds what [text] describes; [text] is also its name.
  bool _addEquation(String text) {
    final object = readSceneEquation(text,
        id: generateSceneObjectId(), label: text.trim(), color: _color);
    if (object != null) _appState.addOrUpdateSceneObject(object);
    return object != null;
  }

  void _submitEquation() {
    if (_equation.text.trim().isEmpty) return;
    final added = _addEquation(_equation.text);
    setState(() {
      _unreadable = !added;
      if (added) _equation.clear();
    });
  }

  Future<void> _showAddSheet() async {
    final t = AppLocalizations.of(context);
    final add = await showModalBottomSheet<Future<SceneObject?> Function()>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (icon, name, dialog) in [
                (
                  Icons.timeline,
                  t.scene3DAddLine,
                  () => showLineEditorDialog(context, color: _color)
                ),
                (
                  Icons.circle_outlined,
                  t.scene3DAddSphere,
                  () => showSphereEditorDialog(context, color: _color)
                ),
                (
                  Icons.bubble_chart_outlined,
                  t.scene3DAddQuadric,
                  () => showQuadricEditorDialog(context, color: _color)
                ),
                (
                  Icons.layers_outlined,
                  t.scene3DAddParametricSurface,
                  () => showParametricSurfaceEditorDialog(context,
                      color: _color)
                ),
                (
                  Icons.show_chart,
                  t.scene3DAddParametricCurve,
                  () => showParametricCurveEditorDialog(context, color: _color)
                ),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(name),
                  onTap: () => Navigator.of(sheetCtx).pop(dialog),
                ),
            ],
          ),
        ),
      ),
    );
    final object = mounted ? await add?.call() : null;
    if (object != null) _appState.addOrUpdateSceneObject(object);
  }

  Future<void> _editObject(SceneObject obj) async {
    final color = obj.color;
    final updated = await switch (obj) {
      LineObject l => showLineEditorDialog(context, existing: l, color: color),
      SphereObject s =>
        showSphereEditorDialog(context, existing: s, color: color),
      QuadricObject q when q.preset != null && !_isEquation(q) =>
        showQuadricEditorDialog(context, existing: q, color: color),
      ParametricSurfaceObject ps when !isHeightGraph(ps) =>
        showParametricSurfaceEditorDialog(context, existing: ps, color: color),
      ParametricCurveObject pc =>
        showParametricCurveEditorDialog(context, existing: pc, color: color),
      _ => showEquationEditorDialog(context, existing: obj, color: color),
    };
    if (updated != null) _appState.addOrUpdateSceneObject(updated);
  }

  /// Whether [object] was typed, and has its equation as its name.
  static bool _isEquation(SceneObject object) => object.label.contains('=');

  void _toggleVisibility(SceneObject obj) {
    final visible = !obj.visible;
    switch (obj) {
      case PlaneObject p:
        _appState.addOrUpdateSceneObject(PlaneObject(
          id: p.id,
          label: p.label,
          color: p.color,
          visible: visible,
          a: p.a,
          b: p.b,
          c: p.c,
          d: p.d,
        ));
      case LineObject l:
        _appState.addOrUpdateSceneObject(LineObject(
          id: l.id,
          label: l.label,
          color: l.color,
          visible: visible,
          point: l.point,
          direction: l.direction,
        ));
      case SphereObject s:
        _appState.addOrUpdateSceneObject(SphereObject(
          id: s.id,
          label: s.label,
          color: s.color,
          visible: visible,
          center: s.center,
          radius: s.radius,
        ));
      case QuadricObject q:
        _appState.addOrUpdateSceneObject(QuadricObject(
          id: q.id,
          label: q.label,
          color: q.color,
          visible: visible,
          cA: q.cA,
          cB: q.cB,
          cC: q.cC,
          cD: q.cD,
          cE: q.cE,
          cF: q.cF,
          cG: q.cG,
          cH: q.cH,
          cI: q.cI,
          cJ: q.cJ,
          preset: q.preset,
        ));
      case ParametricSurfaceObject ps:
        _appState.addOrUpdateSceneObject(ParametricSurfaceObject(
          id: ps.id,
          label: ps.label,
          color: ps.color,
          visible: visible,
          exprX: ps.exprX,
          exprY: ps.exprY,
          exprZ: ps.exprZ,
          uMin: ps.uMin,
          uMax: ps.uMax,
          vMin: ps.vMin,
          vMax: ps.vMax,
          uSteps: ps.uSteps,
          vSteps: ps.vSteps,
        ));
      case ParametricCurveObject pc:
        _appState.addOrUpdateSceneObject(ParametricCurveObject(
          id: pc.id,
          label: pc.label,
          color: pc.color,
          visible: visible,
          exprX: pc.exprX,
          exprY: pc.exprY,
          exprZ: pc.exprZ,
          tMin: pc.tMin,
          tMax: pc.tMax,
          steps: pc.steps,
        ));
    }
  }

  /// Compute every pairwise intersection of visible objects. Cheap
  /// to recompute on each build for V1 — handful of objects, all
  /// closed-form math. Returned in (objectA, objectB, result) tuples
  /// so the panel can show the labels alongside the analytical
  /// description and the painter can highlight matching geometry.
  List<IntersectionEntry> _computeIntersections(List<SceneObject> objects) {
    final visible = objects.where((o) => o.visible).toList();
    final results = <IntersectionEntry>[];
    for (var i = 0; i < visible.length; i++) {
      for (var j = i + 1; j < visible.length; j++) {
        final res = intersect(visible[i], visible[j]);
        if (res == null) continue;
        results.add(IntersectionEntry(
          a: visible[i],
          b: visible[j],
          result: res,
        ));
      }
    }
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scene = _appState.scene3D;
    final wide = MediaQuery.of(context).size.width >= 720;
    final intersections = _computeIntersections(scene.objects);
    final intersectionResults =
        intersections.map((e) => e.result).toList(growable: false);

    final empty = scene.objects.isEmpty;
    final view = _buildViewport(context, t, intersectionResults);
    final sidePanel = CustomScrollView(slivers: [
      SliverToBoxAdapter(
          child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 4),
        child: _equationField(t),
      )),
      _buildObjectList(t, scene.objects),
      SliverToBoxAdapter(child: _addButton(t)),
      SliverToBoxAdapter(
          child: Scene3DIntersectionsPanel(entries: intersections)),
      const SliverPadding(padding: EdgeInsets.only(bottom: 16)),
    ]);

    return Scaffold(
      appBar: AppBar(
        title: Text(t.module3DScene),
        actions: [
          IconButton(
            icon: const Icon(Icons.center_focus_strong),
            tooltip: t.resetView,
            onPressed: _appState.resetSceneViewport,
          ),
          const ModuleHelpButton(kind: ModuleHelpKind.scene3D),
        ],
      ),
      body: MathKeys(equation: true, child: empty
          ? Column(
              children: [
                Expanded(child: view),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: _equationField(t),
                    ),
                    const SizedBox(height: 16),
                    StartExamples(
                      alignment: WrapAlignment.center,
                      crossAlignment: CrossAxisAlignment.center,
                      examples: [
                        ..._examples(t).keys,
                        'z = x^2 - y^2',
                        'x^2 + y^2 = z^2 + 1',
                      ],
                      onExample: (name) {
                        final objects = _examples(t)[name];
                        objects == null
                            ? _addEquation(name)
                            : objects.forEach(_appState.addOrUpdateSceneObject);
                      },
                    ),
                    _addButton(t),
                  ]),
                ),
              ],
            )
          : wide
              ? Row(
                  children: [
                    Expanded(child: view),
                    const VerticalDivider(width: 1),
                    SizedBox(width: 340, child: sidePanel),
                  ],
                )
              : Column(
                  children: [
                    Expanded(flex: 3, child: view),
                    const Divider(height: 1),
                    Expanded(flex: 2, child: sidePanel),
                  ],
                )),
    );
  }

  Widget _equationField(AppLocalizations t) => TextField(
        controller: _equation,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() => _unreadable = false),
        onSubmitted: (_) => _submitEquation(),
        // The next one can follow at once.
        onEditingComplete: () {},
        decoration: InputDecoration(
          labelText: t.scene3DEquation,
          hintText: 'x + y + 2z = 2',
          floatingLabelBehavior: FloatingLabelBehavior.always,
          border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
          errorText: _unreadable ? t.scene3DEquationHint : null,
          errorMaxLines: 4,
          suffixIcon: _equation.text.trim().isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: t.scene3DAdd,
                  onPressed: _submitEquation,
                ),
        ),
      );

  Widget _addButton(AppLocalizations t) => Align(
        alignment: _appState.scene3D.objects.isEmpty
            ? Alignment.center
            : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: Text(t.scene3DAddObject),
            onPressed: _showAddSheet,
          ),
        ),
      );

  /// Two objects each, so that there is something to see where they meet.
  static Map<String, List<SceneObject>> _examples(AppLocalizations t) {
    final plane = PlaneObject(
        id: 'example-plane',
        label: t.scene3DPlane,
        color: kSceneObjectPalette[1],
        a: 1,
        b: 1,
        c: 2,
        d: 2);
    final sphere = SphereObject(
        id: 'example-sphere',
        label: t.scene3DSphere,
        color: kSceneObjectPalette[3],
        center: const Vector3(0, 0, 0),
        radius: 3);
    return {
      '${t.scene3DSphere} + ${t.scene3DPlane}': [sphere, plane],
      '${t.scene3DPlane} + ${t.scene3DPlane}': [
        plane,
        PlaneObject(
            id: 'example-plane-2',
            label: '${t.scene3DPlane} 2',
            color: kSceneObjectPalette[2],
            a: 1,
            b: -1,
            c: 0,
            d: 1),
      ],
      '${t.scene3DSphere} + ${t.scene3DLine}': [
        sphere,
        LineObject(
            id: 'example-line',
            label: t.scene3DLine,
            color: kSceneObjectPalette[2],
            point: const Vector3(0, 0, 1),
            direction: const Vector3(1, 2, 1)),
      ],
    };
  }

  double _zoomBefore = 1;

  Widget _buildViewport(
    BuildContext context,
    AppLocalizations t,
    List<Intersection> intersections,
  ) {
    final scene = _appState.scene3D;
    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          _appState.updateSceneViewport(
              zoom: (scene.zoom * math.exp(-event.scrollDelta.dy / 500))
                  .clamp(0.2, 5.0));
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (_) => _zoomBefore = scene.zoom,
        onScaleUpdate: (d) => _appState.updateSceneViewport(
          azimuth: draggedAzimuth(scene.azimuth, d.focalPointDelta),
          elevation: draggedElevation(scene.elevation, d.focalPointDelta),
          // The scale counts from the start of the pinch.
          zoom: (_zoomBefore * d.scale).clamp(0.2, 5.0),
        ),
        child: ClipRect(
          child: CustomPaint(
            painter: Scene3DPainter(
              scene: scene,
              intersections: intersections,
              text: MediaQuery.textScalerOf(context),
              ink: Theme.of(context).colorScheme.onSurface,
              highlight: Theme.of(context).brightness == Brightness.dark
                  ? kIntersectionColor
                  : const Color(0xFF00838F),
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }

  Widget _buildObjectList(AppLocalizations t, List<SceneObject> objects) {
    return SliverReorderableList(
      itemCount: objects.length,
      onReorderItem: (oldIndex, newIndex) {
        _appState.reorderSceneObjects(oldIndex, newIndex);
      },
      itemBuilder: (ctx, i) {
        final obj = objects[i];
        return Material(
          key: ValueKey(obj.id),
          type: MaterialType.transparency,
          child: ListTile(
          contentPadding: const EdgeInsets.only(left: 16, right: 8),
          onTap: () => _editObject(obj),
          leading: ReorderableDragStartListener(
            index: i,
            child: Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: Color(obj.color),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: obj.visible ? Colors.transparent : Colors.grey,
                  width: 1.5,
                ),
              ),
            ),
          ),
          title: Text(obj.label),
          subtitle: switch (_subtitleFor(obj)) {
            null => null,
            final text when text.replaceAll(' ', '') ==
                obj.label.replaceAll(' ', '') => null,
            final text => Text(showLocalValues(text),
                style: const TextStyle(fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          },
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: Icon(
                  obj.visible ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                ),
                tooltip: obj.visible ? t.scene3DHide : t.scene3DShow,
                onPressed: () => _toggleVisibility(obj),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                tooltip: t.scene3DDelete,
                onPressed: () => _appState.removeSceneObject(obj.id),
              ),
            ],
          ),
          ),
        );
      },
    );
  }

  /// Null when the name of [obj] says it already.
  String? _subtitleFor(SceneObject obj) {
    switch (obj) {
      case PlaneObject() when _isEquation(obj):
      case ParametricSurfaceObject() when _isEquation(obj):
      case QuadricObject(preset: null) when _isEquation(obj):
        return null;
      case PlaneObject p:
        return '${formatModuleTerms([
              (p.a, 'x'),
              (p.b, 'y'),
              (p.c, 'z')
            ])} = ${_fmt(p.d)}';
      case LineObject l:
        return '${_pt(l.point)} + t·${_pt(l.direction)}';
      case SphereObject s:
        String square(String name, double at) => at == 0
            ? '$name²'
            : '($name ${at < 0 ? '+' : '-'} ${_fmt(at.abs())})²';
        return '${square('x', s.center.x)} + ${square('y', s.center.y)}'
            ' + ${square('z', s.center.z)} = ${_fmt(s.radius * s.radius)}';
      case QuadricObject q:
        final p = q.preset;
        final t = AppLocalizations.of(context);
        if (p == null) return equationOfSceneObject(q) ?? t.scene3DQuadricCustom;
        return '${_kindShortName(t, p.kind)} a=${_fmt(p.a)}, b=${_fmt(p.b)}, c=${_fmt(p.c)}';
      case ParametricSurfaceObject ps when isHeightGraph(ps):
        return equationOfSceneObject(ps)!;
      case ParametricSurfaceObject ps:
        return 'r(u,v) = (${_short(ps.exprX)}, ${_short(ps.exprY)}, ${_short(ps.exprZ)})';
      case ParametricCurveObject pc:
        return 'r(t) = (${_short(pc.exprX)}, ${_short(pc.exprY)}, ${_short(pc.exprZ)})';
    }
  }

  static String _short(String s, {int max = 12}) {
    if (s.length <= max) return s;
    return '${s.substring(0, max - 1)}…';
  }

  static String _pt(dynamic v) {
    // Vector3 from plane_math, but typed dynamic here so this method
    // doesn't have to import it just for formatting.
    return '(${_fmt(v.x as double)}, ${_fmt(v.y as double)}, ${_fmt(v.z as double)})';
  }

  static String _kindShortName(AppLocalizations t, QuadricKind k) {
    switch (k) {
      case QuadricKind.ellipsoid:
        return t.quadricKindEllipsoid;
      case QuadricKind.ellipticCone:
        return t.scene3DShortCone;
      case QuadricKind.ellipticCylinder:
        return t.scene3DShortCylinder;
      case QuadricKind.ellipticParaboloid:
        return t.scene3DShortParaboloid;
      case QuadricKind.hyperboloid1Sheet:
        return t.scene3DShortHyperboloid1;
      case QuadricKind.hyperboloid2Sheets:
        return t.scene3DShortHyperboloid2;
    }
  }

  static String _fmt(double v) => formatModuleNumber(v);
}
