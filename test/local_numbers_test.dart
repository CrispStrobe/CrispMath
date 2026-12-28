// Input in a language with a decimal comma: `sin(0,5)`, `max(2,5; 3)`, and the
// keys that type it.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/graph_expression.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/calculator_screen.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => commaIsDecimal = false);

  test('the arguments of a function with a number in its name', () {
    expect(readNumbers('f2(3,7)').text, 'f2(3,7)');
    expect(readNumbers('max2(2.5,4)').problem, isNull);
    // A bracket after a number is none.
    expect(readNumbers('2*(3,7)').text, '2*(3.7)');
  });

  test('a decimal comma inside the brackets of a function', () {
    const cases = {
      'sin(0,5)': 'sin(0.5)',
      'sqrt(2,25)': 'sqrt(2.25)',
      'max(2,5; 3)': 'max(2.5, 3)',
      'max(2,5, 3)': 'max(2.5, 3)',
      'mean(1,5;2,5;3)': 'mean(1.5, 2.5, 3)',
      'integrate(x^2; x; 0; 1,5)': 'integrate(x^2, x, 0, 1.5)',
      'round(1.234,56; 1)': 'round(1234.56, 1)',
      '2 * sin(0,5) + max(1; cos(0,25))': '2 * sin(0.5) + max(1, cos(0.25))',
      '(1,5; 2)': '(1.5, 2)',
      // Two arguments, or a list
      'gcd(12,18)': 'gcd(12,18)',
      'gcd(12,18, 24)': 'gcd(12,18, 24)',
      'max(1,2)': 'max(1,2)',
      'mean(1,2,3)': 'mean(1,2,3)',
      'round(2.5,1)': 'round(2.5,1)',
      'f(1,2)': 'f(1,2)',
      // Rows of a matrix, several assignments, text
      '[1,2;3,4]': '[1,2;3,4]',
      'a = 5; b = 6': 'a = 5; b = 6',
      '"a (1,5; 2)"': '"a (1,5; 2)"',
    };
    cases.forEach((typed, read) {
      expect(readLocalNumbers(typed), typed, reason: 'point: $typed');
    });
    commaIsDecimal = true;
    cases.forEach((typed, read) {
      expect(readLocalNumbers(typed), read, reason: typed);
      // What has been read once stays.
      expect(readLocalNumbers(read), read, reason: read);
    });
  });

  test('values on the pages of the analysis', () {
    const cases = {
      '(0.5, -1.25)': '(0,5; -1,25)',
      'ha = 4,  hb = 3,  hc = 2.4': 'ha = 4;  hb = 3;  hc = 2,4',
      'Odd, symmetric about 1.5': 'Odd, symmetric about 1,5',
      'a = 3, b = 4': 'a = 3, b = 4',
      '1.2300e-7': '1,2300e-7',
      '2.1, 3.9, 6.0': '2,1; 3,9; 6,0',
    };
    cases.forEach((stored, shown) => expect(showLocalValues(stored), stored));
    expect(showLocalLatex('0.5x'), '0.5x');
    commaIsDecimal = true;
    cases.forEach((stored, shown) => expect(showLocalValues(stored), shown));
    expect(showLocalLatex('0.5x'), '0{,}5x');
  });

  test('and shown the same way', () {
    const cases = {
      'max(2.5, 3)': 'max(2,5; 3)',
      'gcd(12,18)': 'gcd(12;18)',
      '2,5 * 1,3': '2,5 * 1,3',
      '2.5 * sin(0.5)': '2,5 * sin(0,5)',
      '24.12.2027 - 1.5 days': '24.12.2027 - 1,5 days',
      'Tage bis 24.12.': 'Tage bis 24.12.',
    };
    cases.forEach((stored, shown) => expect(showLocalNumbers(stored), stored));
    commaIsDecimal = true;
    cases.forEach((stored, shown) => expect(showLocalNumbers(stored), shown));
  });

  test('three decimals are no thousands where the comma is decimal', () {
    expect(readNumbers('3,125 * 2').problem, contains('ambiguous'));
    commaIsDecimal = true;
    expect(readNumbers('3,125 * 2').problem, isNull);
    expect(ExtendedCalculator.tryEvaluate('3,125 kg * 2')?.text, '6.25 kg');
  });

  test('notepad and graph read it too', () {
    String? body(String line) =>
        classifyNotepadLine(line, lineIndex: 0, firstCodeLineIndex: 0).body;
    commaIsDecimal = true;
    expect(body('max(2,5; 3)'), 'max(2.5, 3)');
    expect(body('a = sqrt(2,25)'), 'sqrt(2.25)');
    expect(GraphExpression.read('sin(0,5)*x').problem, isNull);
    expect(GraphExpression.read('(1,5; 2)').kind, GraphKind.points);
  });

  group('keypad', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AppState().load(force: true);
      AppState()
        ..setLocale(const Locale('de'))
        ..setCalculatorKeypad(true);
    });
    tearDown(() async {
      SharedPreferences.setMockInitialValues({});
      await AppState().load(force: true);
    });

    testWidgets('has the comma and the words of the language', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(
          locale: Locale('de'),
          localizationsDelegates: [
            AppLocalizationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('de')],
          home: Scaffold(body: CalculatorScreen())));
      await tester.pumpAndSettle();
      expect(find.text('Einheit'), findsOneWidget);
      expect(find.text('to'), findsNothing);
      for (final key in ['2', ',', '5', '×', '4']) {
        await tester.tap(find.text(key).last);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      final bar = tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));
      expect(bar.controller.text, startsWith('2,5'));
      expect(bar.resultPreview, '10');
      await tester.tap(find.text('in'));
      await tester.pump();
      expect(bar.controller.text, endsWith(' in '));
      await tester.pump(const Duration(seconds: 2));
    });
  });

  test('light or dark as the device, until one is chosen', () async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
    expect(AppState().themeMode, ThemeMode.system);
    SharedPreferences.setMockInitialValues({'crisp.themeMode': 'dark'});
    await AppState().load(force: true);
    expect(AppState().themeMode, ThemeMode.dark);
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
  });

  test('a list keeps its decimal commas', () {
    commaIsDecimal = true;
    addTearDown(() => commaIsDecimal = false);
    expect(readBareList('2,5; 4; 4; 5'), '[2.5, 4, 4, 5]');
    expect(readBareList('2,5, 4,5, 3'), '[2.5, 4.5, 3]');
    expect(readBareList('2,4,4,5'), '[2, 4, 4, 5]');
    expect(readBareList('12,50 €; 9 €; 1,234 €'), '[12.50 €, 9 €, 1.234 €]');
    commaIsDecimal = false;
    expect(readBareList('2,5; 4; 4; 5'), '[2.5, 4, 4, 5]');
    expect(readBareList('1,200, 950, 1,050'), '[1200, 950, 1050]');
    expect(readBareList('1,234,567'), isNull);
    expect(readBareList('a = 5; b = 6; a + b'), isNull);
  });
}
