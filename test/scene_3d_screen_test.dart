// P9-A2: smoke tests for the Scene3DScreen. Verifies the empty
// state, that adding a plane shows up in the object panel, and
// that delete removes it. Doesn't exercise the painter — that's
// covered by the engine tests + the in-app render check.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/plane_math.dart' show Vector3;
import 'package:crisp_math/engine/scene_3d/scene_object.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/scene_3d_screen.dart';
import 'package:crisp_math/widgets/scene_3d_painter.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // Reset the singleton AppState so each test starts with a clean
    // (empty) scene.
    final s = AppState();
    s.history.clear();
    s.userVariables.clear();
    s.userFunctions.clear();
    s.notepadDocuments.clear();
    // Drain the scene to defaults.
    for (final obj in List.of(s.scene3D.objects)) {
      s.removeSceneObject(obj.id);
    }
  });

  Future<void> pumpScene(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: [AppLocalizationsDelegate()],
      supportedLocales: [Locale('en')],
      home: Scene3DScreen(),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('an empty scene offers examples that meet', (tester) async {
    await pumpScene(tester);
    expect(find.text('3D Scene'), findsOneWidget);
    await tester.tap(find.text('Sphere + Plane'));
    await tester.pumpAndSettle();
    expect(AppState().scene3D.objects.map((o) => o.label), ['Sphere', 'Plane']);
    expect(find.text('1 intersection'), findsOneWidget);
    // x + y + 2z = 2 cuts the sphere of radius 3 at distance 2/√6.
    expect(find.textContaining('Circle: C=(0.333333, 0.333333, 0.666667), r=2.88675'),
        findsOneWidget);
    expect(find.text('Try'), findsNothing);
  });

  testWidgets('a pinch zooms by its scale once', (tester) async {
    await pumpScene(tester);
    AppState().resetSceneViewport();
    final before = AppState().scene3D.zoom;
    final centre = tester.getCenter(find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is Scene3DPainter));
    final a = await tester.startGesture(centre - const Offset(50, 0));
    final b = await tester.startGesture(centre + const Offset(50, 0), pointer: 7);
    for (var i = 1; i <= 10; i++) {
      await a.moveTo(centre - Offset(50 + i * 5, 0));
      await b.moveTo(centre + Offset(50 + i * 5, 0));
    }
    await a.up();
    await b.up();
    await tester.pump(const Duration(seconds: 1));
    expect(AppState().scene3D.zoom / before, inInclusiveRange(1.2, 2.1));
    AppState().resetSceneViewport();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('plane added via AppState appears in the panel', (tester) async {
    AppState().addOrUpdateSceneObject(const PlaneObject(
      id: 'p1',
      label: 'X = 0',
      color: 0xFFE53935,
      a: 1,
      b: 0,
      c: 0,
      d: 0,
    ));
    await pumpScene(tester);
    expect(find.text('X = 0'), findsOneWidget);
    expect(find.text('Try'), findsNothing);
  });

  testWidgets('line + sphere added via AppState appear in the panel',
      (tester) async {
    AppState().addOrUpdateSceneObject(const LineObject(
      id: 'l1',
      label: 'X axis',
      color: 0xFF43A047,
      point: Vector3(0, 0, 0),
      direction: Vector3(1, 0, 0),
    ));
    AppState().addOrUpdateSceneObject(const SphereObject(
      id: 's1',
      label: 'Unit sphere',
      color: 0xFFFB8C00,
      center: Vector3(0, 0, 0),
      radius: 1,
    ));
    await pumpScene(tester);
    expect(find.text('X axis'), findsOneWidget);
    expect(find.text('Unit sphere'), findsOneWidget);
  });

  testWidgets('reorderSceneObjects shuffles panel entries', (tester) async {
    AppState().addOrUpdateSceneObject(const PlaneObject(
      id: 'p1',
      label: 'First',
      color: 0xFFE53935,
      a: 1,
      b: 0,
      c: 0,
      d: 0,
    ));
    AppState().addOrUpdateSceneObject(const PlaneObject(
      id: 'p2',
      label: 'Second',
      color: 0xFF1E88E5,
      a: 0,
      b: 1,
      c: 0,
      d: 0,
    ));
    await pumpScene(tester);
    // Initial order — both visible. (Specific position assertions
    // would couple to the panel layout; ordering is exercised in the
    // engine-level tests.)
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);

    // Move 'First' (index 0) to end. onReorder semantics:
    // newIndex = 2 (length), method adjusts to insert at 1.
    AppState().reorderSceneObjects(0, 2);
    await tester.pumpAndSettle();
    expect(AppState().scene3D.objects.map((o) => o.label).toList(),
        ['Second', 'First']);
  });

  testWidgets('removeSceneObject empties the panel', (tester) async {
    AppState().addOrUpdateSceneObject(const PlaneObject(
      id: 'p1',
      label: 'X = 0',
      color: 0xFFE53935,
      a: 1,
      b: 0,
      c: 0,
      d: 0,
    ));
    await pumpScene(tester);
    expect(find.text('X = 0'), findsOneWidget);

    AppState().removeSceneObject('p1');
    await tester.pumpAndSettle();
    expect(find.text('X = 0'), findsNothing);
    expect(find.text('Try'), findsOneWidget);
  });
}
