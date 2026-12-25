import 'dart:math' as math;

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/plane_math.dart' show Vector3;
import 'package:crisp_math/engine/scene_3d/equation_object.dart';
import 'package:crisp_math/engine/scene_3d/quadric_wireframe.dart';
import 'package:crisp_math/engine/scene_3d/scene_object.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/scene_3d_screen.dart';
import 'package:crisp_math/widgets/scene_3d_painter.dart';
import 'package:crisp_math/widgets/view_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

SceneObject? read(String text) =>
    sceneObjectFromEquation(text, id: 'o', label: text, color: 0xFF000000);

void main() {
  test('z is up from everywhere, and space is not mirrored', () {
    for (var azimuth = -3.0; azimuth < 3; azimuth += .5) {
      final at = projection3D(
          azimuth: azimuth,
          elevation: kDefaultElevation,
          center: Offset.zero,
          scale: 1);
      expect(at(0, 0, 1).dy, lessThan(0), reason: '$azimuth');
      expect(at(0, 0, 1).dx, closeTo(0, 1e-12));
    }
    // From above, y is up and x to the right, as on paper.
    final paper = projection3D(
        azimuth: 0, elevation: math.pi / 2, center: Offset.zero, scale: 1);
    expect(paper(1, 0, 0).dx, closeTo(1, 1e-12));
    expect(paper(0, 1, 0).dy, closeTo(-1, 1e-12));
  });

  test('what an equation is', () {
    expect(
        read('x + y + 2z = 2'),
        isA<PlaneObject>()
            .having((p) => [p.a, p.b, p.c, p.d], 'form', [1, 1, 2, 2]));
    final sphere = read('(x-1)^2 + y^2 + (z+2)^2 = 9') as SphereObject;
    expect(sphere.radius, closeTo(3, 1e-12));
    expect('${sphere.center}', '(1.0, 0.0, -2.0)');
    for (final (text, kind) in [
      ('x²/4 + y² + z² = 1', QuadricKind.ellipsoid),
      ('x^2 + y^2 = z^2', QuadricKind.ellipticCone),
      ('x^2 + y^2 = 4', QuadricKind.ellipticCylinder),
      ('z = x^2 + y^2', QuadricKind.ellipticParaboloid),
      ('z = 3 - x^2 - 2y^2', QuadricKind.ellipticParaboloid),
      ('x^2 + y^2 - z^2 = 1', QuadricKind.hyperboloid1Sheet),
      ('z^2 - x^2 - y^2 = 1', QuadricKind.hyperboloid2Sheets),
      // Without a sign of equality it is a height.
      ('x^2 + y^2', QuadricKind.ellipticParaboloid),
    ]) {
      final quadric = read(text) as QuadricObject;
      expect(quadric.preset?.kind, kind, reason: text);
      // The named form is the same surface as the equation.
      final named = QuadricObject.fromPreset(
          id: '', label: '', color: 0, preset: quadric.preset!);
      final points = quadricWireframe(quadric, 5);
      expect(points, isNotEmpty);
      for (final (p, _) in points) {
        expect(named.evaluate(p.x, p.y, p.z), closeTo(0, 1e-6), reason: text);
      }
    }
    for (final text in [
      'z = x^2 - y^2', 'y^2 + z^2 = 1', 'y = x^2 + z^2', 'x*y = 1', //
      'x^2 = z', 'y^2 = 4', 'z = x*y',
    ]) {
      expect(read(text),
          isA<QuadricObject>().having((q) => q.preset, 'preset', null),
          reason: text);
    }
    expect((read('z = sin(x)*2y') as ParametricSurfaceObject).exprZ,
        'sin(u)*2*v');
    expect((read('z = exp(xy)') as ParametricSurfaceObject).exprZ, 'exp(u*v)');
    for (final text in [
      '', '3 = 3', 'x^2 + y^2 + z^2 = -1', 'x^2 + y^2 + z^2 = 0', //
      'x^2 + y^2 = 0', 'sin(x) = y', 'z = sin(z)', 'x = 1 = y',
    ]) {
      expect(read(text), isNull, reason: text);
    }
  });

  test('products may be left out', () {
    for (final (typed, read) in [
      ('2cos(t)', '2*cos(t)'), ('(1+u)v', '(1+u)*v'), ('2(u+1)', '2*(u+1)'), //
      ('0.5t + 3', '0.5*t + 3'), ('log10(u)', 'log10(u)'), ('2e-3*u', '2e-3*u'),
      ('cos(u)sin(v)', 'cos(u)*sin(v)'), ('2exp(u)', '2*exp(u)'),
    ]) {
      expect(explicitProducts(typed), read);
    }
  });

  test('an object says the equation it comes from', () {
    for (final text in [
      'x + y/3 - 2z = 2', 'x^2 + 0.1y^2 = z^2 + x*y - 1', 'z = sin(x)*y', //
      '1e-9x + y = 0'.replaceAll('1e-9', '10^-9*'),
    ]) {
      final object = read(text)!;
      final again = read(equationOfSceneObject(object)!)!;
      expect(again.equalsByGeometry(object), isTrue,
          reason: '$text → ${equationOfSceneObject(object)}');
    }
  });

  test('the lines are on the surface, inside the box, and all over it', () {
    for (final text in [
      'y^2 + z^2 = 1', 'z = x^2 - y^2', 'x*y = 1', 'x^2 + y^2 + z^2 = x*y + 2', //
      '(y - 2)^2 + (z - 1)^2 = 0.04',
    ]) {
      final quadric = read(text) as QuadricObject;
      final lines = quadricWireframe(quadric, 5);
      expect(lines.length, greaterThan(400), reason: text);
      for (final (a, b) in lines) {
        for (final p in [a, b]) {
          expect(quadric.evaluate(p.x, p.y, p.z), closeTo(0, 1e-6));
          expect([p.x, p.y, p.z].every((v) => v.abs() <= 5 + 1e-6), isTrue);
        }
        expect(
            Vector3(a.x - b.x, a.y - b.y, a.z - b.z).length, lessThan(1.1));
      }
    }
    // A pipe along x reaches both ends of the box and goes all the way round.
    final pipe = quadricWireframe(read('y^2 + z^2 = 1') as QuadricObject, 5);
    final xs = [for (final (a, _) in pipe) a.x];
    expect(xs.reduce(math.min), closeTo(-5, .1));
    expect(xs.reduce(math.max), closeTo(5, .1));
    final angles = {
      for (final (a, _) in pipe) (math.atan2(a.z, a.y) * 6 / math.pi).round()
    };
    expect(angles.length, greaterThanOrEqualTo(12));
  });

  group('the screen', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      for (final object in List.of(AppState().scene3D.objects)) {
        AppState().removeSceneObject(object.id);
      }
    });

    List<SceneObject> objects() => AppState().scene3D.objects;

    Future<void> show(WidgetTester tester, [Size? size]) async {
      if (size != null) {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
      }
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: [AppLocalizationsDelegate()],
        supportedLocales: [Locale('en')],
        home: Scene3DScreen(),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> add(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    testWidgets('objects are typed one after the other', (tester) async {
      await show(tester);
      await add(tester, 'x^2 + y^2 = 4');
      await add(tester, 'z = 1');
      expect(objects().map((o) => o.label), ['x^2 + y^2 = 4', 'z = 1']);
      // Told apart by their colours.
      expect(objects()[0].color, isNot(objects()[1].color));
      expect(find.textContaining('C=(0, 0, 1), r=2'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await add(tester, 'x +* y');
      expect(objects(), hasLength(2));
      expect(find.textContaining('An equation in x, y and z'), findsOneWidget);
      // Still there to be corrected, without the message.
      expect(find.text('x +* y'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'x + y');
      await tester.pump();
      expect(find.textContaining('An equation in x, y and z'), findsNothing);
    });

    testWidgets('a tap on a plane changes its equation', (tester) async {
      await show(tester);
      await add(tester, 'z = 1');
      await tester.tap(find.text('z = 1'));
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(dialog, findsOneWidget);
      final input = find
          .descendant(of: dialog, matching: find.byType(TextField))
          .first;
      await tester.enterText(input, 'z =');
      await tester.pump();
      final save = find.widgetWithText(FilledButton, 'Save');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.enterText(input, 'x + z = 3');
      await tester.pump();
      await tester.tap(save);
      await tester.pumpAndSettle();
      final plane = objects().single as PlaneObject;
      expect([plane.a, plane.b, plane.c, plane.d], [1, 0, 1, 3]);
      expect(plane.label, 'x + z = 3');
    });

    // Parametric ones need the native engine; browsers have it.
    testWidgets('each dialog fits a phone and adds its object',
        (tester) async {
      await show(tester, const Size(390, 760));
      for (final (entry, matcher) in [
        ('Add line', isA<LineObject>()),
        ('Add sphere', isA<SphereObject>()),
        ('Add quadric', isA<QuadricObject>()),
      ]) {
        await tester.tap(find.text('Add object'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(entry));
        await tester.pumpAndSettle();
        expect(
            find.descendant(
                of: find.byType(AlertDialog),
                matching: find.byWidgetPredicate((w) =>
                    w is CustomPaint &&
                    w.painter is Scene3DPainter &&
                    (w.painter! as Scene3DPainter).scene.objects.length == 1)),
            findsOneWidget,
            reason: entry);
        await tester.tap(find.widgetWithText(FilledButton, 'Add'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(objects().last, matcher);
        AppState().removeSceneObject(objects().last.id);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a line keeps its place when it is said by two points',
        (tester) async {
      AppState().addOrUpdateSceneObject(const LineObject(
          id: 'l',
          label: 'Line',
          color: 0xFF43A047,
          point: Vector3(1, 2, 3),
          direction: Vector3(1, 0, -1)));
      await show(tester);
      await tester.tap(find.text('Line'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Two points'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      final line = objects().single as LineObject;
      expect('${line.point} ${line.direction}',
          '(1.0, 2.0, 3.0) (1.0, 0.0, -1.0)');
    });
  });
}
