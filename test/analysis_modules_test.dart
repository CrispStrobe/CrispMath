import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/conic_section_screen.dart';
import 'package:crisp_math/screens/curve_analysis_input_screen.dart';
import 'package:crisp_math/screens/graphing_3d_screen.dart';
import 'package:crisp_math/screens/plane_analysis_screen.dart';
import 'package:crisp_math/widgets/calculator_keypad.dart';
import 'package:crisp_math/widgets/conic_plot.dart';
import 'package:crisp_math/widgets/module_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> show(WidgetTester tester, Widget screen,
    {Size size = const Size(1280, 800),
    Locale locale = const Locale('en')}) async {
  SharedPreferences.setMockInitialValues({});
  await AppState().load(force: true);
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('de')],
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: screen));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  final computer = TargetPlatformVariant.only(TargetPlatform.linux);

  test('a number may be calculated, and what is none is not zero', () {
    for (final (text, value) in [
      ('-2', -2.0), ('0,5', .5), ('0.5', .5), ('1/4', .25), ('−3', -3.0), //
      ('sqrt(4)', 2.0), (' 7 ', 7.0),
    ]) {
      expect(readModuleNumber(text), closeTo(value, 1e-12), reason: text);
    }
    for (final text in ['', '1/', 'abc', '1/0', '--', '1 2 3']) {
      expect(readModuleNumber(text), isNull, reason: text);
    }
  });

  testWidgets('a conic is classified while it is typed', (tester) async {
    await show(tester, const ConicSectionScreen());
    final equation = find.byType(TextField);
    Future<void> type(String text) async {
      await tester.enterText(equation, text);
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    expect(find.text('Circle'), findsOneWidget);
    expect(find.text('(2, 3)'), findsOneWidget);
    expect(find.byType(ConicPlot), findsOneWidget);
    await type('x²/9 + y²/4 = 1');
    expect(find.text('Ellipse'), findsOneWidget);
    // √5 to either side.
    expect(find.text('(-2.23607, 0),  (2.23607, 0)'), findsOneWidget);
    await type('x^2/4 - y^2 = 1');
    expect(find.text('Hyperbola'), findsOneWidget);
    expect(find.text('y = 0.5x,  y = -0.5x'), findsOneWidget);
    await type('y = x^2');
    expect(find.text('Parabola'), findsOneWidget);
    expect(find.text('y = -0.25'), findsOneWidget);
    // Half an equation is none, and has no result rather than the one before.
    await type('y = x^');
    expect(find.text('Parabola'), findsNothing);
    expect(find.byType(ConicPlot), findsNothing);
    expect(find.textContaining('An equation in x and y'), findsOneWidget);
    await type('x^2 + y^2 + z^2 = 1');
    expect(find.byType(ConicPlot), findsNothing);
    await type('x^2 + y^2 = -1');
    expect(find.text('No real points'), findsOneWidget);
    await type('x^2 = y^2');
    expect(find.text('y = x,  y = -x'), findsOneWidget);
    await type('x + y = 2');
    expect(find.text('y = -x + 2'), findsOneWidget);
    await tester.tap(find.widgetWithText(ActionChip, 'x*y = 1'));
    await tester.pump();
    expect(find.text('Hyperbola'), findsOneWidget);
  });

  testWidgets('a plane follows its coefficients', (tester) async {
    await show(tester, const PlaneAnalysisScreen());
    // In the field, among the examples and as the result.
    expect(find.text('x + 2y - 2z = 6'), findsNWidgets(3));
    expect(find.text('(0, 3, 0)'), findsOneWidget);
    // (6, 0, 0) and the directions satisfy the equation without its 6.
    expect(find.text('(6, 0, 0) + s·(-2, 1, 0) + t·(2, 0, 1)'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'x + y/2 - 2z = 6');
    await tester.pump();
    expect(find.text('(0, 12, 0)'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'x^2 + y = 6');
    await tester.pump();
    expect(find.textContaining('An equation in x, y and z'), findsOneWidget);
    expect(find.text('(0, 12, 0)'), findsNothing);
    await tester.tap(find.text('Parametric'));
    await tester.pump();
    expect(find.text('x = 1'), findsOneWidget);
  });

  testWidgets('results fit a phone in German', (tester) async {
    for (final screen in const [
      ConicSectionScreen(),
      PlaneAnalysisScreen(),
      CurveAnalysisInputScreen(initialFunction: 'x^2 - 4'),
    ]) {
      await show(tester, screen,
          size: const Size(360, 740), locale: const Locale('de'));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a curve is analysed as it is typed', (tester) async {
    await show(
        tester, const CurveAnalysisInputScreen(initialFunction: 'x^2-4'));
    expect(find.byType(CalculatorKeypad), findsNothing);
    expect(find.text('Local Minimum'), findsOneWidget);
    expect(find.bySemanticsLabel('x = -2, x = 2'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '4-x^2');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Local Maximum'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '42');
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Local Maximum'), findsNothing);
    expect(find.textContaining('Enter a function of x'), findsOneWidget);
  }, variant: computer);

  testWidgets('the example gives way and the curve has an overview',
      (tester) async {
    Finder formula(String said) => find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == said);
    await show(tester, const CurveAnalysisInputScreen());
    await tester.pump();
    expect(find.text('Odd: symmetric about the origin'), findsOneWidget);
    // As one key does it: the selection is replaced, by a bracket as well.
    tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: '(', selection: TextSelection.collapsed(offset: 1)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isNot(contains('x^3')));
    await tester.enterText(find.byType(TextField), 'sin(2x)');
    await tester.pump(const Duration(milliseconds: 400));
    expect(formula('-1 ≤ y ≤ 1'), findsOneWidget);
    expect(formula('pi'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '(x^2+1)/(x-1)');
    await tester.pump(const Duration(milliseconds: 400));
    expect(formula('x = 1, y = x + 1'), findsOneWidget);
  }, variant: computer);

  testWidgets('a phone shows the keypad while the function is edited',
      (tester) async {
    await show(tester, const CurveAnalysisInputScreen(initialFunction: 'x^2-4'),
        size: const Size(390, 844));
    expect(find.byType(CalculatorKeypad), findsNothing);
    expect(find.text('Local Minimum'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('curve-input')));
    await tester.pump();
    expect(find.byType(CalculatorKeypad), findsOneWidget);
    await tester.tap(find.byIcon(Icons.check));
    await tester.pump();
    expect(find.byType(CalculatorKeypad), findsNothing);
  });

  testWidgets('a surface is there at once and follows what is typed',
      (tester) async {
    final surface = find.byWidgetPredicate((w) =>
        w is CustomPaint && '${w.painter.runtimeType}' == '_Surface3DPainter');
    Future<void> settle() => tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1500)));
    await show(tester, const Graphing3DScreen());
    await settle();
    await tester.pump();
    expect(surface, findsOneWidget);
    await tester.enterText(find.byType(TextField), 'x +* y');
    await tester.pump(const Duration(milliseconds: 500));
    await settle();
    await tester.pump();
    // Not the surface of the function before.
    expect(surface, findsNothing);
    await tester.enterText(find.byType(TextField), 'x^2 - y^2');
    await tester.pump(const Duration(milliseconds: 500));
    await settle();
    await tester.pump();
    expect(surface, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
