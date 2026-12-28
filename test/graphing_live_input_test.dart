// The graph follows the input: the curve is there before Enter, an error is
// told where it was made, and the wheel zooms at the pointer.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/graphing_screen.dart';
import 'package:crisp_math/widgets/keypad_grid.dart';
import 'package:crisp_math/widgets/latex_input_field.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
    for (var i = 0; i < 10; i++) {
      AppState().clearFunction(i);
    }
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: [AppLocalizationsDelegate()],
      supportedLocales: [Locale('en')],
      home: GraphingScreen(),
    ));
    await tester.pumpAndSettle();
  }

  GraphPainter painter(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<GraphPainter>()
      .single;

  final field = find.byType(TextField);
  final computer = TargetPlatformVariant.only(TargetPlatform.linux);

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(field, text);
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('a curve is drawn while it is typed', (tester) async {
    await pump(tester);
    await type(tester, 'x^2');
    expect(painter(tester).functions, ['x^2']);
    expect(AppState().graphFunctions.first, isEmpty,
        reason: 'It is added with Enter');

    // Half an input keeps the last curve, and half a name is no parameter.
    for (final text in ['x^2+', 'x^2+sin(', 'si']) {
      await type(tester, text);
      expect(painter(tester).functions, ['x^2'], reason: text);
    }

    await type(tester, '');
    expect(painter(tester).functions, isEmpty);
    await tester.pumpAndSettle();
  }, variant: computer);

  testWidgets('a function is plotted once', (tester) async {
    await pump(tester);
    Future<void> enter(String text) async {
      await type(tester, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    int plotted() => AppState().graphFunctions.where((f) => f.isNotEmpty).length;
    await enter('x^2+1');
    await enter('x^2 + 1');
    expect(plotted(), 1);
    expect(find.text('Already plotted as Y1'), findsOneWidget);
    // Its preview would lie on the curve in another colour.
    expect(painter(tester).functions.where((f) => f.isNotEmpty), hasLength(1));
    await type(tester, 'x^2+3');
    expect(painter(tester).functions.where((f) => f.isNotEmpty), hasLength(2));
    await type(tester, 'x^2+1');
    expect(painter(tester).functions.where((f) => f.isNotEmpty), hasLength(1));
    // Another one is added as before.
    await enter('x^2 + 2');
    expect(plotted(), 2);
    expect(find.text('Already plotted as Y1'), findsNothing);

    // One that is not shown comes back.
    AppState().setGraphHidden(0, true);
    await enter('x^2+1');
    expect(plotted(), 2);
    expect(AppState().hiddenGraphs, isEmpty);
    expect(find.text('Already plotted as Y1'), findsNothing);
  }, variant: computer);

  testWidgets('Enter tells what is wrong at the input', (tester) async {
    await pump(tester);
    await type(tester, 'sin(x)+');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.textContaining('ends with an operator'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(AppState().graphFunctions.every((f) => f.isEmpty), isTrue);

    await type(tester, 'sin(x)');
    expect(find.textContaining('ends with an operator'), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions.first, 'sin(x)');
  }, variant: computer);

  testWidgets('equations, areas and points go into the same input',
      (tester) async {
    await pump(tester);
    for (final text in ['y = 2x + 1', 'x^2 + y^2 = 25', 'y > x', '(3, 4)']) {
      await type(tester, text);
      expect(find.text('y ='), findsNothing, reason: text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }
    expect(find.text('y ='), findsOneWidget);
    expect(AppState().graphFunctions.take(4),
        ['2x+1', 'x^2+y^2 = 25', 'y > x', '(3, 4)']);
    expect(AppState().functionParameters, isEmpty);
    expect(find.byType(Slider), findsNothing);
    // Only a function has a name.
    expect(find.bySemanticsLabel('Y1 = 2x+1'), findsOneWidget);
    expect(find.bySemanticsLabel('x^2+y^2 = 25'), findsOneWidget);
  }, variant: computer);

  testWidgets('words and equations without x are explained', (tester) async {
    await pump(tester);
    for (final (text, error) in [
      ('hello world', 'mean nothing here: hello, world'),
      ('a = 3', 'neither an x nor a y'),
      ('x = 1 = y', 'cannot be drawn'),
      ('x =', 'ends with an operator'),
    ]) {
      await type(tester, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining(error), findsOneWidget, reason: text);
    }
    expect(AppState().graphFunctions.every((f) => f.isEmpty), isTrue);
  }, variant: computer);

  testWidgets('a phone has the keys for a circle', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(LatexInputField));
    await tester.pumpAndSettle();
    Future<void> press(String key) async {
      await tester.tap(find
          .descendant(
              of: find.byType(KeypadGrid), matching: find.text(key))
          .first);
      await tester.pump();
    }

    for (final key in ['x', '+', 'y', '=', '2']) {
      await press(key);
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(painter(tester).functions, ['x+y= 2']);
    await tester.tap(find.byTooltip('Plot'));
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions.first, 'x+y = 2');
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a function is edited in place, and Escape leaves it alone',
      (tester) async {
    AppState().updateFunction(0, 'x^2');
    AppState().updateFunction(1, 'sin(x)');
    await pump(tester);
    await tester.tap(find.bySemanticsLabel('Y1 = x^2'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'x^2');
    await type(tester, 'x^3');
    expect(painter(tester).functions, ['x^3', 'sin(x)']);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(painter(tester).functions, ['x^2', 'sin(x)']);
    expect(AppState().graphFunctions.first, 'x^2');
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
  }, variant: computer);

  testWidgets('the name and the slider of what was plotted are in view',
      (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (i, f) in ['sin(x)', 'x^2 - 2', '3*x^2 + 2*x', 'cos(2*x)'].indexed) {
      AppState().updateFunction(i, f);
    }
    await pump(tester);

    await type(tester, 'a*x^3 + a');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final slider = find.byType(Slider);
    void inView() {
      final place = tester.getRect(slider);
      expect(place.left, greaterThanOrEqualTo(0));
      expect(place.right, lessThanOrEqualTo(390));
    }

    inView();
    AppState().updateFunction(4, 'cos(3*x)');
    await tester.pumpAndSettle();

    // Y1 is far to the left now.
    tester
        .widget<InkWell>(find
            .ancestor(
                of: find.byWidgetPredicate((w) =>
                    w is Semantics && w.properties.label == 'Y1 = sin(x)'),
                matching: find.byType(InkWell))
            .first)
        .onTap!();
    await tester.pumpAndSettle();
    await type(tester, 'b*x');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions.first, 'b*x');
    inView();
  }, variant: computer);

  testWidgets('the wheel zooms at the pointer', (tester) async {
    AppState().updateFunction(0, 'x');
    await pump(tester);
    final plot = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is GraphPainter);
    final box = tester.getRect(plot);
    final at = box.topLeft + const Offset(150, 100);
    double xAt() {
      final p = painter(tester);
      return (at.dx - box.left - box.width / 2 - p.offset.dx) / (25 * p.scale);
    }

    final x = xAt(), scale = painter(tester).scale;
    final pointer = TestPointer(1, PointerDeviceKind.mouse)..hover(at);
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -200)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(painter(tester).scale, greaterThan(scale));
    expect(xAt(), moreOrLessEquals(x, epsilon: 1e-9));

    // One turn is one step back.
    await tester.tap(find.byTooltip('Undo graph change'));
    await tester.pumpAndSettle();
    expect(painter(tester).scale, scale);
  }, variant: computer);

  testWidgets('an empty graph offers functions to try', (tester) async {
    await pump(tester);
    await tester.tap(find.text('a*x + b'));
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions.first.replaceAll(' ', ''), 'a*x+b');
    expect(find.byType(Slider), findsNWidgets(2));
    expect(find.text('Try'), findsNothing);
  }, variant: computer);
}
