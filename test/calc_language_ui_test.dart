// The extended calculator language reached through the real calculator screen
// and the notepad dispatcher.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/result_evidence.dart';
import 'package:crisp_math/screens/calculator_screen.dart';
import 'package:crisp_math/services/engine_service.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
  });

  Future<String> submit(WidgetTester tester, String expression) async {
    final bar =
        tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));
    bar.controller.setEditingValue(TextEditingValue(
      text: expression,
      selection: TextSelection.collapsed(offset: expression.length),
    ));
    bar.onEvaluate();
    await tester.pumpAndSettle();
    return AppState().history.first.result;
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: CalculatorScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('programmer, unit, statistics and date input', (tester) async {
    await open(tester);
    for (final (input, result) in [
      ('0xFF + 1', '256'),
      ('255 to hex', '0xFF'),
      ('0b1100 & 0b1010', '8'),
      ('(5 km + 300 m) to mi', '3.29326731886 mi'),
      ('electron_mass * c^2 to MeV', '0.510998950692 MeV'),
      ('stdevp([2, 4, 4, 4, 5, 5, 7, 9])', '2'),
      ('2026-01-31 + 1 month', '2026-02-28'),
      ('x + y where x = 3, y = 4', '7'),
      (r'\frac{100\text{ km}}{2\text{ h}}', '50 km/h'),
      ('5 km + 3 s', 'Error: cannot add km and s'),
    ]) {
      final got = await submit(tester, input);
      if (result.startsWith('Error')) {
        expect(got, startsWith('Error'), reason: input);
      } else {
        expect(got, result, reason: input);
      }
    }
  });

  testWidgets('a quantity can be stored and used', (tester) async {
    await open(tester);
    expect(await submit(tester, 'd = 150 km'), 'Stored d = 150 km');
    expect(AppState().getVariable('d'), '150 km');
    expect(await submit(tester, 'd / (2 h)'), '75 km/h');
    expect(await submit(tester, 'mask = 255 to hex'), 'Stored mask = 0xFF');
    expect(AppState().getVariable('mask'), '255');
    // A right-hand side with a free name still becomes a graph function.
    await submit(tester, 'q = x^2 + 1');
    expect(AppState().getVariable('q'), isNull);
  });

  testWidgets('a matrix can be stored and used', (tester) async {
    await open(tester);
    expect(await submit(tester, 'A = [[1,2],[3,4]]'), startsWith('Stored A = '));
    // Drawn, without the word that the engine wants.
    expect(find.byType(Math), findsOneWidget);
    expect(find.textContaining('Matrix('), findsNothing);
    // The worker is a real isolate.
    addTearDown(EngineService.shutdownForTest);
    Future<String> worker(String expression) async {
      final before = AppState().history.length;
      await submit(tester, expression);
      for (var i = 0; i < 200 && AppState().history.length == before; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      return AppState().history.first.result;
    }

    expect(await worker('A * A - 2 A'), 'Matrix([[5, 6], [9, 14]])');
    expect(await worker('A * [5,6]'), '[17, 39]');
    final bar =
        tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));
    bar.controller.setEditingValue(const TextEditingValue(
        text: '2A + A', selection: TextSelection.collapsed(offset: 6)));
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    // Was `3A`.
    expect(
        tester
            .widget<CalculatorInputBar>(find.byType(CalculatorInputBar))
            .resultPreview,
        '[[3, 6], [9, 12]]');
  });

  testWidgets('Ans keeps the value behind a notation', (tester) async {
    await open(tester);
    expect(await submit(tester, '255 to hex'), '0xFF');
    expect(await submit(tester, 'Ans to bin'), '0b11111111');
    expect(await submit(tester, 'Ans + 1'), '256');
    await submit(tester, '5 km + 300 m');
    expect(await submit(tester, 'Ans * 2 to m'), '10600 m');
  });

  testWidgets('the angle button changes numeric trigonometry only',
      (tester) async {
    await open(tester);
    expect(find.text('RAD'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('angle-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('angle:degrees')));
    await tester.pumpAndSettle();
    expect(find.text('DEG'), findsOneWidget);
    expect(AppState().angleMode, CalcAngleMode.degrees);
    expect(await submit(tester, 'sin(30)'), '0.5');
    expect(await submit(tester, 'asin(0.5)'), '30°');
    // A typed unit always wins over the setting.
    expect(await submit(tester, 'sin(pi/6 rad)'), '0.5');
    await AppState().load(force: true);
    expect(AppState().angleMode, CalcAngleMode.degrees, reason: 'persisted');
  });

  testWidgets('results record how they were computed', (tester) async {
    await open(tester);
    await submit(tester, '0xFF + 1');
    expect(AppState().history.first.resultEvidence!.accuracy,
        ResultAccuracy.exact);
    await submit(tester, 'normdist(1, 0, 1, 1)');
    final evidence = AppState().history.first.resultEvidence!;
    expect(evidence.accuracy, ResultAccuracy.approximate);
    expect(evidence.method, ComputationMethod.calculatorLanguage);
  });

  testWidgets('functions of the native library have a fallback',
      (tester) async {
    await open(tester);
    expect(await submit(tester, 'besselj(0, 1)'), '0.765197686558');
    expect(await submit(tester, 'pi(20000)'), startsWith('Error'));
  });

  testWidgets('the preview shows a result but never a half-typed error',
      (tester) async {
    await open(tester);
    final bar =
        tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));
    Future<String> preview(String text) async {
      bar.controller.setEditingValue(TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length)));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      return tester
          .widget<CalculatorInputBar>(find.byType(CalculatorInputBar))
          .resultPreview;
    }

    expect(await preview('255 to hex'), '0xFF');
    expect(await preview('5 km / 0'), isEmpty);
    expect(await preview('rand()'), isEmpty);
  });

  test('the notepad uses the same language', () async {
    final worker = <String>[];
    final dispatcher = NotepadDispatcher(
        formatNumber: (v) => v,
        angleMode: () => CalcAngleMode.degrees,
        evaluateExpression: (e) async {
          worker.add(e);
          return 'symbolic';
        });
    expect(await dispatcher.evaluate('0xFF + 1'), '256');
    expect(await dispatcher.evaluate('sin(30)'), '0.5');
    expect(await dispatcher.evaluate('(5.3 km) * 2 to m'), '10600 m');
    expect(await dispatcher.evaluate('mean([1, 2, 6]) + 1'), '4');
    expect(worker, isEmpty);
    expect(await dispatcher.evaluate('sin(x) + 1'), 'symbolic');
  });
}
