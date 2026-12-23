import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/conic_section_screen.dart';
import 'package:crisp_math/screens/curve_analysis_input_screen.dart';
import 'package:crisp_math/screens/graphing_3d_screen.dart';
import 'package:crisp_math/screens/plane_analysis_screen.dart';
import 'package:crisp_math/widgets/calculator_keypad.dart';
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
    expect(find.text('Circle'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'C'), '1/4');
    await tester.pump();
    expect(find.text('Ellipse'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'C'), '-1');
    await tester.pump();
    expect(find.text('Hyperbola'), findsOneWidget);
    // Half a number is no number, and no result rather than one for zero.
    await tester.enterText(find.widgetWithText(TextField, 'C'), '1/');
    await tester.pump();
    expect(find.text('Hyperbola'), findsNothing);
    expect(find.text('Parabola'), findsNothing);
  });

  testWidgets('a plane follows its coefficients', (tester) async {
    await show(tester, const PlaneAnalysisScreen());
    expect(find.text('x + 2y - 2z = 6'), findsOneWidget);
    expect(find.text('(0, 3, 0)'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'b'), '1/2');
    await tester.pump();
    expect(find.text('(0, 12, 0)'), findsOneWidget);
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
