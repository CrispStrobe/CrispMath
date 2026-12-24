// The graph follows the input: the curve is there before Enter, an error is
// told where it was made, and the wheel zooms at the pointer.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/graphing_screen.dart';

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

  testWidgets('a function is edited in place, and Escape leaves it alone',
      (tester) async {
    AppState().updateFunction(0, 'x^2');
    AppState().updateFunction(1, 'sin(x)');
    await pump(tester);
    await tester.tap(find.text('Y1 = x^2'));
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
