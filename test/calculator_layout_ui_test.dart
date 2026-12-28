// Hints, the angle unit, the phone toolbar, long results and the keypad on the
// real calculator screen.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/calculator_screen.dart';
import 'package:crisp_math/widgets/angle_mode_button.dart';
import 'package:crisp_math/widgets/calculator_button.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:crisp_math/widgets/calculator_keypad.dart';
import 'package:crisp_math/widgets/fitted_result_text.dart';
import 'package:crisp_math/widgets/start_examples.dart';
import 'package:crisp_math/widgets/list_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _problem = find.byKey(const ValueKey('input-problem'));
final _angle = find.byKey(const ValueKey('angle-mode'));

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'crisp.onboardingDismissed': true});
    await AppState().load(force: true);
  });

  CalculatorInputBar bar(WidgetTester tester) =>
      tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));

  Future<void> open(WidgetTester tester, Size size,
      {String language = 'en', double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
        locale: Locale(language),
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('en'), Locale('de'), Locale('fr'), Locale('es') //
        ],
        home: const Scaffold(body: CalculatorScreen())));
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String text) async {
    bar(tester).controller
      ..clear()
      ..insert(text);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, String key) async {
    final button = find.byWidgetPredicate(
        (w) => w is CalculatorButton && w.text == key);
    await tester.tap(button.first);
    await tester.pumpAndSettle();
  }

  const phone = Size(360, 640), desktop = Size(1200, 900);

  testWidgets('a mistake is named after a pause and goes with the next key',
      (tester) async {
    await open(tester, phone);
    await enter(tester, '5 km + 3 s');
    expect(_problem, findsNothing, reason: 'still typing');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(
        tester.widget<Text>(_problem).data, 'km and s do not measure the same thing.');
    bar(tester).controller.insert('*');
    await tester.pump();
    expect(_problem, findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(_problem, findsNothing, reason: 'unfinished');
    await enter(tester, '5 km + 3 m');
    await tester.pump(const Duration(seconds: 2));
    expect(_problem, findsNothing);
    expect(bar(tester).resultPreview, '5.003 km');
  });

  testWidgets('hints are translated', (tester) async {
    await open(tester, phone, language: 'de');
    await enter(tester, '5 km + 3 s');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('km und s messen nicht dasselbe.'), findsOneWidget);
  });

  testWidgets('the angle unit stands out beside results that depend on it',
      (tester) async {
    await open(tester, phone);
    await enter(tester, '2+2');
    bool strong() => tester.widget<AngleModeButton>(_angle).strong;
    expect(strong(), isFalse);
    await enter(tester, 'sin(30)');
    expect(strong(), isTrue);
    expect(bar(tester).resultPreview, startsWith('-0.988'));
    await tester.tap(_angle);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('angle:degrees')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(AppState().angleMode, CalcAngleMode.degrees);
    expect(bar(tester).resultPreview, '0.5', reason: 'recalculated');
    expect(find.text('DEG'), findsOneWidget);
  });

  final menu = find.byTooltip('Calculator menu');
  final toggle = find.byKey(const ValueKey('keypad-toggle'));
  final evaluateKey = find.byWidgetPredicate((w) =>
      w is CalculatorButton && w.text == CalculatorButton.evaluate ||
      w.key == const ValueKey('evaluate'));

  testWidgets('occasional tools are in one menu', (tester) async {
    AppState().addHistoryEntry('2+2', '4');
    for (final size in const [phone, desktop]) {
      await open(tester, size);
      expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
      expect(find.byIcon(Icons.help_outline), findsNothing);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.text('Scan math'), findsOneWidget);
      expect(find.text('Write math'), findsOneWidget);
      expect(find.text('Search history'), findsOneWidget);
      await tester.tap(find.text('Worked examples'));
      await tester.pumpAndSettle();
      expect(find.byType(ListDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('help mode shows its way out', (tester) async {
    await open(tester, phone);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Help mode'));
    await tester.pumpAndSettle();
    expect(AppState().helpMode, isTrue);
    await tester.tap(find.byIcon(Icons.help));
    await tester.pumpAndSettle();
    expect(AppState().helpMode, isFalse);
    expect(find.byIcon(Icons.help), findsNothing);
  });

  testWidgets('a computer shows the keypad when asked and remembers it',
      (tester) async {
    await open(tester, desktop);
    expect(find.byType(CalculatorKeypad), findsNothing);
    expect(evaluateKey, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(CalculatorKeypad), findsOneWidget);
    expect(evaluateKey, findsOneWidget, reason: 'the number pad has it now');
    await press(tester, '7');
    await press(tester, '*');
    await press(tester, '6');
    await press(tester, CalculatorButton.evaluate);
    expect(AppState().history.first.result, '42');
    await AppState().load(force: true);
    expect(AppState().calculatorKeypad, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byType(CalculatorKeypad), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('touch: there is always one key for the result', (tester) async {
    await open(tester, phone);
    expect(toggle, findsNothing);
    expect(evaluateKey, findsOneWidget);
    await tester.tap(find.text('Algebra'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('evaluate')), findsOneWidget);
  });

  testWidgets('an empty calculator offers examples that work', (tester) async {
    for (final example in StartExamples.calculatorExamples) {
      AppState().clearHistory();
      await open(tester, desktop);
      await tester.tap(find.text(example));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(bar(tester).controller.text, example);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(_problem, findsNothing, reason: example);
    }
    AppState().addHistoryEntry('2+2', '4');
    await tester.pumpAndSettle();
    expect(find.byType(StartExamples), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('examples are in the language of the app and have a preview',
      (tester) async {
    for (final MapEntry(key: language, value: examples)
        in StartExamples.examplesIn.entries) {
      for (final example in examples) {
        AppState().clearHistory();
        await open(tester, desktop, language: language);
        await tester.tap(find.text(example));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        if (!example.contains('=')) {
          expect(bar(tester).resultPreview, isNotEmpty, reason: example);
        }
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(_problem, findsNothing, reason: example);
      }
    }
    // A comma between digits
    await open(tester, desktop);
    await enter(tester, '2,5 * 1,3');
    expect(bar(tester).resultPreview, '3.25');
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('long results shrink, longer ones wrap in full', (tester) async {
    Future<double> size(String result) async {
      AppState().clearHistory();
      AppState().addHistoryEntry('a', result);
      await open(tester, phone);
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.descendant(
          of: find.byType(FittedResultText), matching: find.byType(Text)));
      expect(text.data, '= $result');
      expect(text.maxLines, isNull);
      return text.style!.fontSize!;
    }

    expect(await size('4'), 28);
    final medium = await size('1234.567 kg');
    expect(medium, lessThan(28));
    expect(await size('x + ' * 40), 18);
  });

  testWidgets('large text: hint and toolbar do not overflow', (tester) async {
    AppState().addHistoryEntry('2+2', '4');
    await open(tester, const Size(390, 844), textScale: 2);
    await enter(tester, 'sin(5 km)');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(_problem, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [phone, Size(390, 844), desktop]) {
    testWidgets('${size.width}: every number key is on screen', (tester) async {
      await open(tester, size);
      final pad = tester.getRect(find.byType(CalculatorKeypad));
      final keys = <String>{};
      for (final e in find
          .descendant(
              of: find.byType(CalculatorKeypad),
              matching: find.byType(CalculatorButton))
          .evaluate()) {
        final key = (e.widget as CalculatorButton).text;
        final rect = tester.getRect(find.byWidget(e.widget));
        if (rect.bottom <= pad.bottom && rect.right <= pad.right) keys.add(key);
      }
      expect(
          keys,
          containsAll([
            for (var i = 0; i < 10; i++) '$i', //
            'x', '^', 'sqrt', 'frac', 'π', 'to', 'units', '±', ',', 'Ans',
            CalculatorButton.evaluate,
          ]));
    });
  }

  testWidgets('a tablet held upright has the functions above the numbers',
      (tester) async {
    await open(tester, const Size(740, 1100));
    Rect key(String text) => tester.getRect(find.byWidgetPredicate(
        (w) => w is CalculatorButton && w.text == text));
    final pad = tester.getRect(find.byType(CalculatorKeypad));
    expect(key('sin').bottom, lessThanOrEqualTo(key('7').top));
    // The last key of the functions, without scrolling.
    expect(key('cbrt').bottom, lessThanOrEqualTo(key('7').top));
    expect(key(CalculatorButton.evaluate).bottom, lessThanOrEqualTo(pad.bottom));
    await press(tester, 'cbrt');
    await press(tester, '8');
    await press(tester, CalculatorButton.evaluate);
    expect(AppState().history.first.result, '2');
    await tester.tap(find.descendant(
        of: find.byType(CalculatorKeypad), matching: find.text('Algebra')));
    await tester.pumpAndSettle();
    expect(key('factor').bottom, lessThanOrEqualTo(key('7').top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a phone on its side has the keypad beside the input',
      (tester) async {
    await open(tester, const Size(760, 340));
    final keys = tester.getRect(find.byType(CalculatorKeypad));
    expect(keys.left,
        greaterThanOrEqualTo(tester.getRect(find.byType(CalculatorInputBar)).right));
    final seven = find.byWidgetPredicate(
        (w) => w is CalculatorButton && w.text == '7');
    expect(tester.getSize(seven).height, greaterThan(40));
    expect(evaluateKey, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the advanced keys stand under headings', (tester) async {
    await open(tester, phone);
    await tester.ensureVisible(find.text('Advanced'));
    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(find.text('Numbers'), findsOneWidget);
    expect(find.text('Statistics and probability'), findsOneWidget);
    expect(tester.getTopLeft(find.text('nCr')).dy,
        greaterThan(tester.getTopLeft(find.text('floor')).dy));
    await tester.tap(find.text('nCr'));
    await tester.pumpAndSettle();
    final input = bar(tester).controller;
    expect(input.text, 'nCr(, )');
    // Between the bracket and the comma.
    expect(input.selection.baseOffset, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the last advanced key can be scrolled to', (tester) async {
    await open(tester, phone);
    await tester.ensureVisible(find.text('Advanced'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    final last = find.byWidgetPredicate(
        (w) => w is CalculatorButton && w.text == '√(2,N)');
    expect(last, findsNothing);
    await tester.scrollUntilVisible(last, 120,
        scrollable: find.descendant(
            of: find.byType(CustomScrollView).last,
            matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(bar(tester).controller.text, startsWith('sqrt(2,'));
  });

  testWidgets('to, ± and units build an input', (tester) async {
    await open(tester, phone);
    for (final key in ['5', '±', '1']) {
      await press(tester, key);
    }
    expect(bar(tester).controller.text, '5±1');
    await press(tester, 'units');
    expect(find.byType(ListDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'kilometer');
    await tester.pumpAndSettle();
    await tester.tap(find
        .descendant(
            of: find.byType(ListDialog), matching: find.byType(ListTile))
        .first);
    await tester.pumpAndSettle();
    final withUnit = bar(tester).controller.text;
    expect(withUnit, startsWith('5±1'));
    expect(withUnit.length, greaterThan(3));
    await press(tester, 'to');
    expect(bar(tester).controller.text, '$withUnit to ');

    bar(tester).controller.clear();
    AppState().addHistoryEntry('250+5', '255');
    await press(tester, 'to');
    expect(bar(tester).controller.text, 'Ans to ');
  });
}
