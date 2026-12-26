import 'dart:math' as math;

import 'package:crisp_math/engine/triangle_solver.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/triangle_screen.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/widgets/triangle_plot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whether the laws of cosines and sines hold, computed apart from the solver.
void expectTriangle(Triangle t, String reason) {
  double rad(double d) => d * math.pi / 180;
  expect(t.alpha + t.beta + t.gamma, closeTo(180, 1e-7), reason: reason);
  expect(t.c * t.c,
      closeTo(t.a * t.a + t.b * t.b - 2 * t.a * t.b * math.cos(rad(t.gamma)), 1e-7 * t.c * t.c),
      reason: reason);
  expect(t.a / math.sin(rad(t.alpha)), closeTo(t.b / math.sin(rad(t.beta)), 1e-6 * t.a / math.sin(rad(t.alpha))),
      reason: reason);
}

Future<void> show(WidgetTester tester, Widget screen,
    {Size size = const Size(1280, 800),
    Locale locale = const Locale('en')}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('de'), Locale('fr'), Locale('es')],
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: screen));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  test('three values give the triangle back', () {
    // Every triangle with these sides, asked for in every way.
    for (final (a, b, c) in const [(3.0, 4.0, 5.0), (7.0, 5.0, 6.0), (2.0, 2.0, 3.9), (1.0, 1.0, 1.0), (8.0, 3.0, 6.0)]) {
      final whole = solveTriangle({'a': a, 'b': b, 'c': c}).found.single;
      expectTriangle(whole, '$a $b $c');
      for (var i = 0; i < 6; i++) {
        for (var j = i + 1; j < 6; j++) {
          for (var k = j + 1; k < 6; k++) {
            final names = [for (final n in [i, j, k]) triangleNames[n]];
            final given = {for (final n in names) n: whole[n]};
            final (:found, :problem) = solveTriangle(given);
            if (i == 3) {
              expect(problem, TriangleProblem.tooFew, reason: 'three angles');
              continue;
            }
            expect(problem, isNull, reason: '$given');
            expect(found.length, lessThan(3));
            for (final t in found) {
              expectTriangle(t, '$given');
              for (final n in names) {
                expect(t[n], closeTo(whole[n], 1e-6 * whole[n]), reason: '$given $n');
              }
            }
            expect(
                found.any((t) => triangleNames
                    .every((n) => (t[n] - whole[n]).abs() < 1e-4)),
                isTrue,
                reason: '$given');
          }
        }
      }
    }
  });

  test('two, one or no triangle', () {
    int count(Map<String, double> v) => solveTriangle(v).found.length;
    expect(count({'a': 6, 'b': 8, 'A': 40}), 2);
    expect(count({'a': 9, 'b': 8, 'A': 40}), 1);
    expect(count({'a': 5, 'b': 8, 'A': 40}), 0);
    expect(count({'a': 4, 'b': 8, 'A': 30}), 1, reason: 'just touches');
    expect(count({'a': 1, 'b': 2, 'c': 5}), 0);
    expect(count({'a': 1, 'b': 2, 'c': 3}), 0, reason: 'flat');
    expect(count({'a': 1, 'A': 100, 'B': 80}), 0);
    expect(count({'a': 3, 'b': 4, 'C': 180}), 0);
    expect(count({'a': -3, 'b': 4, 'c': 5}), 0);
    expect(solveTriangle({'a': 3, 'b': 4, 'c': 5, 'C': 90}).problem, isNull);
    expect(solveTriangle({'a': 3, 'b': 4, 'c': 5, 'C': 80}).problem,
        TriangleProblem.conflict);
    expect(solveTriangle({'a': 3, 'b': 4}).problem, TriangleProblem.tooFew);
  });

  test('what follows from the sides', () {
    final t = solveTriangle({'a': 3, 'b': 4, 'c': 5}).found.single;
    expect(t.area, closeTo(6, 1e-9));
    expect(t.perimeter, 12);
    expect(t.inradius, closeTo(1, 1e-9));
    expect(t.circumradius, closeTo(2.5, 1e-9));
    expect(t.heightOn(t.c), closeTo(2.4, 1e-9));
    expect(t.kinds, [TriangleKind.right]);
    List<TriangleKind> kinds(double a, double b, double c) =>
        solveTriangle({'a': a, 'b': b, 'c': c}).found.single.kinds;
    expect(kinds(2, 2, 2), [TriangleKind.equilateral]);
    expect(kinds(2, 2, 3), [TriangleKind.obtuse, TriangleKind.isosceles]);
    expect(kinds(4, 5, 6), [TriangleKind.acute]);
  });

  test('a triangle asked for in words', () {
    const answers = {
      'triangle 3 4 5': '"A = 36.8699°, B = 53.1301°, C = 90°, area = 6"',
      'solve triangle a=7, b=5, C=60°':
          '"c = 6.245, A = 76.1021°, B = 43.8979°, area = 15.1554"',
      'right triangle 3 4': '"c = 5, A = 36.8699°, B = 53.1301°, area = 6"',
      'right triangle a=3 c=5': '"b = 4, A = 36.8699°, B = 53.1301°, area = 6"',
      'law of cosines 3 4 60':
          '"c = 3.60555, A = 46.1021°, B = 73.8979°, area = 5.19615"',
      'triangle 1 2 5': '"Error: there is no such triangle"',
    };
    answers.forEach((q, a) => expect(readNotation(q).trim(), a, reason: q));
    expect(readNotation('Dreieck a=6 b=8 A=40'), contains(' ∨ '));
    // Base and height, and the area alone, are other questions.
    expect(readNotation('triangle(3, 4)'), 'triangle(3, 4)');
    expect(readNotation('area of triangle 3 4 5'), isNot(contains('A =')));
  });

  testWidgets('the page fills in what follows and draws it', (tester) async {
    await show(tester, const TriangleScreen());
    expect(find.byType(TrianglePlot), findsOneWidget);
    expect(find.text('Right-angled'), findsOneWidget);
    final fields = find.byType(TextField);
    String? hint(int i) =>
        tester.widget<TextField>(fields.at(i)).decoration!.hintText;
    expect(hint(5), '90');

    await tester.enterText(fields.at(2), '');
    await tester.enterText(fields.at(5), '60');
    await tester.pump();
    expect(double.parse(hint(2)!), closeTo(math.sqrt(13), 1e-4));
    expect(find.text('Acute'), findsOneWidget);

    await tester.enterText(fields.at(5), '200');
    await tester.pump();
    expect(find.byType(TrianglePlot), findsNothing);
    expect(find.text('There is no such triangle.'), findsOneWidget);

    await tester.enterText(fields.at(5), 'abc');
    await tester.pump();
    expect(find.byType(TrianglePlot), findsNothing);
  });

  testWidgets('of two triangles either can be shown', (tester) async {
    await show(tester, const TriangleScreen());
    await tester.tap(find.text('a = 6, b = 8, A = 40°'));
    await tester.pump();
    expect(find.byType(ChoiceChip), findsNWidgets(2));
    expect(find.text('Acute'), findsOneWidget);
    await tester.tap(find.byType(ChoiceChip).last);
    await tester.pump();
    expect(find.text('Obtuse'), findsOneWidget);
  });

  testWidgets('the page fits a phone with large text in every language',
      (tester) async {
    final semantics = tester.ensureSemantics();
    for (final code in const ['en', 'de', 'fr', 'es']) {
      await show(
          tester,
          MediaQuery(
              key: ValueKey(code),
              data: const MediaQueryData(
                  size: Size(360, 740), textScaler: TextScaler.linear(2)),
              child: const TriangleScreen(
                  initial: {'a': '1', 'b': '9', 'C': '3'})),
          size: const Size(360, 740),
          locale: Locale(code));
      expect(tester.takeException(), isNull, reason: code);
      expect(find.byType(TrianglePlot), findsOneWidget);
    }
    semantics.dispose();
  });
}
