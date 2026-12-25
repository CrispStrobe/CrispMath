import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/services/engine_service.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:flutter/material.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> open(WidgetTester tester, Map<String, Object> stored) async {
    SharedPreferences.setMockInitialValues(
        {'crisp.onboardingDismissed': true, ...stored});
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.binding.setSurfaceSize(null);
      await EngineService.shutdownForTest();
    });
    await AppState().load(force: true);
    await tester.pumpWidget(const CrispMathApp());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the calculator understands everyday input', (tester) async {
    await open(tester, {});
    final edit = find.byTooltip('Edit expression');
    if (edit.evaluate().isNotEmpty) await tester.tap(edit);
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    Future<CalculationEntry> run(String text) async {
      await tester.enterText(field, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      return AppState().history.first;
    }

    const cases = {
      '80 + 19%': '95.2',
      '15% off 80': '68',
      'half of 30': '15',
      'what is 5 plus 3?': '8',
      'average of 3, 4, 8': '5',
      '(3+4i)*(1-2i)': '11 - 2i',
      '100 usd to eur': '92 EUR',
      '12:30 + 1:45': '14:15',
      '1 hour 20 min + 50 min': '2 h 10 min',
      '15/100': '3/20',
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      expect((await run(key)).result, value, reason: key);
    }
    expect((await run('hello there world')).result,
        'Error: unknown words: hello, there, world');
    expect(find.textContaining('hello, there, world'), findsWidgets);
    await run('15/100');
    expect(find.text('= 0.15'), findsWidgets);
    await run('100 usd to eur');
    expect(find.text('Approximate rate from June 2026'), findsWidgets);

    // An i of one's own is no imaginary unit.
    await run('i = 5');
    expect((await run('i^2')).result, '25');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('saved work with log is announced until it is read',
      (tester) async {
    await open(tester, {'crisp.functions': '["log(x)"]'});
    expect(find.textContaining('y = log(x)'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.byType(MaterialBanner), findsNothing);
    expect(AppState().worksWithLog, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('nothing is announced to anybody else', (tester) async {
    await open(tester, {'crisp.functions': '["ln(x)"]'});
    expect(find.byType(MaterialBanner), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  test('the notepad too', () async {
    final engine = CalculatorEngine();
    final dispatcher = NotepadDispatcher(
        yieldLocalWork: false,
        formatNumber: (v) => v,
        evaluateExpression: (e) async => engine.evaluate(e));
    const cases = {
      '80 + 19%': '95.2',
      '(3+4i)*(1-2i)': '11 - 2i',
      '1 hour 20 min + 50 min': '2 h 10 min',
      '17:15 - 8:30': '8:45',
      'hello there world': 'Error: unknown words: hello, there, world',
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      expect(await dispatcher.evaluate(key), value, reason: key);
    }
  });

  test('notepad lines carry no false tags', () async {
    final engine = CalculatorEngine();
    final dispatcher = NotepadDispatcher(
        yieldLocalWork: false,
        formatNumber: (v) => v,
        evaluateExpression: (e) async => engine.evaluate(e));
    final doc = NotepadDocument.fresh(name: 'n');
    doc.lines
      ..clear()
      ..addAll([
        for (final s in [
          'price = 80', '15% of price', 'half of price', //
          '1 hour 20 min + 50 min', '100 usd to eur', 'buy milk and bread', //
          'buy milk 3 + 4', '2x + 1', '32 °F in K', //
        ])
          NotepadLine.fresh(source: s)
      ]);
    await NotepadEvaluator(dispatcher: dispatcher.evaluate).evaluateAll(doc);
    expect([for (final l in doc.lines) l.cachedResult], [
      '80', '12', '40', '2 h 10 min', '92 EUR', null, '7', '2x + 1', '273.15 K', //
    ]);
    expect([for (final l in doc.lines) l.cachedFreeVars.join()],
        ['', '', '', '', '', '', anything, 'x', '']);
    expect(doc.lines[5].cachedError, isNull);
  });

  test('lists, trips and roots as other calculators take them', () async {
    const formulas = {
      '{1,2,3} * 2': '[1,2,3] * 2',
      '[1,2,3] . [4,5,6]': 'dot([1,2,3], [4,5,6])',
      '[1,0,0] x [0,1,0]': 'cross([1,0,0], [0,1,0])',
      '100 km at 80 km/h': '100 km / (80 km/h) to h',
      '6 ft 2 in cm': '6 ft 2 in to cm',
      // Not one of these
      '{1,2,3}': '{1,2,3}',
      '3.5 * 4': '3.5 * 4',
      'x^{2} * 3': 'x^{2} * 3',
      '{5} * 2': '{5} * 2',
    };
    formulas.forEach((typed, formula) =>
        expect(readNotation(typed), formula, reason: typed));

    final engine = CalculatorEngine();
    final dispatcher = NotepadDispatcher(
        yieldLocalWork: false,
        formatNumber: (v) => v,
        evaluateExpression: (e) async =>
            // What the algebra library answers where it is there
            e.contains('8') ? '(I*sin(pi/3) + cos(pi/3))*8^(1/3)' : engine.evaluate(e));
    final root = await dispatcher.evaluate('(-8)^(1/3)');
    expect(root, startsWith('1 + 1.7320508075688'));
  });
}
