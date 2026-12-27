import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/graphing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final state = AppState();

  Future<void> pump(WidgetTester tester, List<String> functions) async {
    SharedPreferences.setMockInitialValues({});
    for (var i = 0; i < state.graphFunctions.length; i++) {
      state.clearFunction(i);
    }
    for (final (i, f) in functions.indexed) {
      state.updateFunction(i, f);
    }
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: [AppLocalizationsDelegate()],
      supportedLocales: [Locale('en')],
      home: GraphingScreen(),
    ));
    await tester.pumpAndSettle();
  }

  Rect plot(WidgetTester tester) => tester.getRect(find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is GraphPainter));

  /// 25 pixels are one unit.
  Offset at(WidgetTester tester, double x, double y) =>
      plot(tester).center + Offset(25 * x, -25 * y);

  List<String> shown() => [
        for (final f in state.graphFunctions)
          if (f.isNotEmpty) f
      ];

  testWidgets('a point is pulled, and the figure and its size follow',
      (tester) async {
    await pump(tester, ['A = (0, 0)', 'B = (3, 4)', 'segment(A, B)']);
    expect(find.text('length 5'), findsOneWidget);
    final finger = await tester.startGesture(at(tester, 3, 4));
    await finger.moveTo(at(tester, 5, 8));
    await tester.pump();
    await finger.moveTo(at(tester, 6, 8));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(shown(), ['A = (0, 0)', 'B = (6, 8)', 'segment(A, B)']);
    expect(find.text('length 10'), findsOneWidget);
    // All of it is one change.
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pumpAndSettle();
    expect(shown()[1], 'B = (3, 4)');
  });

  testWidgets('beside a point the plot moves, and the point stays',
      (tester) async {
    await pump(tester, ['A = (0, 0)']);
    final finger = await tester.startGesture(at(tester, 3, 3));
    await finger.moveTo(at(tester, 5, 5));
    await tester.pump();
    await finger.moveTo(at(tester, 6, 6));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(shown(), ['A = (0, 0)']);
    final painter = tester
        .widget<CustomPaint>(find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is GraphPainter))
        .painter! as GraphPainter;
    expect(painter.offset, isNot(Offset.zero));
  });

  testWidgets('a long press puts a point there, with the next free letter',
      (tester) async {
    await pump(tester, ['A = (0, 0)']);
    await tester.longPressAt(at(tester, 4, -2));
    await tester.pumpAndSettle();
    expect(shown(), ['A = (0, 0)', 'B = (4, -2)']);
    // Where there is one already, no second one.
    await tester.longPressAt(at(tester, 4, -2));
    await tester.pumpAndSettle();
    expect(shown(), hasLength(2));
  });

  testWidgets('the menu draws a triangle with the points that are there',
      (tester) async {
    await pump(tester, ['A = (0, 0)', 'B = (3, 4)']);
    await tester.tap(find.byKey(const ValueKey('graph-plot-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Triangle'));
    await tester.pumpAndSettle();
    expect(shown(), hasLength(4));
    expect(shown()[2], startsWith('C = ('));
    expect(shown().last, 'triangle(A, B, C)');
    expect(find.textContaining('Area '), findsOneWidget);
  });

  testWidgets('a letter is the same everywhere and has one slider',
      (tester) async {
    await pump(tester, ['f(x) = x^2', 'P = (a, f(a))', "f(a) + f'(a)*(x - a)"]);
    expect(find.byType(Slider), findsOneWidget);
    // The point is pulled along its curve, and the tangent goes with it.
    final finger = await tester.startGesture(at(tester, 1, 1));
    await finger.moveTo(at(tester, 2, 2));
    await tester.pump();
    await finger.moveTo(at(tester, 3, 5));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(state.functionParameters[1], {'a': 3});
    expect(state.functionParameters[2], {'a': 3});
    expect(shown()[1], 'P = (a, f(a))');
  });

  testWidgets('a new line takes the value that its letter has',
      (tester) async {
    await pump(tester, ['a*x', 'x^2']);
    state.setParameter(0, 'a', 4);
    state.updateFunction(2, 'a + x');
    await tester.pumpAndSettle();
    expect(state.functionParameters[2], {'a': 4});
    expect(find.byType(Slider), findsOneWidget);
    // From before letters were shared: both have to be seen.
    state.setParameter(2, 'a', 7);
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNWidgets(2));
  });

  testWidgets('there is room for more than ten lines, and they are kept',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await state.load(force: true);
    final lines = [for (var i = 1; i <= 24; i++) 'x + $i'];
    await pump(tester, lines);
    expect(shown().length, 24);
    expect(tester.takeException(), isNull);
    // The input stays in sight, for the next line.
    await tester.enterText(find.byType(TextField), 'x + 25');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(shown().length, 25);
    expect(tester.getRect(find.byType(TextField)).bottom,
        lessThanOrEqualTo(800));
    await state.load(force: true);
    expect(shown().length, 25);
    // Lines that call others with two digits
    state.updateFunction(25, 'Y12 + 1');
    expect(state.graphBody(25), contains('12'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('several functions in one line get a line each', (tester) async {
    await pump(tester, []);
    Future<void> type(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await type('sin(x), cos(x)');
    expect(shown(), ['sin(x)', 'cos(x)']);
    // The commas of pieces and of data separate no functions.
    await type('{x < 0: -x, x^2}');
    await type('boxplot -3 -4 -4 -5 -9');
    expect(shown().length, 4);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
}
